# StammVM Upstream Rebase Notes & Co-Existence Guide

This document records the rebase of StammVM onto upstream ScummVM (`upstream/master` @ `21dec1ac`, 131 engines), the strict co-existence invariants that keep upstream untouched, every upstream API/file drift resolved during verification, and the exact procedure for future upstream rebases.

---

## 1. Strict Upstream Co-Existence Invariants

To keep future rebases onto `upstream/master` mechanical and conflict-free:

1. **Zero Deleted Upstream Files**:
   `git diff --diff-filter=D --name-only upstream/master..HEAD` MUST remain empty (`0` deleted files). Upstream `configure`, `Makefile`, `gui/`, `backends/`, `dists/`, and all upstream tooling co-exist untouched.
2. **Zero Modified Upstream Engine Sources**:
   `git diff --name-only upstream/master..HEAD -- engines/` MUST contain ONLY `engines/CMakeLists.txt`. Never patch engine `.cpp`/`.h` files inside `engines/`.
3. **Zero Modified Upstream Core C++/Header Files**:
   Do NOT modify `base/main.cpp`, `base/plugins.cpp`, `common/scummsys.h`, `common/formats/json.h`, `audio/*`, `graphics/*`, etc.
   - Instead of patching `base/main.cpp` to `#ifdef STAMMVM` around `GUI::LauncherChooser` and `GUI::dumpAllDialogs`, StammVM provides link-time stubs in `gui/stammvm/dialog_stubs.cpp` (delegating `GUI::LauncherChooser::runModal()` to `StammVM::StammVMLauncherDialog`).
   - Instead of placing `config.h` in the repository root (where it would collide with upstream `./configure`), StammVM stores its template at `cmake/stammvm_config.h` and generates `${CMAKE_CURRENT_BINARY_DIR}/config.h` via `configure_file(... COPYONLY)` at CMake configure time.
   - Standalone CLI entry point is named `stammvm_cli_main.cpp` (not `main.cpp`) to avoid any root-level collision.

### Modified vs. Purely Added Files (`upstream/master..HEAD`)

Only **3 upstream files** are modified in the entire tree (everything else is purely additive):

| File | Change Type | Reason |
| --- | --- | --- |
| `.gitignore` | Append-only | Appends `!/CMakeLists.txt` (countering upstream's `/CMakeLists.txt` ignore at line 54) plus StammVM build/Flutter/Wasm ignore patterns. |
| `vcpkg.json` | Modified | Scoped manifest to `["sdl3", "zlib"]` required by StammVM's CMake build (replaces upstream's SDL2/full-lib manifest). |
| `AGENTS.md` | Modified | Replaced with StammVM's cross-compiler C++20 and pure-facade architecture guidelines. |

All StammVM code lives in purely additive paths:
- Root build & docs: `CMakeLists.txt`, `CMakePresets.json`, `cmake/`, `stammvm_cli_main.cpp`, `DESIGN.md`, `REBASE_NOTES.md`
- Subsystem CMake files: `common/`, `math/`, `graphics/`, `audio/`, `image/`, `video/`, `base/`, `backends/`, `engines/`, `gui/` (`CMakeLists.txt` + `common/stammvm_pch.h`)
- Engine generator: `scripts/generate_engines_cmake.py`
- Backend & C ABI: `include/stammvm/`, `backends/stammvm/`, `backends/fs/stdfs/`
- Headless GUI stubs: `gui/stammvm/`
- Flutter UI port: `ports/flutter/`

---

## 2. Upstream ScummVM Drift Encountered & Resolved (vs. `21dec1ac`)

### A. Build System & Moved/Added Upstream Source Files
1. **Windows MIDI Driver Rename (`audio/CMakeLists.txt`)**:
   - Upstream uses `backends/midi/winmm.cpp` (previously referenced as `backends/midi/windows.cpp`).
   - Updated `audio/CMakeLists.txt` to compile `${CMAKE_SOURCE_DIR}/backends/midi/winmm.cpp`.
2. **ASF Decoder Relocation (`audio/decoders/CMakeLists.txt`)**:
   - Upstream removed `audio/decoders/asf.cpp` (ASF handling moved to `video/asf.cpp` / `video/asf_decoder.cpp`).
   - Removed `asf.cpp` from `audio/decoders/CMakeLists.txt`.
3. **NinePatch Promotion (`graphics/macgui/CMakeLists.txt`)**:
   - Upstream moved `graphics/macgui/nine_patch.cpp` to `graphics/nine_patch.cpp`.
   - Because `graphics/nine_patch.cpp` calls `Graphics::MacWindowManager::findBestColor`, it is compiled as `${CMAKE_SOURCE_DIR}/graphics/nine_patch.cpp` inside `scummvm_macgui` rather than core `scummvm_graphics`, keeping `scummvm_graphics` decoupled when `MacGUI` is inactive.
4. **Apple CgBI Image Decoder (`image/CMakeLists.txt`)**:
   - Upstream `engines/sky/control.cpp` now references `Image::CgBIDecoder`.
   - Added `cgbi.cpp` to `image/CMakeLists.txt`.
5. **TFMX Audio Guard (`audio/mods/CMakeLists.txt`)**:
   - Upstream `audio/mods/tfmx.h` guards its declaration behind `#if defined(ENABLE_SCUMM) || defined(DYNAMIC_MODULES)`.
   - Added `target_compile_definitions(scummvm_audio_trackers PRIVATE ENABLE_SCUMM=1)` so `tfmx.cpp` compiles its symbols without modifying upstream headers.
6. **SCUMM Engine Optional Subsystem Dependencies (`scripts/generate_engines_cmake.py`)**:
   - Upstream `scumm` (including subengines `he` and `rebel2_psx`) now links against `MacGUI` (`macgui_impl.cpp`, `macgui_v6.cpp`), `TinyGL`, and `VideoMedia` (`BinkDecoder`).
   - Added `"scumm": ["macgui", "tinygl", "bink"]` to `ENGINE_EXTRA_COMPONENTS`.
   - Verified `generate_engines_cmake.py` with `ENGINES_PRESET=ALL` parses and generates CMake targets for all **131** upstream engines cleanly.

### B. Feature Flags (`cmake/stammvm_config.h`)
1. **`USE_SJIS` & `USE_COKTEL_DECODER`**:
   - Upstream now guards `graphics/sjis.h` behind `#ifdef USE_SJIS` (required by `graphics/sjis.cpp` and `engines/scumm/charset.cpp`) and `video/coktel_decoder.h` behind `#ifdef USE_COKTEL_DECODER`.
   - Added `#define USE_SJIS 1` and `#define USE_COKTEL_DECODER 1` to `cmake/stammvm_config.h`.
2. **`FORBIDDEN_SYMBOL_ALLOW_ALL` Guard**:
   - Wrapped `#define FORBIDDEN_SYMBOL_ALLOW_ALL 1` in `#ifndef` to prevent MSVC `C4005` macro redefinition warnings.

### C. Upstream `GUI::` API Drift (`backends/stammvm/` & `gui/stammvm/`)
1. **`GUI::GuiObject` New Pure Virtuals (`backends/stammvm/stammvm_extra_options.cpp`)**:
   - Upstream `gui/object.h` made `handleMouseWheel(int, int, int)` and `registerTickleWidget(Widget *)` pure virtual on `GUI::GuiObject`.
   - Added overrides to `ProbeGuiBoss` in `backends/stammvm/stammvm_extra_options.cpp`.
2. **Removed Members/Methods in Upstream `GUI::` (`gui/stammvm/widget_stubs.cpp`)**:
   - Removed `_mouseUpdatedOnFocus` initializer from `GUI::Dialog` constructors.
   - Removed `Widget::hasVisibleScrollBar()`, `TabWidget::handleTickle()`, `ScrollContainerWidget::lostFocusWidget()`, and `RichTextWidget::lostFocusWidget()`.
3. **Added Virtual Methods in Upstream `GUI::` (`gui/stammvm/widget_stubs.cpp`)**:
   - Implemented `Dialog::registerTickleWidget` / `unregisterTickleWidget`.
   - Implemented `getSpokenDescription() const` on `ButtonWidget`, `CheckboxWidget`, `RadiobuttonWidget`, `SliderWidget`, `EditTextWidget`, `ListWidget`, `PopUpWidget`, and `TabWidget`.
   - Implemented `cancelDrag()` and `cancelTickle()` on `ListWidget`, `RichTextWidget`, and `ScrollContainerWidget`, plus `ScrollContainerWidget::handleDragHook`.
4. **New `GUI::ExtraGuiOptionsWidget` & Untouched `base/main.cpp` (`gui/stammvm/dialog_stubs.cpp`)**:
   - Upstream `engines/metaengine.cpp` now constructs `GUI::ExtraGuiOptionsWidget` directly in `MetaEngine::buildEngineOptionsWidget`. Added `GUI::ExtraGuiOptionsWidget` stub in `gui/stammvm/dialog_stubs.cpp` (creating child `CheckboxWidget`s so `stammvm_get_extra_gui_options` probing continues to work).
   - Added `GUI::LauncherChooser` (delegating `runModal()` to `StammVM::StammVMLauncherDialog`) and `GUI::dumpAllDialogs` stubs so upstream `base/main.cpp` compiles and links completely unmodified.

---

## 3. Clean 6-Commit Stack

The branch `feat/stammvm-clean-upstream` is organized as 6 purely additive commits on top of `upstream/master`:

1. `build(cmake): add modern CMake + vcpkg build system alongside upstream configure/make`
2. `build(engines): add generate_engines_cmake.py automated engine target & dependency generator`
3. `feat(backend): add StammVM headless OSystem, SessionRunner, and C ABI (stammvm_core DLL/Wasm)`
4. `feat(gui): add StammVM headless GUI & dialog stubs co-existing with upstream gui/`
5. `feat(flutter): add cross-platform Flutter Desktop/Mobile/Web UI port`
6. `docs: add REBASE_NOTES.md with upstream co-existence invariants and future rebase guide`

---

## 4. How to Rebase Future `upstream/master` Updates Cleanly

```powershell
# 1. Fetch latest upstream ScummVM
git fetch upstream

# 2. Rebase the 6-commit StammVM stack onto upstream/master
git rebase upstream/master
# Because only .gitignore, vcpkg.json, and AGENTS.md touch upstream files,
# any conflict will be trivial and isolated to those 3 files.

# 3. Verify all upstream engines parse cleanly (configure-only)
cmake -S . -B build_all_check -G Ninja `
  -DCMAKE_TOOLCHAIN_FILE="$env:VCPKG_ROOT/scripts/buildsystems/vcpkg.cmake" `
  -DCMAKE_BUILD_TYPE=Release -DENGINES_PRESET=ALL -DSTAMMVM_BUILD_FLUTTER_UI=OFF
Remove-Item -Recurse -Force build_all_check

# 4. Verify stammvm_core.dll compiles and links against the new upstream headers
cmake -S . -B build_verify -G Ninja `
  -DCMAKE_TOOLCHAIN_FILE="$env:VCPKG_ROOT/scripts/buildsystems/vcpkg.cmake" `
  -DCMAKE_BUILD_TYPE=Release -DENGINES_PRESET=NONE `
  -DENABLE_SCUMM=ON -DENABLE_LURE=ON -DENABLE_SKY=ON -DENABLE_AGI=ON `
  -DSTAMMVM_BUILD_FLUTTER_UI=OFF
cmake --build build_verify --target stammvm_core_shared
Remove-Item -Recurse -Force build_verify

# 5. If any upstream file moved or GUI::/OSystem API changed:
#    - Subsystem CMakeLists / config.h fixes -> amend Commit 1
#    - Engine generator mapping fixes        -> amend Commit 2
#    - OSystem / SessionRunner fixes         -> amend Commit 3
#    - GUI stub fixes                        -> amend Commit 4
#    - Document the new drift                -> amend Commit 6 (REBASE_NOTES.md)

# 6. Verify invariants and Flutter static analysis
git diff --diff-filter=D --name-only upstream/master..HEAD          # Must be empty
git diff --name-only upstream/master..HEAD -- engines/              # Must be only engines/CMakeLists.txt
Push-Location ports/flutter; flutter analyze; Pop-Location
```
