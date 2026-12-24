#include "host/SoftwareCompositor.h"
#include "host/UiUiRenderer.h"
#include "shell/DesktopShell.h"

#include <SDL.h>

#include <chrono>
#include <cstring>
#include <filesystem>
#include <iostream>
#include <string>
#include <thread>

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
    int width = 1440;
    int height = 900;
    bool headless = false;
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
        } else if (std::strcmp(argv[i], "--help") == 0) {
            std::cout << "openmacos-desktop [--screenshot PATH] [--scene login|desktop|about|control|spotlight|lock] [--headless]\n";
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
    if (sceneName == "desktop") {
        shell.hover(430, 838);
        for (int i = 0; i < 24; ++i) {
            tick();
        }
    }
    for (int i = 0; i < 36; ++i) {
        tick();
    }

    auto framebuffer = uiuiRenderer.render(shell.rootLayer(), width, height, 1.0);
    if (!screenshot.empty()) {
        if (!openmacos::SoftwareCompositor::writePNG(framebuffer, screenshot)) {
            std::cerr << "failed to write " << screenshot << "\n";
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
    bool mouseDown = false;
    while (running) {
        SDL_Event event;
        while (SDL_PollEvent(&event)) {
            if (event.type == SDL_QUIT) {
                running = false;
            } else if (event.type == SDL_KEYDOWN && event.key.keysym.sym == SDLK_ESCAPE) {
                running = false;
            } else if (event.type == SDL_MOUSEMOTION) {
                uiui::HoverFrame hover;
                hover.location = {static_cast<double>(event.motion.x), static_cast<double>(event.motion.y)};
                hover.timestamp = nowSeconds();
                shell.windowScene()->dispatchHover(hover);
                shell.hover(hover.location.x, hover.location.y);
            } else if (event.type == SDL_MOUSEBUTTONDOWN || event.type == SDL_MOUSEBUTTONUP) {
                mouseDown = event.type == SDL_MOUSEBUTTONDOWN;
                uiui::TouchesFrame frame;
                frame.timestamp = nowSeconds();
                uiui::TouchContact contact;
                contact.identifier = 1;
                contact.location = {static_cast<double>(event.button.x), static_cast<double>(event.button.y)};
                contact.phase = mouseDown ? uiui::PointerPhase::Began : uiui::PointerPhase::Ended;
                contact.kind = uiui::PointerKind::IndirectPointer;
                frame.contacts.push_back(contact);
                frame.buttonMask = mouseDown ? uiui::EventButtonMask::Primary : uiui::EventButtonMask::None;
                shell.windowScene()->sendEvent(frame);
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
