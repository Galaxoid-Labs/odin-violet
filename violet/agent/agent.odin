package agent
import v ".."
import "core:encoding/json"
import "core:strings"
import p "core:sys/posix"
Format :: enum {
	PNG,
	JPEG,
	RGB,
}
Image :: struct {
	format:        Format,
	width, height: int,
	data:          []byte,
}
Request :: struct {
	prompt, system, schema: string,
	max_tokens:             u32,
	images:                 []Image,
}
Kind :: enum {
	Unknown,
	Status,
	Done,
	Error,
}
Message :: struct {
	kind:                       Kind,
	text, model, code, message: string,
	body:                       json.Value,
}
Session :: struct {
	fd:     p.FD,
	opened: bool,
}
@(private)
Attachment :: struct {
	kind:                 string `json:"type"`,
	width, height, bytes: int,
}
@(private)
Header :: struct {
	prompt:     string,
	system:     string `json:"system,omitempty"`,
	max_tokens: u32,
	images:     []Attachment,
}
encode :: proc(req: Request) -> (data: []byte, err: v.Error) {
	if req.prompt == "" {return nil, .EINVAL}
	a := make([]Attachment, len(req.images))
	defer delete(a)
	types := [Format]string {
		.RGB  = "rgb",
		.PNG  = "png",
		.JPEG = "jpeg",
	}
	for im, i in req.images {
		n := len(im.data)
		if n == 0 || n > 0xffffffff {return nil, .EINVAL}
		a[i] = {types[im.format], 0, 0, n}
		if im.format == .RGB {
			if im.width <= 0 ||
			   im.height <= 0 ||
			   im.width > n / 3 / im.height ||
			   im.width * im.height * 3 != n {return nil, .EINVAL}
			a[i].width = im.width; a[i].height = im.height
		}
	}
	schema := strings.trim_space(req.schema)
	if schema != "" &&
	   (schema[0] != '{' || !json.is_valid(transmute([]byte)schema, .JSON)) {return nil, .EINVAL}
	raw: []byte
	e: json.Marshal_Error
	if req.max_tokens == 0 {
		Basic :: struct {
			prompt: string,
			system: string `json:"system,omitempty"`,
			images: []Attachment,
		}
		raw, e = json.marshal(Basic{req.prompt, req.system, a})
	} else {
		raw, e = json.marshal(Header{req.prompt, req.system, req.max_tokens, a})
	}
	if e != nil {return nil, .EINVAL}
	if schema == "" {return raw, .NONE}
	defer delete(raw)
	key :: ",\"schema\":"
	result := make([]byte, len(raw) + len(key) + len(schema))
	n := copy(
		result,
		raw[:len(raw) - 1],
	); n += copy(result[n:], key); n += copy(result[n:], schema); result[n] = '}'
	return result, .NONE
}
decode :: proc(data: []byte) -> (msg: Message, err: v.Error) {
	root, e := json.parse_bytes(data, .JSON, true)
	if e != .None {return {}, .EINVAL}
	obj, ok := root.(json.Object)
	if !ok {json.destroy_value(root); return {}, .EINVAL}
	msg.body = root
	msg.text, _ = obj["text"].(string)
	msg.model, _ = obj["model"].(string)
	msg.message, _ = obj["message"].(string)
	msg.code, _ = obj["code"].(string)
	kind, _ := obj["t"].(string)
	switch kind {
	case "done":
		msg.kind = .Done
	case "status":
		msg.kind = .Status
	case "error":
		msg.kind = .Error
	}
	return
}
destroy :: proc(msg: ^Message) {if msg.body != nil {json.destroy_value(msg.body)}; msg^ = {}}
structured :: proc(msg: ^Message) -> (json.Value, bool) {
	obj, ok := msg.body.(json.Object)
	if !ok {return nil, false}
	result, found := obj["json"]
	return result, found
}
close :: proc(s: ^Session) {if s.opened {v.close(s.fd); s^ = {}}}
begin :: proc(s: ^Session, req: Request) -> v.Error {
	if s.opened {return .EBUSY}
	data := encode(req) or_return
	defer delete(data)
	fd := v.open_agent() or_return
	s^ = {fd, true}
	err := v.send_frame(fd, data)
	for im in req.images {if err != .NONE {break}; err = v.send_frame(fd, im.data)}
	if err != .NONE {close(s)}
	return err
}
next :: proc(s: ^Session, buf: []byte) -> (msg: Message, err: v.Error) {
	if !s.opened {return {}, .EBADF}
	data, e := v.receive_frame(s.fd, buf)
	if e != .NONE {close(s); return {}, e}
	msg, err = decode(data)
	if err != .NONE || msg.kind == .Done || msg.kind == .Error {close(s)}
	return
}
ask :: proc(
	req: Request,
	buf: []byte,
	progress: proc(_: string) = nil,
) -> (
	msg: Message,
	err: v.Error,
) {
	session: Session
	begin(&session, req) or_return
	defer close(&session)
	for {
		m := next(&session, buf) or_return
		if m.kind == .Done || m.kind == .Error {return m, .NONE}
		if progress != nil && m.kind == .Status {progress(m.message)}
		destroy(&m)
	}
}
