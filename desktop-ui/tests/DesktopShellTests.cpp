#include "host/SoftwareCompositor.h"
#include "host/UiUiRenderer.h"
#include "shell/DesktopShell.h"

#include <array>
#include <filesystem>
#include <iostream>
#include <string>

namespace {

int failures = 0;

void expect(bool condition, const std::string &message) {
    if (!condition) {
        std::cerr << "FAIL: " << message << "\n";
        ++failures;
    } else {
        std::cout << "PASS: " << message << "\n";
    }
}

} // namespace

int main() {
    const std::string assets = OPENMACOS_ASSET_DIR;
    openmacos::UiUiRenderer renderer;
    std::string rendererError;
    expect(renderer.initialize(&rendererError), "UiUi WebGPU renderer starts: " + rendererError);
    openmacos::DesktopShell shell(assets);
    expect(shell.loadLogo(), "logo loads from processed PNG assets");
    shell.resize(1280, 800);
    shell.showScene(openmacos::ShellScene::Desktop);
    shell.update(0.016);
    expect(shell.windowScene()->windows().size() == 1, "desktop scene owns one window");
    expect(shell.rootLayer() != nullptr, "scene exposes an IPR root layer");

    auto desktop = renderer.render(shell.rootLayer(), 1280, 800, 1.0);
    expect(desktop.bgra.size() == 1280u * 800u * 4u, "software compositor produces a full framebuffer");
    size_t nonzero = 0;
    for (size_t i = 0; i < desktop.bgra.size(); i += 4) {
        if (desktop.bgra[i] | desktop.bgra[i + 1] | desktop.bgra[i + 2]) {
            ++nonzero;
        }
    }
    expect(nonzero > 10000, "desktop render is not a blank frame");

    const auto preview = std::filesystem::path("/tmp/openmacos-desktop-test.png");
    expect(openmacos::SoftwareCompositor::writePNG(desktop, preview.string()), "software compositor writes a PNG");
    expect(std::filesystem::exists(preview), "preview PNG exists");

    shell.showScene(openmacos::ShellScene::About);
    shell.update(0.032);
    auto about = renderer.render(shell.rootLayer(), 1280, 800, 1.0);
    expect(about.bgra != desktop.bgra, "About scene changes the rendered desktop");

    shell.showScene(openmacos::ShellScene::ControlCenter);
    for (int i = 1; i <= 40; ++i) {
        shell.update(0.032 + i / 60.0);
    }
    auto control = renderer.render(shell.rootLayer(), 1280, 800, 1.0);
    auto pixel = [&](int x, int y) {
        const size_t i = (static_cast<size_t>(y) * 1280u + static_cast<size_t>(x)) * 4u;
        return std::array<uint8_t, 3>{control.bgra[i + 2], control.bgra[i + 1], control.bgra[i]};
    };
    const auto switchKnob = pixel(1206, 123);
    const auto sliderThumb = pixel(1142, 232);
    expect(switchKnob[0] > 240 && switchKnob[1] > 240 && switchKnob[2] > 240, "Wi-Fi switch draws its white knob");
    expect(sliderThumb[0] > 240 && sliderThumb[1] > 240 && sliderThumb[2] > 240, "Sound slider draws its white thumb");

    if (failures) {
        std::cerr << failures << " checks failed\n";
        return 1;
    }
    std::cout << "all desktop shell checks passed\n";
    return 0;
}
