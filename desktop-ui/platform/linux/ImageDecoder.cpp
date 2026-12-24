#include "Source/Images/Internal/ImageDecoder.h"

#include <png.h>

#include <cstring>
#include <vector>

namespace uiui::detail {
namespace {

class BitmapSource final : public ipr::ImageSource {
public:
    BitmapSource(size_t width, size_t height, std::vector<uint8_t> pixels, bool opaque)
        : width_(width), height_(height), pixels_(std::move(pixels)), opaque_(opaque) {}

    ipr::Size pixelSize() const override {
        return {static_cast<double>(width_), static_cast<double>(height_)};
    }

    bool rasterize(size_t width, size_t height, ipr::Size, std::vector<uint8_t> &pixels) const override {
        if (width == width_ && height == height_) {
            pixels = pixels_;
            return true;
        }
        pixels.assign(width * height * 4, 0);
        if (width == 0 || height == 0 || width_ == 0 || height_ == 0) {
            return false;
        }
        for (size_t y = 0; y < height; ++y) {
            const size_t srcY = y * height_ / height;
            for (size_t x = 0; x < width; ++x) {
                const size_t srcX = x * width_ / width;
                std::memcpy(
                    &pixels[(y * width + x) * 4],
                    &pixels_[(srcY * width_ + srcX) * 4],
                    4
                );
            }
        }
        return true;
    }

    bool isOpaque() const override { return opaque_; }

private:
    size_t width_;
    size_t height_;
    std::vector<uint8_t> pixels_;
    bool opaque_;
};

} // namespace

std::shared_ptr<const ipr::ImageSource> decodeImage(std::span<const uint8_t> data) {
    if (data.size() < 8 || png_sig_cmp(data.data(), 0, 8) != 0) {
        return nullptr;
    }
    png_image image;
    std::memset(&image, 0, sizeof(image));
    image.version = PNG_IMAGE_VERSION;
    if (!png_image_begin_read_from_memory(&image, data.data(), data.size())) {
        return nullptr;
    }
    image.format = PNG_FORMAT_BGRA;
    std::vector<uint8_t> pixels(PNG_IMAGE_SIZE(image));
    if (!png_image_finish_read(&image, nullptr, pixels.data(), 0, nullptr)) {
        png_image_free(&image);
        return nullptr;
    }
    const bool opaque = (image.format & PNG_FORMAT_FLAG_ALPHA) == 0;
    if (!opaque) {
        for (size_t i = 0; i < pixels.size(); i += 4) {
            const uint8_t a = pixels[i + 3];
            pixels[i + 0] = static_cast<uint8_t>((pixels[i + 0] * a + 127) / 255);
            pixels[i + 1] = static_cast<uint8_t>((pixels[i + 1] * a + 127) / 255);
            pixels[i + 2] = static_cast<uint8_t>((pixels[i + 2] * a + 127) / 255);
        }
    }
    auto source = std::make_shared<BitmapSource>(image.width, image.height, std::move(pixels), opaque);
    png_image_free(&image);
    return source;
}
} // namespace uiui::detail
