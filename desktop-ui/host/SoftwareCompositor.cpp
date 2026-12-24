#include "host/SoftwareCompositor.h"

#include "Scene/BackdropLayer.h"
#include "Scene/BlurFilter.h"
#include "Scene/GradientLayer.h"
#include "Scene/ImageContent.h"

#include <png.h>

#include <algorithm>
#include <cmath>
#include <cstdio>
#include <cstring>

namespace openmacos {
namespace {

struct RectI {
    int x = 0;
    int y = 0;
    int w = 0;
    int h = 0;
};

uint8_t clampByte(double value) {
    return static_cast<uint8_t>(std::lround(std::clamp(value, 0.0, 255.0)));
}

void blendPixel(uint8_t *dst, double b, double g, double r, double a) {
    if (a <= 0) {
        return;
    }
    const double inv = 1.0 - a;
    dst[0] = clampByte(b * 255.0 * a + dst[0] * inv);
    dst[1] = clampByte(g * 255.0 * a + dst[1] * inv);
    dst[2] = clampByte(r * 255.0 * a + dst[2] * inv);
    dst[3] = clampByte(a * 255.0 + dst[3] * inv);
}

double roundedCoverage(double px, double py, double x, double y, double w, double h, double radius) {
    if (w <= 0 || h <= 0) {
        return 0;
    }
    const double r = std::max(0.0, std::min(radius, std::min(w, h) * 0.5));
    const double cx = std::clamp(px, x + r, x + w - r);
    const double cy = std::clamp(py, y + r, y + h - r);
    const double dx = px - cx;
    const double dy = py - cy;
    const double dist = std::sqrt(dx * dx + dy * dy);
    if (r <= 0.5) {
        return (px >= x && py >= y && px < x + w && py < y + h) ? 1.0 : 0.0;
    }
    if (dist <= r - 0.5) {
        return 1.0;
    }
    if (dist >= r + 0.5) {
        return 0.0;
    }
    return std::clamp(r + 0.5 - dist, 0.0, 1.0);
}

void fillRounded(
    Framebuffer &fb,
    double x,
    double y,
    double w,
    double h,
    double radius,
    ipr::Color color,
    double opacity
) {
    const int minX = std::max(0, static_cast<int>(std::floor(x)));
    const int minY = std::max(0, static_cast<int>(std::floor(y)));
    const int maxX = std::min(fb.width, static_cast<int>(std::ceil(x + w)));
    const int maxY = std::min(fb.height, static_cast<int>(std::ceil(y + h)));
    for (int py = minY; py < maxY; ++py) {
        for (int px = minX; px < maxX; ++px) {
            const double coverage = roundedCoverage(px + 0.5, py + 0.5, x, y, w, h, radius);
            if (coverage <= 0) {
                continue;
            }
            blendPixel(
                &fb.bgra[(static_cast<size_t>(py) * fb.width + px) * 4],
                color.blue,
                color.green,
                color.red,
                color.alpha * opacity * coverage
            );
        }
    }
}

void blitImage(
    Framebuffer &fb,
    double x,
    double y,
    double w,
    double h,
    const std::vector<uint8_t> &src,
    int srcW,
    int srcH,
    double opacity,
    double radius
) {
    if (srcW <= 0 || srcH <= 0 || w <= 0 || h <= 0) {
        return;
    }
    const int minX = std::max(0, static_cast<int>(std::floor(x)));
    const int minY = std::max(0, static_cast<int>(std::floor(y)));
    const int maxX = std::min(fb.width, static_cast<int>(std::ceil(x + w)));
    const int maxY = std::min(fb.height, static_cast<int>(std::ceil(y + h)));
    for (int py = minY; py < maxY; ++py) {
        const double v = ((py + 0.5) - y) / h;
        const int sy = std::clamp(static_cast<int>(v * srcH), 0, srcH - 1);
        for (int px = minX; px < maxX; ++px) {
            const double coverage = roundedCoverage(px + 0.5, py + 0.5, x, y, w, h, radius);
            if (coverage <= 0) {
                continue;
            }
            const double u = ((px + 0.5) - x) / w;
            const int sx = std::clamp(static_cast<int>(u * srcW), 0, srcW - 1);
            const uint8_t *sp = &src[(static_cast<size_t>(sy) * srcW + sx) * 4];
            const double a = (sp[3] / 255.0) * opacity * coverage;
            if (a <= 0) {
                continue;
            }
            // Source is premultiplied BGRA.
            uint8_t *dst = &fb.bgra[(static_cast<size_t>(py) * fb.width + px) * 4];
            const double inv = 1.0 - a;
            dst[0] = clampByte(sp[0] * opacity * coverage + dst[0] * inv);
            dst[1] = clampByte(sp[1] * opacity * coverage + dst[1] * inv);
            dst[2] = clampByte(sp[2] * opacity * coverage + dst[2] * inv);
            dst[3] = clampByte(sp[3] * opacity * coverage + dst[3] * inv);
        }
    }
}

void boxBlur(Framebuffer &fb, int radius) {
    if (radius <= 0) {
        return;
    }
    Framebuffer tmp = fb;
    const int w = fb.width;
    const int h = fb.height;
    for (int y = 0; y < h; ++y) {
        for (int x = 0; x < w; ++x) {
            int sum[4] = {0, 0, 0, 0};
            int count = 0;
            for (int oy = -radius; oy <= radius; ++oy) {
                const int yy = std::clamp(y + oy, 0, h - 1);
                for (int ox = -radius; ox <= radius; ++ox) {
                    const int xx = std::clamp(x + ox, 0, w - 1);
                    const uint8_t *p = &tmp.bgra[(static_cast<size_t>(yy) * w + xx) * 4];
                    sum[0] += p[0];
                    sum[1] += p[1];
                    sum[2] += p[2];
                    sum[3] += p[3];
                    ++count;
                }
            }
            uint8_t *d = &fb.bgra[(static_cast<size_t>(y) * w + x) * 4];
            d[0] = static_cast<uint8_t>(sum[0] / count);
            d[1] = static_cast<uint8_t>(sum[1] / count);
            d[2] = static_cast<uint8_t>(sum[2] / count);
            d[3] = static_cast<uint8_t>(sum[3] / count);
        }
    }
}

void applyBackdrop(Framebuffer &fb, double x, double y, double w, double h, double radius, double opacity) {
    Framebuffer captured = fb;
    boxBlur(captured, 8);
    const int minX = std::max(0, static_cast<int>(std::floor(x)));
    const int minY = std::max(0, static_cast<int>(std::floor(y)));
    const int maxX = std::min(fb.width, static_cast<int>(std::ceil(x + w)));
    const int maxY = std::min(fb.height, static_cast<int>(std::ceil(y + h)));
    for (int py = minY; py < maxY; ++py) {
        for (int px = minX; px < maxX; ++px) {
            const double coverage = roundedCoverage(px + 0.5, py + 0.5, x, y, w, h, radius) * opacity;
            if (coverage <= 0) {
                continue;
            }
            const uint8_t *src = &captured.bgra[(static_cast<size_t>(py) * fb.width + px) * 4];
            uint8_t *dst = &fb.bgra[(static_cast<size_t>(py) * fb.width + px) * 4];
            const double inv = 1.0 - coverage;
            dst[0] = clampByte(src[0] * coverage + dst[0] * inv);
            dst[1] = clampByte(src[1] * coverage + dst[1] * inv);
            dst[2] = clampByte(src[2] * coverage + dst[2] * inv);
            dst[3] = 255;
            // Glass tint
            blendPixel(dst, 0.86, 0.92, 0.98, 0.18 * coverage);
            // Specular rim
            const double edge = 1.0 - roundedCoverage(px + 0.5, py + 0.5, x + 1.2, y + 1.2, w - 2.4, h - 2.4, std::max(0.0, radius - 1.2));
            if (edge > 0) {
                blendPixel(dst, 1, 1, 1, 0.22 * edge * coverage);
            }
        }
    }
}

void drawGradient(Framebuffer &fb, const ipr::GradientLayer &layer, double x, double y, double w, double h, double opacity) {
    const auto &colors = layer.colors();
    if (colors.size() < 2) {
        return;
    }
    const int minX = std::max(0, static_cast<int>(std::floor(x)));
    const int minY = std::max(0, static_cast<int>(std::floor(y)));
    const int maxX = std::min(fb.width, static_cast<int>(std::ceil(x + w)));
    const int maxY = std::min(fb.height, static_cast<int>(std::ceil(y + h)));
    const auto start = layer.startPoint();
    const auto end = layer.endPoint();
    const double dx = end.x - start.x;
    const double dy = end.y - start.y;
    const double denom = dx * dx + dy * dy;
    for (int py = minY; py < maxY; ++py) {
        for (int px = minX; px < maxX; ++px) {
            const double u = w > 0 ? ((px + 0.5) - x) / w : 0;
            const double v = h > 0 ? ((py + 0.5) - y) / h : 0;
            double t = 0;
            if (denom > 0) {
                t = ((u - start.x) * dx + (v - start.y) * dy) / denom;
            }
            t = std::clamp(t, 0.0, 1.0);
            const double scaled = t * (colors.size() - 1);
            const size_t i = std::min(colors.size() - 2, static_cast<size_t>(scaled));
            const double f = scaled - i;
            const auto &c0 = colors[i];
            const auto &c1 = colors[i + 1];
            blendPixel(
                &fb.bgra[(static_cast<size_t>(py) * fb.width + px) * 4],
                c0.blue + (c1.blue - c0.blue) * f,
                c0.green + (c1.green - c0.green) * f,
                c0.red + (c1.red - c0.red) * f,
                (c0.alpha + (c1.alpha - c0.alpha) * f) * opacity
            );
        }
    }
}

struct World {
    double x = 0;
    double y = 0;
};

void compositeLayer(Framebuffer &fb, const ipr::Layer &layer, World parent, double opacity, double scale, bool isRoot);

void compositeLayer(Framebuffer &fb, const ipr::Layer &layer, World parent, double opacity, double scale, bool isRoot) {
    if ((!isRoot && !layer.compositesInParent()) || layer.opacity() <= 0) {
        return;
    }
    const double layerOpacity = opacity * layer.opacity();
    const auto bounds = layer.bounds();
    const auto position = layer.position();
    const auto anchor = layer.anchorPoint();
    const double w = bounds.size.width * scale;
    const double h = bounds.size.height * scale;
    // UiUi's scene root uses a top-left origin. Child layers use the Core Animation
    // convention: position is the anchor point in the superlayer.
    const double originX = isRoot ? 0.0 : (position.x - bounds.size.width * anchor.x);
    const double originY = isRoot ? 0.0 : (position.y - bounds.size.height * anchor.y);
    const double x = parent.x + (originX - bounds.origin.x) * scale;
    const double y = parent.y + (originY - bounds.origin.y) * scale;
    const double radius = layer.cornerRadius() * scale;

    if (layer.capturesBackdrop()) {
        applyBackdrop(fb, x, y, w, h, radius, layerOpacity);
    }

    const auto bg = layer.backgroundColor();
    if (bg.alpha > 0) {
        fillRounded(fb, x, y, w, h, radius, bg, layerOpacity);
    }

    if (const auto *gradient = dynamic_cast<const ipr::GradientLayer *>(&layer)) {
        drawGradient(fb, *gradient, x, y, w, h, layerOpacity);
    }

    if (const auto &content = layer.content()) {
        if (const auto image = std::dynamic_pointer_cast<ipr::ImageContent>(content)) {
            const auto pixelSize = image->source() ? image->source()->pixelSize() : ipr::Size{};
            const int srcW = std::max(1, static_cast<int>(std::lround(pixelSize.width)));
            const int srcH = std::max(1, static_cast<int>(std::lround(pixelSize.height)));
            std::vector<uint8_t> pixels;
            if (image->copyPixels(static_cast<size_t>(srcW), static_cast<size_t>(srcH), pixels)) {
                blitImage(fb, x, y, w, h, pixels, srcW, srcH, layerOpacity, layer.clipToBounds() ? radius : 0);
            }
        }
    }

    for (const auto &filter : layer.filters()) {
        if (std::dynamic_pointer_cast<ipr::BlurFilter>(filter)) {
            applyBackdrop(fb, x, y, w, h, radius, layerOpacity * 0.85);
        }
    }

    World child{parent.x + originX * scale, parent.y + originY * scale};
    // Sublayer coordinates are in the layer's bounds space, whose origin is bounds.origin.
    child.x -= bounds.origin.x * scale;
    child.y -= bounds.origin.y * scale;

    layer.forEachRenderedSublayer([&](const std::shared_ptr<ipr::Layer> &sublayer) {
        if (sublayer) {
            compositeLayer(fb, *sublayer, child, layerOpacity, scale, false);
        }
    });
}

} // namespace

Framebuffer SoftwareCompositor::render(const std::shared_ptr<ipr::Layer> &root, int width, int height, double scale) {
    Framebuffer fb;
    fb.width = width;
    fb.height = height;
    fb.bgra.assign(static_cast<size_t>(width) * height * 4, 0);
    if (!root) {
        return fb;
    }
    compositeLayer(fb, *root, World{0, 0}, 1.0, scale, true);
    return fb;
}

bool SoftwareCompositor::writePNG(const Framebuffer &framebuffer, const std::string &path) {
    FILE *file = std::fopen(path.c_str(), "wb");
    if (!file) {
        return false;
    }
    png_structp png = png_create_write_struct(PNG_LIBPNG_VER_STRING, nullptr, nullptr, nullptr);
    png_infop info = png_create_info_struct(png);
    if (!png || !info) {
        std::fclose(file);
        return false;
    }
    if (setjmp(png_jmpbuf(png))) {
        png_destroy_write_struct(&png, &info);
        std::fclose(file);
        return false;
    }
    png_init_io(png, file);
    png_set_IHDR(
        png,
        info,
        framebuffer.width,
        framebuffer.height,
        8,
        PNG_COLOR_TYPE_RGBA,
        PNG_INTERLACE_NONE,
        PNG_COMPRESSION_TYPE_DEFAULT,
        PNG_FILTER_TYPE_DEFAULT
    );
    png_write_info(png, info);
    std::vector<uint8_t> row(static_cast<size_t>(framebuffer.width) * 4);
    for (int y = 0; y < framebuffer.height; ++y) {
        const uint8_t *src = &framebuffer.bgra[static_cast<size_t>(y) * framebuffer.width * 4];
        for (int x = 0; x < framebuffer.width; ++x) {
            row[x * 4 + 0] = src[x * 4 + 2];
            row[x * 4 + 1] = src[x * 4 + 1];
            row[x * 4 + 2] = src[x * 4 + 0];
            row[x * 4 + 3] = src[x * 4 + 3];
        }
        png_write_row(png, row.data());
    }
    png_write_end(png, nullptr);
    png_destroy_write_struct(&png, &info);
    std::fclose(file);
    return true;
}

} // namespace openmacos
