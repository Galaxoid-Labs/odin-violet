#pragma once
#include <stdint.h>
#include <stdbool.h>
uint32_t ov_shader_load(const char *name,const char *source);
void ov_shader_free(uint32_t id);
bool ov_shader_valid(uint32_t id);
int ov_shader_location(uint32_t id,const char *name);
bool ov_shader_set(uint32_t id,int location,const float *data,int width);
bool ov_shade(uint32_t id, SDL_Renderer *r, SDL_Surface *screen, SDL_Texture *texture,
              const SDL_Vertex *vertices,int count);
bool ov_shader_rect(uint32_t id, SDL_Renderer *r, SDL_Surface *screen, SDL_Texture *texture,
                    const SDL_FRect *dest);
