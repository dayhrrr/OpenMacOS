cmake_minimum_required(VERSION 3.20)
project(OpenMacOSDesktopUI LANGUAGES CXX)

set(CMAKE_CXX_STANDARD 20)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_CXX_EXTENSIONS OFF)

include(FetchContent)

set(OPENMACOS_UIUI_GIT_REPOSITORY "https://github.com/ktiays/UiUi.git" CACHE STRING "UiUi git URL")
set(OPENMACOS_UIUI_GIT_TAG "02fb4205e49ebdb05eb595f1b6b293a667ec7e55" CACHE STRING "Pinned UiUi commit")
set(OPENMACOS_IPR_GIT_REPOSITORY "https://github.com/ktiays/IPR.git" CACHE STRING "IPR git URL")
set(OPENMACOS_IPR_GIT_TAG "76ece46c9291313af4d88670a339e20ab226c6bd" CACHE STRING "Pinned IPR commit")

FetchContent_Declare(
    ipr
    GIT_REPOSITORY ${OPENMACOS_IPR_GIT_REPOSITORY}
    GIT_TAG ${OPENMACOS_IPR_GIT_TAG}
)
FetchContent_Declare(
    uiui
    GIT_REPOSITORY ${OPENMACOS_UIUI_GIT_REPOSITORY}
    GIT_TAG ${OPENMACOS_UIUI_GIT_TAG}
)

FetchContent_GetProperties(ipr)
if(NOT ipr_POPULATED)
    FetchContent_Populate(ipr)
endif()
FetchContent_GetProperties(uiui)
if(NOT uiui_POPULATED)
    FetchContent_Populate(uiui)
endif()

find_package(Python3 REQUIRED COMPONENTS Interpreter)
execute_process(
    COMMAND "${Python3_EXECUTABLE}" "${CMAKE_CURRENT_SOURCE_DIR}/scripts/patch_uiui_linux.py"
            --uiui "${uiui_SOURCE_DIR}"
            --desktop-ui "${CMAKE_CURRENT_SOURCE_DIR}"
    RESULT_VARIABLE OPENMACOS_UIUI_PATCH_RESULT
)
if(NOT OPENMACOS_UIUI_PATCH_RESULT EQUAL 0)
    message(FATAL_ERROR "Failed to apply UiUi Linux host patches")
endif()

set(UIUI_IPR_SOURCE_DIR "${ipr_SOURCE_DIR}" CACHE PATH "IPR source" FORCE)
set(UIUI_FETCH_IPR OFF CACHE BOOL "Do not fetch a second IPR copy" FORCE)
set(UIUI_BUILD_TESTS OFF CACHE BOOL "Skip UiUi tests in the desktop shell build" FORCE)
set(UIUI_BUILD_APPKIT OFF CACHE BOOL "" FORCE)
set(BUILD_TESTING OFF CACHE BOOL "" FORCE)
set(TYPESET_BUILD_TESTS OFF CACHE BOOL "" FORCE)

# UiUi draws through IPR. On Linux the UiUi renderer is IPR's WebGPU backend (Dawn).
set(OPENMACOS_DAWN_ROOT "${ipr_SOURCE_DIR}/External/Dawn")
if(NOT EXISTS "${OPENMACOS_DAWN_ROOT}/lib/cmake/Dawn/DawnConfig.cmake"
   AND NOT EXISTS "${OPENMACOS_DAWN_ROOT}/lib64/cmake/Dawn/DawnConfig.cmake")
    execute_process(
        COMMAND "${Python3_EXECUTABLE}" "${ipr_SOURCE_DIR}/Scripts/fetch-dawn.py" "${OPENMACOS_DAWN_ROOT}"
        RESULT_VARIABLE OPENMACOS_DAWN_FETCH_RESULT
    )
    if(NOT OPENMACOS_DAWN_FETCH_RESULT EQUAL 0)
        message(FATAL_ERROR "Failed to fetch the Dawn WebGPU package for the UiUi renderer")
    endif()
endif()
if(EXISTS "${OPENMACOS_DAWN_ROOT}/lib64/cmake/Dawn/DawnConfig.cmake")
    set(Dawn_DIR "${OPENMACOS_DAWN_ROOT}/lib64/cmake/Dawn" CACHE PATH "Dawn package" FORCE)
else()
    set(Dawn_DIR "${OPENMACOS_DAWN_ROOT}/lib/cmake/Dawn" CACHE PATH "Dawn package" FORCE)
endif()
set(IPR_WEBGPU ON CACHE BOOL "Build IPR's WebGPU backend for the UiUi renderer" FORCE)

add_subdirectory("${ipr_SOURCE_DIR}" "${CMAKE_CURRENT_BINARY_DIR}/ipr" EXCLUDE_FROM_ALL)
add_subdirectory("${uiui_SOURCE_DIR}" "${CMAKE_CURRENT_BINARY_DIR}/uiui" EXCLUDE_FROM_ALL)

find_package(PNG REQUIRED)
find_package(SDL2 REQUIRED)

add_executable(openmacos-desktop
    host/main.cpp
    host/SoftwareCompositor.cpp
    host/UiUiRenderer.cpp
    shell/DesktopShell.cpp
)
target_include_directories(openmacos-desktop PRIVATE
    "${CMAKE_CURRENT_SOURCE_DIR}"
    ${SDL2_INCLUDE_DIRS}
)
target_compile_definitions(openmacos-desktop PRIVATE
    OPENMACOS_ASSET_DIR="${CMAKE_CURRENT_SOURCE_DIR}/assets"
)
target_link_libraries(openmacos-desktop PRIVATE UiUi::UiUi IPRWebGPU PNG::PNG ${SDL2_LIBRARIES})

add_executable(openmacos-desktop-tests
    tests/DesktopShellTests.cpp
    host/SoftwareCompositor.cpp
    host/UiUiRenderer.cpp
    shell/DesktopShell.cpp
)
target_include_directories(openmacos-desktop-tests PRIVATE "${CMAKE_CURRENT_SOURCE_DIR}")
target_compile_definitions(openmacos-desktop-tests PRIVATE
    OPENMACOS_ASSET_DIR="${CMAKE_CURRENT_SOURCE_DIR}/assets"
)
target_link_libraries(openmacos-desktop-tests PRIVATE UiUi::UiUi IPRWebGPU PNG::PNG)

enable_testing()
add_test(NAME OpenMacOSDesktopShellTests COMMAND openmacos-desktop-tests)
add_test(
    NAME OpenMacOSLogoAssets
    COMMAND "${Python3_EXECUTABLE}" "${CMAKE_CURRENT_SOURCE_DIR}/tests/test_logo_assets.py"
            --root "${CMAKE_CURRENT_SOURCE_DIR}"
)
