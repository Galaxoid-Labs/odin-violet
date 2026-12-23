#pragma once
#include <stdbool.h>
#define OV_MAX 65536
typedef struct { float x,y,z,w,r,g,b,a; } OVVertex;
_Static_assert(sizeof(OVVertex)==32, "A610 vertex stride");
void *ov_gpu_open(void);
void ov_gpu_close(void *);
bool ov_gpu_draw(void *,const OVVertex *,unsigned,unsigned,bool);
bool ov_dry_run(unsigned,unsigned,bool);
void *ov_renderer_new(void *renderer,int width,int height,int mode);
void ov_renderer_free(void *);
int ov_renderer_flush(void *);
int ov_renderer_path(void *);
int ov_renderer_vertices(void *);
