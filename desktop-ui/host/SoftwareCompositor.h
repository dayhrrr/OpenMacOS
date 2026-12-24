#pragma once

#include "Scene/Layer.h"

#include <cstdint>
#include <string>
#include <vector>

namespace openmacos {

struct Framebuffer {
    int width = 0;
    int height = 0;
    std::vector<uint8_t> bgra; // top-down, premultiplied BGRA8
};

class SoftwareCompositor {
public:
    // Rasterizes an IPR layer tree into a software framebuffer. This is the
    // PureDarwin / llvmpipe fallback when an IPR GPU backend is unavailable.
    static Framebuffer render(const std::shared_ptr<ipr::Layer> &root, int width, int height, double scale = 1.0);

    static bool writePNG(const Framebuffer &framebuffer, const std::string &path);
};

} // namespace openmacos
