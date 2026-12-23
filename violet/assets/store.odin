// Single-owner asset cache. Returned slices and canvases are borrowed.
package assets

import v ".."
import audio "../audio"
import fs "../fs"
import resources "../resources"
import "core:mem"
import "core:strings"
import "core:unicode/utf8"

CAPACITY :: 64
DEFAULT_BUDGET :: 16 * 1024 * 1024
Handle :: distinct u64
Kind :: enum {
	Bytes,
	Text,
	Image,
	Sound,
}
Source :: struct {
	name, path: string,
	data:       []byte,
	bundled: bool,
}

embedded :: proc(name: string, data: []byte) -> Source {return {name = name, data = data}}
resource :: proc(path: string) -> Source {return {name = path, path = path, bundled = true}}
file :: proc(path: string) -> Source {return {name = path, path = path}}

Store :: struct {
	entries:      [CAPACITY]Entry,
	allocator:    mem.Allocator,
	budget, used: int,
	serial:       u64,
}
Entry :: struct {
	bundled: bool,
	name:       string,
	kind:       Kind,
	id:         Handle,
	stamp:      u64,
	refs, size: int,
	data:       []byte,
	image:      v.Canvas,
	sound:      audio.Sound,
}
Stats :: struct {
	resident, pinned, bytes, budget: int,
}

init :: proc(store: ^Store, budget := DEFAULT_BUDGET, allocator := context.allocator) -> v.Error {
	if budget <= 0 {return .EINVAL}
	if store.budget != 0 {return .EBUSY}
	store^ = {
		budget    = budget,
		allocator = allocator,
		serial    = store.serial,
	}
	return .NONE
}

stats :: proc(s: ^Store) -> (info: Stats) {
	info.bytes, info.budget = s.used, s.budget
	for &e in s.entries {
		if e.id != 0 {info.resident += 1}
		if e.refs > 0 {info.pinned += 1}
	}
	return
}

@(private)
free_entry :: proc(e: ^Entry, allocator: mem.Allocator) {
	if e.name != "" {delete(e.name, allocator)}
	switch e.kind {
	case .Bytes, .Text:
		if e.data != nil {delete(e.data, allocator)}
	case .Image:
		if e.image.pixels != nil {delete(e.image.pixels, allocator)}
	case .Sound:
		audio.unload_sound(&e.sound)
	}
	e^ = {}
}

@(private)
evict :: proc(s: ^Store) -> bool {
	oldest: ^Entry
	for &e in s.entries {
		if e.id != 0 && e.refs == 0 && (oldest == nil || e.stamp < oldest.stamp) {oldest = &e}
	}
	if oldest == nil {return false}
	s.used -= oldest.size
	free_entry(oldest, s.allocator)
	return true
}

// Drop unreferenced entries in least-recently-used order.
trim :: proc(s: ^Store, target_bytes := 0) -> int {
	before := s.used
	for s.used > max(0, target_bytes) && evict(s) {}
	return before - s.used
}

destroy :: proc(s: ^Store) {
	for &e in s.entries {if e.id != 0 {free_entry(&e, s.allocator)}}
	s^ = {
		serial = s.serial,
	}
}

@(private)
lookup :: proc(s: ^Store, h: Handle) -> ^Entry {
	for &e in s.entries {if e.id == h && e.refs > 0 {return &e}}
	return nil
}

retain :: proc(s: ^Store, h: Handle) -> bool {
	e := lookup(s, h)
	if e == nil {return false}
	e.refs += 1
	return true
}

release :: proc(s: ^Store, h: Handle) -> bool {
	e := lookup(s, h)
	if e == nil {return false}
	e.refs -= 1
	s.serial += 1
	e.stamp = s.serial
	return true
}

unload :: proc(s: ^Store, name: string, kind: Kind) -> v.Error {
	for &e in s.entries {
		if e.id != 0 && e.name == name && e.kind == kind {
			if e.refs > 0 {return .EBUSY}
			s.used -= e.size
			free_entry(&e, s.allocator)
			return .NONE
		}
	}
	return .ENOENT
}

@(private)
Decoder :: #type proc(e: ^Entry, src: []byte, limit: int) -> v.Error

@(private)
acquire :: proc(
	s: ^Store,
	source: Source,
	kind: Kind,
	decode: Decoder,
) -> (
	result: Handle,
	err: v.Error,
) {
	if source.name == "" || s.budget <= 0 {return 0, .EINVAL}
	slot: ^Entry
	pinned := 0
	for &e in s.entries {
		if e.id == 0 {slot = &e; continue}
		if e.kind == kind && e.name == source.name && e.bundled == source.bundled {
			s.serial += 1
			if e.refs == 0 {e.id = Handle(s.serial)}
			e.stamp = s.serial
			e.refs += 1
			return e.id, .NONE
		}
		if e.refs > 0 {pinned += e.size}
	}
	if pinned >= s.budget {return 0, .ENOSPC}
	context.allocator = s.allocator
	src := source.data
	if source.bundled {
		src = resources.load(source.path, s.budget) or_return
	} else if source.path != "" {
		src = fs.read_file(source.path, s.budget) or_return
	}
	defer {if source.path != "" {delete(src)}}
	if len(src) > s.budget {return 0, .EFBIG}
	item := Entry {
		bundled = source.bundled,
		kind = kind,
		refs = 1,
	}
	if err = decode(&item, src, s.budget - pinned); err != .NONE {return 0, err}
	if item.size > s.budget - pinned {free_entry(&item, s.allocator); return 0, .ENOSPC}
	owned, ae := strings.clone(source.name)
	if ae != nil {free_entry(&item, s.allocator); return 0, .ENOMEM}
	item.name = owned
	for item.size > s.budget - s.used || slot == nil {
		if !evict(s) {free_entry(&item, s.allocator); return 0, .ENOSPC}
		if slot == nil {for &e in s.entries {if e.id == 0 {slot = &e; break}}}
	}
	s.serial += 1
	item.id, item.stamp = Handle(s.serial), s.serial
	slot^ = item
	s.used += item.size
	return item.id, .NONE
}

@(private)
copy_bytes :: proc(e: ^Entry, src: []byte, limit: int) -> v.Error {
	if len(src) > limit {return .ENOSPC}
	if e.kind == .Text && !utf8.valid_string(string(src)) {return .EINVAL}
	data, err := make([]byte, len(src))
	if err != nil {return .ENOMEM}
	copy(data, src)
	e.data, e.size = data, max(1, len(data))
	return .NONE
}

load_bytes :: proc(s: ^Store, src: Source) -> (Handle, v.Error) {return acquire(
		s,
		src,
		.Bytes,
		copy_bytes,
	)}
load_text :: proc(s: ^Store, src: Source) -> (Handle, v.Error) {return acquire(
		s,
		src,
		.Text,
		copy_bytes,
	)}
load_image :: proc(s: ^Store, src: Source) -> (Handle, v.Error) {return acquire(
		s,
		src,
		.Image,
		decode_image,
	)}
load_sound :: proc(s: ^Store, src: Source) -> (Handle, v.Error) {
	return acquire(s, src, .Sound, proc(e: ^Entry, data: []byte, limit: int) -> v.Error {
		if limit < 4 {return .ENOSPC}
		e.sound = audio.load_sound(data, max_frames = limit / 4) or_return
		e.size = cap(e.sound.storage) * 2
		return .NONE
	})
}

bytes :: proc(s: ^Store, h: Handle) -> ([]byte, bool) {
	e := lookup(s, h)
	if e == nil || (e.kind != .Bytes && e.kind != .Text) {return nil, false}
	return e.data, true
}

text :: proc(s: ^Store, h: Handle) -> (string, bool) {
	e := lookup(s, h)
	if e == nil || e.kind != .Text {return "", false}
	return string(e.data), true
}

image :: proc(s: ^Store, h: Handle) -> (v.Canvas, bool) {
	e := lookup(s, h)
	if e == nil || e.kind != .Image {return {}, false}
	return e.image, true
}

sound :: proc(s: ^Store, h: Handle) -> (audio.Sound, bool) {
	e := lookup(s, h)
	if e == nil || e.kind != .Sound {return {}, false}
	return {pcm = e.sound.pcm}, true
}
