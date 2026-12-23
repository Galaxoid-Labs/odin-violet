package main
import ui "../../adapters/studio"
import v "../../violet"
import app "../../violet/app"
import jobs "../../violet/async"
import cache "../../violet/cache"
import http "../../violet/http"
import "core:encoding/json"
import "core:fmt"
import "core:time"

URL :: "https://jsonplaceholder.typicode.com/todos/1"
Todo :: struct {
	userId, id: int,
	title:      string,
	completed:  bool,
}
task: http.Task
fetch: v.Button
note := "Ready to fetch"
title: [384]byte
length: int
complete: bool
status: int

KEY :: APP_ID + ".todo"
TTL :: cache.Policy{5 * time.Minute, 24 * time.Hour}
timer := cache.Refresh {
	interval = TTL.fresh_for,
	retry    = time.Minute,
}
automatic: bool
saved: time.Time
main :: proc() {
	fetch.bounds = ui.rect(12, 548, 336, 62)
	buf: [32768]byte
	entry, e := cache.load(KEY, buf[:], TTL, time.now())
	if e == .NONE && (entry.state == .Fresh || entry.state == .Stale) && decode(entry.data) {
		saved = entry.saved
		note = entry.state == .Fresh ? "Cached" : "Offline copy"
		automatic = true
		timer.next = max(0, TTL.fresh_for - entry.age)
	}
	defer http.discard(&task)
	app.run({mode = .On_Demand, event = input, draw = draw})
}
input :: proc(a: ^app.App, e: v.Event) {
	if !v.button_event(&fetch, e) {return}
	if jobs.active(
		&task.job,
	) {automatic = false; http.cancel(&task); note = "Cancelling…"; return}
	automatic = true
	start(a, true)
}
start :: proc(a: ^app.App, force: bool) {
	if !cache.begin(&timer, time.tick_since(a.origin), force) {return}
	status = 0
	if http.get_async(&task, URL, {max_body = 32768}) !=
	   .None {cache.finish(&timer, time.tick_since(a.origin), false); note = "Could not start request"; return}
	note = "Loading…"
}
decode :: proc(data: []byte) -> bool {
	item: Todo
	if json.unmarshal(data, &item, .JSON, allocator = context.temp_allocator) != nil ||
	   item.id <= 0 ||
	   len(item.title) == 0 ||
	   len(item.title) > len(title) {return false}
	length = copy(title[:], item.title)
	complete = item.completed
	return true
}
finish :: proc(a: ^app.App) {
	success := false
	defer cache.finish(&timer, time.tick_since(a.origin), success)
	response, err := http.result(&task)
	defer http.destroy(&response)
	status = response.status
	switch {
	case err == .Cancelled:
		note = "Cancelled"
	case err != .None:
		note = "Request failed • try again"
	case status != 200:
		note = "Server returned an error"
	case !decode(response.body):
		note = "Unexpected JSON"
	case:
		success = true
		saved = time.now()
		note = cache.store(KEY, response.body, saved) == .NONE ? "Updated" : "Updated • unsaved"
	}
}
draw :: proc(a: ^app.App) {
	if http.ready(&task) {finish(a)}
	if length > 0 {
		state, _ := cache.classify(saved, time.now(), TTL)
		if state == .Expired {length = 0; note = "Cached data expired"}
	}
	if automatic {
		start(a, false)
		if !timer.busy {app.request_frame(a, timer.next - time.tick_since(a.origin))}
	}
	busy := jobs.active(&task.job)
	if busy {app.request_frame(a, 50 * time.Millisecond)}
	c := a.display.canvas
	p := ui.palette(false)
	ui.ground(c); ui.title(c, APP_TITLE, false)
	ui.group_label(c, "Remote task", 12, 124, 336)
	ui.panel(c, ui.rect(12, 174, 336, 194), p.key)
	ui.note(
		c,
		length > 0 ? string(title[:length]) : "Fetch a JSON record to get started.",
		28,
		196,
		304,
	)
	if length > 0 {ui.label(c, complete ? "Completed" : "Open", 28, 302, .Label, p.ink_2)}
	ui.one_line(c, .Heading, note, 20, 396, 320, p.ink_1)
	buf: [48]byte
	if status > 0 {ui.label(c, fmt.bprintf(buf[:], "HTTP %d", status), 20, 450, .Label, p.ink_2)}
	ui.action_key(
		c,
		12,
		548,
		336,
		62,
		busy ? "Cancel" : length > 0 ? "Refresh" : "Fetch",
		"",
		.Strong,
		fetch.held,
	)
	ui.note(c, "Public sample • JSONPlaceholder", 18, 640, 324)
	ui.home_indicator(c)
}
