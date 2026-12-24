#include "Typeset/Font.h"
#include "Typeset/Source/Validation.h"

#include <ft2build.h>
#include FT_FREETYPE_H

#include <cmath>
#include <filesystem>
#include <mutex>
#include <stdexcept>
#include <string>
#include <vector>

namespace typeset {
namespace {

double validPointSize(double pointSize) {
    if (!std::isfinite(pointSize) || pointSize <= 0 || pointSize > 16384) {
        throw std::invalid_argument("A font size must be finite, positive and at most 16384 points");
    }
    return pointSize;
}

const char *firstExisting(const std::vector<const char *> &paths) {
    for (const char *path : paths) {
        if (std::filesystem::exists(path)) {
            return path;
        }
    }
    return nullptr;
}

std::string facePath(FontWeight weight, bool italic) {
    const bool bold = weight == FontWeight::Semibold || weight == FontWeight::Bold ||
                      weight == FontWeight::Heavy || weight == FontWeight::Black;
    if (italic && bold) {
        if (const char *path = firstExisting({
                "/usr/share/fonts/truetype/macos/Inter-BoldItalic.ttf",
                "/usr/share/fonts/truetype/dejavu/DejaVuSans-BoldOblique.ttf",
                "/usr/share/fonts/truetype/liberation/LiberationSans-BoldItalic.ttf",
            })) {
            return path;
        }
    }
    if (italic) {
        if (const char *path = firstExisting({
                "/usr/share/fonts/truetype/macos/Inter-Italic.ttf",
                "/usr/share/fonts/truetype/dejavu/DejaVuSans-Oblique.ttf",
                "/usr/share/fonts/truetype/liberation/LiberationSans-Italic.ttf",
            })) {
            return path;
        }
    }
    if (bold) {
        if (const char *path = firstExisting({
                "/usr/share/fonts/truetype/macos/Inter-Bold.ttf",
                "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf",
                "/usr/share/fonts/truetype/liberation/LiberationSans-Bold.ttf",
            })) {
            return path;
        }
    }
    if (weight == FontWeight::Medium) {
        if (const char *path = firstExisting({
                "/usr/share/fonts/truetype/macos/Inter-Medium.ttf",
                "/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf",
            })) {
            return path;
        }
    }
    if (const char *path = firstExisting({
            "/usr/share/fonts/truetype/macos/Inter-Regular.ttf",
            "/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf",
            "/usr/share/fonts/truetype/liberation/LiberationSans-Regular.ttf",
        })) {
        return path;
    }
    throw std::runtime_error("No usable TrueType font found for Typeset Linux");
}

FT_Library library() {
    static FT_Library lib = nullptr;
    static std::once_flag once;
    std::call_once(once, [] {
        if (FT_Init_FreeType(&lib) != 0) {
            throw std::runtime_error("FreeType failed to initialize");
        }
    });
    return lib;
}

} // namespace

struct Font::Storage {
    double pointSize = 17;
    FontWeight weight = FontWeight::Regular;
    bool italic = false;
    std::optional<double> leading;
    std::string path;
    std::string family;
    std::string postscript;
    FT_Face face = nullptr;
    double ascender = 0;
    double descender = 0;
    double capHeight = 0;
    double xHeight = 0;

    ~Storage() {
        if (face) {
            FT_Done_Face(face);
        }
    }
};

Font::Font() : Font(system(17)) {}

Font::Font(std::shared_ptr<const Storage> storage) : storage_(std::move(storage)) {}

Font Font::system(double pointSize, FontWeight weight) {
    auto storage = std::make_shared<Storage>();
    storage->pointSize = validPointSize(pointSize);
    storage->weight = weight;
    storage->path = facePath(weight, false);
    if (FT_New_Face(library(), storage->path.c_str(), 0, &storage->face) != 0) {
        throw std::runtime_error("Failed to load font " + storage->path);
    }
    FT_Set_Char_Size(storage->face, 0, static_cast<FT_F26Dot6>(storage->pointSize * 64.0), 72, 72);
    storage->family = storage->face->family_name ? storage->face->family_name : "System";
    storage->postscript = storage->family;
    const double scale = storage->pointSize / storage->face->units_per_EM;
    storage->ascender = storage->face->ascender * scale;
    storage->descender = storage->face->descender * scale;
    storage->capHeight = storage->pointSize * 0.7;
    storage->xHeight = storage->pointSize * 0.5;
    if (storage->face->ascender == 0) {
        storage->ascender = storage->pointSize * 0.95;
        storage->descender = -storage->pointSize * 0.25;
    }
    return Font(storage);
}

std::optional<Font> Font::named(std::string_view postScriptName, double pointSize) {
    validPointSize(pointSize);
    if (postScriptName.empty()) {
        return std::nullopt;
    }
    return system(pointSize);
}

Font Font::withSize(double pointSize) const {
    Font next = system(pointSize, storage_->weight);
    if (storage_->italic) {
        next = next.withItalic();
    }
    if (storage_->leading) {
        next = next.withLeading(*storage_->leading);
    }
    return next;
}

Font Font::withWeight(FontWeight weight) const {
    Font next = system(storage_->pointSize, weight);
    if (storage_->italic) {
        next = next.withItalic();
    }
    if (storage_->leading) {
        next = next.withLeading(*storage_->leading);
    }
    return next;
}

Font Font::withItalic() const {
    auto storage = std::make_shared<Storage>();
    storage->pointSize = storage_->pointSize;
    storage->weight = storage_->weight;
    storage->italic = true;
    storage->leading = storage_->leading;
    storage->path = facePath(storage_->weight, true);
    if (FT_New_Face(library(), storage->path.c_str(), 0, &storage->face) != 0) {
        return *this;
    }
    FT_Set_Char_Size(storage->face, 0, static_cast<FT_F26Dot6>(storage->pointSize * 64.0), 72, 72);
    storage->family = storage->face->family_name ? storage->face->family_name : storage_->family;
    storage->postscript = storage->family;
    storage->ascender = storage_->ascender;
    storage->descender = storage_->descender;
    storage->capHeight = storage_->capHeight;
    storage->xHeight = storage_->xHeight;
    return Font(storage);
}

Font Font::withLeading(double leading) const {
    if (!std::isfinite(leading)) {
        throw std::invalid_argument("A font's leading must be finite");
    }
    auto storage = std::make_shared<Storage>();
    storage->pointSize = storage_->pointSize;
    storage->weight = storage_->weight;
    storage->italic = storage_->italic;
    storage->leading = leading;
    storage->path = storage_->path;
    storage->family = storage_->family;
    storage->postscript = storage_->postscript;
    storage->ascender = storage_->ascender;
    storage->descender = storage_->descender;
    storage->capHeight = storage_->capHeight;
    storage->xHeight = storage_->xHeight;
    if (FT_New_Face(library(), storage->path.c_str(), 0, &storage->face) != 0) {
        throw std::runtime_error("Failed to load font " + storage->path);
    }
    FT_Set_Char_Size(storage->face, 0, static_cast<FT_F26Dot6>(storage->pointSize * 64.0), 72, 72);
    return Font(storage);
}

double Font::pointSize() const { return storage_->pointSize; }
FontWeight Font::weight() const { return storage_->weight; }
bool Font::isItalic() const { return storage_->italic; }
std::string Font::familyName() const { return storage_->family; }
std::string Font::postScriptName() const { return storage_->postscript; }
double Font::ascender() const { return storage_->ascender; }
double Font::descender() const { return storage_->descender; }
double Font::leading() const { return storage_->leading.value_or(0); }
double Font::capHeight() const { return storage_->capHeight; }
double Font::xHeight() const { return storage_->xHeight; }
double Font::lineHeight() const { return ascender() - descender(); }

bool Font::operator==(const Font &other) const {
    return storage_->pointSize == other.storage_->pointSize && storage_->weight == other.storage_->weight &&
           storage_->italic == other.storage_->italic && storage_->leading == other.storage_->leading;
}

const void *Font::platformFont() const {
    return storage_->face;
}
} // namespace typeset
