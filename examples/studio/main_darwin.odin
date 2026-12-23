package main
import host "../../adapters/desktop"
main :: proc() {
	ok := host.run("Odin Violet", draw, input, #config(SMOKE, false))
	assert(ok)
}
