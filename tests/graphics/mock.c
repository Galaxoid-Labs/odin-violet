// Run the actual device code against an in-process mock. No GPU required.
#include "a610_template.h"
#if OV_A610
#include <assert.h>
#include <stdbool.h>
static unsigned long fail_op;
static unsigned live, handles, submitted, presented, waits;
static uint64_t chip=0x06010001;
static int fake_ioctl(int fd,unsigned long op,void *arg) {
    assert(fd==77);
    if (op==fail_op) return -1;
    switch(op) {
    case DRM_IOCTL_MSM_GET_PARAM: ((struct drm_msm_param*)arg)->value=chip; break;
    case DRM_IOCTL_MSM_SUBMITQUEUE_NEW: ((struct drm_msm_submitqueue*)arg)->id=42; break;
    case DRM_IOCTL_MSM_GEM_NEW:
        ((struct drm_msm_gem_new*)arg)->handle=++handles;
        live++;
        break;
    case DRM_IOCTL_MSM_GEM_INFO: {
        struct drm_msm_gem_info *i=arg;
        i->value=(uint64_t)i->handle*0x800000;
        break;
    }
    case DRM_IOCTL_GEM_CLOSE: assert(live);live--;break;
    case DRM_IOCTL_MSM_GEM_CPU_FINI: break;
    case DRM_IOCTL_MSM_GEM_SUBMIT: {
        struct drm_msm_gem_submit *s=arg;
        assert(s->queueid==42 && s->nr_bos==3 && s->nr_cmds==1);
        struct drm_msm_gem_submit_cmd *cmd=(void*)(uintptr_t)s->cmds;
        assert(cmd->submit_idx==1 && cmd->size>0 && cmd->size<=16384);
        s->fence=++submitted;
        break;
    }
    case DRM_IOCTL_MSM_WAIT_FENCE:
        assert(((struct drm_msm_wait_fence*)arg)->fence==submitted);
        waits++;break;
    case DRM_IOCTL_VIOLET_PRESENT:
        assert(((struct drm_violet_present*)arg)->h==1600 && waits>presented);
        presented++;break;
    default: assert(0);
    }
    return 0;
}
static void *fake_map(size_t n) { return calloc(1,n); }
#define open(path,flags) 77
#define ioctl fake_ioctl
#define mmap(addr,len,prot,flags,fd,off) fake_map(len)
#define munmap(addr,len) free(addr)
#define close(fd) ((void)0)
#include "../../adapters/graphics/a610.c"
int main(void) {
    static OVVertex v[OV_MAX];
    assert(!ov_dry_run(0,0,false) && !ov_dry_run(4,0,false) && !ov_dry_run(OV_MAX+2,0,false));
    assert(ov_dry_run(3,0xfefdc2,false) && ov_dry_run(65535,0x060abc,true));
    chip=1;
    assert(!ov_gpu_open());
    chip=0x06010001;
    unsigned long errors[]={DRM_IOCTL_MSM_GET_PARAM,DRM_IOCTL_MSM_SUBMITQUEUE_NEW,
        DRM_IOCTL_MSM_GEM_NEW,DRM_IOCTL_MSM_GEM_INFO,DRM_IOCTL_MSM_GEM_CPU_FINI,
        DRM_IOCTL_MSM_GEM_SUBMIT,DRM_IOCTL_MSM_WAIT_FENCE,DRM_IOCTL_VIOLET_PRESENT};
    for (unsigned i=0;i<sizeof(errors)/sizeof(*errors);i++) {
        fail_op=errors[i];
        struct device *d=ov_gpu_open();
        assert(!d || !ov_gpu_draw(d,v,3,0x101020,false));
        ov_gpu_close(d);
        assert(!live && !presented);
    }
    fail_op=0;
    struct device *d=ov_gpu_open();
    assert(d && ov_gpu_draw(d,v,3,0x123456,false));
    assert(d->vertices.size==8192);
    assert(ov_gpu_draw(d,v,65535,0x111111,false));
    assert(ov_gpu_draw(d,v,6,0x112233,true));
    assert(presented==3);
    ov_gpu_close(d);
    assert(!live);
    puts("A610 mock: bounds, chip, 8 failure cases, resize, submission and cleanup passed");
}
#else
int main(void) {return 0;}
#endif
