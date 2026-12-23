// Decode from borrowed memory in bounded chunks, using the pinned raylib codecs.
// Keep codec symbols local so this also links alongside raudio and SDL_mixer.
#include <stdint.h>
#include <stdlib.h>
#include "stb_vorbis.c"
#define MA_NO_DEVICE_IO
#define MA_NO_ENGINE
#define MA_NO_NODE_GRAPH
#define MA_NO_RESOURCE_MANAGER
#define MA_NO_GENERATION
#define MA_NO_ENCODING
#define MA_NO_STDIO
#define MINIAUDIO_IMPLEMENTATION
#include "miniaudio.h"

void *ova_open(const void *data, size_t n) {
    ma_decoder *d = malloc(sizeof *d);
    ma_decoder_config config = ma_decoder_config_init(ma_format_s16, 2, 48000);
    if (!d || ma_decoder_init_memory(data, n, &config, d) != MA_SUCCESS) {
        free(d);
        return NULL;
    }
    return d;
}
void ova_close(ma_decoder *d) {
    ma_decoder_uninit(d);
    free(d);
}
int ova_read(ma_decoder *d, int16_t *pcm, int frames) {
    ma_uint64 got = 0;
    ma_result result = ma_decoder_read_pcm_frames(d, pcm, frames, &got);
    return result == MA_SUCCESS || result == MA_AT_END ? (int)got : -1;
}
int ova_seek(ma_decoder *d, uint64_t frame) {
    return ma_decoder_seek_to_pcm_frame(d, frame) == MA_SUCCESS;
}
uint64_t ova_length(ma_decoder *d) {
    ma_uint64 frames = 0;
    ma_decoder_get_length_in_pcm_frames(d, &frames);
    return frames;
}
