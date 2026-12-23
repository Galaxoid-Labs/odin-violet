// VioletOS playback ABI. Keep in sync with violet/raw/abi.odin.
#include <errno.h>
#include <fcntl.h>
#include <stdint.h>
#include <sys/ioctl.h>
#include <time.h>
#include <unistd.h>
#define atomic_load(p) __c11_atomic_load(p, __ATOMIC_SEQ_CST)
#define atomic_store(p,v) __c11_atomic_store(p,v,__ATOMIC_SEQ_CST)
#define atomic_fetch_add(p,v) __c11_atomic_fetch_add(p,v,__ATOMIC_SEQ_CST)

static _Atomic uint64_t audible_frames;
uint64_t ov_audio_frames(void) { return atomic_load(&audible_frames); }

typedef struct { int fd; int64_t next; } Output;

static int64_t now_ns(void) {
    struct timespec t;
    clock_gettime(CLOCK_MONOTONIC, &t);
    return (int64_t)t.tv_sec*1000000000 + t.tv_nsec;
}

static int open_output(Output *out) {
    out->next = 0;
    out->fd = open("/dev/violet/audio", O_WRONLY);
    if (out->fd < 0) return 0;
    uint32_t config[] = {48000, 2, 1, 0};
    if (ioctl(out->fd, 0x5610, config) != 0) {
        close(out->fd);
        return 0;
    }
    return 1;
}

// Pace against a monotonic deadline instead of filling the entire device ring.
static int send_pcm(Output *out, const void *buf, int bytes) {
    int64_t now = now_ns();
    while (out->next > now) {
        struct timespec delay = {0, out->next - now};
        nanosleep(&delay, NULL);
        now = now_ns();
    }
    if (now - out->next > 20000000) out->next = now;
    out->next += (int64_t)bytes * 1000000000 / (48000*4);
    const unsigned char *p = buf;
    int left = bytes;
    while (left > 0) {
        ssize_t n = write(out->fd, p, left);
        if (n < 0 && errno == EINTR) continue;
        if (n <= 0) {
            if ((n < 0 && errno != EAGAIN) || now_ns() - now > 250000000) return 0;
            usleep(1000);
            continue;
        }
        p += n;
        left -= n;
    }
    for (int i = 0; i < bytes; ++i) {
        if (((const unsigned char *)buf)[i]) {
            atomic_fetch_add(&audible_frames, bytes/4);
            break;
        }
    }
    return 1;
}
