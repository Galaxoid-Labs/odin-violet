use super::*;
use std::io::{self, Read};
use violet::http as api;

pub struct Request {
    method: String,
    url: String,
    headers: Headers,
    body: Vec<u8>,
    limit: usize,
    response: Option<api::Response>,
    reader: Option<Box<dyn Read + Send>>,
}

#[repr(C)]
pub struct ResultView {
    status: i32,
    count: usize,
    body: Buffer,
    length: i64,
}

fn error(e: io::Error) -> i32 {
    use io::ErrorKind::*;
    match e.kind() {
        InvalidInput => 1,
        TimedOut | WouldBlock => 2,
        NotConnected | ConnectionRefused | ConnectionReset | ConnectionAborted
        | AddrNotAvailable => 3,
        _ if e.to_string().contains("too large") || e.to_string().contains("byte limit") => 4,
        _ => 5,
    }
}

#[no_mangle]
pub unsafe extern "C" fn ovh_new(
    method: Buffer,
    url: Buffer,
    headers: *const Header,
    n: usize,
    body: Buffer,
    limit: usize,
) -> *mut Request {
    let make = || {
        let method = method.text()?;
        let url = url.text()?;
        let rest = url.strip_prefix("https://")?;
        if method.is_empty()
            || !method.bytes().all(|b| b.is_ascii_uppercase() || b == b'-')
            || rest.is_empty()
            || rest.starts_with('/')
            || rest.split('/').next()?.contains(['@', '?'])
            || url.contains('#')
            || url.chars().any(|c| c.is_control() || c.is_whitespace())
        {
            return None;
        }
        Some(Request {
            method: method.into(),
            url: url.into(),
            headers: copy_headers(headers, n)?,
            body: body.bytes().to_vec(),
            limit,
            response: None,
            reader: None,
        })
    };
    make().map_or(std::ptr::null_mut(), |r| Box::into_raw(Box::new(r)))
}

#[no_mangle]
pub unsafe extern "C" fn ovh_run(r: &mut Request, out: &mut ResultView, redirects: i32) -> i32 {
    let h: Vec<_> = r
        .headers
        .iter()
        .map(|(k, v)| (k.as_str(), v.as_str()))
        .collect();
    if redirects >= 0 {
        // Never forward custom headers to a redirect destination.
        let result = if redirects == 0 {
            api::get_stream(&r.url, &h)
        } else {
            api::get_stream_follow(&r.url, &h, &[], redirects as usize)
        };
        match result {
            Ok((status, length, reader)) => {
                r.reader = Some(reader);
                out.status = status.into();
                out.length = length.and_then(|n| n.try_into().ok()).unwrap_or(-1);
                0
            }
            Err(e) => error(e),
        }
    } else {
        match api::request_with_limit(&r.method, &r.url, &h, &r.body, r.limit) {
            Ok(resp) => {
                out.status = resp.status.into();
                out.count = resp.headers.len();
                out.body = Buffer::view(&resp.body);
                r.response = Some(resp);
                0
            }
            Err(e) => error(e),
        }
    }
}

#[no_mangle]
pub unsafe extern "C" fn ovh_header(r: &Request, i: usize, h: &mut Header) -> bool {
    if let Some((k, v)) = r.response.as_ref().and_then(|resp| resp.headers.get(i)) {
        *h = Header {
            name: Buffer::view(k.as_bytes()),
            value: Buffer::view(v.as_bytes()),
        };
        true
    } else {
        false
    }
}

#[no_mangle]
pub unsafe extern "C" fn ovh_read(r: &mut Request, buf: *mut u8, len: usize, n: &mut usize) -> i32 {
    let Some(reader) = r.reader.as_mut() else {
        return 1;
    };
    match reader.read(std::slice::from_raw_parts_mut(buf, len)) {
        Ok(count) => {
            *n = count;
            0
        }
        Err(e) => error(e),
    }
}

#[no_mangle]
pub unsafe extern "C" fn ovh_drop(r: *mut Request) {
    drop(Box::from_raw(r))
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn rejects_request_injection() {
        for (method, url) in [
            ("GET", "http://localhost/"),
            ("GET", "https://example.com/\r\nX-Foo:bar"),
            ("GET /", "https://example.com/"),
            ("GET", "https://user@example.com/"),
        ] {
            let r = unsafe {
                ovh_new(
                    Buffer::view(method.as_bytes()),
                    Buffer::view(url.as_bytes()),
                    std::ptr::null(),
                    0,
                    Buffer::view(b""),
                    10,
                )
            };
            assert!(r.is_null());
        }
    }

    #[test]
    fn copies_request_inputs() {
        let mut bytes = b"payload".to_vec();
        let r = unsafe {
            let h = Header {
                name: Buffer::view(b"Content-Type"),
                value: Buffer::view(b"text/plain"),
            };
            ovh_new(
                Buffer::view(b"POST"),
                Buffer::view(b"https://example.com/"),
                &h,
                1,
                Buffer::view(&bytes),
                1024,
            )
        };
        assert!(!r.is_null());
        bytes.fill(0);
        let owned = unsafe { Box::from_raw(r) };
        assert_eq!(owned.headers[0].1, "text/plain");
        assert_eq!(owned.body, b"payload");
    }
}
