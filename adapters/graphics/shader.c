// Fragment execution for Violet's pinned SDL software renderer.
#include "SDL_internal.h"
#include "render/SDL_sysrender.h"
#include <string.h>
#include <math.h>
#include "shader.h"

typedef float Pixel __attribute__((ext_vector_type(4)));
typedef struct {const SDL_Surface *surface;bool bgra;} Sampler;
typedef Pixel (*Fragment)(const float[][4],const Sampler*,Pixel,Pixel,Pixel);
typedef struct {
    const char *name, *source;
    Fragment run;
    int count;
    struct {const char *name; int width;} uniforms[32];
} Program;
typedef struct {uint32_t id; const Program *program; float u[32][4];} Instance;
static Instance pool[64];
static uint32_t generation;
static inline float ov_fract(float v){return v-floorf(v);}
static inline float ov_clamp(float v,float a,float b){return fminf(b,fmaxf(v,a));}
static inline float ov_mix(float a,float b,float t){return a+(b-a)*t;}
static inline float ov_mod(float a,float b){return a-b*floorf(a/b);}
static inline float ov_step(float edge,float x){return x<edge?0:1;}
static inline float ov_smooth(float a,float b,float x){
    float t=ov_clamp((x-a)/(b-a),0,1);
    return t*t*(3-2*t);
}
static inline float ov_sign(float x){return (x>0)-(x<0);}
static inline float ov_rsqrt(float x){return 1/sqrtf(x);}
static Pixel ov_sample(const Sampler *src,float u,float v) {
    const SDL_Surface *s=src->surface;
    if (!s) return (Pixel){1,1,1,1};
    int x=(int)ov_clamp(u*s->w,0,s->w-1);
    int y=(int)ov_clamp(v*s->h,0,s->h-1);
    const uint8_t *p=(const uint8_t*)s->pixels+y*s->pitch+x*4;
    return (Pixel){p[src->bgra?2:0],p[1],p[src->bgra?0:2],p[3]}/255.f;
}
#include "programs.h"

static Instance *lookup(uint32_t id) {
    Instance *s=&pool[id%64];
    return id && s->id==id ? s:NULL;
}
bool ov_shader_valid(uint32_t id){return lookup(id)!=NULL;}
uint32_t ov_shader_load(const char *name,const char *source) {
    const Program *program=NULL;
    for (unsigned i=0;i<sizeof(programs)/sizeof(*programs);i++) {
        if ((name && !strcmp(name,programs[i].name)) ||
            (source && !strcmp(source,programs[i].source))) {program=&programs[i];break;}
    }
    if (!program) return 0;
    for (unsigned i=0;i<64;i++) if (!pool[i].id) {
        Instance *s=pool+i;
        if (!++generation || generation>=0x4000000) generation=1;
        *s=(Instance){.id=generation*64+i,.program=program};
        for (int j=0;j<program->count;j++) if (!strcmp(program->uniforms[j].name,"colDiffuse"))
            for (int k=0;k<4;k++) s->u[j][k]=1;
        return s->id;
    }
    return 0;
}
void ov_shader_free(uint32_t id){Instance *s=lookup(id);if(s) s->id=0;}
int ov_shader_location(uint32_t id,const char *name){
    Instance *s=lookup(id);
    if (s && name) for(int i=0;i<s->program->count;i++)
        if(!strcmp(name,s->program->uniforms[i].name)) return i;
    return -1;
}
bool ov_shader_set(uint32_t id,int loc,const float *data,int width){
    Instance *s=lookup(id);
    if(!s || !data || loc<0 || loc>=s->program->count ||
       width<1 || width>4 || width!=s->program->uniforms[loc].width) return false;
    memcpy(s->u[loc],data,width*sizeof(float));
    return true;
}

static bool supported(SDL_Surface *s) {
    return s && s->pixels && (s->format==SDL_PIXELFORMAT_RGBA32 || s->format==SDL_PIXELFORMAT_BGRA32);
}
static float edge(SDL_FPoint a,SDL_FPoint b,float x,float y){
    return (b.x-a.x)*(y-a.y)-(b.y-a.y)*(x-a.x);
}
// Adjacent triangles share an edge. Shade each pixel center once.
static bool inside(float d, SDL_FPoint a, SDL_FPoint b) {
    return d>0 || (d==0 && (b.y<a.y || (b.y==a.y && b.x>a.x)));
}
static Pixel color(SDL_FColor c){return (Pixel){c.r,c.g,c.b,c.a};}
static uint8_t byte(float f){return (uint8_t)(ov_clamp(f,0,1)*255.f+0.5f);}
static void triangle(Instance *s,SDL_Surface *dst,const Sampler *tex,SDL_Rect clip,
                     SDL_Vertex a,SDL_Vertex b,SDL_Vertex c){
    SDL_FPoint p=a.position,q=b.position,t=c.position;
    float area=edge(p,q,t.x,t.y);
    if (!isfinite(area) || area==0) return;
    if (area<0) {SDL_Vertex tmp=b;b=c;c=tmp;q=b.position;t=c.position;area=-area;}
    int left=ov_clamp(floorf(fminf(p.x,fminf(q.x,t.x))),clip.x,clip.x+clip.w);
    int right=ov_clamp(ceilf(fmaxf(p.x,fmaxf(q.x,t.x))),clip.x,clip.x+clip.w);
    int top=ov_clamp(floorf(fminf(p.y,fminf(q.y,t.y))),clip.y,clip.y+clip.h);
    int bottom=ov_clamp(ceilf(fmaxf(p.y,fmaxf(q.y,t.y))),clip.y,clip.y+clip.h);
    int red=dst->format==SDL_PIXELFORMAT_BGRA32?2:0;
    for (int y=top;y<bottom;y++) for (int x=left;x<right;x++){
        float px=x+.5f,py=y+.5f;
        float u=edge(q,t,px,py),v=edge(t,p,px,py),w=edge(p,q,px,py);
        if(!inside(u,q,t)||!inside(v,t,p)||!inside(w,p,q)) continue;
        u/=area;v/=area;w/=area;
        Pixel uv={a.tex_coord.x*u+b.tex_coord.x*v+c.tex_coord.x*w,
                  a.tex_coord.y*u+b.tex_coord.y*v+c.tex_coord.y*w,0,0};
        Pixel col=color(a.color)*u+color(b.color)*v+color(c.color)*w;
        Pixel out=s->program->run(s->u,tex,uv,col,(Pixel){px,dst->h-py,.5f,1});
        uint8_t *d=(uint8_t*)dst->pixels+y*dst->pitch+x*4;
        float alpha=ov_clamp(out.a,0,1);
        d[red]=byte(ov_mix(d[red]/255.f,out.r,alpha));
        d[1]=byte(ov_mix(d[1]/255.f,out.g,alpha));
        d[2-red]=byte(ov_mix(d[2-red]/255.f,out.b,alpha));
        d[3]=byte(alpha+(1-alpha)*d[3]/255.f);
    }
}
bool ov_shade(uint32_t id,SDL_Renderer *r,SDL_Surface *screen,SDL_Texture *texture,
              const SDL_Vertex *vertices,int count){
    Instance *s=lookup(id);
    if (!s || !r || !screen || count%3 || !SDL_FlushRenderer(r)) return false;
    SDL_Texture *target=SDL_GetRenderTarget(r);
    if (target && target->native) target=target->native;
    if (texture && texture->native) texture=texture->native;
    if (texture && (texture==target || texture->renderer!=r)) return false;
    SDL_Surface *dst=target ? target->internal : screen;
    SDL_Surface *src=texture ? texture->internal : NULL;
    if(!supported(dst) || (texture && !supported(src))) return SDL_SetError("unsupported shader surface format");
    Sampler sample={src,src && src->format==SDL_PIXELFORMAT_BGRA32};
    SDL_Rect clip={0,0,dst->w,dst->h}, region;
    if (SDL_RenderClipEnabled(r)) {
        if(!SDL_GetRenderClipRect(r,&region)) return false;
        if(!SDL_GetRectIntersection(&clip,&region,&clip)) return true;
    }
    for(int i=0;i<count;i+=3) triangle(s,dst,&sample,clip,vertices[i],vertices[i+1],vertices[i+2]);
    return true;
}
bool ov_shader_rect(uint32_t id,SDL_Renderer *r,SDL_Surface *screen,SDL_Texture *texture,
                    const SDL_FRect *dest){
    if (!dest || dest->w<=0 || dest->h<=0) return false;
    float x=dest->x,y=dest->y,u=x+dest->w,v=y+dest->h;
    SDL_FColor white={1,1,1,1};
    SDL_Vertex quad[]={{{x,y},white,{0,0}},{{u,y},white,{1,0}},{{u,v},white,{1,1}},
                       {{x,y},white,{0,0}},{{u,v},white,{1,1}},{{x,v},white,{0,1}}};
    return ov_shade(id,r,screen,texture,quad,6);
}
