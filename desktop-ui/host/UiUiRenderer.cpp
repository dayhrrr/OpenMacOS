#include "host/UiUiRenderer.h"

#include "WebGPU/Device.h"
#include "WebGPU/LayerRenderer.h"
#include "WebGPU/Readback.h"
#include "WebGPU/RenderOutput.h"

#include <chrono>
#include <iostream>
#include <optional>
#include <thread>

namespace openmacos {
namespace {

bool waitUntil(ipr::webgpu::DeviceRequest &request, int timeoutMs) {
    const auto deadline = std::chrono::steady_clock::now() + std::chrono::milliseconds(timeoutMs);
    while (!request.isFinished() && std::chrono::steady_clock::now() < deadline) {
        request.processEvents();
        std::this_thread::sleep_for(std::chrono::milliseconds(1));
    }
    return request.isFinished();
}

} // namespace

struct UiUiRenderer::Impl {
    std::shared_ptr<ipr::webgpu::Device> device;
    std::unique_ptr<ipr::webgpu::LayerRenderer> renderer;
    std::shared_ptr<ipr::webgpu::TextureOutput> output;
    int width = 0;
    int height = 0;
    std::string adapter;
};

UiUiRenderer::UiUiRenderer() : impl_(std::make_unique<Impl>()) {}

UiUiRenderer::~UiUiRenderer() = default;

bool UiUiRenderer::ready() const {
    return impl_->device && impl_->renderer;
}

const std::string &UiUiRenderer::adapterDescription() const {
    return impl_->adapter;
}

bool UiUiRenderer::initialize(std::string *error) {
    if (ready()) {
        return true;
    }
    std::unique_ptr<ipr::webgpu::Device> device;
    auto request = ipr::webgpu::DeviceRequest::start([&](std::unique_ptr<ipr::webgpu::Device> created) {
        device = std::move(created);
    });
    if (!request) {
        if (error) {
            *error = "WebGPU instance could not be created";
        }
        return false;
    }
    if (!waitUntil(*request, 15000) || !device) {
        if (error) {
            *error = "UiUi WebGPU device is unavailable";
        }
        return false;
    }
    impl_->adapter = device->adapterDescription();
    impl_->device = std::shared_ptr<ipr::webgpu::Device>(std::move(device));
    impl_->renderer = std::make_unique<ipr::webgpu::LayerRenderer>(impl_->device);
    impl_->renderer->setRenderScale(1.0);
    bool prepared = false;
    bool prepareFinished = false;
    impl_->renderer->prepareAsync(WGPUTextureFormat_BGRA8Unorm, [&](bool succeeded) {
        prepared = succeeded;
        prepareFinished = true;
    });
    const auto prepareDeadline = std::chrono::steady_clock::now() + std::chrono::seconds(20);
    while (!prepareFinished && std::chrono::steady_clock::now() < prepareDeadline) {
        impl_->device->processEvents();
        std::this_thread::sleep_for(std::chrono::milliseconds(1));
    }
    if (!prepareFinished || !prepared) {
        if (error) {
            *error = "UiUi WebGPU renderer could not create its pipelines";
        }
        impl_->renderer.reset();
        impl_->device.reset();
        return false;
    }
    std::cerr << "UiUi renderer: " << impl_->adapter << "\n";
    return true;
}

Framebuffer UiUiRenderer::render(const std::shared_ptr<ipr::Layer> &root, int width, int height, double scale) {
    Framebuffer framebuffer;
    framebuffer.width = width;
    framebuffer.height = height;
    framebuffer.bgra.assign(static_cast<size_t>(width) * static_cast<size_t>(height) * 4, 0);
    if (!ready() || !root || width <= 0 || height <= 0) {
        return framebuffer;
    }

    if (!impl_->output || impl_->width != width || impl_->height != height) {
        impl_->output = std::make_shared<ipr::webgpu::TextureOutput>(
            *impl_->device,
            static_cast<uint32_t>(width),
            static_cast<uint32_t>(height)
        );
        impl_->width = width;
        impl_->height = height;
        impl_->renderer->setOutput(impl_->output);
    }
    impl_->renderer->setRenderScale(scale);
    impl_->renderer->setLayer(root);
    impl_->renderer->setNeedsRedraw();
    if (!impl_->renderer->renderIfNeeded()) {
        std::cerr << "UiUi renderer did not submit a frame\n";
        return framebuffer;
    }
    std::optional<ipr::webgpu::TextureContents> contents;
    bool finished = false;
    ipr::webgpu::readTexture(*impl_->device, *impl_->output->texture(), 0, [&](std::optional<ipr::webgpu::TextureContents> read) {
        contents = std::move(read);
        finished = true;
    });
    const auto deadline = std::chrono::steady_clock::now() + std::chrono::seconds(15);
    while (!finished && std::chrono::steady_clock::now() < deadline) {
        impl_->device->processEvents();
        std::this_thread::sleep_for(std::chrono::milliseconds(1));
    }
    if (!contents || contents->bytesPerTexel != 4 || static_cast<int>(contents->width) != width ||
        static_cast<int>(contents->height) != height) {
        std::cerr << "UiUi renderer could not read the frame back\n";
        return framebuffer;
    }
    framebuffer.bgra = std::move(contents->bytes);
    return framebuffer;
}

} // namespace openmacos
