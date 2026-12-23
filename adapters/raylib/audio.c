// Use raylib's buffers, codecs, processors and mixer. Replace only device I/O.
#include "output.h"
#include <pthread.h>
#include <strings.h>
#define MA_ENABLE_ONLY_SPECIFIC_BACKENDS
#define MA_ENABLE_NULL
#define AUDIO_DEVICE_SAMPLE_RATE 48000
#define SUPPORT_TRACELOG 0
#define InitAudioDevice ma_unused_open
#define CloseAudioDevice ma_unused_close
#define SetMasterVolume ma_unused_set
#define GetMasterVolume ma_unused_get
#include "raudio.c"
#undef InitAudioDevice
#undef CloseAudioDevice
#undef SetMasterVolume
#undef GetMasterVolume

static Output output;
static pthread_t thread;
static _Atomic bool running;
static _Atomic float gain;
void SetMasterVolume(float v) { atomic_store(&gain, fmaxf(0, v)); }
float GetMasterVolume(void) { return atomic_load(&gain); }

static void *render(void *arg) {
    (void)arg;
    float samples[960];
    int16_t pcm[960];
    while (atomic_load(&running)) {
        OnSendAudioDataToDevice(&AUDIO.System.device, samples, NULL, 480);
        float volume = GetMasterVolume();
        for (int i = 0; i < 960; ++i)
            pcm[i] = (int16_t)(32767*fminf(1, fmaxf(-1, samples[i]*volume)));
        if (!send_pcm(&output, pcm, sizeof pcm)) break;
    }
    atomic_store(&running, false);
    return NULL;
}

void InitAudioDevice(void) {
    if (AUDIO.System.isReady || !open_output(&output)) return;
    AUDIO.System.device.sampleRate = 48000;
    AUDIO.System.device.playback.channels = 2;
    AUDIO.System.device.playback.format = ma_format_f32;
    AUDIO.System.device.playback.internalPeriodSizeInFrames = 480;
    if (ma_mutex_init(&AUDIO.System.lock) != MA_SUCCESS) {
        close(output.fd);
        return;
    }
    SetMasterVolume(1);
    if (!AUDIO.Buffer.defaultSize) SetAudioStreamBufferSizeDefault(2048);
    atomic_store(&running, true);
    if (pthread_create(&thread, NULL, render, NULL)) {
        atomic_store(&running, false);
        ma_mutex_uninit(&AUDIO.System.lock);
        close(output.fd);
        return;
    }
    AUDIO.System.isReady = true;
}

void CloseAudioDevice(void) {
    if (!AUDIO.System.isReady) return;
    atomic_store(&running, false);
    pthread_join(thread, NULL);
    close(output.fd);
    ma_mutex_uninit(&AUDIO.System.lock);
    RL_FREE(AUDIO.System.pcmBuffer);
    AUDIO.System.pcmBuffer = NULL;
    AUDIO.System.pcmBufferSize = 0;
    AUDIO.System.isReady = false;
}

// File helpers normally supplied by rcore.
const char *GetFileExtension(const char *path) {
    const char *dot = strrchr(path, '.');
    return dot ? dot : "";
}
bool IsFileExtension(const char *path, const char *ext) {
    return !strcasecmp(GetFileExtension(path), ext);
}
unsigned char *LoadFileData(const char *path, int *size) {
    *size = 0;
    FILE *f = fopen(path, "rb");
    if (!f) return NULL;
    long n = fseek(f, 0, SEEK_END) ? -1 : ftell(f);
    rewind(f);
    unsigned char *data = n > 0 && n <= INT32_MAX ? RL_MALLOC(n) : NULL;
    if (data && fread(data, 1, n, f) != (size_t)n) { RL_FREE(data); data = NULL; }
    fclose(f);
    if (data) *size = (int)n;
    return data;
}
void UnloadFileData(unsigned char *data) { RL_FREE(data); }
bool SaveFileData(const char *path, const void *data, int size) {
    if (size < 0) return false;
    FILE *f = fopen(path, "wb");
    if (!f) return false;
    size_t n = fwrite(data, 1, size, f);
    return fclose(f) == 0 && n == (size_t)size;
}
bool SaveFileText(const char *path, const char *text) {
    return SaveFileData(path, text, strlen(text));
}
