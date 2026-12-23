//! Borrowed buffers cross only during a call. Background requests copy their inputs.
#[cfg(feature = "http")]
mod http;
#[cfg(feature = "studio")]
#[path = "../../adapters/studio/bridge.rs"]
mod studio;
#[cfg(feature = "websocket")]
mod websocket;

#[repr(C)]
#[derive(Clone, Copy)]
pub struct Buffer {
    ptr: *const u8,
    len: usize,
}

impl Buffer {
    unsafe fn bytes(&self) -> &[u8] {
        if self.len == 0 {
            return &[];
        }
        std::slice::from_raw_parts(self.ptr, self.len)
    }
    unsafe fn text(&self) -> Option<&str> {
        std::str::from_utf8(self.bytes()).ok()
    }
    fn view(s: &[u8]) -> Self {
        Self {
            ptr: s.as_ptr(),
            len: s.len(),
        }
    }
}

#[repr(C)]
pub struct Header {
    name: Buffer,
    value: Buffer,
}
type Headers = Vec<(String, String)>;

unsafe fn copy_headers(ptr: *const Header, n: usize) -> Option<Headers> {
    if n == 0 {
        return Some(vec![]);
    }
    let mut result = Vec::new();
    for h in std::slice::from_raw_parts(ptr, n) {
        let k = h.name.text()?;
        let v = h.value.text()?;
        if k.is_empty()
            || !k
                .bytes()
                .all(|b| b.is_ascii_alphanumeric() || b"!#$%&'*+-.^_`|~".contains(&b))
            || v.chars().any(char::is_control)
            || matches!(
                k.to_ascii_lowercase().as_str(),
                "host" | "content-length" | "transfer-encoding" | "connection" | "upgrade"
            )
        {
            return None;
        }
        result.push((k.to_owned(), v.to_owned()));
    }
    Some(result)
}

#[cfg(feature = "fixture")]
#[path = "../../tests/network/echo.rs"]
mod fixture;
