# violet/async

Import `jobs "../../violet/async"` from an app two levels below the SDK root.
Use a Job for a single blocking operation, a Pool for repeated work, and a Loop
for timers and readiness. All three can be used independently. The Linux ARM64
build uses inherited pthread scheduling, pipes, epoll and monotonic time.

## Drive the loop

```odin
package main

import "core:time"
import jobs "../../violet/async"

finish :: proc(loop: ^jobs.Loop, event: jobs.Event, data: rawptr) {
    jobs.stop(loop)
}

main :: proc() {
    loop: jobs.Loop
    if jobs.loop_init(&loop) != .NONE {return}
    defer jobs.loop_destroy(&loop)

    _, err := jobs.after(&loop, 50*time.Millisecond, finish)
    if err != .NONE {return}
    if jobs.run(&loop) != .NONE {return}
}
```

For a game or Studio app call `count, err := jobs.run_once(&loop, 0)` each
frame. Zero polls, positive values bound the wait in milliseconds, and the
default -1 waits until a deadline or wakeup. Callbacks run synchronously on the
owner thread. Keep them short. The timeout excludes callback execution.
`run` repeats until stopped or an error occurs. `stop` finishes the batch and
allows a later run to resume. Recursive dispatch returns `.EBUSY`.

- `after` schedules one callback. `every` takes a positive duration and skips
  missed periods. `defer_call` queues work for the next turn. Each returns
  a handle and errno. Cancel a timer with `remove(&loop, handle)`.
- `watch(&loop, net.fd(socket), {.Read}, callback, data)` borrows a descriptor.
  Use nonblocking sockets. Inspect readable, writable, hangup and failed on
  the event. Read until would-block or a per-frame budget is exhausted.
  Enable .Write with `modify` only while output is pending. Readiness is
  level-triggered. Remove a watch before closing its descriptor. A callback
  can remove itself using event.handle. Stale handles return .ENOENT.
- Timers and watches share 64 slots (MAX_SOURCES). At capacity registration
  returns .ENOSPC. Handles belong to one initialized loop.
- Only `post(&loop, callback, data)` and `stop` may cross threads. Both wake a
  blocked loop. Handle .EAGAIN if all 64 post slots are full. A successful post
  queues a pointer, so keep its target valid through dispatch. Posted calls
  have no cancellation handle. A turn processes posts, descriptor events,
  then due timers. New posts and timers from callbacks wait for another turn.

## Jobs and worker pools

Keep zero-initialized Job, Pool, Task and Loop values at stable addresses.
Keep worker inputs and results alive and avoid concurrent unsynchronized access.

For one operation call `start(&job, work, data)` with a
`proc(job: ^jobs.Job, data: rawptr)`. Check `ready`, use `wait` with a timeout,
or watch `fd(&job)` for .Read. Leave the completion pipe unread. Remove its
watch and join before reading output or reusing the Job. `active` means the
job still needs joining. Request cancellation with `cancel` and check
`cancelled` in the worker.

For repeated operations initialize a Pool with `pool_init(&pool, 2)` (1–8
workers, default 2). Submit with `submit(&pool, &task, work, data, done)`.
The worker receives `(task: ^jobs.Task, data: rawptr)`. The optional completion
receives `(data: rawptr, cancelled: bool)` on the thread calling drain.
Worker temporary allocations expire after each task. Write results into
caller-owned storage.

```odin
pool_ready :: proc(loop: ^jobs.Loop, event: jobs.Event, data: rawptr) {
    pool := cast(^jobs.Pool)data
    _, err := jobs.drain(pool, 8)
    if err != .NONE {jobs.stop(loop)}
}
```

Register this callback with `jobs.watch(&loop, jobs.pool_fd(&pool), {.Read}, pool_ready, rawptr(&pool))`.
Alternatively call drain each frame. Only drain should consume the pipe.
It takes a snapshot of completions and releases each task before invoking
its callback, so a completion can resubmit a task. Avoid recursive drains.
`pending` includes queued, running and undrained tasks. At MAX_TASKS (64)
submit returns .EAGAIN. Reusing a busy Task returns .EBUSY.

The owner calls `task_cancel`. Workers skip cancelled queued tasks and should
check `task_cancelled` during long operations. Completion still runs. Its flag
indicates a cancellation request and cannot guarantee that no work occurred.

## Shutdown

1. Call `pool_stop(&pool)` to reject new submissions (.EPIPE). Pass true as
   the second argument to request cancellation of queued and running tasks.
2. Remove watches before joining jobs or destroying pools. `pool_destroy`
   stops, joins and drains remaining completions. Cancellation cannot interrupt
   a blocking call. Avoid workers waiting on callbacks while the owner joins.
3. Join all producers before `loop_destroy`. Handle any required posts first.
   The caller owns borrowed descriptors and callback data.

See the [Preview tests](../../tests/async/main_linux.odin) for runnable
examples and [UDP loopback](../../tests/network/main_linux.odin) for socket
integration. Network apps need `caps: net`.
