package studio
import v "../../violet"
Element :: struct {
	id, role, label, value, package_name: string,
	bounds:                               v.Rect,
	color:                                u32,
	hidden, running, lead, has_color:     bool,
}
Tree :: struct {
	app:                string,
	elements:           []Element,
	scroll_y:           i32,
	editing, searching: bool,
}
// Publish only public UI metadata. This writes a snapshot under /tmp in VioletOS.
publish_tree :: proc(tree: Tree) -> int {
	return ovf_tree(
		borrow(tree.app),
		raw_data(tree.elements),
		len(tree.elements),
		tree.scroll_y,
		tree.editing,
		tree.searching,
		nil,
		0,
		true,
	)
}
tree_json :: proc(buf: []byte, tree: Tree) -> (json: string, required: int) {
	required = ovf_tree(
		borrow(tree.app),
		raw_data(tree.elements),
		len(tree.elements),
		tree.scroll_y,
		tree.editing,
		tree.searching,
		raw_data(buf),
		len(buf),
		false,
	)
	if required <= len(buf) {json = string(buf[:required])}
	return
}
dot_matrix :: proc(c: v.Canvas, rows: []u32, cols: int, x, y, side: f32, color: u32) -> Frame {
	if len(rows) == 0 || cols <= 0 || cols > 32 {return {}}
	return ovf_matrix(pixels(c), raw_data(rows), len(rows), cols, x, y, side, color)
}
matrix_place :: proc(rows: []u32, cols: int, x, y, side: f32) -> Frame {
	if len(rows) == 0 || cols <= 0 || cols > 32 {return {}}
	return ovf_matrix(nil, raw_data(rows), len(rows), cols, x, y, side, 0)
}
foreign import semantic_bridge "system:studio_bridge"
@(default_calling_convention = "c")
foreign semantic_bridge {
	@(private)
	ovf_tree :: proc(app: Text, items: [^]Element, n: int, scroll_y: i32, editing, searching: bool, out: [^]u8, cap: int, publish: bool) -> int ---
	@(private)
	ovf_matrix :: proc(data: [^]u32, rows: [^]u32, n, cols: int, x, y, side: f32, color: u32) -> Frame ---
}
