#include "shell/DesktopShell.h"

#include "UiUi/Configuration/BehaviorSettings/BehaviorSettings.h"
#include "UiUi/Traits/TraitCollection.h"
#include "UiUi/Views/SegmentedControl/SegmentedControl.h"
#include "UiUi/VisualEffects/GlassEffect.h"

#include <chrono>
#include <cmath>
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
        configuration.cornerRadius = 10;
        button->setConfiguration(configuration);
    } else {
        button->setTitleColor(rgb(0.96f, 0.98f, 1.0f));
    }
    button->setAction([action](std::shared_ptr<uiui::Control>) { action(); });
    return button;
}

void DesktopShell::stylePanel(const std::shared_ptr<uiui::View> &view, double radius) {
    view->setClipsToBounds(true);
    view->layer()->setCornerRadius(radius);
    view->layer()->setShadowOpacity(0.42f);
    view->layer()->setShadowRadius(22);
    view->layer()->setShadowOffset({0, 10});
    view->layer()->setShadowColor(ipr::Color{0, 0, 0, 0.45f});
}

std::shared_ptr<uiui::VisualEffectView> DesktopShell::makeGlass(double radius) {
    auto glass = uiui::GlassEffect::effectWithStyle(uiui::GlassEffectStyle::Regular);
    glass->setInteractive(true);
    auto view = std::make_shared<uiui::VisualEffectView>(glass);
    view->setContinuousCornerRadius(radius);
    view->setBackgroundColor(rgb(0.90f, 0.94f, 0.99f, 0.18f));
    stylePanel(view, radius);
    return view;
}

std::shared_ptr<uiui::ImageView> DesktopShell::makeIcon(const std::string &name) {
    auto view = std::make_shared<uiui::ImageView>(loadImage("icons/" + name + ".png"));
    view->setClipsToBounds(true);
    return view;
}

void DesktopShell::build() {
    auto root = window_;
    root->setBackgroundColor(rgb(0.04f, 0.07f, 0.14f, 1));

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
    desktopIconDocs_ = addDesktopIcon("finder", "Documents");

    menuBar_ = makeGlass(0);
    menuBar_->setBackgroundColor(rgb(0.08f, 0.11f, 0.18f, 0.42f));
    menuBar_->layer()->setShadowOpacity(0.12f);
    menuBar_->layer()->setCornerRadius(0);
    root->addSubview(menuBar_);
    menuLogo_ = std::make_shared<uiui::ImageView>(logo_);
    menuBar_->contentView()->addSubview(menuLogo_);
    menuTitle_ = makeLabel("OpenMacOS", 13, rgb(1, 1, 1), true);
    menuBar_->contentView()->addSubview(menuTitle_);
    for (const char *item : {"File", "Edit", "View", "Window", "Help"}) {
        auto label = makeLabel(item, 13, rgb(0.95f, 0.97f, 1.0f));
        menuItems_.push_back(label);
        menuBar_->contentView()->addSubview(label);
    }
    wifiButton_ = makeButton("Wi-Fi", [this] { showScene(ShellScene::ControlCenter); });
    volumeButton_ = makeButton("Vol", [this] { showScene(ShellScene::ControlCenter); });
    batteryButton_ = makeButton("100%", [this] { showScene(ShellScene::ControlCenter); });
    controlButton_ = makeButton("Control", [this] { showScene(ShellScene::ControlCenter); });
    spotlightButton_ = makeButton("Search", [this] { showScene(ShellScene::Spotlight); });
    notifyButton_ = makeButton("Alerts", [this] { showScene(ShellScene::Notifications); });
    clockLabel_ = makeLabel("Thu 9:41 AM", 13, rgb(0.97f, 0.98f, 1.0f), true);
    menuBar_->contentView()->addSubview(wifiButton_);
    menuBar_->contentView()->addSubview(volumeButton_);
    menuBar_->contentView()->addSubview(batteryButton_);
    menuBar_->contentView()->addSubview(controlButton_);
    menuBar_->contentView()->addSubview(spotlightButton_);
    menuBar_->contentView()->addSubview(notifyButton_);
    menuBar_->contentView()->addSubview(clockLabel_);

    finderWindow_ = makeGlass(18);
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
    auto finderTitle = makeLabel("Finder", 13, rgb(0.96f, 0.98f, 1), true);
    finderTitle->setTextAlignment(uiui::TextAlignment::Center);
    auto sidebar = makeGlass(14);
    sidebar->setBackgroundColor(rgb(0.94f, 0.96f, 0.99f, 0.42f));
    sidebar->layer()->setShadowOpacity(0);
    const char *places[] = {"Recents", "Applications", "Desktop", "Documents", "Downloads"};
    for (const char *place : places) {
        sidebar->contentView()->addSubview(makeLabel(place, 13, rgb(0.12f, 0.16f, 0.24f), true));
    }
    auto files = std::make_shared<uiui::View>();
    const std::vector<std::pair<std::string, std::string>> items = {
        {"finder", "Projects"},
        {"disk", "OpenMac HD"},
        {"word", "Notes"},
        {"chrome", "Browser"},
    };
    for (const auto &item : items) {
        auto cell = std::make_shared<uiui::View>();
        auto icon = makeIcon(item.first);
        auto label = makeLabel(item.second, 12, rgb(0.95f, 0.97f, 1));
        label->setTextAlignment(uiui::TextAlignment::Center);
        cell->addSubview(icon);
        cell->addSubview(label);
        files->addSubview(cell);
    }
    finderWindow_->contentView()->addSubview(closeDot);
    finderWindow_->contentView()->addSubview(minDot);
    finderWindow_->contentView()->addSubview(zoomDot);
    finderWindow_->contentView()->addSubview(finderTitle);
    finderWindow_->contentView()->addSubview(sidebar);
    finderWindow_->contentView()->addSubview(files);

    dock_ = makeGlass(26);
    root->addSubview(dock_);
    dockLogo_ = std::make_shared<uiui::ImageView>(logo_);
    dock_->contentView()->addSubview(dockLogo_);
    for (const char *name : {"finder", "ghostty", "chrome", "word", "about"}) {
        auto icon = makeIcon(name);
        dockIcons_.push_back(icon);
        dock_->contentView()->addSubview(icon);
        auto dot = std::make_shared<uiui::View>();
        dot->setBackgroundColor(rgb(1, 1, 1, 0.85f));
        dot->layer()->setCornerRadius(2);
        dockDots_.push_back(dot);
        dock_->contentView()->addSubview(dot);
    }
    dockSeparator_ = std::make_shared<uiui::View>();
    dockSeparator_->setBackgroundColor(rgb(1, 1, 1, 0.28f));
    dock_->contentView()->addSubview(dockSeparator_);
    dockTrash_ = makeIcon("trash");
    dock_->contentView()->addSubview(dockTrash_);
    dockLens_ = std::make_shared<uiui::LiquidLensView>(uiui::LiquidLensStyle::Large);
    dock_->contentView()->addSubview(dockLens_);

    aboutPanel_ = makeGlass(24);
    root->addSubview(aboutPanel_);
    aboutLogo_ = std::make_shared<uiui::ImageView>(logo_);
    aboutPanel_->contentView()->addSubview(aboutLogo_);
    auto aboutTitle = makeLabel("OpenMacOS", 28, rgb(1, 1, 1), true);
    aboutTitle->setTextAlignment(uiui::TextAlignment::Center);
    auto aboutSub = makeLabel("Liquid Glass Desktop", 14, rgb(0.84f, 0.90f, 0.98f));
    aboutSub->setTextAlignment(uiui::TextAlignment::Center);
    auto aboutBody = makeLabel("Independent Darwin desktop for macOS apps", 13, rgb(0.76f, 0.84f, 0.92f));
    aboutBody->setTextAlignment(uiui::TextAlignment::Center);
    aboutPanel_->contentView()->addSubview(aboutTitle);
    aboutPanel_->contentView()->addSubview(aboutSub);
    aboutPanel_->contentView()->addSubview(aboutBody);
    aboutPanel_->contentView()->addSubview(makeButton("Close", [this] { showScene(ShellScene::Desktop); }, true));

    controlCenter_ = makeGlass(24);
    root->addSubview(controlCenter_);
    controlCenter_->contentView()->addSubview(makeLabel("Control Center", 18, rgb(1, 1, 1), true));
    auto wifiTile = makeGlass(16);
    wifiTile->layer()->setShadowOpacity(0);
    wifiSwitch_ = std::make_shared<uiui::Switch>();
    wifiSwitch_->setOn(true, false);
    wifiTile->contentView()->addSubview(makeLabel("Wi-Fi", 13, rgb(1, 1, 1), true));
    wifiTile->contentView()->addSubview(makeLabel("OpenMac Lab", 12, rgb(0.82f, 0.88f, 0.96f)));
    wifiTile->contentView()->addSubview(wifiSwitch_);
    auto volumeTile = makeGlass(16);
    volumeTile->layer()->setShadowOpacity(0);
    volumeSlider_ = std::make_shared<uiui::Slider>();
    volumeSlider_->setValue(0.72f);
    volumeTile->contentView()->addSubview(makeLabel("Sound", 13, rgb(1, 1, 1), true));
    volumeTile->contentView()->addSubview(volumeSlider_);
    auto appearance = std::make_shared<uiui::SegmentedControl>();
    appearance->setSegments({{.title = "Light"}, {.title = "Dark"}, {.title = "Auto"}});
    appearance->setSelectedSegmentIndex(1);
    controlCenter_->contentView()->addSubview(wifiTile);
    controlCenter_->contentView()->addSubview(volumeTile);
    controlCenter_->contentView()->addSubview(appearance);

    spotlight_ = makeGlass(20);
    root->addSubview(spotlight_);
    spotlight_->contentView()->addSubview(makeLabel("Spotlight", 18, rgb(1, 1, 1), true));
    spotlight_->contentView()->addSubview(makeLabel("Finder     Ghostty     Chrome     Word     About OpenMacOS", 13, rgb(0.84f, 0.90f, 0.97f)));

    notificationCenter_ = makeGlass(22);
    root->addSubview(notificationCenter_);
    notificationCenter_->contentView()->addSubview(makeLabel("Notifications", 18, rgb(1, 1, 1), true));
    auto card1 = makeGlass(16);
    card1->layer()->setShadowOpacity(0);
    card1->contentView()->addSubview(makeLabel("OpenMacOS", 13, rgb(1, 1, 1), true));
    card1->contentView()->addSubview(makeLabel("Liquid Glass desktop is ready.", 12, rgb(0.84f, 0.90f, 0.97f)));
    auto card2 = makeGlass(16);
    card2->layer()->setShadowOpacity(0);
    card2->contentView()->addSubview(makeLabel("Finder", 13, rgb(1, 1, 1), true));
    card2->contentView()->addSubview(makeLabel("Documents folder is available.", 12, rgb(0.84f, 0.90f, 0.97f)));
    notificationCenter_->contentView()->addSubview(card1);
    notificationCenter_->contentView()->addSubview(card2);

    loginPanel_ = makeGlass(28);
    root->addSubview(loginPanel_);
    loginLogo_ = std::make_shared<uiui::ImageView>(logo_);
    loginPanel_->contentView()->addSubview(loginLogo_);
    auto loginTitle = makeLabel("OpenMacOS", 28, rgb(1, 1, 1), true);
    loginTitle->setTextAlignment(uiui::TextAlignment::Center);
    auto loginHint = makeLabel("Enter password", 13, rgb(0.82f, 0.88f, 0.96f));
    loginHint->setTextAlignment(uiui::TextAlignment::Center);
    auto password = makeGlass(12);
    password->layer()->setShadowOpacity(0);
    password->contentView()->addSubview(makeLabel("••••••••", 16, rgb(0.92f, 0.95f, 1)));
    loginPanel_->contentView()->addSubview(loginTitle);
    loginPanel_->contentView()->addSubview(loginHint);
    loginPanel_->contentView()->addSubview(password);
    loginPanel_->contentView()->addSubview(makeButton("Continue", [this] { showScene(ShellScene::Desktop); }, true));

    lockPanel_ = makeGlass(28);
    root->addSubview(lockPanel_);
    lockLogo_ = std::make_shared<uiui::ImageView>(logo_);
    lockPanel_->contentView()->addSubview(lockLogo_);
    auto lockTitle = makeLabel("OpenMacOS is locked", 22, rgb(1, 1, 1), true);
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
    desktopIconDisk_->setFrame({width_ - 120, 56, 84, 104});
    desktopIconDocs_->setFrame({width_ - 120, 172, 84, 104});

    menuBar_->setFrame({0, 0, width_, 28});
    menuLogo_->setFrame({10, 4, 20, 20});
    menuTitle_->setFrame({34, 5, 92, 18});
    double x = 132;
    for (auto &item : menuItems_) {
        item->setFrame({x, 5, 62, 18});
        x += 58;
    }
    clockLabel_->setFrame({width_ - 112, 5, 102, 18});
    notifyButton_->setFrame({width_ - 176, 1, 58, 26});
    controlButton_->setFrame({width_ - 248, 1, 68, 26});
    batteryButton_->setFrame({width_ - 300, 1, 48, 26});
    volumeButton_->setFrame({width_ - 344, 1, 40, 26});
    wifiButton_->setFrame({width_ - 398, 1, 50, 26});
    spotlightButton_->setFrame({width_ - 460, 1, 58, 26});

    finderWindow_->setFrame({168, 78, 820, 500});
    auto finderKids = finderWindow_->contentView()->subviews();
    if (finderKids.size() >= 6) {
        finderKids[0]->setFrame({16, 14, 12, 12});
        finderKids[1]->setFrame({34, 14, 12, 12});
        finderKids[2]->setFrame({52, 14, 12, 12});
        finderKids[3]->setFrame({280, 10, 260, 20});
        finderKids[4]->setFrame({14, 44, 196, 440});
        auto places = finderKids[4]->subviews().empty() ? std::vector<std::shared_ptr<uiui::View>>{}
                                                       : finderKids[4]->subviews();
        // sidebar content lives in VisualEffectView contentView
        if (auto sidebar = std::dynamic_pointer_cast<uiui::VisualEffectView>(finderKids[4])) {
            auto labels = sidebar->contentView()->subviews();
            for (size_t i = 0; i < labels.size(); ++i) {
                labels[i]->setFrame({16, 16 + static_cast<double>(i) * 32, 164, 22});
            }
        }
        finderKids[5]->setFrame({226, 56, 572, 420});
        auto cells = finderKids[5]->subviews();
        for (size_t i = 0; i < cells.size(); ++i) {
            const double cx = 18 + (i % 4) * 136;
            const double cy = 18 + (i / 4) * 140;
            cells[i]->setFrame({cx, cy, 120, 124});
            auto parts = cells[i]->subviews();
            if (parts.size() >= 2) {
                parts[0]->setFrame({24, 8, 72, 72});
                parts[1]->setFrame({0, 86, 120, 22});
            }
        }
    }

    const double dockW = 560;
    dock_->setFrame({(width_ - dockW) / 2.0, height_ - 96, dockW, 78});
    dockLogo_->setFrame({16, 12, 52, 52});
    double dockX = 80;
    for (size_t i = 0; i < dockIcons_.size(); ++i) {
        dockIcons_[i]->setFrame({dockX, 10, 54, 54});
        dockDots_[i]->setFrame({dockX + 25, 66, 4, 4});
        dockX += 64;
    }
    dockSeparator_->setFrame({dockX + 4, 18, 1, 42});
    dockTrash_->setFrame({dockX + 16, 12, 52, 52});
    dockLens_->setLensGeometry({107, 37}, {58, 58}, {80, 80});

    aboutPanel_->setFrame({(width_ - 400) / 2.0, (height_ - 340) / 2.0, 400, 340});
    aboutLogo_->setFrame({150, 28, 100, 100});
    if (aboutPanel_->contentView()->subviews().size() >= 5) {
        aboutPanel_->contentView()->subviews()[1]->setFrame({30, 140, 340, 36});
        aboutPanel_->contentView()->subviews()[2]->setFrame({30, 180, 340, 22});
        aboutPanel_->contentView()->subviews()[3]->setFrame({30, 208, 340, 22});
        aboutPanel_->contentView()->subviews()[4]->setFrame({130, 262, 140, 38});
    }

    controlCenter_->setFrame({width_ - 360, 40, 340, 320});
    if (controlCenter_->contentView()->subviews().size() >= 4) {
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
        controlCenter_->contentView()->subviews()[2]->setFrame({16, 142, 308, 88});
        if (auto tile = std::dynamic_pointer_cast<uiui::VisualEffectView>(controlCenter_->contentView()->subviews()[2])) {
            auto kids = tile->contentView()->subviews();
            if (kids.size() >= 2) {
                kids[0]->setFrame({16, 12, 160, 20});
                kids[1]->setFrame({16, 42, 276, 32});
            }
        }
        controlCenter_->contentView()->subviews()[3]->setFrame({16, 246, 308, 36});
    }

    spotlight_->setFrame({(width_ - 620) / 2.0, 118, 620, 96});
    if (spotlight_->contentView()->subviews().size() >= 2) {
        spotlight_->contentView()->subviews()[0]->setFrame({22, 16, 560, 26});
        spotlight_->contentView()->subviews()[1]->setFrame({22, 50, 576, 24});
    }

    notificationCenter_->setFrame({width_ - 360, 40, 340, 280});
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

void DesktopShell::applySceneVisibility() {
    const bool desktopChrome = sceneMode_ != ShellScene::Login && sceneMode_ != ShellScene::Lock;
    menuBar_->setHidden(!desktopChrome);
    dock_->setHidden(!desktopChrome);
    finderWindow_->setHidden(!desktopChrome);
    desktopIconDisk_->setHidden(!desktopChrome);
    desktopIconDocs_->setHidden(!desktopChrome);
    notificationCenter_->setHidden(sceneMode_ != ShellScene::Notifications);
    aboutPanel_->setHidden(sceneMode_ != ShellScene::About);
    controlCenter_->setHidden(sceneMode_ != ShellScene::ControlCenter);
    spotlight_->setHidden(sceneMode_ != ShellScene::Spotlight);
    loginPanel_->setHidden(sceneMode_ != ShellScene::Login);
    lockPanel_->setHidden(sceneMode_ != ShellScene::Lock);
}

void DesktopShell::hover(double x, double y) {
    const auto dockFrame = dock_->bounds();
    (void)dockFrame;
    const double dockLeft = (width_ - 560) / 2.0;
    const double dockTop = height_ - 96;
    int hovered = -1;
    if (y >= dockTop && y <= dockTop + 78 && x >= dockLeft && x <= dockLeft + 560) {
        double best = 1e9;
        for (size_t i = 0; i < dockIcons_.size(); ++i) {
            const double cx = dockLeft + 80 + static_cast<double>(i) * 64 + 27;
            const double dist = std::abs(x - cx);
            if (dist < best) {
                best = dist;
                hovered = static_cast<int>(i);
            }
        }
    }
    hoveredDockIndex_ = hovered;
    uiui::View::animateSpring(0.42, 0.72, 0, 0, uiui::AnimationOptions{}, [&] {
        double dockX = 80;
        for (size_t i = 0; i < dockIcons_.size(); ++i) {
            double scale = 1.0;
            if (hovered >= 0) {
                const double dist = std::abs(static_cast<double>(hovered) - static_cast<double>(i));
                scale = dist < 0.1 ? 1.28 : (dist < 1.1 ? 1.12 : 1.0);
            }
            const double size = 54 * scale;
            dockIcons_[i]->setFrame({dockX - (size - 54) / 2.0, 12 - (size - 54) * 0.85, size, size});
            dockX += 64;
        }
    });
    if (hovered >= 0) {
        const double cx = 80 + hovered * 64 + 27;
        dockLens_->setLensGeometry({cx, 37}, {58, 58}, {84, 84});
        dockLens_->setLifted(true, true);
    } else {
        dockLens_->setLifted(false, true);
    }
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
