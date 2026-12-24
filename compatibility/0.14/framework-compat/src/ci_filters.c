#include "omw_compat.h"

int omw_ci_invert_rgba(uint8_t *pixels, size_t count) {
    if (!pixels) return -1;
    for (size_t i = 0; i < count; i++) {
        pixels[i * 4 + 0] = (uint8_t)(255 - pixels[i * 4 + 0]);
        pixels[i * 4 + 1] = (uint8_t)(255 - pixels[i * 4 + 1]);
        pixels[i * 4 + 2] = (uint8_t)(255 - pixels[i * 4 + 2]);
    }
    return 0;
}

int omw_ci_grayscale_rgba(uint8_t *pixels, size_t count) {
    if (!pixels) return -1;
    for (size_t i = 0; i < count; i++) {
        uint8_t r = pixels[i * 4], g = pixels[i * 4 + 1], b = pixels[i * 4 + 2];
        uint8_t y = (uint8_t)((r * 30 + g * 59 + b * 11) / 100);
        pixels[i * 4] = pixels[i * 4 + 1] = pixels[i * 4 + 2] = y;
    }
    return 0;
}

int omw_ci_brightness_rgba(uint8_t *pixels, size_t count, float delta) {
    if (!pixels) return -1;
    int d = (int)(delta * 255.0f);
    for (size_t i = 0; i < count; i++) {
        for (int c = 0; c < 3; c++) {
            int v = pixels[i * 4 + c] + d;
            if (v < 0) v = 0;
            if (v > 255) v = 255;
            pixels[i * 4 + c] = (uint8_t)v;
        }
    }
    return 0;
}
