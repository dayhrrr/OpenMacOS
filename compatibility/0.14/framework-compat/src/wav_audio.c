#include "omw_compat.h"
#include <stdlib.h>
#include <string.h>

static uint16_t rd16(const uint8_t *p) { return (uint16_t)(p[0] | (p[1] << 8)); }
static uint32_t rd32(const uint8_t *p) {
    return (uint32_t)p[0] | ((uint32_t)p[1] << 8) | ((uint32_t)p[2] << 16) | ((uint32_t)p[3] << 24);
}
static void wr16(uint8_t *p, uint16_t v) { p[0] = (uint8_t)v; p[1] = (uint8_t)(v >> 8); }
static void wr32(uint8_t *p, uint32_t v) {
    p[0] = (uint8_t)v; p[1] = (uint8_t)(v >> 8); p[2] = (uint8_t)(v >> 16); p[3] = (uint8_t)(v >> 24);
}

int omw_wav_parse(const uint8_t *data, size_t len, omw_wav_info *out) {
    if (!data || !out || len < 44) return -1;
    if (memcmp(data, "RIFF", 4) != 0 || memcmp(data + 8, "WAVE", 4) != 0) return -1;
    size_t off = 12;
    int got_fmt = 0, got_data = 0;
    memset(out, 0, sizeof(*out));
    while (off + 8 <= len) {
        const uint8_t *id = data + off;
        uint32_t sz = rd32(data + off + 4);
        off += 8;
        if (off + sz > len) return -1;
        if (memcmp(id, "fmt ", 4) == 0 && sz >= 16) {
            uint16_t format = rd16(data + off);
            if (format != 1) return -1; /* PCM only */
            out->channels = rd16(data + off + 2);
            out->sample_rate = rd32(data + off + 4);
            out->bits_per_sample = rd16(data + off + 14);
            got_fmt = 1;
        } else if (memcmp(id, "data", 4) == 0) {
            out->data_bytes = sz;
            got_data = 1;
        }
        off += sz + (sz & 1);
    }
    if (!got_fmt || !got_data || !out->channels || !out->sample_rate || !out->bits_per_sample) return -1;
    double bytes_per_sec = (double)out->sample_rate * out->channels * (out->bits_per_sample / 8.0);
    out->duration = bytes_per_sec > 0 ? out->data_bytes / bytes_per_sec : 0;
    return 0;
}

int omw_wav_build_silence(uint16_t channels, uint32_t rate, uint16_t bits,
                          double seconds, uint8_t **out, size_t *out_len) {
    if (!out || !out_len || !channels || !rate || (bits != 8 && bits != 16) || seconds < 0) return -1;
    uint32_t frames = (uint32_t)(seconds * rate + 0.5);
    uint32_t data_bytes = frames * channels * (bits / 8);
    size_t total = 44 + data_bytes;
    uint8_t *buf = calloc(1, total);
    if (!buf) return -1;
    memcpy(buf, "RIFF", 4);
    wr32(buf + 4, (uint32_t)(total - 8));
    memcpy(buf + 8, "WAVE", 4);
    memcpy(buf + 12, "fmt ", 4);
    wr32(buf + 16, 16);
    wr16(buf + 20, 1);
    wr16(buf + 22, channels);
    wr32(buf + 24, rate);
    wr32(buf + 28, rate * channels * (bits / 8));
    wr16(buf + 32, (uint16_t)(channels * (bits / 8)));
    wr16(buf + 34, bits);
    memcpy(buf + 36, "data", 4);
    wr32(buf + 40, data_bytes);
    *out = buf;
    *out_len = total;
    return 0;
}
