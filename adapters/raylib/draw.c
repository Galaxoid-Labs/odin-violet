#include <stdio.h>
// raylib's rshapes and rtextures generate vertices through this 2D rlgl subset.
#include "raylib.h"
#include "rlgl.h"
#include "raymath.h"
#include <SDL3/SDL.h>
#include "backend.h"
#include "shader.h"
#include <math.h>
#include <string.h>

enum { TEXTURES=256, BATCH=1536, DEPTH=32 };
static struct {
    SDL_Renderer *r;
    SDL_Surface *surface;
    SDL_Texture *textures[TEXTURES];
    void *backend;
    unsigned tex,shader,target;
    bool render_target[TEXTURES];
    Matrix saved_transform;
    int primitive, count, pending, depth;
    bool failed;
    Matrix transform, stack[DEPTH];
    SDL_Vertex vertex, input[4], batch[BATCH];
} ctx;

extern void LoadFontDefault(void);
extern void UnloadFontDefault(void);
void ov_ray_close(void) {
    if (ctx.backend) UnloadFontDefault();
    ov_renderer_free(ctx.backend);
    if (ctx.r) SDL_DestroyRenderer(ctx.r);
    if (ctx.surface) SDL_DestroySurface(ctx.surface);
    memset(&ctx,0,sizeof(ctx));
}
void *ov_ray_open(void *pixels,int w,int h,int pitch,int mode) {
    if (ctx.r || !pixels || w<=0 || h<=0 || pitch/4<w) return NULL;
    ctx.surface=SDL_CreateSurfaceFrom(w,h,SDL_PIXELFORMAT_ARGB8888,pixels,pitch);
    if (ctx.surface) ctx.r=SDL_CreateSoftwareRenderer(ctx.surface);
    if (ctx.r) ctx.backend=ov_renderer_new(ctx.r,w,h,mode);
    if (!ctx.backend) {ov_ray_close();return NULL;}
    ctx.transform=MatrixIdentity();
    ctx.vertex.color=(SDL_FColor){1,1,1,1};
    SDL_SetRenderDrawBlendMode(ctx.r,SDL_BLENDMODE_BLEND);
    LoadFontDefault();
    return ctx.backend;
}
static void flush(void) {
    if (!ctx.count) return;
    if (ctx.tex>=TEXTURES || (ctx.tex>1 && !ctx.textures[ctx.tex]) ||
        !(ctx.shader ? ov_shade(ctx.shader,ctx.r,ctx.surface,ctx.textures[ctx.tex],ctx.batch,ctx.count)
                     : SDL_RenderGeometry(ctx.r,ctx.textures[ctx.tex],ctx.batch,ctx.count,NULL,0))) ctx.failed=true;
    ctx.count=0;
}
int ov_ray_flush(void) {
    flush();
    int rc=ov_renderer_flush(ctx.backend);
    if(ctx.failed || rc<0) fprintf(stderr,"DRAW error: %s\n",SDL_GetError());
    return ctx.failed ? -1 : rc;
}
void BeginDrawing(void) { ctx.failed=false; ctx.transform=MatrixIdentity(); ctx.depth=0; }
void EndDrawing(void) {flush();}
void ClearBackground(Color c) {
    flush();
    if (!SDL_SetRenderDrawColor(ctx.r,c.r,c.g,c.b,c.a) || !SDL_RenderClear(ctx.r)) ctx.failed=true;
}
int GetScreenWidth(void) {return ctx.surface ? ctx.surface->w : 0;}
int GetScreenHeight(void) {return ctx.surface ? ctx.surface->h : 0;}
int GetRenderWidth(void) {return ctx.target ? ctx.textures[ctx.target]->w : GetScreenWidth();}
int GetRenderHeight(void) {return ctx.target ? ctx.textures[ctx.target]->h : GetScreenHeight();}
void rlSetTexture(unsigned id) {
    if (id<=1) id=0;
    if (ctx.tex!=id) {flush();ctx.tex=id;}
}
void rlBegin(int mode) {ctx.primitive=mode;ctx.pending=0;}
void rlEnd(void) {ctx.pending=0;}
void rlNormal3f(float x,float y,float z) {} // unlit 2D
void rlColor4ub(unsigned char r,unsigned char g,unsigned char b,unsigned char a) {
    ctx.vertex.color=(SDL_FColor){r/255.f,g/255.f,b/255.f,a/255.f};
}
void rlTexCoord2f(float u,float v) {ctx.vertex.tex_coord=(SDL_FPoint){u,v};}
void rlVertex2f(float x,float y) {
    Vector2 p=Vector2Transform((Vector2){x,y},ctx.transform);
    ctx.vertex.position=(SDL_FPoint){p.x,p.y};
    SDL_Vertex vertex=ctx.vertex;
    if (ctx.tex<TEXTURES && ctx.render_target[ctx.tex]) vertex.tex_coord.y=1-vertex.tex_coord.y;
    ctx.input[ctx.pending++]=vertex;
    if (ctx.primitive==RL_LINES) {
        if (ctx.pending<2) return;
        flush();
        SDL_FColor c=ctx.input[0].color;
        SDL_FPoint a=ctx.input[0].position;
        if (!SDL_SetRenderDrawColorFloat(ctx.r,c.r,c.g,c.b,c.a) ||
            !SDL_RenderLine(ctx.r,a.x,a.y,p.x,p.y)) ctx.failed=true;
    } else {
        int n=ctx.primitive==RL_QUADS ? 4 : 3;
        if (ctx.pending<n) return;
        if (ctx.count+6>BATCH) flush();
        static const int order[]={0,1,2,0,2,3};
        for (int i=0;i<(n==4?6:3);i++) ctx.batch[ctx.count++]=ctx.input[order[i]];
    }
    ctx.pending=0;
}
Matrix rlGetMatrixTransform(void) {return ctx.transform;}
void rlPushMatrix(void) {
    if (ctx.depth==DEPTH) {ctx.failed=true;return;}
    ctx.stack[ctx.depth++]=ctx.transform;
}
void rlPopMatrix(void) {
    if (!ctx.depth) {ctx.failed=true;return;}
    ctx.transform=ctx.stack[--ctx.depth];
}
void rlTranslatef(float x,float y,float z) {ctx.transform=MatrixMultiply(MatrixTranslate(x,y,z),ctx.transform);}
void rlRotatef(float a,float x,float y,float z) {ctx.transform=MatrixMultiply(MatrixRotate((Vector3){x,y,z},a*DEG2RAD),ctx.transform);}
void rlScalef(float x,float y,float z) {ctx.transform=MatrixMultiply(MatrixScale(x,y,z),ctx.transform);}
void BeginMode2D(Camera2D camera) {
    rlPushMatrix();
    rlTranslatef(camera.offset.x,camera.offset.y,0);
    rlRotatef(camera.rotation,0,0,1);
    rlScalef(camera.zoom,camera.zoom,1);
    rlTranslatef(-camera.target.x,-camera.target.y,0);
}
void EndMode2D(void) {rlPopMatrix();}
void BeginScissorMode(int x,int y,int w,int h) {
    flush();
    SDL_Rect rect={x,y,w,h};
    if (!SDL_SetRenderClipRect(ctx.r,&rect)) ctx.failed=true;
}
void EndScissorMode(void) {flush(); if (!SDL_SetRenderClipRect(ctx.r,NULL)) ctx.failed=true;}

static bool upload(SDL_Texture *tex,const void *data,int x,int y,int w,int h,int format) {
    if (!data || w<=0 || h<=0 || w>16384 || h>16384 ||
        format<PIXELFORMAT_UNCOMPRESSED_GRAYSCALE || format>PIXELFORMAT_UNCOMPRESSED_R8G8B8A8) return false;
    Image src={(void*)data,w,h,1,format};
    Color *converted=NULL;
    if (format!=PIXELFORMAT_UNCOMPRESSED_R8G8B8A8) {
        converted=LoadImageColors(src);
        if (!converted) return false;
        data=converted;
    }
    SDL_Rect rect={x,y,w,h};
    bool ok=SDL_UpdateTexture(tex,&rect,data,w*4);
    if (converted) UnloadImageColors(converted);
    return ok;
}
unsigned rlLoadTexture(const void *data,int w,int h,int format,int levels) {
    if (!ctx.r || w<=0 || h<=0 || levels!=1) return 0;
    for (unsigned i=2;i<TEXTURES;i++) if (!ctx.textures[i]) {
        SDL_Texture *t=SDL_CreateTexture(ctx.r,SDL_PIXELFORMAT_RGBA32,SDL_TEXTUREACCESS_STATIC,w,h);
        if (!t) return 0;
        if (!upload(t,data,0,0,w,h,format)) {SDL_DestroyTexture(t);return 0;}
        SDL_SetTextureBlendMode(t,SDL_BLENDMODE_BLEND);
        SDL_SetTextureScaleMode(t,SDL_SCALEMODE_NEAREST);
        ctx.textures[i]=t;
        return i;
    }
    return 0;
}
void rlUpdateTexture(unsigned id,int x,int y,int w,int h,int format,const void *data) {
    flush();
    if (id>=TEXTURES || !ctx.textures[id] || !upload(ctx.textures[id],data,x,y,w,h,format)) ctx.failed=true;
}
void rlUnloadTexture(unsigned id) {
    if (id<TEXTURES && ctx.textures[id]) {
        flush();
        SDL_DestroyTexture(ctx.textures[id]);
        ctx.textures[id]=NULL;
        ctx.render_target[id]=false;
    }
}
void rlTextureParameters(unsigned id,int param,int value) {
    if (id<TEXTURES && ctx.textures[id] &&
        (param==RL_TEXTURE_MIN_FILTER || param==RL_TEXTURE_MAG_FILTER)) {
        flush();
        SDL_SetTextureScaleMode(ctx.textures[id],value==RL_TEXTURE_FILTER_NEAREST ?
            SDL_SCALEMODE_NEAREST : SDL_SCALEMODE_LINEAR);
    }
}

RenderTexture2D LoadRenderTextureEx(int w,int h,int format) {
    RenderTexture2D out={0};
    if (!ctx.r || w<=0 || h<=0 || format!=PIXELFORMAT_UNCOMPRESSED_R8G8B8A8) return out;
    for (unsigned i=2;i<TEXTURES;i++) if (!ctx.textures[i]) {
        SDL_Texture *t=SDL_CreateTexture(ctx.r,SDL_PIXELFORMAT_RGBA32,SDL_TEXTUREACCESS_TARGET,w,h);
        if (!t) return out;
        SDL_SetTextureScaleMode(t,SDL_SCALEMODE_NEAREST);
        SDL_SetTextureBlendMode(t,SDL_BLENDMODE_BLEND);
        ctx.textures[i]=t;
        ctx.render_target[i]=true;
        out.id=i;
        out.texture=(Texture){i,w,h,1,format};
        break;
    }
    return out;
}
RenderTexture2D LoadRenderTexture(int w,int h) {
    return LoadRenderTextureEx(w,h,PIXELFORMAT_UNCOMPRESSED_R8G8B8A8);
}
bool IsRenderTextureValid(RenderTexture2D t) {
    return t.id>=2 && t.id<TEXTURES && t.id==t.texture.id && ctx.render_target[t.id];
}
void BeginTextureMode(RenderTexture2D t) {
    flush();
    if (ctx.target || !IsRenderTextureValid(t) || !SDL_SetRenderTarget(ctx.r,ctx.textures[t.id])) {
        ctx.failed=true;return;
    }
    ctx.target=t.id;
    ctx.saved_transform=ctx.transform;
    ctx.transform=MatrixIdentity();
}
void EndTextureMode(void) {
    flush();
    if (!ctx.target || !SDL_SetRenderTarget(ctx.r,NULL)) {ctx.failed=true;return;}
    ctx.target=0;
    ctx.transform=ctx.saved_transform;
}
void UnloadRenderTexture(RenderTexture2D t) {
    if (!IsRenderTextureValid(t)) return;
    if (ctx.target==t.id) EndTextureMode();
    rlUnloadTexture(t.id);
}
Shader LoadShader(const char *vs,const char *fs) {
    return (Shader){.id=vs ? 0 : ov_shader_load(fs,NULL)};
}
Shader LoadShaderFromMemory(const char *vs,const char *fs) {
    return (Shader){.id=vs ? 0 : ov_shader_load(NULL,fs)};
}
bool IsShaderValid(Shader shader){return ov_shader_valid(shader.id);}
void BeginShaderMode(Shader shader){
    flush();
    if (!IsShaderValid(shader)) {ctx.failed=true;return;}
    ctx.shader=shader.id;
}
void EndShaderMode(void){flush();ctx.shader=0;}
void UnloadShader(Shader shader){
    if (ctx.shader==shader.id) EndShaderMode();
    ov_shader_free(shader.id);
}
int GetShaderLocation(Shader shader,const char *name){return ov_shader_location(shader.id,name);}
void SetShaderValue(Shader shader,int location,const void *data,int type) {
    if (location<0) return;
    if (ctx.shader==shader.id) flush();
    if (type<SHADER_UNIFORM_FLOAT || type>SHADER_UNIFORM_VEC4 ||
        !ov_shader_set(shader.id,location,data,type+1)) ctx.failed=true;
}
void SetShaderValueV(Shader shader,int location,const void *data,int type,int count) {
    if (count==1) SetShaderValue(shader,location,data,type);
    else ctx.failed=true;
}
