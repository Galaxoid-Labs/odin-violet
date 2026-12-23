# Networking on VioletOS

[Network Lab](examples/online/main_linux.odin) · [Live checks](tests/network/main_linux.odin) · [Sockets](violet/net/net.odin) · [Jobs](violet/async/async.odin) · [HTTPS](violet/http/http.odin) · [WebSockets](violet/websocket/websocket.odin)

Add `caps: net` to the app's manifest.txt, combining it with any other capabilities on the same line. Handle a denied request or an unavailable network. The first connection can trigger the system consent prompt.

From the SDK root, run `./preview.sh online`. Tap **Fetch page** for an HTTPS GET to example.com. Switch to **WebSocket** and tap **Connect and send**. This sends “Hello from Odin” to echo.websocket.org over WSS. Try **Send again** and **Disconnect**. The first timing includes any permission prompt. The app sends only fixed demonstration data. The endpoints are public services and may be unavailable.

## Choose a package

| App need | Import from examples/myapp | Implementation |
| --- | --- | --- |
| REST, JSON or downloads | `import http "../../violet/http"` | Violet's HTTPS client with rustls |
| Live messages | `import ws "../../violet/websocket"` | Tungstenite 0.28, rustls and an inherited-scheduling worker |
| TCP or UDP protocol | `import net "../../violet/net"` | Odin core:net with the system resolver |
| Background computation | `import jobs "../../violet/async"` | POSIX threads and completion pipes |

Use the normal graphics backend, such as `./build.sh examples/myapp myapp native`. The build detects HTTP and WebSocket references in the Odin object and links one ARM64 static library with the required features. The first bridge build downloads the crates pinned in [Cargo.lock](scripts/bridge/Cargo.lock) under build/bridge-cargo. It uses Violet Agent’s Cargo, rustc and musl toolchain. Studio on its own retains its offline build. Sockets and background jobs require no Rust bridge. For an external app, copy the full violet directory and adjust relative imports. The SDK checkout supplies scripts/bridge and must match those bindings.

## Lifetime rules

- Give each job, dial, task, stream, response and client one owner. Keep live handles at stable addresses. Avoid copying them or storing active workers in growable arrays that can relocate. Start with zero values.
- Draw and handle input on the app thread. Use nonblocking readiness checks on an app tick or poll completion descriptors with input. Blocking forever on the next touch can leave a completed request invisible.
- Keep concurrency low. Each job uses a thread, a 1 MiB stack and two descriptors. Violet has a small shared socket budget. Release finished work before starting more.

## HTTPS

A task copies request inputs before returning. Once result succeeds, the response owns the body and headers. Keep them read-only and copy anything you need after destroy.

```odin
import http "../../violet/http"

task: http.Task

start_fetch :: proc() -> http.Error {
    return http.get_async(&task, "https://example.com/", {max_body = 64*1024})
}

update :: proc() {
    if !http.ready(&task) {return}
    response, err := http.result(&task)
    if err != .None {return} // Display the error in your app.
    defer http.destroy(&response)
    if response.status == 200 {
        // Consume response.body here, or clone it into app storage.
    }
}
```

Call `http.discard(&task)` on shutdown if the task could still be active.

| Operation | Behavior |
| --- | --- |
| `get(url, options)`, `post(url, body, options)`, `request(method, url, body, options)` | Blocking. Returns a Response and Error. Use uppercase methods, HTTPS URLs and byte slices. Body defaults to nil for request. |
| `get_async`, `post_async`, `request_async` | Same arguments with a leading ^Task. Returns a start error. One operation per task. |
| `ready`, `result` | result returns .Pending while running and consumes a completed task once. A successful HTTP exchange can still have a 4xx or 5xx status. |
| `cancel`, `discard` | cancel requests that the result be discarded. Consume .Cancelled with result. discard joins and cleans up directly. In-flight I/O can run until completion or timeout. Cancellation cannot undo server-side writes. |
| `header(response, name)`, `header_at(response, i)` | Case-insensitive first match or zero-based iteration through header_count. Each returns a value and bool. |
| `open_stream(url, headers, redirects)`, `read(&stream, buf)`, `close(&stream)` | Blocking streamed GET. length is -1 when unknown. Read into a nonempty slice until zero bytes with .None. The caller sets any total download limit. Redirects default to zero and are capped at 16. Custom headers are dropped after the first hop. |

Options default to a 4 MiB buffered body limit. Provide a positive max_body to change it. Request headers use `[]http.Header`. The bridge rejects control characters and caller overrides of Host, Content-Length, Transfer-Encoding, Connection and Upgrade. Use a slash before a query and omit URL fragments. A buffered request returns the original HTTP response without redirect following.

```odin
headers := [1]http.Header{{"Content-Type", "application/json"}}
payload := `{"enabled":true}`
err := http.post_async(&task, url, transmute([]byte)payload, {headers = headers[:]})
```

## Async WebSockets

```odin
import ws "../../violet/websocket"

client: ws.Client
buf: [ws.MAX_MESSAGE]byte

open_chat :: proc() -> ws.Error {
    if err := ws.connect(&client, "wss://echo.websocket.org/"); err != .None {
        return err
    }
    return ws.send_text(&client, "Hello from Odin")
}

read_chat :: proc() {
    for {
        n, kind, err := ws.recv(&client, buf[:])
        if err == .Pending {break}
        if err != .None {break} // Inspect state and release a finished client.
        if kind == .Text {
            // string(buf[:n]) is valid until the buffer is reused.
        }
    }
}
```

- connect starts a worker. Check `state(&client)` for .Connecting, .Open, .Closing, .Closed or .Failed and a terminal error. Use WSS for remote traffic. Plain WS is available for local servers. Optional `[]ws.Header` values are copied. The library owns the upgrade headers.
- send_text, send and ping queue a copy, including while connecting. Success means queued. It does not confirm delivery. Text must be UTF-8. Binary messages can contain zeros. Ping payloads are limited to 125 bytes. Incoming pings are answered automatically.
- recv is nonblocking. It reports .Text, .Binary or .Pong. With .Too_Large it returns the needed size and keeps the message queued. A client allows up to 64 KiB per message and 16 messages per direction. On .Queue_Full retry later. An incoming queue overflow terminates the connection with .Overflow.
- close requests a graceful shutdown. Continue servicing the app until finished, then call destroy to join and release. destroy also works during shutdown but may block through a connection attempt. Reconnect explicitly after destroying the previous client. A job completion descriptor signals worker exit, not each incoming message. Network Lab checks for messages every 25 ms while active.

## Sockets

`net.resolve(host, port)` uses IPv4 getaddrinfo. Violet returns process-local address aliases. Resolve again after restart. Preview supplies /etc/resolv.conf and /etc/hosts. POSIX read both files, but the default Odin resolver failed when core:os tried to read the configuration. Standard net socket types and errors are shared with core:net.

- Use `dial_tcp(host, port)` for blocking connects. For async DNS and connection, start `dial_async(&dial, host, port)` on a net.Dial, wait for `jobs.ready(&dial.job)`, then call `net.finish(&dial)`. Finish blocks if called early. Close the returned socket. Use `net.discard(&dial)` for abandoned work.
- send_all and recv_exact return counts as well as errors. Handle partial transfers, EOF and nonblocking retries. Use set_blocking, wait, fd and poll for readiness. wait defaults to an immediate readability check. Pass writable = true to check output. A hangup can also wake the poll.
- listen_tcp, accept_tcp, send_tcp, recv_tcp, bound_endpoint, peer_endpoint, set_option, shutdown and close use core:net semantics. Use open_udp or bind_udp with send_udp and recv_udp. Test UDP on Wi-Fi. Phone Internet has TCP relay limitations. IPv6-only destinations are outside this package.

## Timers, sockets and pools

See the [async guide](violet/async/README.md) for lifecycle and callback examples. Register a nonblocking socket with `jobs.watch(&loop, net.fd(socket), {.Read}, callback, data)`. In a UI call `jobs.run_once(&loop, 0)` each frame. Enable write readiness only while sending. Remove watches before closing sockets. The [UDP probe](tests/network/main_linux.odin) exercises this path in Preview.

## Background jobs and core:thread

A worker has signature `proc(job: ^jobs.Job, data: rawptr)`. Start with `jobs.start(&job, work, data)`. Keep the pointed-to data alive through join. The worker has its own Odin context. Avoid sharing temporary allocator storage.

Use active to detect an owned job, ready for a zero-timeout check, wait for a millisecond timeout or fd for a borrowed poll descriptor. Leave the descriptor unread. cancel sets a flag that cooperative workers can read via cancelled. Always join before reading worker output or reusing the job. Do not join from inside its own worker.

On the tested Odin build, core/thread/thread_unix.odin explicitly requests EXPLICIT_SCHED before pthread_create. A controlled Preview test kept the same 8 MiB stack and changed only that flag. Explicit scheduling failed with ENOSYS on AArch64 syscall 119 (sched_setscheduler). INHERIT_SCHED succeeded. This package uses inherited scheduling and leaves Odin unchanged. core:nbio also requires io_uring_setup (425), which returned Unsupported.

## Verification

```sh
./test.sh
bash scripts/bridge.sh test
./preview.sh tests/network odnetlab core
```

The first command type-checks ARM64 and runs the SDK tests. The second runs host tests for request validation, input ownership and queue behavior without contacting application endpoints. The last installs a test app in Preview. Allow Internet access for the test. It exercises worker reuse, UDP loopback, TCP and HTTPS against example.com, WS against a test-only loopback server, and WSS against echo.websocket.org. Look for `NETWORK all checks passed` in the selected profile's emulator/logs/runtime.log. Public endpoints require working connectivity. The loopback test uses UDP 37913 and TCP 37914. No physical phone has been tested.
