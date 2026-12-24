#pragma once

#include "host/SoftwareCompositor.h"

#include <memory>
#include <string>

namespace ipr {
class Layer;
}

namespace openmacos {

// Renders a UiUi/IPR layer tree with IPR's WebGPU backend, which is the UiUi
// renderer on Linux. Glass, Liquid Lens, blur, and portals go through that
// renderer rather than the software compositor.
class UiUiRenderer {
public:
    UiUiRenderer();
    ~UiUiRenderer();

    UiUiRenderer(const UiUiRenderer &) = delete;
    UiUiRenderer &operator=(const UiUiRenderer &) = delete;

    bool initialize(std::string *error = nullptr);
    bool ready() const;
    const std::string &adapterDescription() const;

    Framebuffer render(const std::shared_ptr<ipr::Layer> &root, int width, int height, double scale = 1.0);

private:
    struct Impl;
    std::unique_ptr<Impl> impl_;
};

} // namespace openmacos
