// A fixed set of reusable workers. The owner submits tasks and drains callbacks.
package async

import "core:sync"
import p "core:sys/posix"
import raw "../raw"

MAX_WORKERS :: 8
MAX_TASKS :: 64
Task_Work :: #type proc(task: ^Task, data: rawptr)
Completion :: #type proc(data: rawptr, cancelled: bool)
Task :: struct {
	work: Task_Work,
	complete: Completion,
	data: rawptr,
	stop: bool,
}
Pool :: struct {
	workers: [MAX_WORKERS]Job,
	size: int,
	pending, completed: [MAX_TASKS]^Task,
	head, queued, first, done, outstanding: int,
	current: [MAX_WORKERS]^Task,
	mutex: sync.Mutex,
	available: sync.Sema,
	pipe: [2]p.FD,
	closing, draining: bool,
}

task_cancel :: proc(t: ^Task) {
	if t != nil {sync.atomic_store(&t.stop, true)}
}

task_cancelled :: proc(t: ^Task) -> bool {
	return t != nil && sync.atomic_load(&t.stop)
}

@(private)
worker :: proc(job: ^Job, data: rawptr) {
	pool := cast(^Pool)data
	index := 0
	for &j, i in pool.workers {
		if &j == job {index = i; break}
	}
	for {
		sync.wait(&pool.available)
		sync.lock(&pool.mutex)
		if pool.queued == 0 {
			closing := pool.closing
			sync.unlock(&pool.mutex)
			if closing {return}
			continue
		}
		task := pool.pending[pool.head]
		pool.head = (pool.head+1)%MAX_TASKS
		pool.queued -= 1
		pool.current[index] = task
		sync.unlock(&pool.mutex)

		if !task_cancelled(task) {task.work(task, task.data)}
		free_all(context.temp_allocator)

		sync.lock(&pool.mutex)
		pool.current[index] = nil
		pool.completed[(pool.first+pool.done)%MAX_TASKS] = task
		pool.done += 1
		// One byte for each completed task, bounded by MAX_TASKS.
		b := [1]u8{1}
		raw.write_all(pool.pipe[1], b[:])
		sync.unlock(&pool.mutex)
	}
}

pool_init :: proc(pool: ^Pool, workers := 2) -> p.Errno {
	if pool == nil || workers <= 0 || workers > MAX_WORKERS {return .EINVAL}
	if pool.size != 0 {return .EBUSY}
	if p.pipe(&pool.pipe) == .FAIL {return p.errno()}
	for i in 0 ..< workers {
		err := start(&pool.workers[i], worker, pool)
		if err != .NONE {
			if i > 0 {
				pool_destroy(pool)
			} else {
				p.close(pool.pipe[0])
				p.close(pool.pipe[1])
				pool^ = {}
			}
			return err
		}
		pool.size += 1
	}
	return .NONE
}

// One owner. The task and data must remain stable until drained.
submit :: proc(pool: ^Pool, task: ^Task, work: Task_Work, data: rawptr = nil, complete: Completion = nil) -> p.Errno {
	if pool == nil || pool.size == 0 || task == nil || work == nil {return .EINVAL}
	sync.lock(&pool.mutex)
	defer sync.unlock(&pool.mutex)
	if pool.closing {return .EPIPE}
	if task.work != nil {return .EBUSY}
	if pool.outstanding == MAX_TASKS {return .EAGAIN}
	task^ = Task{work = work, data = data, complete = complete}
	pool.pending[(pool.head+pool.queued)%MAX_TASKS] = task
	pool.queued += 1
	pool.outstanding += 1
	sync.post(&pool.available)
	return .NONE
}

// Borrow this descriptor for a read watch. Only drain consumes it.
pool_fd :: proc(pool: ^Pool) -> p.FD {
	return pool != nil && pool.size > 0 ? pool.pipe[0] : -1
}

pending :: proc(pool: ^Pool) -> int {
	if pool == nil {return 0}
	return pool.outstanding
}

// Completions run on the caller's thread. A callback may resubmit its task.
drain :: proc(pool: ^Pool, limit := MAX_TASKS) -> (int, p.Errno) {
	if pool == nil || pool.size == 0 || limit < 0 {return 0, .EINVAL}
	if pool.draining {return 0, .EBUSY}
	pool.draining = true
	defer pool.draining = false
	sync.lock(&pool.mutex)
	batch := min(limit, pool.done)
	sync.unlock(&pool.mutex)
	for i in 0 ..< batch {
		b: [1]byte
		if err := raw.read_exact(pool.pipe[0], b[:]); err != .NONE {return i, err}
		sync.lock(&pool.mutex)
		task := pool.completed[pool.first]
		pool.first = (pool.first+1)%MAX_TASKS
		pool.done -= 1
		pool.outstanding -= 1
		data, complete, stopped := task.data, task.complete, task_cancelled(task)
		task^ = {}
		sync.unlock(&pool.mutex)
		if complete != nil {complete(data, stopped)}
	}
	return batch, .NONE
}

// Stop accepting work. Optionally request cancellation of queued and running tasks.
pool_stop :: proc(pool: ^Pool, cancel_pending := false) {
	if pool == nil || pool.size == 0 {return}
	sync.lock(&pool.mutex)
	defer sync.unlock(&pool.mutex)
	if cancel_pending {
		for i in 0 ..< pool.queued {task_cancel(pool.pending[(pool.head+i)%MAX_TASKS])}
		for task in pool.current {task_cancel(task)}
	}
	if pool.closing {return}
	pool.closing = true
	for _ in 0 ..< pool.size {sync.post(&pool.available)}
}

// Remove any watch on pool_fd before destroying. May block for running work.
pool_destroy :: proc(pool: ^Pool, cancel_pending := false) -> p.Errno {
	if pool == nil || pool.size == 0 {return .EINVAL}
	if pool.draining {return .EBUSY}
	pool_stop(pool, cancel_pending)
	for &j in pool.workers[:pool.size] {
		if active(&j) {join(&j) or_return}
	}
	_, err := drain(pool)
	if err != .NONE {return err}
	p.close(pool.pipe[0])
	p.close(pool.pipe[1])
	pool^ = {}
	return .NONE
}
