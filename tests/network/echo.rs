//! Test-only echo peer. The Odin side binds a loopback listener and owns the socket.
use std::{mem::ManuallyDrop, net::TcpStream, os::fd::FromRawFd, time::Duration};
use tungstenite::Message;

#[no_mangle]
pub unsafe extern "C" fn ov_test_echo(fd: i32) -> bool {
    let stream = ManuallyDrop::new(TcpStream::from_raw_fd(fd));
    let timeout = Some(Duration::from_secs(5));
    if stream.set_read_timeout(timeout).is_err() || stream.set_write_timeout(timeout).is_err() {
        return false;
    }
    let Ok(mut ws) = tungstenite::accept(&*stream) else {
        return false;
    };
    while let Ok(msg) = ws.read() {
        match msg {
            Message::Close(_) => {
                let _ = ws.flush();
                return true;
            }
            Message::Ping(_) => {
                if ws.flush().is_err() {
                    return false;
                }
            }
            Message::Text(_) | Message::Binary(_) => {
                if ws.send(msg).is_err() {
                    return false;
                }
            }
            _ => {}
        }
    }
    false
}
