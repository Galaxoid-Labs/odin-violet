// One frame at a time, one opaque triangle list. The local SDK sample supplies
// the shader and fixed pipeline state. Only the checked A610 revision is used.
#include "a610_template.h"
#include <stdbool.h>
#include <stdlib.h>
#include <stdint.h>
#include <string.h>
#include "backend.h"

#if OV_A610
struct device {
    int fd;
    uint32_t queue;
    struct bo vertices, commands, target;
};
static void release_bo(int fd, struct bo b) {
    if (b.ptr) munmap(b.ptr, b.size);
    if (b.handle) {
        struct drm_gem_close req = { .handle = b.handle };
        ioctl(fd, DRM_IOCTL_GEM_CLOSE, &req);
    }
}
void ov_gpu_close(void *ptr) {
    struct device *dev = ptr;
    if (!dev) return;
    release_bo(dev->fd, dev->vertices);
    release_bo(dev->fd, dev->commands);
    release_bo(dev->fd, dev->target);
    close(dev->fd);
    free(dev);
}
static bool allocate(int fd, struct bo *b, size_t size) {
    struct drm_msm_gem_new req = { .size = size };
    if (ioctl(fd, DRM_IOCTL_MSM_GEM_NEW, &req)) return false;
    b->handle = req.handle;
    struct drm_msm_gem_info addr = {req.handle, MSM_INFO_GET_IOVA, 0};
    struct drm_msm_gem_info off = {req.handle, MSM_INFO_GET_OFFSET, 0};
    if (ioctl(fd, DRM_IOCTL_MSM_GEM_INFO, &addr) || !addr.value ||
        addr.value > UINT32_MAX - size || ioctl(fd, DRM_IOCTL_MSM_GEM_INFO, &off)) return false;
    void *map = mmap(NULL, size, PROT_READ | PROT_WRITE, MAP_SHARED, fd, off.value);
    if (map == MAP_FAILED) return false;
    *b = (struct bo){req.handle, addr.value, size, map};
    return true;
}
void *ov_gpu_open(void) {
    int fd = open("/dev/dri/renderD128", O_RDWR);
    if (fd < 0) fd = open("/dev/violet/gpu", O_RDWR);
    if (fd < 0) return NULL;
    struct drm_msm_param chip = {MSM_PIPE_3D0, MSM_PARAM_CHIP_ID, 0};
    struct drm_msm_submitqueue q = {0};
    if (ioctl(fd, DRM_IOCTL_MSM_GET_PARAM, &chip) || chip.value != 0x06010001ull ||
        ioctl(fd, DRM_IOCTL_MSM_SUBMITQUEUE_NEW, &q)) { close(fd); return NULL; }
    struct device *dev = calloc(1,sizeof(*dev));
    if (!dev) {close(fd); return NULL;}
    dev->fd = fd;
    dev->queue = q.id;
    if (!allocate(fd,&dev->commands,16384) || !allocate(fd,&dev->target,RT_BYTES)) {
        ov_gpu_close(dev);
        return NULL;
    }
    return dev;
}
static unsigned encode(uint32_t *ib, uint32_t base, uint32_t target, unsigned count, unsigned color, bool blend) {
    if (!count || count > OV_MAX || count%3) return 0;
    // Keep the clear timestamp separate from the entire vertex range.
    return build_ib1(ib,base,base+128,base+4096,base+512,target,count,color,blend);
}
bool ov_dry_run(unsigned count, unsigned color, bool blend) {
    uint32_t words[4096];
    unsigned n = encode(words,0x100000,0x800000,count,color,blend);
    if (n < 4 || n > 4096 || words[n-4]!=pkt7(0x38,3) || words[n-1]!=count) return false;
    if (blend && (n<11 || words[n-7]!=pkt4(0x08820,2) || words[n-5]!=0x01000701)) return false;
    bool vertices = false, clear = false;
    for (unsigned i=0; i+6<n; ++i) {
        if (words[i]==pkt4(0xa00e,6)) vertices = words[i+3]==0x101000 && words[i+5]==count*32;
        if (words[i]==pkt4(0x8c2c,4)) clear = words[i+1]==((color>>16)&255) &&
            words[i+2]==((color>>8)&255) && words[i+3]==(color&255);
    }
    return vertices && clear;
}
bool ov_gpu_draw(void *ptr, const OVVertex *vertices, unsigned count, unsigned color, bool blend) {
    struct device *d = ptr;
    if (!d || !vertices || !count || count>OV_MAX || count%3) return false;
    // Violet uploads every byte of a readable BO. Grow to the actual high-water
    // mark in pages instead of uploading 2 MiB for even a single rectangle.
    size_t bytes=(4096 + count*sizeof(OVVertex) + 4095) & ~(size_t)4095;
    if (d->vertices.size < bytes) {
        release_bo(d->fd,d->vertices);
        d->vertices=(struct bo){0};
        if (!allocate(d->fd,&d->vertices,bytes)) return false;
        memcpy(d->vertices.ptr,ir3_vs,sizeof(ir3_vs));
        memcpy(d->vertices.ptr+128,ir3_fs,sizeof(ir3_fs));
    }
    struct bo v=d->vertices, ib=d->commands, rt=d->target;
    unsigned n=encode((uint32_t*)ib.ptr,v.iova,rt.iova,count,color,blend);
    if (!n || n > ib.size/4) return false;
    memcpy(v.ptr+4096,vertices,count*sizeof(*vertices));
    struct drm_msm_gem_cpu_fini done={v.handle};
    if (ioctl(d->fd,DRM_IOCTL_MSM_GEM_CPU_FINI,&done)) return false;
    done.handle=ib.handle;
    if (ioctl(d->fd,DRM_IOCTL_MSM_GEM_CPU_FINI,&done)) return false;
    struct drm_msm_gem_submit_bo bos[]={
        {MSM_SUBMIT_BO_READ|MSM_SUBMIT_BO_WRITE,v.handle,v.iova},
        {MSM_SUBMIT_BO_READ,ib.handle,ib.iova},
        {MSM_SUBMIT_BO_WRITE,rt.handle,rt.iova}
    };
    struct drm_msm_gem_submit_cmd cmd={.type=MSM_SUBMIT_CMD_BUF,.submit_idx=1,.size=n*4};
    struct drm_msm_gem_submit sub={.flags=MSM_PIPE_3D0,.nr_bos=3,.nr_cmds=1,
        .bos=(uintptr_t)bos,.cmds=(uintptr_t)&cmd,.fence_fd=-1,.queueid=d->queue};
    if (ioctl(d->fd,DRM_IOCTL_MSM_GEM_SUBMIT,&sub)) return false;
    struct drm_msm_wait_fence fence={.fence=sub.fence,.timeout=deadline_s(2),.queueid=d->queue};
    if (ioctl(d->fd,DRM_IOCTL_MSM_WAIT_FENCE,&fence)) return false;
    struct drm_violet_present frame={.handle=rt.handle,.h=H};
    return ioctl(d->fd,DRM_IOCTL_VIOLET_PRESENT,&frame)==0;
}
#else
void *ov_gpu_open(void) {return NULL;}
void ov_gpu_close(void *d) {}
bool ov_dry_run(unsigned n,unsigned c,bool blend) {return false;}
bool ov_gpu_draw(void *p,const OVVertex *v,unsigned n,unsigned c,bool blend) {return false;}
#endif
