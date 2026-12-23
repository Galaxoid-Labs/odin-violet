// Network Lab. Switch tabs while a request is running.
package main

import "core:fmt"
import "core:time"
import ui "../../adapters/studio"
import v "../../violet"
import http "../../violet/http"
import jobs "../../violet/async"
import ws "../../violet/websocket"

tabs := [2]string{"HTTPS", "WebSocket"}
selected: int
selector, action, disconnect: v.Button
task: http.Task
socket: ws.Client
http_note := "Ready to fetch"
ws_note := "Ready to connect"
status, body_bytes, sent, echoes: int
elapsed: [2]int
started: [2]time.Tick
last_state := ws.State.Closed
received: [ws.MAX_MESSAGE]byte

main :: proc() {
	d, err := v.open_display()
	if err != .NONE {return}
	defer v.close_display(&d)
	fd, event_err := v.open_events()
	if event_err != .NONE {return}
	defer v.close(fd)
	defer http.discard(&task)
	defer ws.destroy(&socket)

	selector.bounds = ui.rect(12, 94, 336, ui.PLACES_H)
	action.bounds = ui.rect(12, 608, 336, ui.KEY_H)
	disconnect.bounds = ui.rect(12, 532, 336, ui.KEY_H)
	dirty := true
	for {
		if update() || dirty {
			draw(d.canvas)
			if v.show(&d) != .NONE {return}
			dirty = false
		}
		// Go fully idle when there is no background work.
		timeout: i32 = -1
		if jobs.active(&task.job) || jobs.active(&socket.job) {timeout = 25}
		readable, wait_err := v.wait_readable(fd, timeout)
		if wait_err == .EINTR {continue}
		if wait_err != .NONE {return}
		if !readable {continue}
		e, read_err := v.next_event(fd)
		if read_err != .NONE || v.lifecycle(e) == .Quit {return}
		dirty = true
		if v.button_event(&selector, e) {
			selected = ui.place_at(f32(e.x)/ui.SCALE, len(tabs))
		}
		if v.button_event(&disconnect, e) && selected == 1 {ws.close(&socket)}
		if v.button_event(&action, e) {
			if selected == 0 {fetch()} else {echo()}
		}
	}
}

fetch :: proc() {
	if jobs.active(&task.job) {
		http.cancel(&task)
		http_note = "Cancelling"
		return
	}
	started[0] = time.tick_now()
	status, body_bytes, elapsed[0] = 0, 0, 0
	http_note = "Fetching"
	if http.get_async(&task, "https://example.com/") != .None {
		http_note = "Could not start request"
	}
}

echo :: proc() {
	if sent != echoes && jobs.active(&socket.job) {return}
	started[1] = time.tick_now()
	if !jobs.active(&socket.job) {
		if ws.connect(&socket, "wss://echo.websocket.org/") != .None {
			ws_note = "Could not start connection"
			return
		}
		sent, echoes = 0, 0
	}
	if ws.send_text(&socket, "Hello from Odin") == .None {
		sent += 1
		ws_note = "Waiting for echo"
	} else {
		ws_note = "Could not queue message"
	}
}

update :: proc() -> bool {
	dirty := false
	if http.ready(&task) {
		r, err := http.result(&task)
		defer http.destroy(&r)
		elapsed[0] = int(time.tick_since(started[0])/time.Millisecond)
		switch {
		case err == .Cancelled: http_note = "Cancelled"
		case err != .None: http_note = "Request failed"
		case:
			status, body_bytes = r.status, len(r.body)
			http_note = "Response received"
		}
		dirty = true
	}
	if jobs.active(&socket.job) {
		state, _ := ws.state(&socket)
		if state != last_state {dirty = true}
		last_state = state
		for {
			n, kind, err := ws.recv(&socket, received[:])
			if err != .None {break}
			if kind == .Text && string(received[:n]) == "Hello from Odin" {
				echoes += 1
				elapsed[1] = int(time.tick_since(started[1])/time.Millisecond)
				ws_note = "Hello from Odin"
				dirty = true
			}
		}
		if ws.finished(&socket) {
			_, err := ws.state(&socket)
			ws_note = err == .None ? "Disconnected" : "Connection failed"
			ws.destroy(&socket)
			dirty = true
		}
	}
	return dirty
}

draw :: proc(c: v.Canvas) {
	a, b, detail: [64]u8
	ui.page(c)
	ui.name(c, "Network Lab")
	ui.places(c, 94, tabs[:], selected)
	value := elapsed[selected] > 0 ? fmt.bprintf(a[:], "%d", elapsed[selected]) : "–"
	ui.figure(c, value, " ms", 190)
	ui.words_centred(c, selected == 0 ? "Request time" : "Round trip", 180, 272, ui.SOFT)
	text := "Fetch page"
	if selected == 0 {
		ui.row(c, 326, "example.com", http_note)
		ui.row(c, 416, "Response", status == 0 ? "No response yet" : fmt.bprintf(b[:], "HTTP %d  ·  %d bytes", status, body_bytes))
		if jobs.active(&task.job) {text = "Cancel"}
	} else {
		state, _ := ws.state(&socket)
		ui.row(c, 326, "echo.websocket.org", fmt.bprintf(detail[:], "%v  ·  %d %s", state, echoes, echoes == 1 ? "echo" : "echoes"))
		ui.row(c, 416, "Message", ws_note)
		text = "Connect and send"
		if jobs.active(&socket.job) {
			text = sent == echoes ? "Send again" : "Waiting for echo"
			ui.key(c, 12, 532, 336, "Disconnect", dark = false, pressed = disconnect.held ? 1 : 0)
		}
	}
	ui.key(c, 12, 608, 336, text, pressed = action.held ? 1 : 0)
}
