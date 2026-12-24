#include "omw_compat.h"
#include <stdlib.h>
#include <string.h>

struct omw_audio_player {
    uint8_t *wav;
    size_t wav_len;
    omw_wav_info info;
    const uint8_t *pcm;
    size_t pcm_bytes;
    size_t cursor;
    int playing;
};

omw_audio_player *omw_audio_open_wav(const uint8_t *data, size_t len) {
    if (!data) return NULL;
    omw_wav_info info;
    if (omw_wav_parse(data, len, &info) != 0) return NULL;
    omw_audio_player *p = calloc(1, sizeof(*p));
    if (!p) return NULL;
    p->wav = malloc(len);
    if (!p->wav) { free(p); return NULL; }
    memcpy(p->wav, data, len);
    p->wav_len = len;
    p->info = info;
    /* PCM starts after 44-byte canonical header when present; otherwise scan. */
    p->pcm = p->wav + 44;
    p->pcm_bytes = info.data_bytes;
    if (44 + info.data_bytes > len) {
        p->pcm = p->wav;
        p->pcm_bytes = len;
    }
    return p;
}

void omw_audio_destroy(omw_audio_player *p) {
    if (!p) return;
    free(p->wav);
    free(p);
}

int omw_audio_play(omw_audio_player *p) { if (!p) return -1; p->playing = 1; return 0; }
void omw_audio_pause(omw_audio_player *p) { if (p) p->playing = 0; }
void omw_audio_stop(omw_audio_player *p) { if (p) { p->playing = 0; p->cursor = 0; } }

int omw_audio_read_frames(omw_audio_player *p, int16_t *out, int frames) {
    if (!p || !out || frames <= 0 || !p->playing) return 0;
    int bytes_per = p->info.channels * (p->info.bits_per_sample / 8);
    if (bytes_per <= 0) return 0;
    int wrote = 0;
    for (int i = 0; i < frames; i++) {
        if (p->cursor + (size_t)bytes_per > p->pcm_bytes) {
            p->playing = 0;
            break;
        }
        if (p->info.bits_per_sample == 16) {
            const uint8_t *s = p->pcm + p->cursor;
            out[i * p->info.channels] = (int16_t)(s[0] | (s[1] << 8));
            if (p->info.channels > 1)
                out[i * p->info.channels + 1] = (int16_t)(s[2] | (s[3] << 8));
        } else {
            out[i * p->info.channels] = (int16_t)(((int)p->pcm[p->cursor] - 128) << 8);
        }
        p->cursor += (size_t)bytes_per;
        wrote++;
    }
    return wrote;
}

double omw_audio_duration(const omw_audio_player *p) { return p ? p->info.duration : 0; }
double omw_audio_current_time(const omw_audio_player *p) {
    if (!p || !p->info.sample_rate || !p->info.channels) return 0;
    int bytes_per = p->info.channels * (p->info.bits_per_sample / 8);
    if (bytes_per <= 0) return 0;
    return (double)(p->cursor / (size_t)bytes_per) / (double)p->info.sample_rate;
}
