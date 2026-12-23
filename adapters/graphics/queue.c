// This translation unit uses the pinned SDL 3.4.18 software queue layout.
// Read only until an entire frame has submitted and presented successfully.
#include "SDL_internal.h"
#include "render/SDL_sysrender.h"
#include "backend.h"
#include <stdlib.h>
#include <math.h>

typedef struct {
    SDL_Renderer *renderer;
    void *device;
    int mode, path;
    bool blend;
    unsigned count, clear;
    OVVertex *vertices;
} Context;

void *ov_renderer_new(void *renderer,int w,int h,int mode) {
    Context *c = calloc(1,sizeof(*c));
    if (!c) return NULL;
    c->renderer=renderer;
    if (w==720 && h==1600 && mode!=0 && SDL_VERSION==3004018) {
        if (mode==2) c->device=ov_gpu_open();
        if (mode==1 || c->device) c->vertices=malloc(OV_MAX*sizeof(OVVertex));
        c->mode=mode;
    }
    return c;
}
void ov_renderer_free(void *ptr) {
    Context *c=ptr;
    if (!c) return;
    ov_gpu_close(c->device);
    free(c->vertices);
    free(c);
}
static unsigned channel(float v) {
    return (unsigned)(fminf(1,fmaxf(0,v))*255+0.5f);
}
static SDL_Color rgba(SDL_FColor f,float scale) {
    return (SDL_Color){channel(f.r*scale),channel(f.g*scale),channel(f.b*scale),channel(f.a)};
}
static void push(Context *c,float x,float y,SDL_Color col) {
    float alpha=col.a/255.f;
    if (col.a!=255) c->blend=true;
    c->vertices[c->count++]=(OVVertex){x/360-1,y/800-1,0,1,
        alpha*col.r/255.f,alpha*col.g/255.f,alpha*col.b/255.f,alpha};
}
static bool collect(Context *c) {
    SDL_Renderer *r=c->renderer;
    if (!c->vertices || r->target) return false;
    bool clear=false, viewport=false, clip=false;
    SDL_Color color={0};
    for (SDL_RenderCommand *q=r->render_commands;q;q=q->next) {
        switch(q->command) {
        case SDL_RENDERCMD_NO_OP: continue;
        case SDL_RENDERCMD_SETVIEWPORT: {
            SDL_Rect a=q->data.viewport.rect;
            viewport=a.x==0 && a.y==0 && a.w==720 && a.h==1600;
            continue;
        }
        case SDL_RENDERCMD_SETCLIPRECT: clip=q->data.cliprect.enabled; continue;
        case SDL_RENDERCMD_SETDRAWCOLOR:
            color=rgba(q->data.color.color,q->data.color.color_scale);
            continue;
        case SDL_RENDERCMD_CLEAR: {
            SDL_Color bg=rgba(q->data.color.color,q->data.color.color_scale);
            if (bg.a!=255) return false;
            c->clear=bg.r<<16|bg.g<<8|bg.b;
            clear=true;
            c->blend=false;
            c->count=0;
            continue;
        }
        case SDL_RENDERCMD_FILL_RECTS:
        case SDL_RENDERCMD_GEOMETRY: break;
        default: return false;
        }
        if (!clear || !viewport || clip || q->data.draw.texture || q->data.draw.gpu_render_state ||
            (q->data.draw.blend!=SDL_BLENDMODE_NONE && q->data.draw.blend!=SDL_BLENDMODE_BLEND)) return false;
        size_t first=q->data.draw.first,n=q->data.draw.count;
        if (first>r->vertex_data_used || !r->vertex_data) return false;
        size_t available=r->vertex_data_used-first;
        const unsigned char *base=(const unsigned char*)r->vertex_data+first;
        if (q->command==SDL_RENDERCMD_FILL_RECTS) {
            if (n>available/sizeof(SDL_Rect) || n>(OV_MAX-c->count)/6 ||
                (color.a!=255 && q->data.draw.blend!=SDL_BLENDMODE_BLEND)) return false;
            for (size_t i=0;i<n;i++) {
                SDL_Rect a;
                memcpy(&a,base+i*sizeof(a),sizeof(a));
                float x=a.x,y=a.y,u=x+a.w,v=y+a.h;
                push(c,x,y,color); push(c,u,y,color); push(c,u,v,color);
                push(c,x,y,color); push(c,u,v,color); push(c,x,v,color);
            }
        } else {
            // SW_QueueGeometry stores positions in 1-bit fractional fixed point.
            struct fill { SDL_Point p; SDL_Color color; };
            if (n%3 || n>available/sizeof(struct fill) || n>OV_MAX-c->count) return false;
            unsigned char alpha=0;
            for (size_t i=0;i<n;i++) {
                struct fill a;
                memcpy(&a,base+i*sizeof(a),sizeof(a));
                if (a.color.a!=255 && q->data.draw.blend!=SDL_BLENDMODE_BLEND) return false;
                if (i%3==0) alpha=a.color.a;
                else if (a.color.a!=alpha) return false;
                push(c,a.p.x*.5f,a.p.y*.5f,a.color);
            }
        }
    }
    return clear && c->count>0;
}
static bool consumed(SDL_Renderer *r,SDL_RenderCommand *cmd,void *v,size_t n) {return true;}
int ov_renderer_flush(void *ptr) {
    Context *c=ptr;
    if (!c) return -1;
    SDL_Renderer *r=c->renderer;
    c->path=0;
    c->count=0;
    if (collect(c)) {
        if (c->device) {
            if (ov_gpu_draw(c->device,c->vertices,c->count,c->clear,c->blend)) {
                // SDL still owns recycling commands and resetting queued state.
                bool (*previous)(SDL_Renderer*,SDL_RenderCommand*,void*,size_t)=r->RunCommandQueue;
                r->RunCommandQueue=consumed;
                bool ok=SDL_FlushRenderer(r);
                r->RunCommandQueue=previous;
                c->path=2;
                return ok ? 1 : -1;
            }
            c->mode=0; // don't reuse buffers after a failed fence
            free(c->vertices);
            c->vertices=NULL;
        } else if (c->mode==1 && ov_dry_run(c->count,c->clear,c->blend)) c->path=1;
    } else c->count=0;
    return SDL_FlushRenderer(r) ? 0 : -1;
}
int ov_renderer_path(void *p) {return p ? ((Context*)p)->path : 0;}
int ov_renderer_vertices(void *p) {return p ? ((Context*)p)->count : 0;}
