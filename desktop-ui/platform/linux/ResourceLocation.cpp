#include "Source/Resources/Internal/ResourceLocation.h"

#include <unistd.h>

#include <filesystem>

namespace uiui::detail {
std::optional<std::filesystem::path> executableDirectory() {
    std::error_code error;
    const auto path = std::filesystem::read_symlink("/proc/self/exe", error);
    if (error) {
        return std::nullopt;
    }
    return path.parent_path();
}

std::optional<std::filesystem::path> mainResourceDirectory() {
    return executableDirectory();
}

std::span<const uint8_t> platformEmbeddedResource(std::string_view) {
    return {};
}
} // namespace uiui::detail
