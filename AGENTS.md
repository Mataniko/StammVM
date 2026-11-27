# StammVM Developer & Agent Guidelines

This document outlines mandatory guidelines for AI agents and contributors working on the StammVM codebase to ensure continuous compatibility across supported platforms (macOS, Windows, Linux, Android, iOS) and compilers (Apple Clang, GCC, MSVC).

---

## 1. Cross-Compiler C++ Guidelines (Clang, GCC, MSVC)

All C++ code must strictly adhere to standard ISO C++20 and avoid compiler-specific non-standard extensions.

### A. Avoid C99 Compound Literals in C++
- **Rule**: Never use C99 parenthesized type literals like `(Type){ a, b }` in C++ source files.
- **Why**: GCC and Clang permit this as a GNU extension, but MSVC (`cl.exe /TP`) strictly rejects it with `error C4576: a parenthesized type followed by an initializer list is a non-standard explicit type conversion syntax`.

### B. Include What You Use (IWYU)
- **Rule**: Never rely on transitive header inclusions from other standard or engine headers.
- **Why**: MSVC's STL header hierarchy is aggressively modularized for compile speed; headers like `<vector>` or `<algorithm>` do NOT transitively include `<string>`, `<cstdint>`, or `<memory>`.
- **Checklist**:
  - Using `std::string` $\rightarrow$ `#include <string>`
  - Using `std::vector` $\rightarrow$ `#include <vector>`
  - Using `std::unique_ptr` / `std::shared_ptr` $\rightarrow$ `#include <memory>`
  - Using `std::clamp`, `std::min`, `std::max`, `std::sort` $\rightarrow$ `#include <algorithm>`
  - Using `std::filesystem` $\rightarrow$ `#include <filesystem>`
  - Using `uint8_t`, `uint32_t`, `int64_t` $\rightarrow$ `#include <cstdint>`

### C. Preprocessor & Macro Hygiene
- **Rule**: Guard all common macro definitions against redefinition.
- **Why**: Macros like `NOMINMAX` or `FORBIDDEN_SYMBOL_ALLOW_ALL` are defined across multiple subsystems and SDKs. Token or value differences cause MSVC warning `C4005: macro redefinition`.
- **Correct Pattern**:
  ```cpp
  #ifndef NOMINMAX
  #define NOMINMAX 1
  #endif
  ```
- Avoid unhandled compiler-specific pragmas like `#pragma mark` without guarding them, or suppress them portably via CMake compile options.

### D. Brace-Initialization Narrowing
- **Rule**: In `{}` brace initializers, ensure types match or use explicit `static_cast`.
- **Why**: Clang and GCC with `-Wc++11-narrowing` (and MSVC with `/W3`) reject implicit float-to-int or signed-to-unsigned conversions inside initializer lists.

### E. Namespace Hygiene & No `using namespace` in Headers
- **Rule**: Never use `using namespace <name>;` in any `.h` or `.hpp` header file.
- **Why**: Header-level `using namespace` injects symbols into every translation unit that includes the header, causing silent collisions, ambiguous symbol resolution, and namespace pollution.
- **Guidelines**:
  - In headers: always use fully qualified names (`std::string`, `StammVM::SessionRunner`).
  - In source files (`.cpp`): pulling in specific types via `using std::string;` is acceptable, but `using namespace std;` is strongly discouraged.
  - Internal helpers in `.cpp` files must reside in an anonymous `namespace { ... }`.

---

## 2. Dependency Management
- **All external libraries must be installed via `vcpkg`** (manifest mode in `vcpkg.json`).
- Do not commit vendored library sources directly into the tree when a vcpkg package exists (e.g. `sdl3`, `zlib`).

---

## 3. UI Architecture, Pure Facade Principle & Decoupling
- **Never Modify Upstream Engine Code (`engines/`)**:
  - **Rule**: Never edit or patch any files inside `engines/`. Upstream game engines must remain 100% untouched so ScummVM upstream merges stay clean and behavior remains authentic.
  - **Where fixes belong**: Any event translation (e.g., Keymapper custom engine actions), modal/dialog interception (`GUI::MessageDialog`, `GUI::TimedMessageDialog`, `SaveLoadChooser`), backend capabilities (`OSystem`), and save/load orchestration must be implemented strictly in `backends/stammvm/`, `gui/stammvm/`, `include/stammvm/`, and `ports/flutter/`.
- **Pure Facade Over ScummVM C++ Subsystems (No Re-Implementation in Host UI / Dart)**:
  - **Rule**: Host UIs (Flutter/Dart) must act strictly as a presentation and interaction facade on top of ScummVM's working C++ subsystems (`Common::ConfigManager` / `ConfMan`, `EngineManager` / `EngineMan`, `PluginManager`, `SaveFileManager`, `Audio::Mixer`, `OSystem`).
  - **Never re-implement ScummVM subsystem logic in Dart or UI code**: Do not parse or rewrite `.ini` configuration files in Dart, do not hardcode game file detection heuristics in Dart, and do not spawn separate CLI processes (`StammVM.exe --list-targets` / `--detect`) to work around missing FFI bindings.
  - **Single Source of Truth**: Expose thin C ABI functions in `include/stammvm/stammvm_api.h` (`stammvm_core`) that delegate directly to ScummVM's C++ classes (`ConfMan`, `EngineMan`, `MetaEngine`) so upstream ScummVM changes work automatically without duplicating logic across languages.

---

## 4. Research Artifacts & Repository Hygiene
- **Research Notes Location**: All research notes and investigative technical writeups must be saved as Markdown documents directly in the repository's `.research/` directory.
- **Source Control Invariant**: The `.research/` directory must never be tracked in source control; verify that `.research/` is listed in `.gitignore` and add it if missing.
