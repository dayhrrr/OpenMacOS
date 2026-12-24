#pragma once

#include "UiUi/Application/Application.h"
#include "UiUi/Application/Window.h"
#include "UiUi/Application/WindowScene.h"
#include "UiUi/Views/Button/Button.h"
#include "UiUi/Views/ImageView/ImageView.h"
#include "UiUi/Views/Label/Label.h"
#include "UiUi/Views/LiquidLens/LiquidLensView.h"
#include "UiUi/Views/Slider/Slider.h"
#include "UiUi/Views/Switch/Switch.h"
#include "UiUi/Views/VisualEffectView/VisualEffectView.h"

#include <memory>
#include <string>
#include <vector>

namespace openmacos {

enum class ShellScene { Login, Desktop, About, ControlCenter, Spotlight, Lock };

class DesktopShell {
public:
    explicit DesktopShell(std::string assetRoot);

    void resize(double width, double height);
    void update(double timestamp);
    void showScene(ShellScene scene);
    ShellScene scene() const { return sceneMode_; }

    std::shared_ptr<uiui::WindowScene> windowScene() const { return scene_; }
    std::shared_ptr<ipr::Layer> rootLayer() const { return scene_->layer(); }

    bool loadLogo();
    const std::string &assetRoot() const { return assetRoot_; }

private:
    std::shared_ptr<uiui::Label> makeLabel(const std::string &text, double size, uiui::Color color);
    std::shared_ptr<uiui::Button> makeButton(const std::string &title, std::function<void()> action, bool filled = false);
    std::shared_ptr<uiui::VisualEffectView> makeGlass(double radius);
    void build();
    void layout();
    void applySceneVisibility();

    std::string assetRoot_;
    double width_ = 1440;
    double height_ = 900;
    ShellScene sceneMode_ = ShellScene::Desktop;

    std::shared_ptr<uiui::Application> application_;
    std::shared_ptr<uiui::WindowScene> scene_;
    std::shared_ptr<uiui::Window> window_;
    std::shared_ptr<const uiui::Image> logo_;

    std::shared_ptr<uiui::ImageView> wallpaper_;
    std::shared_ptr<uiui::VisualEffectView> menuBar_;
    std::shared_ptr<uiui::ImageView> menuLogo_;
    std::shared_ptr<uiui::Button> menuButton_;
    std::vector<std::shared_ptr<uiui::Label>> menuItems_;
    std::shared_ptr<uiui::Label> clockLabel_;
    std::shared_ptr<uiui::Button> controlButton_;
    std::shared_ptr<uiui::Button> wifiButton_;
    std::shared_ptr<uiui::Button> volumeButton_;
    std::shared_ptr<uiui::Button> batteryButton_;

    std::shared_ptr<uiui::VisualEffectView> dock_;
    std::shared_ptr<uiui::LiquidLensView> dockLens_;
    std::vector<std::shared_ptr<uiui::View>> dockIcons_;
    std::shared_ptr<uiui::ImageView> dockLogo_;

    std::shared_ptr<uiui::VisualEffectView> finderWindow_;
    std::shared_ptr<uiui::VisualEffectView> aboutPanel_;
    std::shared_ptr<uiui::VisualEffectView> controlCenter_;
    std::shared_ptr<uiui::VisualEffectView> spotlight_;
    std::shared_ptr<uiui::VisualEffectView> notificationCenter_;
    std::shared_ptr<uiui::VisualEffectView> loginPanel_;
    std::shared_ptr<uiui::VisualEffectView> lockPanel_;
    std::shared_ptr<uiui::Switch> wifiSwitch_;
    std::shared_ptr<uiui::Slider> volumeSlider_;
    std::shared_ptr<uiui::ImageView> aboutLogo_;
    std::shared_ptr<uiui::ImageView> loginLogo_;
    std::shared_ptr<uiui::ImageView> lockLogo_;
};

} // namespace openmacos
