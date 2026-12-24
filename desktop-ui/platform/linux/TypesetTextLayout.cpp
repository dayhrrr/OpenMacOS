#include "Typeset/TextLayout.h"
#include "Typeset/Source/Validation.h"

#include <ft2build.h>
#include FT_FREETYPE_H

#include <algorithm>
#include <cmath>
#include <cstdint>
#include <thread>
#include <vector>

namespace typeset {
namespace {

uint32_t nextCodepoint(const std::string &text, size_t &index) {
    const auto lead = static_cast<unsigned char>(text[index]);
    if (lead < 0x80) {
        ++index;
        return lead;
    }
    if ((lead >> 5) == 0x6 && index + 1 < text.size()) {
        const uint32_t cp = ((lead & 0x1F) << 6) | (static_cast<unsigned char>(text[index + 1]) & 0x3F);
        index += 2;
        return cp;
    }
    if ((lead >> 4) == 0xE && index + 2 < text.size()) {
        const uint32_t cp = ((lead & 0x0F) << 12) |
                            ((static_cast<unsigned char>(text[index + 1]) & 0x3F) << 6) |
                            (static_cast<unsigned char>(text[index + 2]) & 0x3F);
        index += 3;
        return cp;
    }
    if ((lead >> 3) == 0x1E && index + 3 < text.size()) {
        const uint32_t cp = ((lead & 0x07) << 18) |
                            ((static_cast<unsigned char>(text[index + 1]) & 0x3F) << 12) |
                            ((static_cast<unsigned char>(text[index + 2]) & 0x3F) << 6) |
                            (static_cast<unsigned char>(text[index + 3]) & 0x3F);
        index += 4;
        return cp;
    }
    ++index;
    return 0xFFFD;
}

size_t utf16LengthOf(uint32_t cp) {
    return cp > 0xFFFF ? 2 : 1;
}

FT_Face faceOf(const Font &font) {
    return static_cast<FT_Face>(const_cast<void *>(font.platformFont()));
}

double glyphAdvance(FT_Face face, uint32_t cp, double kern) {
    if (!face) {
        return 8;
    }
    if (FT_Load_Char(face, cp, FT_LOAD_DEFAULT) != 0) {
        return face->size->metrics.x_ppem * 0.5 + kern;
    }
    return face->glyph->advance.x / 64.0 + kern;
}

} // namespace

struct TextLayout::Storage {
    std::vector<LineMetrics> lines;
    Size size;
    bool overflowing = false;
    bool truncated = false;
    size_t utf16Length = 0;
    std::thread::id thread;
    std::vector<AttributedRun> runs;
    LayoutConstraints constraints;
};

TextLayout::TextLayout(std::shared_ptr<const Storage> storage) : storage_(std::move(storage)) {}
TextLayout::~TextLayout() = default;

bool TextLayout::isSupported() { return true; }

std::shared_ptr<const TextLayout> TextLayout::create(const AttributedString &string, const LayoutConstraints &constraints) {
    if (!detail::isValidConstraints(constraints.size) &&
        !(constraints.size.width > 0 && constraints.size.height > 0)) {
        if (!detail::isFinite(constraints.size.width) || !detail::isFinite(constraints.size.height) ||
            constraints.size.width <= 0 || constraints.size.height <= 0) {
            return nullptr;
        }
    }

    auto storage = std::make_shared<Storage>();
    storage->thread = std::this_thread::get_id();
    storage->runs = string.runs();
    storage->constraints = constraints;

    const double maxWidth = constraints.size.width;
    double cursorX = 0;
    double cursorY = 0;
    double lineWidth = 0;
    double lineAscent = 0;
    double lineDescent = 0;
    size_t lineStart = 0;
    size_t utf16 = 0;
    size_t lineUtf16Start = 0;
    size_t visibleLines = 0;

    auto flushLine = [&](bool last) {
        LineMetrics line;
        line.location = lineUtf16Start;
        line.length = utf16 - lineUtf16Start;
        line.baseline = {0, cursorY + lineAscent};
        line.width = lineWidth;
        line.ascent = lineAscent;
        line.descent = lineDescent;
        storage->lines.push_back(line);
        storage->size.width = std::max(storage->size.width, lineWidth);
        cursorY += lineAscent + lineDescent;
        cursorX = 0;
        lineWidth = 0;
        lineAscent = 0;
        lineDescent = 0;
        lineUtf16Start = utf16;
        ++visibleLines;
        (void)last;
        (void)lineStart;
    };

    for (const auto &run : string.runs()) {
        FT_Face face = faceOf(run.attributes.font);
        if (face) {
            FT_Set_Char_Size(face, 0, static_cast<FT_F26Dot6>(run.attributes.font.pointSize() * 64.0), 72, 72);
        }
        lineAscent = std::max(lineAscent, run.attributes.font.ascender());
        lineDescent = std::max(lineDescent, -run.attributes.font.descender());
        size_t index = 0;
        while (index < run.text.size()) {
            const uint32_t cp = nextCodepoint(run.text, index);
            storage->utf16Length += utf16LengthOf(cp);
            if (cp == '\n') {
                utf16 += 1;
                flushLine(false);
                lineAscent = run.attributes.font.ascender();
                lineDescent = -run.attributes.font.descender();
                continue;
            }
            const double advance = glyphAdvance(face, cp, run.attributes.kern);
            if (cursorX > 0 && cursorX + advance > maxWidth &&
                run.attributes.paragraphStyle.lineBreakMode != LineBreakMode::Clipping) {
                utf16 += utf16LengthOf(cp);
                flushLine(false);
                lineAscent = run.attributes.font.ascender();
                lineDescent = -run.attributes.font.descender();
            } else {
                utf16 += utf16LengthOf(cp);
            }
            cursorX += advance;
            lineWidth = cursorX;
            if (constraints.maximumNumberOfLines > 0 && visibleLines + 1 >= constraints.maximumNumberOfLines &&
                cursorY + lineAscent + lineDescent > constraints.size.height) {
                storage->overflowing = true;
            }
        }
    }
    if (lineWidth > 0 || storage->lines.empty()) {
        flushLine(true);
    }
    if (constraints.maximumNumberOfLines > 0 && storage->lines.size() > constraints.maximumNumberOfLines) {
        storage->lines.resize(constraints.maximumNumberOfLines);
        storage->truncated = true;
        storage->overflowing = true;
        storage->lines.back().truncated = true;
    }
    storage->size.height = 0;
    for (const auto &line : storage->lines) {
        storage->size.height = std::max(storage->size.height, line.baseline.y + line.descent);
    }
    if (storage->size.height > constraints.size.height) {
        storage->overflowing = true;
    }
    return std::shared_ptr<const TextLayout>(new TextLayout(storage));
}

Size TextLayout::size() const { return storage_->size; }
const std::vector<LineMetrics> &TextLayout::lines() const { return storage_->lines; }
bool TextLayout::isOverflowing() const { return storage_->overflowing; }
bool TextLayout::isTruncated() const { return storage_->truncated; }
size_t TextLayout::utf16Length() const { return storage_->utf16Length; }

std::optional<HitTestResult> TextLayout::hitTest(Point point) const {
    if (storage_->lines.empty()) {
        return std::nullopt;
    }
    HitTestResult result;
    result.lineIndex = 0;
    for (size_t i = 0; i < storage_->lines.size(); ++i) {
        const auto &line = storage_->lines[i];
        if (point.y <= line.baseline.y + line.descent) {
            result.lineIndex = i;
            result.utf16Offset = line.location;
            result.isInside = point.x >= 0 && point.x <= line.width;
            return result;
        }
    }
    result.lineIndex = storage_->lines.size() - 1;
    result.utf16Offset = storage_->utf16Length;
    return result;
}

std::optional<CaretOffsets> TextLayout::caretOffsets(size_t, size_t) const {
    return CaretOffsets{0, 0};
}

bool TextLayout::isCreatingThread() const {
    return storage_->thread == std::this_thread::get_id();
}

std::optional<PixelSize> TextLayout::canvasPixelSize(Size canvasSize, double scale) {
    return detail::canvasPixelSize(canvasSize, scale);
}

std::shared_ptr<const Bitmap> TextLayout::rasterize(Size canvasSize, double scale, Point offset) const {
    const auto pixels = canvasPixelSize(canvasSize, scale);
    if (!pixels) {
        return nullptr;
    }
    return rasterize(canvasSize, scale, offset, PixelRect{0, 0, pixels->width, pixels->height});
}

std::shared_ptr<const Bitmap> TextLayout::rasterize(Size canvasSize, double scale, Point offset, PixelRect region) const {
    if (region.width == 0 || region.height == 0) {
        return nullptr;
    }
    std::vector<uint8_t> pixels(region.width * region.height * 4, 0);
    size_t utf16 = 0;
    size_t lineIndex = 0;
    for (const auto &run : storage_->runs) {
        FT_Face face = faceOf(run.attributes.font);
        if (face) {
            FT_Set_Char_Size(
                face, 0, static_cast<FT_F26Dot6>(run.attributes.font.pointSize() * scale * 64.0), 72, 72
            );
        }
        size_t index = 0;
        double penX = offset.x;
        while (index < run.text.size() && lineIndex < storage_->lines.size()) {
            const uint32_t cp = nextCodepoint(run.text, index);
            if (cp == '\n') {
                ++lineIndex;
                ++utf16;
                penX = offset.x;
                continue;
            }
            const auto &line = storage_->lines[lineIndex];
            if (utf16 >= line.location + line.length && lineIndex + 1 < storage_->lines.size()) {
                ++lineIndex;
                penX = offset.x;
            }
            const auto &drawLine = storage_->lines[std::min(lineIndex, storage_->lines.size() - 1)];
            if (face && FT_Load_Char(face, cp, FT_LOAD_RENDER) == 0) {
                const FT_GlyphSlot glyph = face->glyph;
                const int destX = static_cast<int>(std::lround((penX + glyph->bitmap_left) * scale)) -
                                  static_cast<int>(region.x);
                const int destY = static_cast<int>(std::lround((drawLine.baseline.y + offset.y) * scale)) -
                                  glyph->bitmap_top - static_cast<int>(region.y);
                const auto &color = run.attributes.foregroundColor;
                for (unsigned row = 0; row < glyph->bitmap.rows; ++row) {
                    const int y = destY + static_cast<int>(row);
                    if (y < 0 || y >= static_cast<int>(region.height)) {
                        continue;
                    }
                    for (unsigned col = 0; col < glyph->bitmap.width; ++col) {
                        const int x = destX + static_cast<int>(col);
                        if (x < 0 || x >= static_cast<int>(region.width)) {
                            continue;
                        }
                        const uint8_t coverage = glyph->bitmap.buffer[row * glyph->bitmap.pitch + col];
                        if (coverage == 0) {
                            continue;
                        }
                        const double a = (coverage / 255.0) * color.alpha;
                        uint8_t *px = &pixels[(static_cast<size_t>(y) * region.width + static_cast<size_t>(x)) * 4];
                        const double inv = 1.0 - a;
                        px[0] = static_cast<uint8_t>(std::lround(color.blue * a * 255.0 + px[0] * inv));
                        px[1] = static_cast<uint8_t>(std::lround(color.green * a * 255.0 + px[1] * inv));
                        px[2] = static_cast<uint8_t>(std::lround(color.red * a * 255.0 + px[2] * inv));
                        px[3] = static_cast<uint8_t>(std::lround(a * 255.0 + px[3] * inv));
                    }
                }
                penX += glyph->advance.x / 64.0 / scale + run.attributes.kern;
            } else {
                penX += glyphAdvance(face, cp, run.attributes.kern);
            }
            utf16 += utf16LengthOf(cp);
        }
    }
    (void)canvasSize;
    return std::make_shared<Bitmap>(region.width, region.height, scale, std::move(pixels));
}
} // namespace typeset
