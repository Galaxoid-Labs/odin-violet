// VioletOS Open Runtime ABI. See runtime/open/abi.rs at 0b23070.
package violet_raw

import "core:c"
import p "core:sys/posix"

Device :: enum {
	Screen,
	Events,
	System,
	Audio,
	Microphone,
	Camera,
	Bluetooth,
	Agent,
	GPU,
	Render,
	Biometrics,
	HCI,
}
PATHS :: [Device]cstring {
	.Screen     = "/dev/violet/screen",
	.Events     = "/dev/violet/events",
	.System     = "/dev/violet/sys",
	.Audio      = "/dev/violet/audio",
	.Microphone = "/dev/violet/mic",
	.Camera     = "/dev/violet/camera",
	.Bluetooth  = "/dev/violet/bluetooth",
	.Agent      = "/dev/violet/agent",
	.GPU        = "/dev/violet/gpu",
	.Render     = "/dev/dri/renderD128",
	.Biometrics = "/dev/violet/bio",
	.HCI        = "/dev/violet/hci",
}
SCREEN_IOC_INFO :: 0x5601
SCREEN_IOC_WAIT_VSYNC :: 0x5604
SCREEN_IOC_VSYNC_INFO :: 0x5605
PIXEL_FORMAT_BGRA8888 :: 1
AUDIO_IOC_CONFIG :: 0x5610
CAMERA_MAGIC :: 0x31464356
CAMERA_TORN :: 1 << 31
CAMERA_RAW8 :: 1
CAMERA_RAW10 :: 2
CAMERA_STREAMING :: 2
CAMERA_FAILED :: 3

Surface_Info :: struct {
	width, height, stride_bytes, format, buffers, buffer_bytes: u32,
}
Vsync_Info :: struct {
	seq, period_us: u32,
	timestamp_us:   u64,
}
Present_Rect :: struct {
	x, y, width, height, buffer_index, flags: u32,
}
Audio_Format :: enum u32 {
	S16LE = 1,
	F32LE = 2,
}
Audio_Config :: struct {
	sample_rate, channels: u32,
	format:                Audio_Format,
	keep_in_bg:            u32,
}
Audio_Ring_Header :: struct {
	magic, capacity_bytes, write_pos, read_pos, underruns, sample_rate: u32,
}
Camera_Frame :: struct {
	magic, sequence, width, height, stride, format, sensor, state: u32,
}
Event_Kind :: enum u16 {
	Unknown,
	Touch_Down,
	Touch_Move,
	Touch_Up,
	Key_Down,
	Key_Up,
	Jack,
	Lifecycle,
	Text,
	Pointer,
	Slot_Down,
	Slot_Move,
	Slot_Up,
}
Lifecycle :: enum i32 {
	Unknown,
	Focus_Gained,
	Focus_Lost,
	Quit,
	Low_Memory,
	Apps_Changed,
}
Key :: enum u16 {
	Volume_Up = 1,
	Volume_Down,
	Home,
	Power,
	Finger,
	Enter = 0x128,
	Backspace = 0x12a,
}
Input_Event :: struct {
	timestamp_us: u64,
	kind:         Event_Kind,
	code:         u16,
	x, y, value:  i32,
}
#assert(size_of(Input_Event) == 24 && offset_of(Input_Event, x) == 12)
#assert(size_of(Surface_Info) == 24 && size_of(Present_Rect) == 24)
#assert(size_of(Camera_Frame) == 32 && size_of(Vsync_Info) == 16)
#assert(size_of(Audio_Config) == 16 && size_of(Audio_Ring_Header) == 24)

when ODIN_OS == .Darwin {
	foreign import sys "system:System"
	Request :: c.ulong
} else {
	foreign import sys "system:c"
	// Violet links musl. Linux ioctl request bits occupy a 32-bit int.
	Request :: c.int
}
foreign sys {
	@(link_name = "ioctl")
	ioctl_impl :: proc "c" (fd: p.FD, request: Request, #c_vararg args: ..any) -> c.int ---
}

ioctl :: proc(fd: p.FD, request: u32, argument: rawptr) -> c.int {
	return ioctl_impl(fd, Request(request), argument)
}

open :: proc(device: Device, flags: p.O_Flags = {}) -> (fd: p.FD, err: p.Errno) {
	if .CREAT in flags {return -1, .EINVAL}
	paths := PATHS
	fd = p.open(paths[device], flags)
	if fd < 0 {err = p.errno()}
	return
}
read :: proc(fd: p.FD, buf: []byte) -> (int, p.Errno) {
	for {
		n := p.read(fd, raw_data(buf), uint(len(buf)))
		if n >= 0 {return int(n), .NONE}
		err := p.errno()
		if err != .EINTR {return 0, err}
	}
}
read_exact :: proc(fd: p.FD, buf: []byte) -> p.Errno {
	for i := 0; i < len(buf); {
		n := read(fd, buf[i:]) or_return
		if n == 0 {return .EIO}
		i += n
	}
	return .NONE
}
write_all :: proc(fd: p.FD, buf: []byte) -> p.Errno {
	for i := 0; i < len(buf); {
		n := p.write(fd, raw_data(buf[i:]), uint(len(buf[i:])))
		if n < 0 {
			err := p.errno()
			if err == .EINTR {continue}
			return err
		}
		if n == 0 {return .EIO}
		i += int(n)
	}
	return .NONE
}
