#include "shell/DesktopShell.h"

#include "UiUi/Configuration/BehaviorSettings/BehaviorSettings.h"
#include "UiUi/Traits/TraitCollection.h"
#include "UiUi/Views/SegmentedControl/SegmentedControl.h"
#include "UiUi/VisualEffects/GlassEffect.h"

#include <chrono>
#include <cmath>
#include <ctime>
#include <algorithm>
#include <filesystem>
#include <functional>
#include <string>

namespace openmacos {
namespace {

uiui::Color rgb(float r, float g, float b, float a = 1) {
    return uiui::Color(r, g, b, a);
}

std::filesystem::path assetPath(const std::string &root, const std::string &relative) {
    return std::filesystem::path(root) / relative;
}

constexpr double kDockIcon = 52;
constexpr double kDockGap = 62;
constexpr double kDockPad = 16;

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
    traits.userInterfaceStyle = uiui::UserInterfaceStyle::Light;
    traits.displayScale = 1;
    traits.userInterfaceIdiom = uiui::UserInterfaceIdiom::Mac;
    scene_->setTraitCollection(traits);
    uiui::Application::setBaseFallbackTraitCollection(traits);

    loadLogo();
    build();
    resize(width_, height_);
}

std::shared_ptr<const uiui::Image> DesktopShell::loadImage(const std::string &relative) {
    return uiui::Image::fromFile(assetPath(assetRoot_, relative), 1);
}

bool DesktopShell::loadLogo() {
    logo_ = loadImage("logo/png/openmacos-256.png");
    return static_cast<bool>(logo_);
}

std::shared_ptr<uiui::Label> DesktopShell::makeLabel(const std::string &text, double size, uiui::Color color, bool bold) {
    auto label = std::make_shared<uiui::Label>();
    label->setText(text);
    label->setFont(bold ? uiui::Font::boldSystemFont(size) : uiui::Font::systemFont(size));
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
        configuration.backgroundColor = rgb(0.20f, 0.48f, 0.96f, 1);
        configuration.cornerRadius = 8;
        button->setConfiguration(configuration);
    } else {
        button->setTitleColor(rgb(0.12f, 0.12f, 0.14f));
    }
    button->setAction([action](std::shared_ptr<uiui::Control>) { action(); });
    return button;
}

void DesktopShell::stylePanel(const std::shared_ptr<uiui::View> &view, double radius) {
    view->setClipsToBounds(true);
    view->layer()->setCornerRadius(radius);
    view->layer()->setShadowOpacity(0.28f);
    view->layer()->setShadowRadius(18);
    view->layer()->setShadowOffset({0, 8});
    view->layer()->setShadowColor(ipr::Color{0, 0, 0, 0.28f});
}

std::shared_ptr<uiui::VisualEffectView> DesktopShell::makeGlass(double radius, bool clear) {
    auto glass = uiui::GlassEffect::effectWithStyle(clear ? uiui::GlassEffectStyle::Clear : uiui::GlassEffectStyle::Regular);
    glass->setInteractive(true);
    glass->setTintColor(rgb(1.0f, 1.0f, 1.0f, clear ? 0.18f : 0.28f));
    auto view = std::make_shared<uiui::VisualEffectView>(glass);
    view->setContinuousCornerRadius(radius);
    view->setBackgroundColor(rgb(1.0f, 1.0f, 1.0f, clear ? 0.16f : 0.28f));
    stylePanel(view, radius);
    return view;
}

std::shared_ptr<uiui::ImageView> DesktopShell::makeIcon(const std::string &name) {
    auto view = std::make_shared<uiui::ImageView>(loadImage("icons/" + name + ".png"));
    view->setClipsToBounds(false);
    return view;
}

void DesktopShell::build() {
    auto root = window_;
    root->setBackgroundColor(rgb(0.85f, 0.47f, 0.35f, 1));

    wallpaper_ = std::make_shared<uiui::ImageView>(loadImage("wallpaper/openmacos-desktop.png"));
    root->addSubview(wallpaper_);

    auto addDesktopIcon = [&](const std::string &icon, const std::string &title) {
        auto wrap = std::make_shared<uiui::View>();
        auto image = makeIcon(icon);
        auto label = makeLabel(title, 12, rgb(1, 1, 1), true);
        label->setTextAlignment(uiui::TextAlignment::Center);
        wrap->addSubview(image);
        wrap->addSubview(label);
        image->setFrame({10, 0, 64, 64});
        label->setFrame({0, 68, 84, 32});
        root->addSubview(wrap);
        return wrap;
    };
    desktopIconDisk_ = addDesktopIcon("disk", "OpenMac HD");
    desktopIconDocs_ = addDesktopIcon("documents", "Documents");

    menuBar_ = makeGlass(0);
    menuBar_->setBackgroundColor(rgb(0.96f, 0.90f, 0.86f, 0.58f));
    menuBar_->layer()->setShadowOpacity(0.08f);
    menuBar_->layer()->setCornerRadius(0);
    root->addSubview(menuBar_);
    menuLogo_ = std::make_shared<uiui::ImageView>(logo_);
    menuBar_->contentView()->addSubview(menuLogo_);
    menuTitle_ = makeLabel("Finder", 13, rgb(0.08f, 0.08f, 0.10f), true);
    menuBar_->contentView()->addSubview(menuTitle_);
    for (const char *item : {"File", "Edit", "View", "Go", "Window", "Help"}) {
        auto label = makeLabel(item, 13, rgb(0.12f, 0.12f, 0.14f));
        menuItems_.push_back(label);
        menuBar_->contentView()->addSubview(label);
    }
    volumeIcon_ = makeIcon("status-volume");
    batteryIcon_ = makeIcon("status-battery");
    searchIcon_ = makeIcon("status-search");
    volumeButton_ = makeButton("", [this] { showScene(ShellScene::ControlCenter); });
    batteryButton_ = makeButton("", [this] { showScene(ShellScene::ControlCenter); });
    spotlightButton_ = makeButton("", [this] { showScene(ShellScene::Spotlight); });
    wifiButton_ = makeButton("", [this] { showScene(ShellScene::ControlCenter); });
    controlButton_ = makeButton("", [this] { showScene(ShellScene::ControlCenter); });
    notifyButton_ = makeButton("", [this] { showScene(ShellScene::Notifications); });
    clockLabel_ = makeLabel("Thu, Dec 24  7:20 AM", 13, rgb(0.10f, 0.10f, 0.12f));
    menuBar_->contentView()->addSubview(volumeIcon_);
    menuBar_->contentView()->addSubview(batteryIcon_);
    menuBar_->contentView()->addSubview(searchIcon_);
    menuBar_->contentView()->addSubview(volumeButton_);
    menuBar_->contentView()->addSubview(batteryButton_);
    menuBar_->contentView()->addSubview(spotlightButton_);
    menuBar_->contentView()->addSubview(wifiButton_);
    menuBar_->contentView()->addSubview(controlButton_);
    menuBar_->contentView()->addSubview(notifyButton_);
    menuBar_->contentView()->addSubview(clockLabel_);

    finderWindow_ = makeGlass(12);
    finderWindow_->setBackgroundColor(rgb(0.96f, 0.96f, 0.97f, 0.78f));
    root->addSubview(finderWindow_);
    auto closeDot = std::make_shared<uiui::View>();
    auto minDot = std::make_shared<uiui::View>();
    auto zoomDot = std::make_shared<uiui::View>();
    closeDot->setBackgroundColor(rgb(1.0f, 0.38f, 0.35f));
    minDot->setBackgroundColor(rgb(1.0f, 0.76f, 0.24f));
    zoomDot->setBackgroundColor(rgb(0.30f, 0.80f, 0.38f));
    closeDot->layer()->setCornerRadius(6);
    minDot->layer()->setCornerRadius(6);
    zoomDot->layer()->setCornerRadius(6);
    auto finderTitle = makeLabel("Finder", 13, rgb(0.18f, 0.18f, 0.20f), true);
    finderTitle->setTextAlignment(uiui::TextAlignment::Center);
    auto toolbar = std::make_shared<uiui::View>();
    toolbar->setBackgroundColor(rgb(0.93f, 0.93f, 0.94f, 0.55f));
    auto back = makeLabel("‹", 20, rgb(0.28f, 0.28f, 0.32f));
    auto forward = makeLabel("›", 20, rgb(0.62f, 0.62f, 0.66f));
    auto iconsMode = makeLabel("Icons", 13, rgb(0.12f, 0.12f, 0.14f), true);
    auto listMode = makeLabel("List", 13, rgb(0.28f, 0.28f, 0.32f));
    auto columnsMode = makeLabel("Columns", 13, rgb(0.28f, 0.28f, 0.32f));
    toolbar->addSubview(back);
    toolbar->addSubview(forward);
    toolbar->addSubview(iconsMode);
    toolbar->addSubview(listMode);
    toolbar->addSubview(columnsMode);
    auto sidebar = makeGlass(0);
    sidebar->setBackgroundColor(rgb(0.93f, 0.93f, 0.94f, 0.62f));
    sidebar->layer()->setShadowOpacity(0);
    sidebar->layer()->setCornerRadius(0);
    const char *places[] = {"Recents", "Applications", "Desktop", "Documents", "Downloads", "Pictures", "Music"};
    for (const char *place : places) {
        sidebar->contentView()->addSubview(makeLabel(place, 13, rgb(0.16f, 0.16f, 0.18f)));
    }
    auto files = std::make_shared<uiui::View>();
    const std::vector<std::pair<std::string, std::string>> items = {
        {"folder", "Applications"},
        {"folder", "Desktop"},
        {"folder", "Documents"},
        {"folder", "Downloads"},
        {"folder", "Pictures"},
        {"folder", "Music"},
        {"disk", "OpenMac HD"},
        {"textedit", "Notes"},
    };
    for (const auto &item : items) {
        auto cell = std::make_shared<uiui::View>();
        auto icon = makeIcon(item.first);
        auto label = makeLabel(item.second, 12, rgb(0.16f, 0.16f, 0.18f));
        label->setTextAlignment(uiui::TextAlignment::Center);
        cell->addSubview(icon);
        cell->addSubview(label);
        files->addSubview(cell);
    }
    finderWindow_->contentView()->addSubview(closeDot);
    finderWindow_->contentView()->addSubview(minDot);
    finderWindow_->contentView()->addSubview(zoomDot);
    finderWindow_->contentView()->addSubview(finderTitle);
    finderWindow_->contentView()->addSubview(toolbar);
    finderWindow_->contentView()->addSubview(sidebar);
    finderWindow_->contentView()->addSubview(files);

    dock_ = makeGlass(30, true);
    dock_->setBackgroundColor(rgb(1.0f, 1.0f, 1.0f, 0.22f));
    dock_->setClipsToBounds(false);
    dock_->layer()->setShadowOpacity(0.34f);
    root->addSubview(dock_);
    dockHoverGlow_ = makeGlass(28, true);
    dockHoverGlow_->setBackgroundColor(rgb(1.0f, 1.0f, 1.0f, 0.22f));
    dockHoverGlow_->layer()->setShadowOpacity(0);
    dockHoverGlow_->setHidden(true);
    dock_->contentView()->addSubview(dockHoverGlow_);
    for (const char *name : {"finder", "textedit", "calendar", "contacts", "settings", "terminal", "activity", "ghostty", "chrome", "word"}) {
        auto icon = makeIcon(name);
        dockIcons_.push_back(icon);
        dock_->contentView()->addSubview(icon);
        auto dot = std::make_shared<uiui::View>();
        dot->setBackgroundColor(rgb(0.18f, 0.18f, 0.20f, 0.72f));
        dot->layer()->setCornerRadius(2);
        dot->setHidden(std::string(name) != "finder");
        dockDots_.push_back(dot);
        dock_->contentView()->addSubview(dot);
    }
    dockSeparator_ = std::make_shared<uiui::View>();
    dockSeparator_->setBackgroundColor(rgb(0.35f, 0.28f, 0.24f, 0.28f));
    dock_->contentView()->addSubview(dockSeparator_);
    dockTrash_ = makeIcon("trash");
    dock_->contentView()->addSubview(dockTrash_);
    dockLens_ = std::make_shared<uiui::LiquidLensView>(uiui::LiquidLensStyle::Large);
    dock_->contentView()->addSubview(dockLens_);

    aboutPanel_ = makeGlass(18);
    aboutPanel_->setBackgroundColor(rgb(0.97f, 0.96f, 0.95f, 0.72f));
    root->addSubview(aboutPanel_);
    aboutLogo_ = std::make_shared<uiui::ImageView>(logo_);
    aboutPanel_->contentView()->addSubview(aboutLogo_);
    auto aboutTitle = makeLabel("OpenMacOS", 28, rgb(0.10f, 0.10f, 0.12f), true);
    aboutTitle->setTextAlignment(uiui::TextAlignment::Center);
    auto aboutSub = makeLabel("Liquid Glass Desktop", 14, rgb(0.28f, 0.28f, 0.32f));
    aboutSub->setTextAlignment(uiui::TextAlignment::Center);
    auto aboutBody = makeLabel("Independent Darwin desktop for macOS apps", 13, rgb(0.36f, 0.36f, 0.40f));
    aboutBody->setTextAlignment(uiui::TextAlignment::Center);
    aboutPanel_->contentView()->addSubview(aboutTitle);
    aboutPanel_->contentView()->addSubview(aboutSub);
    aboutPanel_->contentView()->addSubview(aboutBody);
    aboutPanel_->contentView()->addSubview(makeButton("Close", [this] { showScene(ShellScene::Desktop); }, true));

    controlCenter_ = makeGlass(24, true);
    controlCenter_->setBackgroundColor(rgb(1.0f, 1.0f, 1.0f, 0.30f));
    controlCenter_->layer()->setShadowOpacity(0.36f);
    root->addSubview(controlCenter_);
    controlCenter_->contentView()->addSubview(makeLabel("Control Center", 18, rgb(0.10f, 0.10f, 0.12f), true));
    auto wifiTile = makeGlass(16, true);
    wifiTile->setBackgroundColor(rgb(1.0f, 1.0f, 1.0f, 0.22f));
    wifiTile->layer()->setShadowOpacity(0);
    wifiSwitch_ = std::make_shared<uiui::Switch>();
    wifiSwitch_->setOn(true, false);
    wifiTile->contentView()->addSubview(makeLabel("Wi-Fi", 13, rgb(0.10f, 0.10f, 0.12f), true));
    wifiTile->contentView()->addSubview(makeLabel("OpenMac Lab", 12, rgb(0.32f, 0.32f, 0.36f)));
    wifiTile->contentView()->addSubview(wifiSwitch_);
    auto volumeTile = makeGlass(16, true);
    volumeTile->setBackgroundColor(rgb(1.0f, 1.0f, 1.0f, 0.22f));
    volumeTile->layer()->setShadowOpacity(0);
    volumeSlider_ = std::make_shared<uiui::Slider>();
    volumeSlider_->setValue(0.72f);
    volumeTile->contentView()->addSubview(makeLabel("Sound", 13, rgb(0.10f, 0.10f, 0.12f), true));
    volumeTile->contentView()->addSubview(volumeSlider_);
    auto displayTile = makeGlass(16, true);
    displayTile->setBackgroundColor(rgb(1.0f, 1.0f, 1.0f, 0.22f));
    displayTile->layer()->setShadowOpacity(0);
    brightnessSlider_ = std::make_shared<uiui::Slider>();
    brightnessSlider_->setValue(0.64f);
    displayTile->contentView()->addSubview(makeLabel("Display", 13, rgb(0.10f, 0.10f, 0.12f), true));
    displayTile->contentView()->addSubview(brightnessSlider_);
    auto appearance = makeGlass(16, true);
    appearance->setBackgroundColor(rgb(1.0f, 1.0f, 1.0f, 0.22f));
    appearance->layer()->setShadowOpacity(0);
    auto lightMode = makeLabel("Light", 13, rgb(0.10f, 0.10f, 0.12f), true);
    auto darkMode = makeLabel("Dark", 13, rgb(0.28f, 0.28f, 0.32f));
    auto autoMode = makeLabel("Auto", 13, rgb(0.28f, 0.28f, 0.32f));
    lightMode->setTextAlignment(uiui::TextAlignment::Center);
    darkMode->setTextAlignment(uiui::TextAlignment::Center);
    autoMode->setTextAlignment(uiui::TextAlignment::Center);
    appearance->contentView()->addSubview(lightMode);
    appearance->contentView()->addSubview(darkMode);
    appearance->contentView()->addSubview(autoMode);
    controlCenter_->contentView()->addSubview(wifiTile);
    controlCenter_->contentView()->addSubview(displayTile);
    controlCenter_->contentView()->addSubview(volumeTile);
    controlCenter_->contentView()->addSubview(appearance);

    spotlight_ = makeGlass(16);
    spotlight_->setBackgroundColor(rgb(0.98f, 0.97f, 0.96f, 0.78f));
    root->addSubview(spotlight_);
    spotlight_->contentView()->addSubview(makeLabel("Spotlight Search", 18, rgb(0.10f, 0.10f, 0.12f), true));
    spotlight_->contentView()->addSubview(makeLabel("Finder     Terminal     Chrome     Word     About OpenMacOS", 13, rgb(0.32f, 0.32f, 0.36f)));

    notificationCenter_ = makeGlass(18);
    notificationCenter_->setBackgroundColor(rgb(0.97f, 0.95f, 0.93f, 0.70f));
    root->addSubview(notificationCenter_);
    notificationCenter_->contentView()->addSubview(makeLabel("Notifications", 18, rgb(0.10f, 0.10f, 0.12f), true));
    auto card1 = makeGlass(14);
    card1->layer()->setShadowOpacity(0);
    card1->contentView()->addSubview(makeLabel("OpenMacOS", 13, rgb(0.10f, 0.10f, 0.12f), true));
    card1->contentView()->addSubview(makeLabel("Liquid Glass desktop is ready.", 12, rgb(0.32f, 0.32f, 0.36f)));
    auto card2 = makeGlass(14);
    card2->layer()->setShadowOpacity(0);
    card2->contentView()->addSubview(makeLabel("Finder", 13, rgb(0.10f, 0.10f, 0.12f), true));
    card2->contentView()->addSubview(makeLabel("Documents folder is available.", 12, rgb(0.32f, 0.32f, 0.36f)));
    notificationCenter_->contentView()->addSubview(card1);
    notificationCenter_->contentView()->addSubview(card2);

    loginPanel_ = makeGlass(20);
    loginPanel_->setBackgroundColor(rgb(0.97f, 0.96f, 0.95f, 0.74f));
    root->addSubview(loginPanel_);
    loginLogo_ = std::make_shared<uiui::ImageView>(logo_);
    loginPanel_->contentView()->addSubview(loginLogo_);
    auto loginTitle = makeLabel("OpenMacOS", 28, rgb(0.10f, 0.10f, 0.12f), true);
    loginTitle->setTextAlignment(uiui::TextAlignment::Center);
    auto loginHint = makeLabel("Enter password", 13, rgb(0.32f, 0.32f, 0.36f));
    loginHint->setTextAlignment(uiui::TextAlignment::Center);
    auto password = makeGlass(10);
    password->layer()->setShadowOpacity(0);
    password->contentView()->addSubview(makeLabel("••••••••", 16, rgb(0.16f, 0.16f, 0.18f)));
    loginPanel_->contentView()->addSubview(loginTitle);
    loginPanel_->contentView()->addSubview(loginHint);
    loginPanel_->contentView()->addSubview(password);
    loginPanel_->contentView()->addSubview(makeButton("Continue", [this] { showScene(ShellScene::Desktop); }, true));

    lockPanel_ = makeGlass(20);
    lockPanel_->setBackgroundColor(rgb(0.97f, 0.96f, 0.95f, 0.74f));
    root->addSubview(lockPanel_);
    lockLogo_ = std::make_shared<uiui::ImageView>(logo_);
    lockPanel_->contentView()->addSubview(lockLogo_);
    auto lockTitle = makeLabel("OpenMacOS is locked", 22, rgb(0.10f, 0.10f, 0.12f), true);
    lockTitle->setTextAlignment(uiui::TextAlignment::Center);
    lockPanel_->contentView()->addSubview(lockTitle);
    lockPanel_->contentView()->addSubview(makeButton("Unlock", [this] { showScene(ShellScene::Desktop); }, true));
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
    desktopIconDisk_->setFrame({width_ - 120, 48, 84, 104});
    desktopIconDocs_->setFrame({width_ - 120, 164, 84, 104});

    menuBar_->setFrame({0, 0, width_, 24});
    menuLogo_->setFrame({8, 3, 18, 18});
    menuTitle_->setFrame({32, 3, 58, 18});
    const double menuWidths[] = {36, 38, 40, 30, 62, 40};
    double x = 98;
    for (size_t i = 0; i < menuItems_.size(); ++i) {
        const double width = i < 6 ? menuWidths[i] : 40;
        menuItems_[i]->setFrame({x, 3, width, 18});
        x += width + 14;
    }
    clockLabel_->setFrame({width_ - 168, 3, 158, 18});
    searchIcon_->setFrame({width_ - 196, 4, 16, 16});
    batteryIcon_->setFrame({width_ - 224, 4, 16, 16});
    volumeIcon_->setFrame({width_ - 252, 4, 16, 16});
    spotlightButton_->setFrame({width_ - 200, 0, 24, 24});
    batteryButton_->setFrame({width_ - 228, 0, 24, 24});
    volumeButton_->setFrame({width_ - 256, 0, 24, 24});
    wifiButton_->setFrame({width_ - 256, 0, 1, 1});
    controlButton_->setFrame({width_ - 228, 0, 1, 1});
    notifyButton_->setFrame({width_ - 176, 0, 176, 24});

    finderWindow_->setFrame({148, 64, 860, 520});
    auto finderKids = finderWindow_->contentView()->subviews();
    if (finderKids.size() >= 7) {
        finderKids[0]->setFrame({14, 12, 12, 12});
        finderKids[1]->setFrame({32, 12, 12, 12});
        finderKids[2]->setFrame({50, 12, 12, 12});
        finderKids[3]->setFrame({300, 8, 260, 20});
        finderKids[4]->setFrame({0, 36, 860, 36});
        auto tools = finderKids[4]->subviews();
        if (tools.size() >= 5) {
            tools[0]->setFrame({16, 6, 20, 24});
            tools[1]->setFrame({40, 6, 20, 24});
            tools[2]->setFrame({78, 8, 44, 20});
            tools[3]->setFrame({128, 8, 36, 20});
            tools[4]->setFrame({170, 8, 70, 20});
        }
        finderKids[5]->setFrame({0, 72, 196, 448});
        if (auto sidebar = std::dynamic_pointer_cast<uiui::VisualEffectView>(finderKids[5])) {
            auto labels = sidebar->contentView()->subviews();
            for (size_t i = 0; i < labels.size(); ++i) {
                labels[i]->setFrame({16, 14 + static_cast<double>(i) * 30, 164, 22});
            }
        }
        finderKids[6]->setFrame({208, 84, 636, 420});
        auto cells = finderKids[6]->subviews();
        for (size_t i = 0; i < cells.size(); ++i) {
            const double cx = 16 + (i % 4) * 152;
            const double cy = 12 + (i / 4) * 140;
            cells[i]->setFrame({cx, cy, 132, 124});
            auto parts = cells[i]->subviews();
            if (parts.size() >= 2) {
                parts[0]->setFrame({30, 4, 72, 72});
                parts[1]->setFrame({0, 82, 132, 22});
            }
        }
    }

    const double dockW = kDockPad * 2 + dockIcons_.size() * kDockGap + 28 + kDockIcon;
    dock_->setFrame({(width_ - dockW) / 2.0, height_ - 88, dockW, 70});
    layoutDock(false);

    aboutPanel_->setFrame({(width_ - 400) / 2.0, (height_ - 340) / 2.0, 400, 340});
    aboutLogo_->setFrame({150, 28, 100, 100});
    if (aboutPanel_->contentView()->subviews().size() >= 5) {
        aboutPanel_->contentView()->subviews()[1]->setFrame({30, 140, 340, 36});
        aboutPanel_->contentView()->subviews()[2]->setFrame({30, 180, 340, 22});
        aboutPanel_->contentView()->subviews()[3]->setFrame({30, 208, 340, 22});
        aboutPanel_->contentView()->subviews()[4]->setFrame({130, 262, 140, 38});
    }

    controlCenter_->setFrame({width_ - 360, 32, 340, 404});
    if (controlCenter_->contentView()->subviews().size() >= 5) {
        controlCenter_->contentView()->subviews()[0]->setFrame({20, 16, 220, 24});
        controlCenter_->contentView()->subviews()[1]->setFrame({16, 52, 308, 78});
        if (auto tile = std::dynamic_pointer_cast<uiui::VisualEffectView>(controlCenter_->contentView()->subviews()[1])) {
            auto kids = tile->contentView()->subviews();
            if (kids.size() >= 3) {
                kids[0]->setFrame({16, 14, 160, 20});
                kids[1]->setFrame({16, 38, 160, 18});
                kids[2]->setFrame({230, 22, 60, 32});
            }
        }
        auto layoutSliderTile = [](const std::shared_ptr<uiui::View> &tileView, double y) {
            tileView->setFrame({16, y, 308, 88});
            if (auto tile = std::dynamic_pointer_cast<uiui::VisualEffectView>(tileView)) {
                auto kids = tile->contentView()->subviews();
                if (kids.size() >= 2) {
                    kids[0]->setFrame({16, 12, 160, 20});
                    kids[1]->setFrame({16, 42, 276, 32});
                }
            }
        };
        layoutSliderTile(controlCenter_->contentView()->subviews()[2], 142);
        layoutSliderTile(controlCenter_->contentView()->subviews()[3], 242);
        controlCenter_->contentView()->subviews()[4]->setFrame({16, 342, 308, 46});
        if (auto tile = std::dynamic_pointer_cast<uiui::VisualEffectView>(controlCenter_->contentView()->subviews()[4])) {
            auto kids = tile->contentView()->subviews();
            if (kids.size() >= 3) {
                kids[0]->setFrame({8, 12, 96, 22});
                kids[1]->setFrame({106, 12, 96, 22});
                kids[2]->setFrame({204, 12, 96, 22});
            }
        }
    }

    spotlight_->setFrame({(width_ - 620) / 2.0, 88, 620, 96});
    if (spotlight_->contentView()->subviews().size() >= 2) {
        spotlight_->contentView()->subviews()[0]->setFrame({22, 16, 560, 26});
        spotlight_->contentView()->subviews()[1]->setFrame({22, 50, 576, 24});
    }

    notificationCenter_->setFrame({width_ - 360, 32, 340, 280});
    if (notificationCenter_->contentView()->subviews().size() >= 3) {
        notificationCenter_->contentView()->subviews()[0]->setFrame({20, 16, 280, 24});
        notificationCenter_->contentView()->subviews()[1]->setFrame({16, 52, 308, 92});
        notificationCenter_->contentView()->subviews()[2]->setFrame({16, 156, 308, 92});
        for (int i = 1; i <= 2; ++i) {
            if (auto card = std::dynamic_pointer_cast<uiui::VisualEffectView>(notificationCenter_->contentView()->subviews()[i])) {
                auto kids = card->contentView()->subviews();
                if (kids.size() >= 2) {
                    kids[0]->setFrame({16, 14, 270, 20});
                    kids[1]->setFrame({16, 40, 270, 36});
                }
            }
        }
    }

    loginPanel_->setFrame({(width_ - 380) / 2.0, (height_ - 400) / 2.0, 380, 400});
    loginLogo_->setFrame({140, 28, 100, 100});
    if (loginPanel_->contentView()->subviews().size() >= 5) {
        loginPanel_->contentView()->subviews()[1]->setFrame({30, 140, 320, 36});
        loginPanel_->contentView()->subviews()[2]->setFrame({30, 180, 320, 22});
        loginPanel_->contentView()->subviews()[3]->setFrame({50, 220, 280, 44});
        if (auto field = std::dynamic_pointer_cast<uiui::VisualEffectView>(loginPanel_->contentView()->subviews()[3])) {
            if (!field->contentView()->subviews().empty()) {
                field->contentView()->subviews()[0]->setFrame({16, 10, 240, 24});
            }
        }
        loginPanel_->contentView()->subviews()[4]->setFrame({110, 286, 160, 40});
    }

    lockPanel_->setFrame({(width_ - 380) / 2.0, (height_ - 320) / 2.0, 380, 320});
    lockLogo_->setFrame({140, 32, 100, 100});
    if (lockPanel_->contentView()->subviews().size() >= 3) {
        lockPanel_->contentView()->subviews()[1]->setFrame({30, 150, 320, 30});
        lockPanel_->contentView()->subviews()[2]->setFrame({110, 210, 160, 40});
    }

    applySceneVisibility();
    window_->layoutIfNeeded();
}

uiui::AnimationOptions springFromCurrentState() {
    return uiui::AnimationOptions(uiui::AnimationCurve::EaseInOut, 1, false, false, false, true);
}

void DesktopShell::animatePanel(const std::shared_ptr<uiui::View> &panel, bool visible, bool &presented) {
    if (!panel) {
        return;
    }
    if (presented == visible) {
        if (!visible) {
            panel->setHidden(true);
        }
        return;
    }
    presented = visible;
    if (visible) {
        uiui::View::performWithoutAnimation([panel] {
            panel->setHidden(false);
            panel->setAlpha(0);
            panel->setTransform(ipr::Transform3D::translation(16, -22).scaled(0.82, 0.82));
        });
        uiui::View::animateSpring(0.48, 0.58, 0.35, 0, springFromCurrentState(), [panel] {
            panel->setAlpha(1);
            panel->setTransform({});
        });
    } else {
        uiui::View::performWithoutAnimation([panel] {
            panel->setHidden(true);
            panel->setAlpha(1);
            panel->setTransform({});
        });
    }
}

void DesktopShell::applySceneVisibility() {
    const bool desktopChrome = sceneMode_ != ShellScene::Login && sceneMode_ != ShellScene::Lock;
    menuBar_->setHidden(!desktopChrome);
    dock_->setHidden(!desktopChrome);
    finderWindow_->setHidden(!desktopChrome);
    const bool desktopIcons = desktopChrome && sceneMode_ != ShellScene::ControlCenter &&
                              sceneMode_ != ShellScene::Notifications;
    desktopIconDisk_->setHidden(!desktopIcons);
    desktopIconDocs_->setHidden(!desktopIcons);
    animatePanel(notificationCenter_, sceneMode_ == ShellScene::Notifications, notificationPresented_);
    animatePanel(aboutPanel_, sceneMode_ == ShellScene::About, aboutPresented_);
    animatePanel(controlCenter_, sceneMode_ == ShellScene::ControlCenter, controlCenterPresented_);
    animatePanel(spotlight_, sceneMode_ == ShellScene::Spotlight, spotlightPresented_);
    loginPanel_->setHidden(sceneMode_ != ShellScene::Login);
    lockPanel_->setHidden(sceneMode_ != ShellScene::Lock);
}

void DesktopShell::layoutDock(bool animated) {
    const double dockW = kDockPad * 2 + dockIcons_.size() * kDockGap + 28 + kDockIcon;
    const double dockLeft = (width_ - dockW) / 2.0;
    const double dockTop = height_ - 88;
    const bool overDock = pointerY_ >= dockTop - 18 && pointerY_ <= dockTop + 78 &&
                          pointerX_ >= dockLeft - 8 && pointerX_ <= dockLeft + dockW + 8;
    int hovered = -1;
    if (overDock) {
        double best = 1e9;
        for (size_t i = 0; i < dockIcons_.size(); ++i) {
            const double cx = dockLeft + kDockPad + static_cast<double>(i) * kDockGap + kDockIcon / 2.0;
            const double dist = std::abs(pointerX_ - cx);
            if (dist < best) {
                best = dist;
                hovered = static_cast<int>(i);
            }
        }
    }
    hoveredDockIndex_ = hovered;

    auto applyIcons = [&] {
        double dockX = kDockPad;
        for (size_t i = 0; i < dockIcons_.size(); ++i) {
            double scale = 1.0;
            if (overDock) {
                const double cx = dockLeft + kDockPad + static_cast<double>(i) * kDockGap + kDockIcon / 2.0;
                const double dist = std::abs(pointerX_ - cx);
                const double falloff = std::max(0.0, 1.0 - dist / (kDockGap * 2.35));
                scale = 1.0 + 0.38 * falloff * falloff;
            }
            const double size = kDockIcon * scale;
            dockIcons_[i]->setFrame({dockX - (size - kDockIcon) / 2.0, 8 - (size - kDockIcon) * 0.9, size, size});
            dockX += kDockGap;
        }
        dockSeparator_->setFrame({dockX + 2, 16, 1, 38});
        dockTrash_->setFrame({dockX + 14, 8, kDockIcon, kDockIcon});
    };

    if (animated) {
        uiui::View::animateSpring(0.38, 0.70, 0, 0, springFromCurrentState(), applyIcons);
    } else {
        uiui::View::performWithoutAnimation(applyIcons);
    }

    if (hovered >= 0) {
        const double cx = kDockPad + hovered * kDockGap + kDockIcon / 2.0;
        dockHoverGlow_->setHidden(false);
        auto placeGlow = [&] {
            dockHoverGlow_->setFrame({cx - 32, 2, 64, 64});
            dockHoverGlow_->setAlpha(1);
        };
        if (animated) {
            uiui::View::animateSpring(0.34, 0.76, 0, 0, springFromCurrentState(), placeGlow);
        } else {
            uiui::View::performWithoutAnimation(placeGlow);
        }
        dockLens_->setHidden(false);
        dockLens_->setLensGeometry({cx, 34}, {58, 58}, {84, 84});
        dockLens_->setLifted(true, animated);
    } else {
        dockHoverGlow_->setHidden(true);
        dockLens_->setLensGeometry({kDockPad + 26, 34}, {56, 56}, {78, 78});
        dockLens_->setLifted(false, animated);
    }
}

void DesktopShell::hover(double x, double y) {
    pointerX_ = x;
    pointerY_ = y;
    layoutDock(true);
}

void DesktopShell::sendPointer(double x, double y, double timestamp, uiui::PointerPhase phase) {
    uiui::TouchesFrame frame;
    frame.timestamp = timestamp;
    uiui::TouchContact contact;
    contact.identifier = 1;
    contact.location = {x, y};
    contact.phase = phase;
    contact.kind = uiui::PointerKind::IndirectPointer;
    frame.contacts.push_back(contact);
    frame.buttonMask = phase == uiui::PointerPhase::Ended || phase == uiui::PointerPhase::Cancelled
                           ? uiui::EventButtonMask::None
                           : uiui::EventButtonMask::Primary;
    scene_->sendEvent(frame);
}

void DesktopShell::pointerBegan(double x, double y, double timestamp) {
    pointerDown_ = true;
    pointerX_ = x;
    pointerY_ = y;
    sendPointer(x, y, timestamp, uiui::PointerPhase::Began);
}

void DesktopShell::pointerMoved(double x, double y, double timestamp) {
    pointerX_ = x;
    pointerY_ = y;
    if (pointerDown_) {
        sendPointer(x, y, timestamp, uiui::PointerPhase::Moved);
        return;
    }
    uiui::HoverFrame hoverFrame;
    hoverFrame.location = {x, y};
    hoverFrame.timestamp = timestamp;
    scene_->dispatchHover(hoverFrame);
    hover(x, y);
}

void DesktopShell::pointerEnded(double x, double y, double timestamp) {
    sendPointer(x, y, timestamp, uiui::PointerPhase::Ended);
    pointerDown_ = false;
    pointerX_ = x;
    pointerY_ = y;
    hover(x, y);
}

float DesktopShell::volumeValue() const {
    return volumeSlider_ ? volumeSlider_->value() : 0;
}

float DesktopShell::brightnessValue() const {
    return brightnessSlider_ ? brightnessSlider_->value() : 0;
}

bool DesktopShell::controlCenterVisible() const {
    return controlCenter_ && !controlCenter_->isHidden() && controlCenter_->alpha() > 0.95;
}

bool DesktopShell::notificationCenterVisible() const {
    return notificationCenter_ && !notificationCenter_->isHidden() && notificationCenter_->alpha() > 0.95;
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
    std::strftime(buffer, sizeof(buffer), "%a, %b %-d  %-I:%M %p", &local);
    clockLabel_->setText(buffer);
}
} // namespace openmacos
