cmake_minimum_required(VERSION 3.21)

if(POLICY CMP0141)
    cmake_policy(SET CMP0141 NEW)
endif()

# Set embedded debug information (/Z7) by default for MSVC to prevent parallel PDB locking
set(CMAKE_MSVC_DEBUG_INFORMATION_FORMAT "Embedded")

# ==============================================================================
# Toolchain & VCPKG_ROOT Resolution (Executed before project())
# ==============================================================================
if(NOT DEFINED CMAKE_TOOLCHAIN_FILE OR NOT EXISTS "${CMAKE_TOOLCHAIN_FILE}")
    find_file(VCPKG_TOOLCHAIN_PATH "scripts/buildsystems/vcpkg.cmake"
        PATHS "$ENV{VCPKG_ROOT}" "$ENV{USERPROFILE}/vcpkg" "C:/vcpkg" "$ENV{HOME}/vcpkg" "${CMAKE_CURRENT_SOURCE_DIR}/vcpkg"
        NO_DEFAULT_PATH
    )
    if(VCPKG_TOOLCHAIN_PATH)
        set(CMAKE_TOOLCHAIN_FILE "${VCPKG_TOOLCHAIN_PATH}" CACHE FILEPATH "vcpkg toolchain" FORCE)
    endif()
endif()

# ==============================================================================
# Project Declaration
# ==============================================================================
if(APPLE)
    project(StammVM VERSION 2.9.0 LANGUAGES C CXX OBJCXX)
else()
    project(StammVM VERSION 2.9.0 LANGUAGES C CXX)
endif()

set(CMAKE_CXX_STANDARD 20)
set(CMAKE_CXX_STANDARD_REQUIRED ON)

include(GNUInstallDirs)

if(MSVC)
    string(REPLACE "/Zi" "/Z7" CMAKE_C_FLAGS_DEBUG "${CMAKE_C_FLAGS_DEBUG}")
    string(REPLACE "/ZI" "/Z7" CMAKE_C_FLAGS_DEBUG "${CMAKE_C_FLAGS_DEBUG}")
    string(REPLACE "/Zi" "/Z7" CMAKE_CXX_FLAGS_DEBUG "${CMAKE_CXX_FLAGS_DEBUG}")
    string(REPLACE "/ZI" "/Z7" CMAKE_CXX_FLAGS_DEBUG "${CMAKE_CXX_FLAGS_DEBUG}")
    add_compile_options(/W3 /wd4996 /wd4244 /wd4267 /wd4068 /utf-8)
else()
    add_compile_options(-Wall -Wno-unused-variable -Wno-unused-function -Wno-sign-compare -Wno-reorder -Wno-pragma-pack -Wno-deprecated-anon-enum-enum-conversion -Wno-deprecated-enum-enum-conversion)
endif()

if(EMSCRIPTEN)
    include("${CMAKE_CURRENT_SOURCE_DIR}/cmake/StammVMWasm.cmake")
else()
    find_package(SDL3 CONFIG REQUIRED)
    find_package(ZLIB REQUIRED)
endif()

# ------------------------------------------------------------------------------
# Core Include Interface Target (Encapsulated build include requirements)
# ------------------------------------------------------------------------------
configure_file(
    "${CMAKE_CURRENT_SOURCE_DIR}/cmake/stammvm_config.h"
    "${CMAKE_CURRENT_BINARY_DIR}/config.h"
    COPYONLY
)

add_library(stammvm_includes INTERFACE)
add_library(StammVM::Includes ALIAS stammvm_includes)
add_library(StammVM::includes ALIAS stammvm_includes)

target_compile_definitions(stammvm_includes INTERFACE
    HAVE_CONFIG_H
    USE_ZLIB
    STAMMVM
)

target_include_directories(stammvm_includes INTERFACE
    $<BUILD_INTERFACE:${CMAKE_CURRENT_BINARY_DIR}>
    $<BUILD_INTERFACE:${CMAKE_CURRENT_SOURCE_DIR}>
    $<BUILD_INTERFACE:${CMAKE_CURRENT_SOURCE_DIR}/engines>
    $<BUILD_INTERFACE:${CMAKE_CURRENT_SOURCE_DIR}/graphics>
    $<BUILD_INTERFACE:${CMAKE_CURRENT_SOURCE_DIR}/audio>
    $<BUILD_INTERFACE:${CMAKE_CURRENT_SOURCE_DIR}/image>
    $<BUILD_INTERFACE:${CMAKE_CURRENT_SOURCE_DIR}/video>
    $<BUILD_INTERFACE:${CMAKE_CURRENT_SOURCE_DIR}/gui>
    $<BUILD_INTERFACE:${CMAKE_CURRENT_SOURCE_DIR}/backends>
    $<BUILD_INTERFACE:${CMAKE_CURRENT_SOURCE_DIR}/math>
    $<BUILD_INTERFACE:${CMAKE_CURRENT_SOURCE_DIR}/include>
)
if(NOT EMSCRIPTEN)
    target_include_directories(stammvm_includes INTERFACE
        $<BUILD_INTERFACE:${CMAKE_CURRENT_SOURCE_DIR}/common>
    )
endif()

# Precompiled Headers (PCH) support
option(ENABLE_PCH "Enable precompiled headers" ON)

function(stammvm_apply_pch TARGET_NAME)
    if(ENABLE_PCH)
        get_target_property(ALIASED ${TARGET_NAME} ALIASED_TARGET)
        if(ALIASED)
            set(TARGET_NAME ${ALIASED})
        endif()

        if(TARGET_NAME STREQUAL "scummvm_common")
            target_precompile_headers(scummvm_common PRIVATE "${PROJECT_SOURCE_DIR}/common/stammvm_pch.h")
        else()
            target_precompile_headers(${TARGET_NAME} REUSE_FROM scummvm_common)
        endif()
    endif()
endfunction()

# Subdirectories
add_subdirectory(common)
stammvm_apply_pch(scummvm_common)

add_subdirectory(math)
add_subdirectory(graphics)
add_subdirectory(audio)
add_subdirectory(image)
add_subdirectory(video)
add_subdirectory(backends)
add_subdirectory(engines)
add_subdirectory(gui)
add_subdirectory(base)

# Precompiled Headers (PCH) for Mandatory Kernel
foreach(tgt IN ITEMS
    scummvm_compression scummvm_formats scummvm_math scummvm_graphics scummvm_audio
    scummvm_audio_midi scummvm_audio_opl scummvm_audio_softsynth
    scummvm_audio_trackers scummvm_audio_codecs scummvm_image
    scummvm_image_codecs scummvm_video scummvm_video_game
    scummvm_engines stammvm_gui_stubs stammvm_base)
    stammvm_apply_pch(${tgt})
endforeach()

# Core Kernel and Subsystem Objects List
set(STAMMVM_CORE_OBJECTS
    $<TARGET_OBJECTS:scummvm_common>
    $<TARGET_OBJECTS:scummvm_compression>
    $<TARGET_OBJECTS:scummvm_formats>
    $<TARGET_OBJECTS:scummvm_math>
    $<TARGET_OBJECTS:scummvm_graphics>
    $<TARGET_OBJECTS:scummvm_audio>
    $<TARGET_OBJECTS:scummvm_audio_midi>
    $<TARGET_OBJECTS:scummvm_audio_opl>
    $<TARGET_OBJECTS:scummvm_audio_softsynth>
    $<TARGET_OBJECTS:scummvm_audio_trackers>
    $<TARGET_OBJECTS:scummvm_audio_codecs>
    $<TARGET_OBJECTS:scummvm_image>
    $<TARGET_OBJECTS:scummvm_image_codecs>
    $<TARGET_OBJECTS:scummvm_video>
    $<TARGET_OBJECTS:scummvm_video_game>
    $<TARGET_OBJECTS:stammvm_backends>
    $<TARGET_OBJECTS:scummvm_engines>
    ${STAMMVM_ACTIVE_SUBSYSTEM_OBJECTS}
    ${STAMMVM_ALL_ENGINES_OBJECTS}
    $<TARGET_OBJECTS:stammvm_gui_stubs>
    $<TARGET_OBJECTS:stammvm_base>
)

# Core Library Target (OBJECT library to avoid MSVC 4GB static archive limit with all engines)
add_library(stammvm_core OBJECT
    ${STAMMVM_CORE_OBJECTS}
)
add_library(StammVM::Core ALIAS stammvm_core)

# Apply PCH for active optional subsystems
foreach(subsys IN LISTS STAMMVM_ACTIVE_SUBSYSTEMS)
    stammvm_apply_pch(${subsys})
endforeach()

# Propagate active optional subsystem definitions and interfaces
if(STAMMVM_ACTIVE_SUBSYSTEMS)
    target_link_libraries(stammvm_base PRIVATE ${STAMMVM_ACTIVE_SUBSYSTEMS})
    target_link_libraries(stammvm_core PRIVATE ${STAMMVM_ACTIVE_SUBSYSTEMS})
endif()

target_link_libraries(stammvm_core PUBLIC
    StammVM::Common
    StammVM::Includes
    StammVM::AudioMIDI
)
if(TARGET SDL3::SDL3)
    target_link_libraries(stammvm_core PUBLIC SDL3::SDL3)
endif()
if(TARGET ZLIB::ZLIB)
    target_link_libraries(stammvm_core PUBLIC ZLIB::ZLIB)
endif()
target_compile_features(stammvm_core PUBLIC cxx_std_20)

if(APPLE)
    target_link_libraries(stammvm_core PUBLIC
        "-framework Cocoa"
        "-framework IOKit"
    )
elseif(ANDROID)
    target_link_libraries(stammvm_core PUBLIC aaudio)
endif()

# Shared Core Library Target for In-Process FFI Interop (Flutter / Mobile / Host UIs)
if(NOT EMSCRIPTEN)
    add_library(stammvm_core_shared SHARED
        ${STAMMVM_CORE_OBJECTS}
    )
    set_target_properties(stammvm_core_shared PROPERTIES
        OUTPUT_NAME "stammvm_core"
    )
    if(STAMMVM_ACTIVE_SUBSYSTEMS)
        target_link_libraries(stammvm_core_shared PRIVATE ${STAMMVM_ACTIVE_SUBSYSTEMS})
    endif()
    target_link_libraries(stammvm_core_shared PRIVATE
        stammvm_core
        StammVM::Includes
    )
    if(TARGET SDL3::SDL3)
        target_link_libraries(stammvm_core_shared PRIVATE SDL3::SDL3)
    endif()
    if(TARGET ZLIB::ZLIB)
        target_link_libraries(stammvm_core_shared PRIVATE ZLIB::ZLIB)
    endif()
    target_compile_features(stammvm_core_shared PRIVATE cxx_std_20)
    if(MSVC)
        target_link_options(stammvm_core_shared PRIVATE $<$<CONFIG:Debug>:/INCREMENTAL:NO>)
    endif()
endif()

# Optional standalone headless C++ CLI runner
option(STAMMVM_BUILD_CLI "Build standalone headless C++ CLI runner" OFF)
if(STAMMVM_BUILD_CLI)
    add_executable(StammVM_CLI
        main.cpp
        ${STAMMVM_CORE_OBJECTS}
    )
    stammvm_apply_pch(StammVM_CLI)

    target_link_libraries(StammVM_CLI PRIVATE
        stammvm_core
        StammVM::Includes
    )
    if(TARGET SDL3::SDL3)
        target_link_libraries(StammVM_CLI PRIVATE SDL3::SDL3)
    endif()
    if(TARGET ZLIB::ZLIB)
        target_link_libraries(StammVM_CLI PRIVATE ZLIB::ZLIB)
    endif()
    target_compile_features(StammVM_CLI PRIVATE cxx_std_20)

    if(MSVC)
        target_link_options(StammVM_CLI PRIVATE $<$<CONFIG:Debug>:/INCREMENTAL:NO>)
    endif()
endif()

# Flutter UI (StammVM.exe) unified build target
option(STAMMVM_BUILD_FLUTTER_UI "Build Flutter UI (StammVM.exe) via CMake" ON)
if(STAMMVM_BUILD_FLUTTER_UI AND NOT EMSCRIPTEN)
    find_program(FLUTTER_EXECUTABLE
        NAMES flutter flutter.bat
        HINTS "$ENV{USERPROFILE}/flutter/bin" "C:/src/flutter/bin" "C:/flutter/bin"
    )
    if(WIN32 AND FLUTTER_EXECUTABLE)
        if(CMAKE_SYSTEM_PROCESSOR MATCHES "^(ARM64|arm64|aarch64)$")
            set(STAMMVM_FLUTTER_ARCH "arm64")
        else()
            set(STAMMVM_FLUTTER_ARCH "x64")
        endif()
        set(STAMMVM_FLUTTER_DIR "${CMAKE_CURRENT_SOURCE_DIR}/ports/flutter")
        set(STAMMVM_FLUTTER_RUNNER_DIR
            "${STAMMVM_FLUTTER_DIR}/build/windows/${STAMMVM_FLUTTER_ARCH}/runner/$<IF:$<CONFIG:Debug>,Debug,Release>"
        )

        add_custom_target(StammVM_App ALL
            COMMAND "${FLUTTER_EXECUTABLE}" build windows $<IF:$<CONFIG:Debug>,--debug,--release>
            COMMAND "${CMAKE_COMMAND}" -E copy_if_different
                "${STAMMVM_FLUTTER_RUNNER_DIR}/StammVM.exe"
                "${STAMMVM_FLUTTER_RUNNER_DIR}/flutter_windows.dll"
                "${CMAKE_CURRENT_BINARY_DIR}"
            COMMAND "${CMAKE_COMMAND}" -E copy_directory
                "${STAMMVM_FLUTTER_RUNNER_DIR}/data"
                "${CMAKE_CURRENT_BINARY_DIR}/data"
            COMMAND "${CMAKE_COMMAND}" -E copy_if_different
                $<TARGET_FILE:stammvm_core_shared>
                $<TARGET_RUNTIME_DLLS:stammvm_core_shared>
                "${CMAKE_CURRENT_BINARY_DIR}"
            WORKING_DIRECTORY "${STAMMVM_FLUTTER_DIR}"
            DEPENDS stammvm_core_shared
            COMMENT "Building Flutter UI (StammVM.exe) and staging runnable bundle into ${CMAKE_CURRENT_BINARY_DIR}"
            COMMAND_EXPAND_LISTS
            USES_TERMINAL
        )
    elseif(WIN32)
        message(WARNING "STAMMVM_BUILD_FLUTTER_UI is ON, but Flutter CLI was not found. Skipping StammVM_App target.")
    endif()
endif()

# ==============================================================================
# Installation Rules
# ==============================================================================
if(NOT EMSCRIPTEN)
    install(TARGETS stammvm_core_shared
        RUNTIME DESTINATION ${CMAKE_INSTALL_BINDIR}
        LIBRARY DESTINATION ${CMAKE_INSTALL_BINDIR}
        BUNDLE DESTINATION .
        COMPONENT Runtime
    )

    # Install dynamic runtime DLLs on Windows (e.g. SDL3.dll, zlib.dll)
    if(WIN32)
        install(FILES $<TARGET_RUNTIME_DLLS:stammvm_core_shared>
            DESTINATION ${CMAKE_INSTALL_BINDIR}
            COMPONENT Runtime
            OPTIONAL
        )
    endif()
endif()

if(STAMMVM_BUILD_CLI)
    install(TARGETS StammVM_CLI
        RUNTIME DESTINATION ${CMAKE_INSTALL_BINDIR}
        BUNDLE DESTINATION .
        COMPONENT Runtime
    )
endif()

if(STAMMVM_BUILD_FLUTTER_UI AND WIN32 AND FLUTTER_EXECUTABLE AND NOT EMSCRIPTEN)
    install(DIRECTORY "${STAMMVM_FLUTTER_RUNNER_DIR}/"
        DESTINATION ${CMAKE_INSTALL_BINDIR}
        COMPONENT Runtime
        OPTIONAL
        PATTERN "*.pdb" EXCLUDE
        PATTERN "*.exp" EXCLUDE
        PATTERN "*.lib" EXCLUDE
    )
endif()

if(EXISTS "${CMAKE_CURRENT_SOURCE_DIR}/data/media_cache")
    install(DIRECTORY "${CMAKE_CURRENT_SOURCE_DIR}/data/media_cache"
        DESTINATION "${CMAKE_INSTALL_BINDIR}/data"
        COMPONENT Runtime
        PATTERN ".git*" EXCLUDE
    )
endif()

# Install Licenses and Documentation
install(FILES
    "${CMAKE_CURRENT_SOURCE_DIR}/AUTHORS"
    "${CMAKE_CURRENT_SOURCE_DIR}/COPYING"
    "${CMAKE_CURRENT_SOURCE_DIR}/COPYRIGHT"
    DESTINATION .
    COMPONENT Runtime
    OPTIONAL
)

# ==============================================================================
# CPack Packaging Configuration
# ==============================================================================
set(CPACK_PACKAGE_NAME "StammVM")
set(CPACK_PACKAGE_VENDOR "StammVM Team")
set(CPACK_PACKAGE_VERSION "${PROJECT_VERSION}")
set(CPACK_PACKAGE_DESCRIPTION_SUMMARY "StammVM - Modern Game Engine Virtual Machine")
set(CPACK_RESOURCE_FILE_LICENSE "${CMAKE_CURRENT_SOURCE_DIR}/COPYING")
set(CPACK_RESOURCE_FILE_README "${CMAKE_CURRENT_SOURCE_DIR}/AUTHORS")
set(CPACK_PACKAGE_FILE_NAME "${CPACK_PACKAGE_NAME}-${CPACK_PACKAGE_VERSION}-${CMAKE_SYSTEM_NAME}-${CMAKE_SYSTEM_PROCESSOR}")

if(WIN32)
    set(CPACK_GENERATOR "ZIP;NSIS")
    set(CPACK_NSIS_DISPLAY_NAME "StammVM")
    set(CPACK_NSIS_PACKAGE_NAME "StammVM")
    set(CPACK_NSIS_MODIFY_PATH OFF)
    set(CPACK_NSIS_ENABLE_UNINSTALL_BEFORE_INSTALL ON)
elseif(APPLE)
    set(CPACK_GENERATOR "DragNDrop;TGZ")
    set(CPACK_DMG_VOLUME_NAME "StammVM")
else()
    set(CPACK_GENERATOR "TGZ;DEB;RPM")
    set(CPACK_DEBIAN_PACKAGE_MAINTAINER "StammVM Team")
    set(CPACK_RPM_PACKAGE_LICENSE "GPLv3")
endif()

set(CPACK_SOURCE_GENERATOR "TGZ;ZIP")
set(CPACK_SOURCE_IGNORE_FILES
    "/\\.git/"
    "/build.*/"
    "/\\.cache/"
    "/\\.research/"
    "/\\.agents/"
    "/CMakeUserPresets\\.json$"
    "\\.dmp$"
    "\\.ini$"
    "/vcpkg_installed/"
)

include(CPack)
