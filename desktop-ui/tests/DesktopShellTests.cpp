#include "host/SoftwareCompositor.h"
#include "shell/DesktopShell.h"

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
    openmacos::DesktopShell shell(assets);
    expect(shell.loadLogo(), "logo loads from processed PNG assets");
    shell.resize(1280, 800);
    shell.showScene(openmacos::ShellScene::Desktop);
    shell.update(0.016);
    expect(shell.windowScene()->windows().size() == 1, "desktop scene owns one window");
    expect(shell.rootLayer() != nullptr, "scene exposes an IPR root layer");

    auto desktop = openmacos::SoftwareCompositor::render(shell.rootLayer(), 1280, 800, 1.0);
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
    auto about = openmacos::SoftwareCompositor::render(shell.rootLayer(), 1280, 800, 1.0);
    expect(about.bgra != desktop.bgra, "About scene changes the rendered desktop");

    if (failures) {
        std::cerr << failures << " checks failed\n";
        return 1;
    }
    std::cout << "all desktop shell checks passed\n";
    return 0;
}
