#include "host/SoftwareCompositor.h"

#include "Scene/GradientLayer.h"
#include "Scene/ImageContent.h"
#include "Scene/PortalLayer.h"

#include <png.h>

#include <algorithm>
#include <cmath>
#include <cstdio>
#include <cstring>
#include <unordered_set>
#include <vector>

namespace openmacos {
namespace {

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

void sampleBilinear(const std::vector<uint8_t> &src, int srcW, int srcH, double u, double v, double out[4]) {
    const double x = std::clamp(u * (srcW - 1), 0.0, static_cast<double>(srcW - 1));
    const double y = std::clamp(v * (srcH - 1), 0.0, static_cast<double>(srcH - 1));
    const int x0 = static_cast<int>(std::floor(x));
    const int y0 = static_cast<int>(std::floor(y));
    const int x1 = std::min(srcW - 1, x0 + 1);
    const int y1 = std::min(srcH - 1, y0 + 1);
    const double tx = x - x0;
    const double ty = y - y0;
    const uint8_t *p00 = &src[(static_cast<size_t>(y0) * srcW + x0) * 4];
    const uint8_t *p10 = &src[(static_cast<size_t>(y0) * srcW + x1) * 4];
    const uint8_t *p01 = &src[(static_cast<size_t>(y1) * srcW + x0) * 4];
    const uint8_t *p11 = &src[(static_cast<size_t>(y1) * srcW + x1) * 4];
    for (int c = 0; c < 4; ++c) {
        const double a = p00[c] + (p10[c] - p00[c]) * tx;
        const double b = p01[c] + (p11[c] - p01[c]) * tx;
        out[c] = a + (b - a) * ty;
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
        const double v = h > 1 ? ((py + 0.5) - y) / h : 0;
        for (int px = minX; px < maxX; ++px) {
            const double coverage = radius > 0.5 ? roundedCoverage(px + 0.5, py + 0.5, x, y, w, h, radius) : 1.0;
            if (coverage <= 0) {
                continue;
            }
            const double u = w > 1 ? ((px + 0.5) - x) / w : 0;
            double sample[4];
            sampleBilinear(src, srcW, srcH, u, v, sample);
            const double a = (sample[3] / 255.0) * opacity * coverage;
            if (a <= 0) {
                continue;
            }
            uint8_t *dst = &fb.bgra[(static_cast<size_t>(py) * fb.width + px) * 4];
            const double inv = 1.0 - a;
            dst[0] = clampByte(sample[0] * opacity * coverage + dst[0] * inv);
            dst[1] = clampByte(sample[1] * opacity * coverage + dst[1] * inv);
            dst[2] = clampByte(sample[2] * opacity * coverage + dst[2] * inv);
            dst[3] = clampByte(sample[3] * opacity * coverage + dst[3] * inv);
        }
    }
}

void blurRegion(Framebuffer &fb, int x, int y, int w, int h, int radius) {
    if (radius <= 0 || w <= 0 || h <= 0) {
        return;
    }
    const int x0 = std::max(0, x);
    const int y0 = std::max(0, y);
    const int x1 = std::min(fb.width, x + w);
    const int y1 = std::min(fb.height, y + h);
    if (x1 <= x0 || y1 <= y0) {
        return;
    }
    auto sample = [&](const std::vector<uint8_t> &src, int px, int py) -> const uint8_t * {
        px = std::clamp(px, 0, fb.width - 1);
        py = std::clamp(py, 0, fb.height - 1);
        return &src[(static_cast<size_t>(py) * fb.width + px) * 4];
    };
    for (int pass = 0; pass < 2; ++pass) {
        std::vector<uint8_t> tmp = fb.bgra;
        for (int py = y0; py < y1; ++py) {
            int sum[4] = {0, 0, 0, 0};
            int count = 0;
            for (int ox = -radius; ox <= radius; ++ox) {
                const uint8_t *p = sample(tmp, x0 + ox, py);
                sum[0] += p[0];
                sum[1] += p[1];
                sum[2] += p[2];
                sum[3] += p[3];
                ++count;
            }
            for (int px = x0; px < x1; ++px) {
                uint8_t *d = &fb.bgra[(static_cast<size_t>(py) * fb.width + px) * 4];
                d[0] = static_cast<uint8_t>(sum[0] / count);
                d[1] = static_cast<uint8_t>(sum[1] / count);
                d[2] = static_cast<uint8_t>(sum[2] / count);
                d[3] = static_cast<uint8_t>(sum[3] / count);
                const uint8_t *leave = sample(tmp, px - radius, py);
                const uint8_t *enter = sample(tmp, px + radius + 1, py);
                sum[0] += enter[0] - leave[0];
                sum[1] += enter[1] - leave[1];
                sum[2] += enter[2] - leave[2];
                sum[3] += enter[3] - leave[3];
            }
        }
        tmp = fb.bgra;
        for (int px = x0; px < x1; ++px) {
            int sum[4] = {0, 0, 0, 0};
            int count = 0;
            for (int oy = -radius; oy <= radius; ++oy) {
                const uint8_t *p = sample(tmp, px, y0 + oy);
                sum[0] += p[0];
                sum[1] += p[1];
                sum[2] += p[2];
                sum[3] += p[3];
                ++count;
            }
            for (int py = y0; py < y1; ++py) {
                uint8_t *d = &fb.bgra[(static_cast<size_t>(py) * fb.width + px) * 4];
                d[0] = static_cast<uint8_t>(sum[0] / count);
                d[1] = static_cast<uint8_t>(sum[1] / count);
                d[2] = static_cast<uint8_t>(sum[2] / count);
                d[3] = static_cast<uint8_t>(sum[3] / count);
                const uint8_t *leave = sample(tmp, px, py - radius);
                const uint8_t *enter = sample(tmp, px, py + radius + 1);
                sum[0] += enter[0] - leave[0];
                sum[1] += enter[1] - leave[1];
                sum[2] += enter[2] - leave[2];
                sum[3] += enter[3] - leave[3];
            }
        }
    }
}

void drawShadow(Framebuffer &fb, double x, double y, double w, double h, double radius, double opacity) {
    for (int i = 7; i >= 1; --i) {
        fillRounded(
            fb,
            x - i * 0.7,
            y + 3 + i * 1.15,
            w + i * 1.4,
            h + i * 1.1,
            radius + i * 0.6,
            ipr::Color{0, 0, 0, 0.055f},
            opacity
        );
    }
}

void applyGlass(Framebuffer &fb, double x, double y, double w, double h, double radius, double opacity) {
    blurRegion(
        fb,
        static_cast<int>(std::floor(x)),
        static_cast<int>(std::floor(y)),
        static_cast<int>(std::ceil(w)),
        static_cast<int>(std::ceil(h)),
        14
    );
    const std::vector<uint8_t> sample = fb.bgra;
    const int minX = std::max(0, static_cast<int>(std::floor(x)));
    const int minY = std::max(0, static_cast<int>(std::floor(y)));
    const int maxX = std::min(fb.width, static_cast<int>(std::ceil(x + w)));
    const int maxY = std::min(fb.height, static_cast<int>(std::ceil(y + h)));
    const double cx = x + w * 0.5;
    const double cy = y + h * 0.5;
    for (int py = minY; py < maxY; ++py) {
        for (int px = minX; px < maxX; ++px) {
            const double coverage = roundedCoverage(px + 0.5, py + 0.5, x, y, w, h, radius) * opacity;
            if (coverage <= 0) {
                continue;
            }
            const double inner = roundedCoverage(
                px + 0.5, py + 0.5, x + 2.2, y + 2.2, w - 4.4, h - 4.4, std::max(0.0, radius - 2.2)
            );
            const double edge = std::clamp(1.0 - inner, 0.0, 1.0);
            const double nx = ((px + 0.5) - cx) / std::max(1.0, w * 0.5);
            const double ny = ((py + 0.5) - cy) / std::max(1.0, h * 0.5);
            const double refract = 5.5 * edge;
            const int sx = std::clamp(static_cast<int>(std::lround(px + nx * refract)), 0, fb.width - 1);
            const int sy = std::clamp(static_cast<int>(std::lround(py + ny * refract)), 0, fb.height - 1);
            const uint8_t *src = &sample[(static_cast<size_t>(sy) * fb.width + sx) * 4];
            uint8_t *dst = &fb.bgra[(static_cast<size_t>(py) * fb.width + px) * 4];
            const double gray = 0.114 * src[0] + 0.587 * src[1] + 0.299 * src[2];
            dst[0] = clampByte(gray + (src[0] - gray) * 1.16);
            dst[1] = clampByte(gray + (src[1] - gray) * 1.16);
            dst[2] = clampByte(gray + (src[2] - gray) * 1.16);
            dst[3] = src[3];
            blendPixel(dst, 0.97, 0.98, 1.0, 0.20 * coverage);
            const double top = std::clamp(1.0 - ((py + 0.5) - y) / std::max(14.0, h * 0.22), 0.0, 1.0);
            if (top > 0) {
                blendPixel(dst, 1, 1, 1, 0.16 * top * coverage);
            }
            const double rim = std::clamp(coverage - inner * opacity, 0.0, 1.0);
            if (rim > 0) {
                blendPixel(dst, 1, 1, 1, 0.28 * rim);
            }
            const double bottom = std::clamp((((py + 0.5) - y) / std::max(1.0, h) - 0.72) / 0.28, 0.0, 1.0);
            if (bottom > 0) {
                blendPixel(dst, 0.55, 0.62, 0.70, 0.06 * bottom * coverage);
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

struct Clip {
    bool enabled = false;
    double x = 0;
    double y = 0;
    double w = 0;
    double h = 0;
    double radius = 0;
};

struct DrawContext {
    double dx = 0;
    double dy = 0;
    bool replaying = false;
    const std::unordered_set<const ipr::Layer *> *hiddenSources = nullptr;
};

void compositeLayer(
    Framebuffer &fb,
    const ipr::Layer &layer,
    World parent,
    double opacity,
    double scale,
    bool isRoot,
    Clip clip,
    DrawContext context
);

void layerWorldOrigin(const ipr::Layer &layer, double scale, double &outX, double &outY) {
    std::vector<const ipr::Layer *> chain;
    for (const ipr::Layer *current = &layer; current; current = current->superlayer()) {
        chain.push_back(current);
    }
    outX = 0;
    outY = 0;
    for (int index = static_cast<int>(chain.size()) - 2; index >= 0; --index) {
        const ipr::Layer &current = *chain[static_cast<size_t>(index)];
        const auto bounds = current.bounds();
        const auto position = current.position();
        const auto anchor = current.anchorPoint();
        outX += (position.x - bounds.size.width * anchor.x - bounds.origin.x) * scale;
        outY += (position.y - bounds.size.height * anchor.y - bounds.origin.y) * scale;
    }
}

void collectHiddenPortalSources(const ipr::Layer &layer, std::unordered_set<const ipr::Layer *> &hidden) {
    if (const auto *portal = dynamic_cast<const ipr::PortalLayer *>(&layer)) {
        if (portal->hidesSourceLayer()) {
            if (const auto source = portal->sourceLayer()) {
                hidden.insert(source.get());
            }
        }
    }
    layer.forEachRenderedSublayer([&](const std::shared_ptr<ipr::Layer> &sublayer) {
        if (sublayer) {
            collectHiddenPortalSources(*sublayer, hidden);
        }
    });
}

bool looksLikeGlass(const ipr::Layer &layer) {
    const auto bg = layer.backgroundColor();
    const auto size = layer.bounds().size;
    const bool panel = layer.cornerRadius() >= 10 && size.width > 48 && size.height > 28;
    const bool menuBar = size.width > 400 && size.height <= 36 && size.height >= 20;
    return (panel || menuBar) && bg.alpha > 0.08 && bg.alpha < 0.72;
}

void compositeLayer(
    Framebuffer &fb,
    const ipr::Layer &layer,
    World parent,
    double opacity,
    double scale,
    bool isRoot,
    Clip clip,
    DrawContext context
) {
    if ((!isRoot && !layer.compositesInParent()) || layer.opacity() <= 0) {
        return;
    }
    if (!context.replaying && context.hiddenSources && context.hiddenSources->count(&layer) > 0) {
        return;
    }
    const double layerOpacity = opacity * layer.opacity();
    const auto bounds = layer.bounds();
    const auto position = layer.position();
    const auto anchor = layer.anchorPoint();
    const double w = bounds.size.width * scale;
    const double h = bounds.size.height * scale;
    const double originX = isRoot ? 0.0 : (position.x - bounds.size.width * anchor.x);
    const double originY = isRoot ? 0.0 : (position.y - bounds.size.height * anchor.y);
    const double x = parent.x + (originX - bounds.origin.x) * scale + context.dx;
    const double y = parent.y + (originY - bounds.origin.y) * scale + context.dy;
    const double radius = layer.cornerRadius() * scale;

    if (const auto *portal = dynamic_cast<const ipr::PortalLayer *>(&layer)) {
        const auto source = portal->sourceLayer();
        if (!source || source->opacity() <= 0 || w <= 0 || h <= 0) {
            return;
        }
        double sourceX = 0;
        double sourceY = 0;
        layerWorldOrigin(*source, scale, sourceX, sourceY);
        double desiredX = sourceX;
        double desiredY = sourceY;
        if (!portal->matchesPosition()) {
            const double centerX = x + bounds.size.width * anchor.x * scale;
            const double centerY = y + bounds.size.height * anchor.y * scale;
            desiredX = centerX - source->bounds().size.width * 0.5 * scale - source->bounds().origin.x * scale;
            desiredY = centerY - source->bounds().size.height * 0.5 * scale - source->bounds().origin.y * scale;
        }
        DrawContext replay = context;
        replay.dx = context.dx + (desiredX - sourceX);
        replay.dy = context.dy + (desiredY - sourceY);
        replay.replaying = true;
        double sourceParentX = 0;
        double sourceParentY = 0;
        if (source->superlayer()) {
            layerWorldOrigin(*source->superlayer(), scale, sourceParentX, sourceParentY);
        }
        compositeLayer(
            fb,
            *source,
            World{sourceParentX, sourceParentY},
            layerOpacity,
            scale,
            source->superlayer() == nullptr,
            clip,
            replay
        );
        return;
    }

    if (clip.enabled) {
        const double cx = x + w * 0.5;
        const double cy = y + h * 0.5;
        if (roundedCoverage(cx, cy, clip.x, clip.y, clip.w, clip.h, clip.radius) <= 0 &&
            (x + w < clip.x || y + h < clip.y || x > clip.x + clip.w || y > clip.y + clip.h)) {
            return;
        }
    }

    if (layer.shadowOpacity() > 0.01f && w > 8 && h > 8) {
        drawShadow(fb, x, y, w, h, radius, layerOpacity * layer.shadowOpacity());
    }

    const bool glass = looksLikeGlass(layer) || layer.capturesBackdrop();
    if (glass && w > 4 && h > 4) {
        applyGlass(fb, x, y, w, h, radius, layerOpacity);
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

    World child{parent.x + originX * scale, parent.y + originY * scale};
    child.x -= bounds.origin.x * scale;
    child.y -= bounds.origin.y * scale;

    Clip childClip = clip;
    if (layer.clipToBounds() && w > 40 && h > 40) {
        childClip = Clip{true, x, y, w, h, radius};
    }

    layer.forEachRenderedSublayer([&](const std::shared_ptr<ipr::Layer> &sublayer) {
        if (sublayer) {
            compositeLayer(fb, *sublayer, child, layerOpacity, scale, false, childClip, context);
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
    std::unordered_set<const ipr::Layer *> hiddenSources;
    collectHiddenPortalSources(*root, hiddenSources);
    DrawContext context;
    context.hiddenSources = &hiddenSources;
    compositeLayer(fb, *root, World{0, 0}, 1.0, scale, true, Clip{}, context);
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
