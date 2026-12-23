// Single-owner, pollable background jobs. Keep Job and data at stable addresses until join.
package async

import "base:runtime"
import "core:sync"
import p "core:sys/posix"

Work :: #type proc(job: ^Job, data: rawptr)
Job :: struct {
	thread: p.pthread_t,
	pipe: [2]p.FD,
	work: Work,
	data: rawptr,
	stop: bool,
}

@(private)
entry :: proc "c" (arg: rawptr) -> rawptr {
	context = runtime.default_context()
	job := cast(^Job)arg
	job.work(job, job.data)
	runtime.run_thread_local_cleaners()
	if context.temp_allocator.procedure == runtime.default_temp_allocator_proc {
		runtime.default_temp_allocator_destroy(auto_cast context.temp_allocator.data)
	}
	// One byte per job. The owner polls without draining, then joins.
	b: u8 = 1
	for p.write(job.pipe[1], &b, 1) < 0 && p.errno() == .EINTR {}
	return nil
}

start :: proc(job: ^Job, work: Work, data: rawptr = nil) -> p.Errno {
	if job == nil || work == nil {return .EINVAL}
	if active(job) {return .EBUSY}
	job^ = Job{work = work, data = data}
	if p.pipe(&job.pipe) == .FAIL {
		err := p.errno()
		job^ = {}
		return err
	}
	// Inherit scheduling. EXPLICIT_SCHED needs sched_setscheduler on musl.
	attr: p.pthread_attr_t
	err := p.pthread_attr_init(&attr)
	if err == .NONE {
		defer p.pthread_attr_destroy(&attr)
		err = p.pthread_attr_setstacksize(&attr, 1024*1024)
		if err == .NONE {err = p.pthread_create(&job.thread, &attr, entry, job)}
	}
	if err != .NONE {
		p.close(job.pipe[0])
		p.close(job.pipe[1])
		job^ = {}
	}
	return err
}

active :: proc(job: ^Job) -> bool {
	return job != nil && job.work != nil
}

// Readiness only. Do not read or close this borrowed descriptor.
fd :: proc(job: ^Job) -> p.FD {
	return active(job) ? job.pipe[0] : -1
}

cancel :: proc(job: ^Job) {
	if active(job) {sync.atomic_store(&job.stop, true)}
}

cancelled :: proc(job: ^Job) -> bool {
	return job != nil && sync.atomic_load(&job.stop)
}

wait :: proc(job: ^Job, timeout_ms: i32 = -1) -> (bool, p.Errno) {
	if !active(job) {return false, .EINVAL}
	item := p.pollfd{fd = fd(job), events = {.IN}}
	n := p.poll(&item, 1, timeout_ms)
	if n < 0 {return false, p.errno()}
	if n > 0 && .IN not_in item.revents {return false, .EIO}
	return n > 0, .NONE
}

ready :: proc(job: ^Job) -> bool {
	done, _ := wait(job, 0)
	return done
}

// Join publishes the worker's writes and releases both descriptors.
join :: proc(job: ^Job) -> p.Errno {
	if !active(job) {return .EINVAL}
	if err := p.pthread_join(job.thread); err != .NONE {return err}
	p.close(job.pipe[0])
	p.close(job.pipe[1])
	job^ = {}
	return .NONE
}
