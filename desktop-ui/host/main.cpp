#include "host/SoftwareCompositor.h"
#include "host/UiUiRenderer.h"
#include "shell/DesktopShell.h"

#include <SDL.h>

#include <chrono>
#include <cmath>
#include <cstdio>
#include <cstring>
#include <filesystem>
#include <iostream>
#include <string>
#include <thread>
#include <vector>

namespace {

std::string findAssetRoot(const char *argv0) {
#ifdef OPENMACOS_ASSET_DIR
    if (std::filesystem::exists(std::filesystem::path(OPENMACOS_ASSET_DIR) / "logo/png/openmacos-256.png")) {
        return OPENMACOS_ASSET_DIR;
    }
#endif
    std::error_code error;
    auto exe = std::filesystem::read_symlink("/proc/self/exe", error);
    if (!error) {
        auto candidate = exe.parent_path() / "assets";
        if (std::filesystem::exists(candidate / "logo/png/openmacos-256.png")) {
            return candidate.string();
        }
        candidate = exe.parent_path().parent_path() / "assets";
        if (std::filesystem::exists(candidate / "logo/png/openmacos-256.png")) {
            return candidate.string();
        }
    }
    (void)argv0;
    return "desktop-ui/assets";
}

openmacos::ShellScene parseScene(const std::string &name) {
    if (name == "login") return openmacos::ShellScene::Login;
    if (name == "about") return openmacos::ShellScene::About;
    if (name == "control") return openmacos::ShellScene::ControlCenter;
    if (name == "spotlight") return openmacos::ShellScene::Spotlight;
    if (name == "notifications") return openmacos::ShellScene::Notifications;
    if (name == "lock") return openmacos::ShellScene::Lock;
    return openmacos::ShellScene::Desktop;
}

double nowSeconds() {
    using clock = std::chrono::steady_clock;
    static const auto start = clock::now();
    return std::chrono::duration<double>(clock::now() - start).count();
}

} // namespace

int main(int argc, char **argv) {
    std::string screenshot;
    std::string sceneName = "desktop";
    std::string recordDir;
    int width = 1440;
    int height = 900;
    bool headless = false;
    bool demo = false;
    for (int i = 1; i < argc; ++i) {
        if (std::strcmp(argv[i], "--screenshot") == 0 && i + 1 < argc) {
            screenshot = argv[++i];
            headless = true;
        } else if (std::strcmp(argv[i], "--scene") == 0 && i + 1 < argc) {
            sceneName = argv[++i];
        } else if (std::strcmp(argv[i], "--width") == 0 && i + 1 < argc) {
            width = std::stoi(argv[++i]);
        } else if (std::strcmp(argv[i], "--height") == 0 && i + 1 < argc) {
            height = std::stoi(argv[++i]);
        } else if (std::strcmp(argv[i], "--headless") == 0) {
            headless = true;
        } else if (std::strcmp(argv[i], "--demo") == 0) {
            demo = true;
            headless = true;
        } else if (std::strcmp(argv[i], "--record-dir") == 0 && i + 1 < argc) {
            recordDir = argv[++i];
            demo = true;
            headless = true;
        } else if (std::strcmp(argv[i], "--help") == 0) {
            std::cout << "openmacos-desktop [--screenshot PATH] [--scene login|desktop|about|control|spotlight|notifications|lock] [--headless] [--demo] [--record-dir DIR]\n";
            return 0;
        }
    }

    openmacos::UiUiRenderer uiuiRenderer;
    std::string rendererError;
    if (!uiuiRenderer.initialize(&rendererError)) {
        std::cerr << "UiUi renderer failed: " << rendererError << "\n";
        return 1;
    }

    openmacos::DesktopShell shell(findAssetRoot(argv[0]));
    if (!shell.loadLogo()) {
        std::cerr << "warning: OpenMacOS logo failed to load from " << shell.assetRoot() << "\n";
    }
    shell.resize(width, height);
    shell.showScene(parseScene(sceneName));
    double clock = 0;
    auto tick = [&] {
        clock += 1.0 / 60.0;
        shell.update(clock);
    };
    auto renderFrame = [&] {
        return uiuiRenderer.render(shell.rootLayer(), width, height, 1.0);
    };
    auto writeFrame = [&](const openmacos::Framebuffer &framebuffer, const std::string &path) {
        if (!openmacos::SoftwareCompositor::writePNG(framebuffer, path)) {
            std::cerr << "failed to write " << path << "\n";
            return false;
        }
        return true;
    };

    if (demo) {
        if (!recordDir.empty()) {
            std::filesystem::create_directories(recordDir);
        }
        int frameIndex = 0;
        auto capture = [&] {
            tick();
            if (recordDir.empty()) {
                return true;
            }
            auto framebuffer = renderFrame();
            char name[64];
            std::snprintf(name, sizeof(name), "frame_%04d.png", frameIndex++);
            return writeFrame(framebuffer, (std::filesystem::path(recordDir) / name).string());
        };
        auto hold = [&](int frames) {
            for (int i = 0; i < frames; ++i) {
                if (!capture()) {
                    return false;
                }
            }
            return true;
        };
        auto moveTo = [&](double x0, double y0, double x1, double y1, int frames) {
            for (int i = 1; i <= frames; ++i) {
                const double t = static_cast<double>(i) / static_cast<double>(frames);
                shell.pointerMoved(x0 + (x1 - x0) * t, y0 + (y1 - y0) * t, clock);
                if (!capture()) {
                    return false;
                }
            }
            return true;
        };
        auto click = [&](double x, double y) {
            shell.pointerBegan(x, y, clock);
            if (!hold(4)) {
                return false;
            }
            shell.pointerEnded(x, y, clock);
            return hold(6);
        };
        auto drag = [&](double x0, double y0, double x1, double y1, int frames) {
            shell.pointerBegan(x0, y0, clock);
            if (!hold(3)) {
                return false;
            }
            if (!moveTo(x0, y0, x1, y1, frames)) {
                return false;
            }
            shell.pointerEnded(x1, y1, clock);
            return hold(8);
        };

        const double dockY = height - 54;
        const double dockLeft = (width - (16 * 2 + 10 * 62 + 28 + 52)) / 2.0;
        if (!hold(12)) {
            return 1;
        }
        if (!moveTo(dockLeft + 40, dockY, dockLeft + 40 + 9 * 62, dockY, 48)) {
            return 1;
        }
        if (!hold(10)) {
            return 1;
        }
        if (!click(width - 240, 12)) {
            return 1;
        }
        if (!hold(28)) {
            return 1;
        }
        const double panelLeft = width - 360;
        const double brightnessY = 32 + 142 + 42 + 16;
        const double soundY = 32 + 242 + 42 + 16;
        const double sliderLeft = panelLeft + 16 + 16;
        const double sliderRight = sliderLeft + 276;
        if (!drag(sliderLeft + 276 * 0.64, brightnessY, sliderLeft + 36, brightnessY, 28)) {
            return 1;
        }
        if (!drag(sliderLeft + 36, brightnessY, sliderRight - 28, brightnessY, 32)) {
            return 1;
        }
        if (!drag(sliderLeft + 276 * 0.72, soundY, sliderLeft + 40, soundY, 28)) {
            return 1;
        }
        if (!drag(sliderLeft + 40, soundY, sliderRight - 24, soundY, 32)) {
            return 1;
        }
        if (!click(width - 80, 12)) {
            return 1;
        }
        if (!hold(32)) {
            return 1;
        }
        if (!moveTo(dockLeft + 80, dockY, dockLeft + 280, dockY, 24)) {
            return 1;
        }
        if (!hold(12)) {
            return 1;
        }
        std::cout << "demo brightness=" << shell.brightnessValue()
                  << " volume=" << shell.volumeValue()
                  << " control=" << shell.controlCenterVisible()
                  << " notifications=" << shell.notificationCenterVisible()
                  << " frames=" << frameIndex << "\n";
        if (shell.brightnessValue() < 0.7f || shell.volumeValue() < 0.7f || !shell.notificationCenterVisible()) {
            std::cerr << "demo interaction did not reach the expected slider and notification state\n";
            return 1;
        }
        return 0;
    }

    if (sceneName == "desktop") {
        shell.hover(430, 838);
        for (int i = 0; i < 24; ++i) {
            tick();
        }
    }
    for (int i = 0; i < 48; ++i) {
        tick();
    }

    auto framebuffer = renderFrame();
    if (!screenshot.empty()) {
        if (!writeFrame(framebuffer, screenshot)) {
            return 1;
        }
        std::cout << "wrote " << screenshot << "\n";
        if (headless) {
            return 0;
        }
    }
    if (headless) {
        return 0;
    }

    if (SDL_Init(SDL_INIT_VIDEO) != 0) {
        std::cerr << "SDL_Init failed: " << SDL_GetError() << "\n";
        return 1;
    }
    SDL_Window *window = SDL_CreateWindow(
        "OpenMacOS Liquid Glass Desktop",
        SDL_WINDOWPOS_CENTERED,
        SDL_WINDOWPOS_CENTERED,
        width,
        height,
        SDL_WINDOW_SHOWN
    );
    SDL_Renderer *renderer = SDL_CreateRenderer(window, -1, SDL_RENDERER_ACCELERATED | SDL_RENDERER_PRESENTVSYNC);
    if (!renderer) {
        renderer = SDL_CreateRenderer(window, -1, SDL_RENDERER_SOFTWARE);
    }
    SDL_Texture *texture = SDL_CreateTexture(renderer, SDL_PIXELFORMAT_ARGB8888, SDL_TEXTUREACCESS_STREAMING, width, height);

    bool running = true;
    while (running) {
        SDL_Event event;
        while (SDL_PollEvent(&event)) {
            if (event.type == SDL_QUIT) {
                running = false;
            } else if (event.type == SDL_KEYDOWN && event.key.keysym.sym == SDLK_ESCAPE) {
                running = false;
            } else if (event.type == SDL_MOUSEMOTION) {
                const double x = static_cast<double>(event.motion.x);
                const double y = static_cast<double>(event.motion.y);
                shell.pointerMoved(x, y, nowSeconds());
            } else if (event.type == SDL_MOUSEBUTTONDOWN || event.type == SDL_MOUSEBUTTONUP) {
                const double x = static_cast<double>(event.button.x);
                const double y = static_cast<double>(event.button.y);
                if (event.type == SDL_MOUSEBUTTONDOWN) {
                    shell.pointerBegan(x, y, nowSeconds());
                } else {
                    shell.pointerEnded(x, y, nowSeconds());
                }
            }
        }
        shell.update(nowSeconds());
        framebuffer = uiuiRenderer.render(shell.rootLayer(), width, height, 1.0);
        std::vector<uint8_t> argb(framebuffer.bgra.size());
        for (size_t i = 0; i < framebuffer.bgra.size(); i += 4) {
            argb[i + 0] = framebuffer.bgra[i + 3];
            argb[i + 1] = framebuffer.bgra[i + 2];
            argb[i + 2] = framebuffer.bgra[i + 1];
            argb[i + 3] = framebuffer.bgra[i + 0];
        }
        SDL_UpdateTexture(texture, nullptr, argb.data(), width * 4);
        SDL_RenderClear(renderer);
        SDL_RenderCopy(renderer, texture, nullptr, nullptr);
        SDL_RenderPresent(renderer);
    }

    SDL_DestroyTexture(texture);
    SDL_DestroyRenderer(renderer);
    SDL_DestroyWindow(window);
    SDL_Quit();
    return 0;
}
