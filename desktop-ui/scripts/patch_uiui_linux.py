#!/usr/bin/env python3
"""Apply the OpenMacOS Linux host patches to a fetched UiUi checkout.

UiUi and Typeset ship Apple, Android, and Web platform backends. Linux desktop
builds otherwise compile unsupported stubs, and two GCC/libstdc++ issues prevent
the library from compiling. This script keeps those fixes in the OpenMacOS tree
and applies them at configure time so the fetched sources stay unmodified in git.
"""

from __future__ import annotations

import argparse
from pathlib import Path


def replace_once(path: Path, old: str, new: str) -> None:
    text = path.read_text(encoding="utf-8")
    if new in text:
        return
    if old not in text:
        raise SystemExit(f"patch site not found in {path}: {old!r}")
    path.write_text(text.replace(old, new, 1), encoding="utf-8")


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--uiui", type=Path, required=True)
    parser.add_argument("--desktop-ui", type=Path, required=True)
    args = parser.parse_args()
    uiui = args.uiui
    desktop = args.desktop_ui.resolve()

    colors = uiui / "Source/Colors/Internal/SystemColors.cpp"
    text = colors.read_text(encoding="utf-8")
    if "#include <cstddef>" not in text:
        colors.write_text(
            text.replace(
                '#include "Source/Colors/Internal/SystemColors.h"',
                '#include "Source/Colors/Internal/SystemColors.h"\n#include <cstddef>',
                1,
            ),
            encoding="utf-8",
        )

    replace_once(
        uiui / "Source/Interactions/FlexInteraction/FlexInteraction.cpp",
        "pulsePosition_.advance(dt, {0.0, 0.0});",
        "pulsePosition_.advance(dt, SpringTolerance{0.0, 0.0});",
    )
    replace_once(
        uiui / "Source/Views/Switch/Internal/SwitchModernVisualElement.cpp",
        "animation->position.advance(step, {0.0, 0.0});",
        "animation->position.advance(step, SpringTolerance{0.0, 0.0});",
    )

    typeset_cmake = uiui / "Typeset/CMakeLists.txt"
    replace_once(
        typeset_cmake,
        """else()
    target_sources(Typeset PRIVATE
        Platform/Unsupported/Font.cpp
        Platform/Unsupported/TextLayout.cpp
    )
endif()
""",
        f"""elseif(UNIX)
    target_sources(Typeset PRIVATE
        "{desktop}/platform/linux/TypesetFont.cpp"
        "{desktop}/platform/linux/TypesetTextLayout.cpp"
    )
    find_package(Freetype REQUIRED)
    target_link_libraries(Typeset PRIVATE Freetype::Freetype)
    target_include_directories(Typeset PRIVATE "{desktop}/platform/linux")
else()
    target_sources(Typeset PRIVATE
        Platform/Unsupported/Font.cpp
        Platform/Unsupported/TextLayout.cpp
    )
endif()
""",
    )

    uiui_cmake = uiui / "CMakeLists.txt"
    replace_once(
        uiui_cmake,
        """else()
    target_sources(UiUi PRIVATE
        Source/Application/Internal/UnsupportedDefaultWritingDirection.cpp
        Source/Images/Internal/UnsupportedImageDecoder.cpp
        Source/Images/Internal/UnsupportedPathRasterizer.cpp
        Source/Resources/Internal/UnsupportedResourceLocation.cpp
    )
endif()
""",
        f"""elseif(UNIX)
    target_sources(UiUi PRIVATE
        "{desktop}/platform/linux/DefaultWritingDirection.cpp"
        "{desktop}/platform/linux/ImageDecoder.cpp"
        "{desktop}/platform/linux/PathRasterizer.cpp"
        "{desktop}/platform/linux/ResourceLocation.cpp"
    )
    find_package(PNG REQUIRED)
    target_link_libraries(UiUi PRIVATE PNG::PNG)
    target_include_directories(UiUi PRIVATE "{desktop}/platform/linux" "${{CMAKE_CURRENT_SOURCE_DIR}}")
else()
    target_sources(UiUi PRIVATE
        Source/Application/Internal/UnsupportedDefaultWritingDirection.cpp
        Source/Images/Internal/UnsupportedImageDecoder.cpp
        Source/Images/Internal/UnsupportedPathRasterizer.cpp
        Source/Resources/Internal/UnsupportedResourceLocation.cpp
    )
endif()
""",
    )
    print(f"patched UiUi Linux host in {uiui}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
