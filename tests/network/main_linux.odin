package main

import "core:fmt"
import "core:time"
import "core:strings"
import n "core:net"
import net "../../violet/net"
import jobs "../../violet/async"
import http "../../violet/http"
import ws "../../violet/websocket"

worker :: proc(j: ^jobs.Job, data: rawptr) {
	for !jobs.cancelled(j) {time.sleep(time.Millisecond)}
	(cast(^int)data)^ = 42
}

check_jobs :: proc() -> bool {
	j: jobs.Job
	value: int
	for _ in 0 ..< 3 {
		if jobs.start(&j, worker, &value) != .NONE {return false}
		if jobs.ready(&j) || jobs.start(&j, worker, &value) != .EBUSY {return false}
		jobs.cancel(&j)
		ok, err := jobs.wait(&j, 3000)
		if !ok || err != .NONE || jobs.join(&j) != .NONE || value != 42 {return false}
	}
	return true
}

udp_ready :: proc(loop: ^jobs.Loop, event: jobs.Event, data: rawptr) {
	(^bool)(data)^ = event.readable && !event.failed
}

check_udp :: proc() -> bool {return udp_roundtrip(false)}
check_async_udp :: proc() -> bool {return udp_roundtrip(true)}

udp_roundtrip :: proc(use_loop: bool) -> bool {
	s, e := net.bind_udp(37913, n.IP4_Loopback)
	if e != nil {return false}
	defer net.close(s)
	t, te := net.open_udp()
	if te != nil {return false}
	defer net.close(t)
	payload := [4]byte{1, 2, 0, 4}
	sent, se := net.send_udp(t, payload[:], {address = n.IP4_Loopback, port = 37913})
	ok := false
	if use_loop {
		loop: jobs.Loop
		if jobs.loop_init(&loop) != .NONE {return false}
		defer jobs.loop_destroy(&loop)
		id, err := jobs.watch(&loop, net.fd(s), {.Read}, udp_ready, rawptr(&ok))
		if err != .NONE {return false}
		n_events, run_err := jobs.run_once(&loop, 2000)
		if jobs.remove(&loop, id) != .NONE || run_err != .NONE || n_events != 1 {return false}
	} else {
		ready, pe := net.wait(s, 2000)
		ok = ready && pe == .NONE
	}
	if sent != 4 || se != nil || !ok {return false}
	buf: [4]byte
	count, _, re := net.recv_udp(s, buf[:])
	return count == 4 && re == nil && payload == buf
}

check_tcp :: proc() -> bool {
	dial: net.Dial
	if net.dial_async(&dial, "example.com", 80) != .NONE {return false}
	defer net.discard(&dial)
	done, _ := jobs.wait(&dial.job, 15000)
	if !done {return false}
	s, e := net.finish(&dial)
	if e != nil {fmt.println("NETWORK dial", e); return false}
	defer net.close(s)
	req := "GET / HTTP/1.1\r\nHost: example.com\r\nConnection: close\r\n\r\n"
	sent, se := net.send_all(s, transmute([]byte)req)
	if sent != len(req) || se != nil {return false}
	ok, pe := net.wait(s, 6000)
	if !ok || pe != .NONE || net.set_blocking(s, false) != nil {return false}
	buf: [12]byte
	count, re := net.recv_exact(s, buf[:])
	return count == 12 && re == nil && strings.contains(string(buf[:]), "200")
}

check_http :: proc() -> bool {
	url :: "https://example.com/"
	_, bad := http.get("http://example.com/")
	if bad != .Invalid_Request {return false}
	headers := [1]http.Header{{"X-Test", "test\r\n"}}
	_, invalid := http.get(url, {headers = headers[:]})
	if invalid != .Invalid_Request {return false}
	headers[0].value = "Violet"
	t: http.Task
	if http.get_async(&t, url, {headers = headers[:]}) != .None {return false}
	defer http.discard(&t)
	headers[0].value = ""
	done, _ := jobs.wait(&t.job, 25000)
	if !done {return false}
	r, err := http.result(&t)
	if err != .None {fmt.println("NETWORK http", err); return false}
	defer http.destroy(&r)
	ct, ok := http.header(r, "CONTENT-TYPE")
	fmt.println("NETWORK http", r.status, len(r.body), ct)
	if !ok || r.status != 200 || !strings.contains(string(r.body), "Example Domain") {return false}
	limited, le := http.get(url, {max_body = 8})
	defer http.destroy(&limited)
	fmt.println("NETWORK limit", le)
	if le != .Too_Large {return false}
	stream, st := http.open_stream(url)
	if st != .None {return false}
	defer http.close(&stream)
	buf: [256]byte
	total := 0
	for {
		count, read_err := http.read(&stream, buf[:])
		if read_err != .None {return false}
		if count == 0 {break}
		total += count
	}
	fmt.println("NETWORK stream", total)
	if total <= 0 || stream.status != 200 {return false}
	if http.get_async(&t, url) != .None {return false}
	http.cancel(&t)
	finished, _ := jobs.wait(&t.job, 25000)
	if !finished {return false}
	cancelled, ce := http.result(&t)
	defer http.destroy(&cancelled)
	return ce == .Cancelled
}

check_ws :: proc(url: string) -> bool {
	c: ws.Client
	if ws.connect(&c, url) != .None {return false}
	defer ws.destroy(&c)
	if ws.connect(&c, url) != .Busy {return false}
	oversize: [126]byte
	if ws.ping(&c, oversize[:]) != .Too_Large {return false}
	if ws.send_text(&c, "violet-echo") != .None {return false}
	payload := [4]byte{0, 1, 2, 255}
	if ws.send(&c, payload[:]) != .None || ws.ping(&c, payload[:]) != .None {return false}
	got_text, got_binary, got_pong := false, false, false
	buf: [2048]byte
	for _ in 0 ..< 750 {
		needed, _, peek := ws.recv(&c, buf[:0])
		nread, kind, err := ws.recv(&c, buf[:])
		if peek == .Too_Large && needed != nread {return false}
		if err == .Pending {time.sleep(20*time.Millisecond); continue}
		fmt.println("NETWORK ws", url, kind, nread, err)
		if err != .None {return false}
		#partial switch kind {
		case .Text: got_text = got_text || string(buf[:nread]) == "violet-echo"
		case .Binary: got_binary = string(buf[:nread]) == string(payload[:])
		case .Pong: got_pong = string(buf[:nread]) == string(payload[:])
		}
		if got_text && got_binary && got_pong {
			ws.close(&c)
			closed, _ := jobs.wait(&c.job, 5000)
			state, end_err := ws.state(&c)
			return closed && state == .Closed && end_err == .None
		}
	}
	return false
}

foreign import fixture "system:violet_bridge"
foreign fixture {
	ov_test_echo :: proc "c" (fd: i32) -> bool ---
}

Peer :: struct {
	listener: net.TCP_Socket,
	done: bool,
}

serve :: proc(j: ^jobs.Job, data: rawptr) {
	peer := cast(^Peer)data
	ready, err := net.wait(peer.listener, 5000)
	if !ready || err != .NONE {return}
	client, _, accept_err := net.accept_tcp(peer.listener)
	if accept_err != nil {return}
	defer net.close(client)
	peer.done = ov_test_echo(i32(net.fd(client)))
}

check_local :: proc() -> bool {
	listener, err := net.listen_tcp({address = n.IP4_Loopback, port = 37914}, 1)
	if err != nil {fmt.println("NETWORK listen", err); return false}
	defer net.close(listener)
	peer := Peer{listener = listener}
	server: jobs.Job
	if jobs.start(&server, serve, &peer) != .NONE {return false}
	ok := check_ws("ws://127.0.0.1:37914/")
	return jobs.join(&server) == .NONE && peer.done && ok
}

main :: proc() {
	passed := true
	tests := [?]struct {name: string, run: proc() -> bool}{
		{"jobs", check_jobs},
		{"UDP", check_udp},
		{"async_udp", check_async_udp},
		{"TCP", check_tcp},
		{"HTTPS", check_http},
		{"WS", check_local},
		{"WSS", proc() -> bool {return check_ws("wss://echo.websocket.org/")}},
	}
	for test in tests {
		ok := test.run()
		fmt.println("NETWORK", test.name, ok)
		passed = passed && ok
	}
	if !passed {panic("Network checks failed")}
	fmt.println("NETWORK all checks passed")
}
