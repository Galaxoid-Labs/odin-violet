use super::*;
use std::{
    collections::VecDeque,
    io::ErrorKind,
    net::{TcpStream, ToSocketAddrs},
    sync::Mutex,
    thread,
    time::{Duration, Instant},
};
use tungstenite::{
    client::IntoClientRequest, protocol::WebSocketConfig, stream::MaybeTlsStream, Error, Message,
};

const CAP: usize = 16;
const MAX: usize = 65536;
const CONNECTING: i32 = 0;
const OPEN: i32 = 1;
const CLOSING: i32 = 2;
const CLOSED: i32 = 3;
const FAILED: i32 = 4;

// The queue lock never covers DNS, network I/O or waiting.
#[derive(Default)]
struct Queues {
    state: i32,
    error: i32,
    incoming: VecDeque<Message>,
    outgoing: VecDeque<Message>,
}

pub struct Client {
    request: Mutex<Option<tungstenite::handshake::client::Request>>,
    queues: Mutex<Queues>,
}

#[no_mangle]
pub unsafe extern "C" fn ovw_new(url: Buffer, headers: *const Header, n: usize) -> *mut Client {
    let make = || {
        let mut req = url.text()?.into_client_request().ok()?;
        if !matches!(req.uri().scheme_str(), Some("ws" | "wss"))
            || req.uri().authority()?.as_str().contains('@')
        {
            return None;
        }
        for (name, value) in copy_headers(headers, n)? {
            if name.to_ascii_lowercase().starts_with("sec-websocket-") {
                return None;
            }
            let k = tungstenite::http::header::HeaderName::from_bytes(name.as_bytes()).ok()?;
            req.headers_mut().append(k, value.parse().ok()?);
        }
        Some(Client {
            request: Mutex::new(Some(req)),
            queues: Mutex::default(),
        })
    };
    make().map_or(std::ptr::null_mut(), |c| Box::into_raw(Box::new(c)))
}

fn blocked(e: &Error) -> bool {
    matches!(e,Error::Io(io) if io.kind()==ErrorKind::WouldBlock)
}

fn session(c: &Client) -> Result<(), i32> {
    let req = c.request.lock().unwrap().take().ok_or(1)?;
    let host = req.uri().host().ok_or(1)?;
    let port = req
        .uri()
        .port_u16()
        .unwrap_or(if req.uri().scheme_str() == Some("wss") {
            443
        } else {
            80
        });
    let addr = (host, port)
        .to_socket_addrs()
        .map_err(|_| 6)?
        .find(|a| a.is_ipv4())
        .ok_or(6)?;
    let timeout = Duration::from_secs(10);
    let tcp = TcpStream::connect_timeout(&addr, timeout).map_err(|_| 6)?;
    tcp.set_read_timeout(Some(timeout)).map_err(|_| 6)?;
    tcp.set_write_timeout(Some(timeout)).map_err(|_| 6)?;
    let config = WebSocketConfig::default()
        .read_buffer_size(8192)
        .write_buffer_size(0)
        .max_write_buffer_size(2 * MAX)
        .max_message_size(Some(MAX))
        .max_frame_size(Some(MAX));
    let (mut socket, _) =
        tungstenite::client_tls_with_config(req, tcp, Some(config), None).map_err(|_| 7)?;
    let stream = match socket.get_ref() {
        MaybeTlsStream::Plain(s) => s,
        MaybeTlsStream::Rustls(s) => &s.sock,
        _ => return Err(7),
    };
    stream.set_nonblocking(true).map_err(|_| 6)?;
    {
        let mut q = c.queues.lock().unwrap();
        if q.state == CONNECTING {
            q.state = OPEN
        }
    }
    let mut closing = false;
    let mut close_started = None;
    loop {
        let mut progress = false;
        let flushed = match socket.flush() {
            Ok(()) => true,
            Err(Error::ConnectionClosed) => return Ok(()),
            Err(e) if blocked(&e) => false,
            Err(_) => return Err(8),
        };
        if c.queues.lock().unwrap().state == CLOSING {
            let start = close_started.get_or_insert_with(Instant::now);
            if start.elapsed() > Duration::from_secs(2) {
                return Err(8);
            }
        }
        if flushed && !closing {
            let (msg, stop) = {
                let mut q = c.queues.lock().unwrap();
                (q.outgoing.pop_front(), q.state == CLOSING)
            };
            let result = if let Some(m) = msg {
                progress = true;
                socket.send(m)
            } else if stop {
                closing = true;
                socket.close(None)
            } else {
                Ok(())
            };
            if let Err(e) = result {
                if !blocked(&e) {
                    return Err(8);
                }
            }
        }
        match socket.read() {
            Ok(Message::Close(_)) => {
                let _ = socket.flush();
                return Ok(());
            }
            Ok(Message::Ping(_)) => {} // tungstenite automatically queues pong
            Ok(m) => {
                let mut q = c.queues.lock().unwrap();
                if q.incoming.len() >= CAP {
                    return Err(9);
                }
                q.incoming.push_back(m);
                progress = true;
            }
            Err(Error::ConnectionClosed) => return Ok(()),
            Err(e) if blocked(&e) => {}
            Err(_) => return Err(8),
        }
        if !progress {
            thread::sleep(Duration::from_millis(12))
        }
    }
}

#[no_mangle]
pub extern "C" fn ovw_run(c: &Client) {
    let result = session(c);
    let mut q = c.queues.lock().unwrap();
    q.error = result.err().unwrap_or(0);
    q.state = if q.error == 0 { CLOSED } else { FAILED };
}

#[no_mangle]
pub extern "C" fn ovw_state(c: &Client, error: &mut i32) -> i32 {
    let q = c.queues.lock().unwrap();
    *error = q.error;
    q.state
}

#[no_mangle]
pub unsafe extern "C" fn ovw_send(c: &Client, kind: i32, data: Buffer) -> i32 {
    if data.len > MAX || (kind == 3 && data.len > 125) {
        return 4;
    }
    let mut q = c.queues.lock().unwrap();
    if q.state >= CLOSING {
        return 2;
    }
    if q.outgoing.len() >= CAP {
        return 3;
    }
    let m = match kind {
        1 => match data.text() {
            Some(s) => Message::text(s.to_owned()),
            None => return 1,
        },
        2 => Message::binary(data.bytes().to_vec()),
        3 => Message::Ping(data.bytes().to_vec().into()),
        _ => return 1,
    };
    q.outgoing.push_back(m);
    0
}

#[no_mangle]
pub unsafe extern "C" fn ovw_recv(
    c: &Client,
    buf: *mut u8,
    len: usize,
    n: &mut usize,
    kind: &mut i32,
) -> i32 {
    let mut q = c.queues.lock().unwrap();
    let Some(m) = q.incoming.front() else {
        return if q.error != 0 {
            q.error
        } else if q.state == CLOSED {
            2
        } else {
            5
        };
    };
    *kind = match m {
        Message::Text(_) => 1,
        Message::Binary(_) => 2,
        Message::Pong(_) => 4,
        _ => return 8,
    };
    *n = m.len();
    if len < *n {
        return 4;
    }
    if *n > 0 {
        let data = m.clone().into_data();
        std::ptr::copy_nonoverlapping(data.as_ptr(), buf, *n)
    }
    q.incoming.pop_front();
    0
}

#[no_mangle]
pub extern "C" fn ovw_close(c: &Client) {
    let mut q = c.queues.lock().unwrap();
    if q.state < CLOSING {
        q.state = CLOSING
    }
}

#[no_mangle]
pub unsafe extern "C" fn ovw_drop(c: *mut Client) {
    drop(Box::from_raw(c))
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn rejects_invalid_headers_and_protocols() {
        unsafe {
            for url in ["http://localhost/", "ws://user@example.com/"] {
                assert!(ovw_new(Buffer::view(url.as_bytes()), std::ptr::null(), 0).is_null());
            }
            for (name, value) in [
                ("X-Test", "a\r\nb"),
                ("Host", "example.com"),
                ("Sec-WebSocket-Key", "x"),
            ] {
                let header = Header {
                    name: Buffer::view(name.as_bytes()),
                    value: Buffer::view(value.as_bytes()),
                };
                assert!(ovw_new(Buffer::view(b"wss://example.com/"), &header, 1).is_null());
            }
        }
    }

    #[test]
    fn queue_limits_and_retry() {
        unsafe {
            let raw = ovw_new(Buffer::view(b"wss://example.com/"), std::ptr::null(), 0);
            assert!(!raw.is_null());
            let c = &*raw;
            assert_eq!(ovw_send(c, 1, Buffer::view(&[0xff])), 1);
            assert_eq!(ovw_send(c, 2, Buffer::view(&vec![0; MAX + 1])), 4);
            for _ in 0..CAP {
                assert_eq!(ovw_send(c, 1, Buffer::view(b"hi")), 0)
            }
            assert_eq!(ovw_send(c, 1, Buffer::view(b"hi")), 3);
            c.queues
                .lock()
                .unwrap()
                .incoming
                .push_back(Message::text("test"));
            let (mut n, mut kind) = (0, 0);
            let mut buf = [0; 4];
            assert_eq!(ovw_recv(c, buf.as_mut_ptr(), 1, &mut n, &mut kind), 4);
            assert_eq!((n, kind), (4, 1));
            assert_eq!(ovw_recv(c, buf.as_mut_ptr(), 4, &mut n, &mut kind), 0);
            assert_eq!(buf, *b"test");
            assert_eq!(ovw_recv(c, buf.as_mut_ptr(), 4, &mut n, &mut kind), 5);
            ovw_close(c);
            assert_eq!(ovw_send(c, 1, Buffer::view(b"hi")), 2);
            ovw_drop(raw);
        }
    }
}
