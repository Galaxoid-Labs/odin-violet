package main
import a "../../../violet/assets"
import r "../../../violet/resources"
import "core:fmt"
resource_checks :: proc() {
	expect(
		"resources.paths",
		r.valid("art/hello.png") &&
		!r.valid("/data/foo") &&
		!r.valid("x/../y") &&
		!r.valid("x//y") &&
		!r.valid(".hidden"),
	)
	data, err := r.load("text/greeting.txt")
	fmt.println("ODCOMPAT INFO load", err)
	if err ==
	   .NONE {defer delete(data); expect("resources.load", string(data) == "Violet resources\n")} else {expect("resources.load", false)}
	store: a.Store
	a.init(&store)
	defer a.destroy(&store)
	embedded, _ := a.load_text(&store, a.embedded("text/greeting.txt", {65}))
	defer a.release(&store, embedded)
	h, e := a.load_text(&store, a.resource("text/greeting.txt"))
	defer a.release(&store, h)
	txt, ok := a.text(&store, h)
	expect("resources.cache", e == .NONE && ok && txt == "Violet resources\n" && embedded != h)
	f, fe := r.open("text/greeting.txt")
	defer r.close(&f)
	chunk: [4]byte
	n, re := r.read_at(f, chunk[:], 7)
	expect("resources.stream", fe == .NONE && re == .NONE && n == 4 && string(chunk[:]) == "reso")
	_, size_err := r.load("text/greeting.txt", 2)
	expect("resources.limit", size_err == .EFBIG)
	_, missing := r.open("not-found.txt")
	expect("resources.missing", missing == .ENOENT)
	meta, me := r.info(context.temp_allocator)
	fmt.println("ODCOMPAT INFO metadata", me)
	expect(
		"resources.info",
		me == .NONE &&
		meta.id == "sdkcpui" &&
		len(meta.resources) == 1 &&
		meta.resources[0] == "text/greeting.txt",
	)
}
