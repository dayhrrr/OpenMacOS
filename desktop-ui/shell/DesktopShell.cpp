#include "shell/DesktopShell.h"

#include "UiUi/Configuration/BehaviorSettings/BehaviorSettings.h"
#include "UiUi/Traits/TraitCollection.h"
#include "UiUi/Views/SegmentedControl/SegmentedControl.h"
#include "UiUi/VisualEffects/GlassEffect.h"

#include <chrono>
#include <ctime>
#include <filesystem>
#include <functional>

namespace openmacos {
namespace {

uiui::Color rgb(float r, float g, float b, float a = 1) {
    return uiui::Color(r, g, b, a);
}

std::filesystem::path assetPath(const std::string &root, const std::string &relative) {
    return std::filesystem::path(root) / relative;
}

} // namespace

DesktopShell::DesktopShell(std::string assetRoot) : assetRoot_(std::move(assetRoot)) {
    uiui::BehaviorSettings::setDesktopInteractionEnabled(true);
    application_ = std::make_shared<uiui::Application>();
    scene_ = std::make_shared<uiui::WindowScene>();
    window_ = std::make_shared<uiui::Window>();
    application_->addScene(scene_);
    scene_->addWindow(window_);
    window_->makeKeyAndVisible();

    uiui::TraitCollection traits;
    traits.userInterfaceStyle = uiui::UserInterfaceStyle::Dark;
    traits.displayScale = 1;
    traits.userInterfaceIdiom = uiui::UserInterfaceIdiom::Mac;
    scene_->setTraitCollection(traits);
    uiui::Application::setBaseFallbackTraitCollection(traits);

    loadLogo();
    build();
    resize(width_, height_);
}

bool DesktopShell::loadLogo() {
    const auto path = assetPath(assetRoot_, "logo/png/openmacos-256.png");
    logo_ = uiui::Image::fromFile(path, 1);
    return static_cast<bool>(logo_);
}

std::shared_ptr<uiui::Label> DesktopShell::makeLabel(const std::string &text, double size, uiui::Color color) {
    auto label = std::make_shared<uiui::Label>();
    label->setText(text);
    label->setFont(uiui::Font::systemFont(size));
    label->setNumberOfLines(0);
    label->setTextColor(color);
    return label;
}

std::shared_ptr<uiui::Button> DesktopShell::makeButton(const std::string &title, std::function<void()> action, bool filled) {
    auto button = std::make_shared<uiui::Button>(uiui::ButtonType::System);
    button->setTitle(title);
    if (filled) {
        uiui::ButtonConfiguration configuration;
        configuration.style = uiui::ButtonConfiguration::Style::Filled;
        configuration.title = title;
        configuration.foregroundColor = rgb(1, 1, 1);
        configuration.backgroundColor = rgb(0.22f, 0.48f, 0.92f, 1);
        configuration.cornerRadius = 8;
        button->setConfiguration(configuration);
    }
    button->setAction([action](std::shared_ptr<uiui::Control>) { action(); });
    return button;
}

std::shared_ptr<uiui::VisualEffectView> DesktopShell::makeGlass(double radius) {
    auto glass = uiui::GlassEffect::effectWithStyle(uiui::GlassEffectStyle::Regular);
    glass->setInteractive(true);
    auto view = std::make_shared<uiui::VisualEffectView>(glass);
    view->setContinuousCornerRadius(radius);
    view->setBackgroundColor(rgb(0.78f, 0.88f, 0.98f, 0.22f));
    return view;
}

void DesktopShell::build() {
    auto root = window_;
    root->setBackgroundColor(rgb(0.05f, 0.08f, 0.14f, 1));

    wallpaper_ = std::make_shared<uiui::ImageView>(
        uiui::Image::fromFile(assetPath(assetRoot_, "wallpaper/openmacos-desktop.png"), 1)
    );
    root->addSubview(wallpaper_);

    menuBar_ = makeGlass(0);
    root->addSubview(menuBar_);
    menuLogo_ = std::make_shared<uiui::ImageView>(logo_);
    menuBar_->contentView()->addSubview(menuLogo_);
    menuButton_ = makeButton("OpenMacOS", [this] { showScene(ShellScene::About); });
    menuBar_->contentView()->addSubview(menuButton_);
    for (const char *item : {"File", "Edit", "View", "Window", "Help"}) {
        auto label = makeLabel(item, 13, rgb(0.95f, 0.97f, 1.0f));
        menuItems_.push_back(label);
        menuBar_->contentView()->addSubview(label);
    }
    wifiButton_ = makeButton("Wi-Fi", [this] { showScene(ShellScene::ControlCenter); });
    volumeButton_ = makeButton("Vol", [this] { showScene(ShellScene::ControlCenter); });
    batteryButton_ = makeButton("100%", [this] { showScene(ShellScene::ControlCenter); });
    controlButton_ = makeButton("Control", [this] { showScene(ShellScene::ControlCenter); });
    clockLabel_ = makeLabel("Thu 9:41 AM", 13, rgb(0.95f, 0.97f, 1.0f));
    menuBar_->contentView()->addSubview(wifiButton_);
    menuBar_->contentView()->addSubview(volumeButton_);
    menuBar_->contentView()->addSubview(batteryButton_);
    menuBar_->contentView()->addSubview(controlButton_);
    menuBar_->contentView()->addSubview(clockLabel_);

    finderWindow_ = makeGlass(16);
    root->addSubview(finderWindow_);
    auto traffic = makeLabel("●  ●  ●", 12, rgb(1, 0.45f, 0.42f));
    auto finderTitle = makeLabel("Finder", 13, rgb(0.95f, 0.97f, 1));
    auto sidebar = makeGlass(12);
    auto recents = makeLabel("Recents\nApplications\nDesktop\nDocuments\nDownloads", 13, rgb(0.9f, 0.93f, 0.98f));
    auto canvas = makeLabel("OpenMacOS Liquid Glass desktop\nUiUi VisualEffectView + LiquidLens", 16, rgb(0.95f, 0.97f, 1));
    finderWindow_->contentView()->addSubview(traffic);
    finderWindow_->contentView()->addSubview(finderTitle);
    finderWindow_->contentView()->addSubview(sidebar);
    sidebar->contentView()->addSubview(recents);
    finderWindow_->contentView()->addSubview(canvas);
    traffic->setFrame({16, 12, 70, 18});
    finderTitle->setFrame({120, 10, 200, 20});
    sidebar->setFrame({12, 40, 180, 280});
    recents->setFrame({12, 12, 156, 160});
    canvas->setFrame({210, 80, 420, 80});

    dock_ = makeGlass(28);
    root->addSubview(dock_);
    dockLogo_ = std::make_shared<uiui::ImageView>(logo_);
    dock_->contentView()->addSubview(dockLogo_);
    const std::vector<std::pair<const char *, uiui::Color>> apps = {
        {"Finder", rgb(0.35f, 0.62f, 0.98f)},
        {"Ghostty", rgb(0.18f, 0.18f, 0.2f)},
        {"Chrome", rgb(0.95f, 0.78f, 0.22f)},
        {"Word", rgb(0.22f, 0.42f, 0.82f)},
        {"About", rgb(0.55f, 0.78f, 0.98f)},
    };
    for (const auto &app : apps) {
        auto icon = std::make_shared<uiui::View>();
        icon->setBackgroundColor(app.second);
        icon->layer()->setCornerRadius(14);
        auto label = makeLabel(app.first, 9, rgb(1, 1, 1));
        icon->addSubview(label);
        label->setFrame({2, 36, 52, 12});
        dockIcons_.push_back(icon);
        dock_->contentView()->addSubview(icon);
    }
    dockLens_ = std::make_shared<uiui::LiquidLensView>(uiui::LiquidLensStyle::Large);
    dock_->contentView()->addSubview(dockLens_);

    aboutPanel_ = makeGlass(22);
    root->addSubview(aboutPanel_);
    aboutLogo_ = std::make_shared<uiui::ImageView>(logo_);
    aboutPanel_->contentView()->addSubview(aboutLogo_);
    aboutPanel_->contentView()->addSubview(makeLabel("OpenMacOS", 28, rgb(1, 1, 1)));
    aboutPanel_->contentView()->addSubview(makeLabel("Liquid Glass Desktop  ·  UiUi", 14, rgb(0.82f, 0.88f, 0.96f)));
    aboutPanel_->contentView()->addSubview(makeLabel("Independent Darwin desktop for macOS apps", 13, rgb(0.75f, 0.82f, 0.9f)));
    aboutPanel_->contentView()->addSubview(makeButton("Close", [this] { showScene(ShellScene::Desktop); }, true));

    controlCenter_ = makeGlass(22);
    root->addSubview(controlCenter_);
    controlCenter_->contentView()->addSubview(makeLabel("Control Center", 18, rgb(1, 1, 1)));
    wifiSwitch_ = std::make_shared<uiui::Switch>();
    wifiSwitch_->setOn(true, false);
    volumeSlider_ = std::make_shared<uiui::Slider>();
    volumeSlider_->setValue(0.7f);
    controlCenter_->contentView()->addSubview(makeLabel("Wi-Fi", 13, rgb(0.9f, 0.94f, 1)));
    controlCenter_->contentView()->addSubview(wifiSwitch_);
    controlCenter_->contentView()->addSubview(makeLabel("Volume", 13, rgb(0.9f, 0.94f, 1)));
    controlCenter_->contentView()->addSubview(volumeSlider_);
    auto appearance = std::make_shared<uiui::SegmentedControl>();
    appearance->setSegments({{.title = "Light"}, {.title = "Dark"}, {.title = "Auto"}});
    appearance->setSelectedSegmentIndex(1);
    controlCenter_->contentView()->addSubview(appearance);

    spotlight_ = makeGlass(18);
    root->addSubview(spotlight_);
    spotlight_->contentView()->addSubview(makeLabel("Spotlight Search", 16, rgb(1, 1, 1)));
    spotlight_->contentView()->addSubview(makeLabel("Finder, Ghostty, Chrome, Word, About OpenMacOS", 13, rgb(0.8f, 0.86f, 0.94f)));

    notificationCenter_ = makeGlass(20);
    root->addSubview(notificationCenter_);
    notificationCenter_->contentView()->addSubview(makeLabel("Notifications", 16, rgb(1, 1, 1)));
    notificationCenter_->contentView()->addSubview(makeLabel("Liquid Glass desktop is ready.", 13, rgb(0.82f, 0.88f, 0.95f)));

    loginPanel_ = makeGlass(24);
    root->addSubview(loginPanel_);
    loginLogo_ = std::make_shared<uiui::ImageView>(logo_);
    loginPanel_->contentView()->addSubview(loginLogo_);
    loginPanel_->contentView()->addSubview(makeLabel("OpenMacOS", 26, rgb(1, 1, 1)));
    loginPanel_->contentView()->addSubview(makeLabel("Enter password", 13, rgb(0.8f, 0.86f, 0.94f)));
    loginPanel_->contentView()->addSubview(makeButton("Continue", [this] { showScene(ShellScene::Desktop); }, true));

    lockPanel_ = makeGlass(24);
    root->addSubview(lockPanel_);
    lockLogo_ = std::make_shared<uiui::ImageView>(logo_);
    lockPanel_->contentView()->addSubview(lockLogo_);
    lockPanel_->contentView()->addSubview(makeLabel("OpenMacOS is locked", 20, rgb(1, 1, 1)));
    lockPanel_->contentView()->addSubview(makeButton("Unlock", [this] { showScene(ShellScene::Desktop); }, true));

    auto spotlightButton = makeButton("Search", [this] { showScene(ShellScene::Spotlight); });
    menuBar_->contentView()->addSubview(spotlightButton);
    spotlightButton->setFrame({0, 0, 1, 1}); // laid out below
    menuItems_.push_back(makeLabel("", 1, rgb(0, 0, 0, 0))); // placeholder unused
}

void DesktopShell::resize(double width, double height) {
    width_ = width;
    height_ = height;
    scene_->setBounds({0, 0, width, height});
    window_->setFrame({0, 0, width, height});
    layout();
}

void DesktopShell::layout() {
    wallpaper_->setFrame({0, 0, width_, height_});
    menuBar_->setFrame({0, 0, width_, 32});
    menuLogo_->setFrame({10, 5, 22, 22});
    menuButton_->setFrame({34, 3, 108, 26});
    double x = 150;
    for (size_t i = 0; i < 5 && i < menuItems_.size(); ++i) {
        menuItems_[i]->setFrame({x, 7, 52, 18});
        x += 54;
    }
    clockLabel_->setFrame({width_ - 118, 7, 108, 18});
    controlButton_->setFrame({width_ - 250, 3, 78, 26});
    batteryButton_->setFrame({width_ - 318, 3, 62, 26});
    volumeButton_->setFrame({width_ - 372, 3, 50, 26});
    wifiButton_->setFrame({width_ - 430, 3, 54, 26});

    finderWindow_->setFrame({180, 90, 720, 420});
    dock_->setFrame({(width_ - 520) / 2.0, height_ - 92, 520, 72});
    dockLogo_->setFrame({16, 12, 48, 48});
    double dockX = 78;
    for (auto &icon : dockIcons_) {
        icon->setFrame({dockX, 12, 52, 48});
        dockX += 64;
    }
    dockLens_->setLensGeometry({104, 36}, {56, 56}, {78, 78});

    aboutPanel_->setFrame({(width_ - 420) / 2.0, (height_ - 320) / 2.0, 420, 320});
    aboutLogo_->setFrame({160, 28, 100, 100});
    if (aboutPanel_->contentView()->subviews().size() >= 5) {
        aboutPanel_->contentView()->subviews()[1]->setFrame({40, 140, 340, 36});
        aboutPanel_->contentView()->subviews()[2]->setFrame({40, 180, 340, 22});
        aboutPanel_->contentView()->subviews()[3]->setFrame({40, 208, 340, 22});
        aboutPanel_->contentView()->subviews()[4]->setFrame({140, 256, 140, 36});
    }

    controlCenter_->setFrame({width_ - 340, 40, 320, 280});
    if (controlCenter_->contentView()->subviews().size() >= 6) {
        controlCenter_->contentView()->subviews()[0]->setFrame({20, 16, 200, 24});
        controlCenter_->contentView()->subviews()[1]->setFrame({20, 60, 80, 20});
        wifiSwitch_->setFrame({230, 54, 60, 32});
        controlCenter_->contentView()->subviews()[3]->setFrame({20, 110, 80, 20});
        volumeSlider_->setFrame({20, 136, 280, 32});
        controlCenter_->contentView()->subviews()[5]->setFrame({20, 190, 280, 36});
    }

    spotlight_->setFrame({(width_ - 560) / 2.0, 120, 560, 88});
    if (spotlight_->contentView()->subviews().size() >= 2) {
        spotlight_->contentView()->subviews()[0]->setFrame({20, 16, 520, 24});
        spotlight_->contentView()->subviews()[1]->setFrame({20, 46, 520, 22});
    }

    notificationCenter_->setFrame({width_ - 340, 40, 320, 420});
    if (notificationCenter_->contentView()->subviews().size() >= 2) {
        notificationCenter_->contentView()->subviews()[0]->setFrame({20, 16, 280, 24});
        notificationCenter_->contentView()->subviews()[1]->setFrame({20, 52, 280, 64});
    }

    loginPanel_->setFrame({(width_ - 360) / 2.0, (height_ - 340) / 2.0, 360, 340});
    loginLogo_->setFrame({130, 28, 100, 100});
    if (loginPanel_->contentView()->subviews().size() >= 4) {
        loginPanel_->contentView()->subviews()[1]->setFrame({40, 140, 280, 34});
        loginPanel_->contentView()->subviews()[2]->setFrame({40, 180, 280, 22});
        loginPanel_->contentView()->subviews()[3]->setFrame({100, 230, 160, 36});
    }

    lockPanel_->setFrame({(width_ - 360) / 2.0, (height_ - 280) / 2.0, 360, 280});
    lockLogo_->setFrame({130, 28, 100, 100});
    if (lockPanel_->contentView()->subviews().size() >= 3) {
        lockPanel_->contentView()->subviews()[1]->setFrame({40, 146, 280, 28});
        lockPanel_->contentView()->subviews()[2]->setFrame({100, 200, 160, 36});
    }

    applySceneVisibility();
    window_->layoutIfNeeded();
}

void DesktopShell::applySceneVisibility() {
    const bool desktopChrome = sceneMode_ != ShellScene::Login && sceneMode_ != ShellScene::Lock;
    menuBar_->setHidden(!desktopChrome);
    dock_->setHidden(!desktopChrome);
    finderWindow_->setHidden(!desktopChrome);
    notificationCenter_->setHidden(sceneMode_ != ShellScene::Desktop);
    aboutPanel_->setHidden(sceneMode_ != ShellScene::About);
    controlCenter_->setHidden(sceneMode_ != ShellScene::ControlCenter);
    spotlight_->setHidden(sceneMode_ != ShellScene::Spotlight);
    loginPanel_->setHidden(sceneMode_ != ShellScene::Login);
    lockPanel_->setHidden(sceneMode_ != ShellScene::Lock);
}

void DesktopShell::showScene(ShellScene scene) {
    sceneMode_ = scene;
    applySceneVisibility();
}

void DesktopShell::update(double timestamp) {
    scene_->update(timestamp);
    const auto now = std::chrono::system_clock::now();
    const std::time_t t = std::chrono::system_clock::to_time_t(now);
    std::tm local {};
    localtime_r(&t, &local);
    char buffer[64];
    std::strftime(buffer, sizeof(buffer), "%a %-I:%M %p", &local);
    clockLabel_->setText(buffer);
}
} // namespace openmacos
