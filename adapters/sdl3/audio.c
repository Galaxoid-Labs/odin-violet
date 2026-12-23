// Supply the bootstrap slot enabled in our static SDL build before libSDL3.a.
#include "SDL_internal.h"
#include "audio/SDL_sysaudio.h"
#include "output.h"

struct SDL_PrivateAudioData {
    Output out;
    Uint8 pcm[480 * 4];
};

static bool violet_open(SDL_AudioDevice *d) {
    if (d->recording) return SDL_Unsupported();
    d->hidden = SDL_calloc(1, sizeof(*d->hidden));
    if (!d->hidden) return false;
    if (!open_output(&d->hidden->out)) {
        SDL_free(d->hidden);
        d->hidden = NULL;
        return SDL_SetError("Cannot open Violet audio (requires audio-out)");
    }
    d->spec = (SDL_AudioSpec){SDL_AUDIO_S16LE, 2, 48000};
    d->sample_frames = 480;
    SDL_UpdatedAudioDeviceFormat(d);
    return true;
}
static void violet_close(SDL_AudioDevice *d) {
    if (d->hidden) {
        close(d->hidden->out.fd);
        SDL_free(d->hidden);
        d->hidden = NULL;
    }
}
static Uint8 *violet_buffer(SDL_AudioDevice *d, int *size) {
    *size = sizeof(d->hidden->pcm);
    return d->hidden->pcm;
}
static bool violet_wait(SDL_AudioDevice *d) { (void)d; return true; }
static bool violet_play(SDL_AudioDevice *d, const Uint8 *buf, int len) {
    return send_pcm(&d->hidden->out, buf, len) || SDL_SetError("Violet audio write failed");
}
static bool violet_init(SDL_AudioDriverImpl *impl) {
    impl->OpenDevice = violet_open;
    impl->CloseDevice = violet_close;
    impl->WaitDevice = violet_wait;
    impl->GetDeviceBuf = violet_buffer;
    impl->PlayDevice = violet_play;
    impl->OnlyHasDefaultPlaybackDevice = true;
    return true;
}
AudioBootStrap DUMMYAUDIO_bootstrap = {
    "violet", "VioletOS PCM", violet_init, false, false
};
