package main

import "core:compress/deflate"
import "core:compress/lz4"
import "core:compress/shoco"
import "core:container/queue"
import "core:crypto"
import ch "core:crypto/hash"
import "core:encoding/base32"
import "core:encoding/base64"
import "core:encoding/hex"
import "core:encoding/json"
import "core:encoding/cbor"
import "core:encoding/uuid"
import "core:encoding/xml"
import "core:encoding/csv"
import "core:encoding/varint"
import "core:fmt"
import "core:hash"
import "core:math"
import "core:math/linalg"
import "core:path/filepath"
import "core:slice"
import "core:strconv"
import "core:strings"
import "core:unicode/utf8"

values :: proc() {
	m := make(map[string]int)
	defer delete(m)
	m["one"], m["two"] = 1, 2
	delete_key(&m, "two")
	check("map", len(m) == 1 && m["one"] == 1)
	q: queue.Queue(int)
	queue.init(&q)
	defer queue.destroy(&q)
	queue.push_back(&q, 12)
	queue.push_front(&q, 3)
	check("queue", queue.pop_front(&q) == 3 && queue.pop_back(&q) == 12)
	a := [4]int{3, -1, 0, 21}
	slice.sort(a[:])
	check("sort", a == ([4]int{-1, 0, 3, 21}))
	x, ok := strconv.parse_int("12345")
	check("strconv", ok && x == 12345)
	check("fmt", fmt.tprintf("%04d", x%100) == "0045")
	check("strings", strings.equal_fold("Hello", "HELLO"))
	check("utf8", utf8.valid_string("Ω🚀") && utf8.rune_count("Ω🚀") == 2 && !utf8.valid_string("\xff"))
	path, pe := filepath.rel("/data/one", "/data/one/file")
	check("filepath", pe == nil && path == "file")
	if pe == nil {delete(path)}
	angle := f64(x)/1000
	check("math", abs(math.sin(angle)*math.sin(angle)+math.cos(angle)*math.cos(angle)-1) < 1e-9)
	v := [3]f32{1,2,3}
	check("linalg", linalg.dot(v, v) == 14)
	b: [32]byte
	crypto.rand_bytes(b[:])
	check("crypto.random", b != ([32]byte{}))
	h := ch.hash_string(.SHA256, "abc")
	defer delete(h)
	digest := hex.encode(h)
	defer delete(digest)
	check("sha256", string(digest) == "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad")
	check("crc32", hash.crc32(transmute([]byte)string("123456789")) == 0xcbf43926)
}

codecs :: proc() {
	context.allocator = context.temp_allocator
	rows, csv_err := csv.read_all_from_string("a,b\n1,2\n")
	check("csv", csv_err == nil && len(rows) == 2 && rows[1][1] == "2")
	num, n, var_err := varint.decode_uleb128([]byte{0xac, 2})
	check("varint", var_err == nil && num == 300 && n == 2)
	data := transmute([]byte)string("hello")
	check("base32", base32.encode(data) == "NBSWY3DP")
	b64 := base64.encode(data)
	decoded, de := base64.decode(b64)
	check("base64", de == nil && b64 == "aGVsbG8=" && string(decoded) == "hello")
	raw, valid := hex.decode(hex.encode(data))
	check("hex", valid && string(raw) == "hello")
	id := uuid.generate_v4()
	parsed, ue := uuid.read(uuid.to_string(id))
	check("uuid", ue == nil && parsed == id)
	Model :: struct {number: int, enabled: bool}
	src := Model{42,true}
	dst: Model
	j, je := json.marshal(src)
	check("json", je == nil && json.unmarshal(j, &dst) == nil && src == dst)
	check("json.invalid", json.unmarshal(transmute([]byte)string("{"), &dst) != nil)
	dst = {}
	cb, ce := cbor.marshal_into_bytes(src)
	check("cbor", ce == nil && cbor.unmarshal(cb, &dst) == nil && src == dst)
	doc, xe := xml.parse_string("<root><item>hi</item></root>")
	check("xml", xe == nil && doc != nil)
	{
		inflated, compressed, back: [dynamic]byte
		check("inflate.gzip", deflate.inflate_gzip(&inflated, #load("fixtures/data.gz")) == nil && string(inflated[:]) == "hello")
		check("deflate.gzip", deflate.deflate_gzip(&compressed, data) == nil && deflate.inflate_gzip(&back, compressed[:]) == nil && string(back[:]) == "hello")
	}
	{
		inflated, compressed, back: [dynamic]byte
		check("inflate.zlib", deflate.inflate_zlib(&inflated, #load("fixtures/data.z")) == nil && string(inflated[:]) == "hello")
		check("deflate.zlib", deflate.deflate_zlib(&compressed, data) == nil && deflate.inflate_zlib(&back, compressed[:]) == nil && string(back[:]) == "hello")
	}
	{
		inflated, compressed, back: [dynamic]byte
		check("inflate.raw", deflate.inflate_raw(&inflated, #load("fixtures/data.raw")) == nil && string(inflated[:]) == "hello")
		check("deflate.raw", deflate.deflate_raw(&compressed, data) == nil && deflate.inflate_raw(&back, compressed[:]) == nil && string(back[:]) == "hello")
	}
	packed, out: [dynamic]byte
	err := lz4.compress_frame(&packed, data, .Level_1, lz4.Frame_Options{flags = lz4.DEFAULT_FRAME_FLAGS})
	check("lz4", err == nil && lz4.decompress_frame(&out, packed[:]) == nil && string(out[:]) == "hello")
	sc, se := shoco.compress_string("hello world")
	st, sde := shoco.decompress_slice_to_string(sc)
	check("shoco", se == nil && sde == nil && st == "hello world")
}
