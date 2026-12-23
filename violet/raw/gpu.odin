package violet_raw

// msm subset in targets/moto-g-play-2024/gpu-apps/gputest/main.c
GPU_Version :: struct {
	major, minor, patch:                            i32,
	pad:                                            u32,
	name_len, name, date_len, date, desc_len, desc: u64,
}
GPU_Param :: struct {
	pipe, param: u32,
	value:       u64,
}
GPU_Time :: struct {
	sec, nsec: i64,
}
GPU_New :: struct {
	size:          u64,
	flags, handle: u32,
}
GPU_Info :: struct {
	handle, info: u32,
	value:        u64,
}
GPU_Close :: struct {
	handle, pad: u32,
}
GPU_Prep :: struct {
	handle, op: u32,
	timeout:    GPU_Time,
}
GPU_Fini :: struct {
	handle: u32,
}
GPU_BO :: struct {
	flags, handle: u32,
	presumed:      u64,
}
GPU_Command :: struct {
	kind, submit_idx, submit_offset, size, pad, nr_relocs: u32,
	relocs:                                                u64,
}
GPU_Submit :: struct {
	flags, fence, nr_bos, nr_cmds: u32,
	bos, cmds:                     u64,
	fence_fd:                      i32,
	queue_id:                      u32,
}
GPU_Fence :: struct {
	fence, flags:  u32,
	timeout:       GPU_Time,
	queue_id, pad: u32,
}
GPU_Queue :: struct {
	flags, priority, id, pad: u32,
}
GPU_Present :: struct {
	handle, y, height, flags: u32,
}
DRM_VERSION :: 0xc0006400 | (size_of(GPU_Version) << 16)
GEM_CLOSE :: 0x40006409 | (size_of(GPU_Close) << 16)
MSM_GET_PARAM :: 0xc0006440 | (size_of(GPU_Param) << 16)
MSM_GEM_NEW :: 0xc0006442 | (size_of(GPU_New) << 16)
MSM_GEM_INFO :: 0xc0006443 | (size_of(GPU_Info) << 16)
MSM_GEM_CPU_PREP :: 0x40006444 | (size_of(GPU_Prep) << 16)
MSM_GEM_CPU_FINI :: 0x40006445 | (size_of(GPU_Fini) << 16)
MSM_GEM_SUBMIT :: 0xc0006446 | (size_of(GPU_Submit) << 16)
MSM_WAIT_FENCE :: 0x40006447 | (size_of(GPU_Fence) << 16)
MSM_SUBMITQUEUE_NEW :: 0xc000644a | (size_of(GPU_Queue) << 16)
VIOLET_PRESENT :: 0x4000647f | (size_of(GPU_Present) << 16)
#assert(size_of(GPU_Submit) == 40 && size_of(GPU_Command) == 32)
