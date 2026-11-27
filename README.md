# StammVM

> [!IMPORTANT]
> **100% AI-Coded Experiment:** Every line of StammVM-specific code, build configuration, UI, and documentation in this repository was written entirely by AI on top of upstream [ScummVM](https://www.scummvm.org/).

**StammVM** is a playful pun on **ScummVM** — in Hebrew, *stam* (*סתם*) means **"for no reason"** or **"nothing"**.

It started as an experiment to answer a simple question:

> *"What if we didn't have to worry about maintaining dozens of legacy ports, and could focus exclusively on modern platforms — iOS, Android, Web, and Desktop (Windows, macOS, Linux)?"*

---

### Screenshots

| Desktop Library & Hero Stage | In-Game Pause, Save & Options (F5) |
| :---: | :---: |
| ![StammVM Desktop Library](docs/stammvm/desktop-hero.png) | ![StammVM In-Game Menu](docs/stammvm/ingame-menu.png) |

| WebAssembly (Live in Browser) | Mobile Portrait Detail |
| :---: | :---: |
| ![StammVM WebAssembly](docs/stammvm/ingame-wasm.png) | <img src="docs/stammvm/mobile-hero.png" alt="StammVM Mobile" width="260" /> |

---

### What's New in StammVM

- **Headless C++ Backend & Thin C ABI (`backends/stammvm/`, `include/stammvm/`, `gui/stammvm/`):** A clean `OSystem` implementation that delegates directly to ScummVM's native `ConfMan`, `EngineMan`, `SaveFileManager`, and `Audio::Mixer` through `libstammvm_core` — with native `AAudio` on Android, `SDL3` on desktop, and Web Audio in WebAssembly.
- **Modern CMake + vcpkg Build System (`CMakeLists.txt`, `cmake/`, `vcpkg.json`):** Automated CMake engine generation for all 125 upstream ScummVM engines, unified CMake + Flutter desktop builds (`StammVM.exe`), Android NDK (`arm64-v8a`) builds, and an Emscripten WebAssembly target for chromeless single-game web deployments.
- **Modern Cross-Platform Flutter UI (`ports/flutter/`):**
  - Adaptive desktop & mobile launcher with full-bleed hero artwork, Polaroid save-slot previews, and live SteamGridDB v2 artwork fetching & caching.
  - Native in-game F5 pause, save/load, and runtime options overlay (aspect ratio, CRT scanlines, live volume/mute, subtitles).
  - Mobile-first controls: app-wide immersive fullscreen, auto-hiding HUD pill, full-screen fine-precision virtual trackpad with corner L/R click pad, virtual gamepad overlay, native soft keyboard, and native Android/iOS folder pickers.
- **Easy to Keep Updated with Upstream:** Because an opinionated experiment like this is unlikely to ever be merged into upstream ScummVM, StammVM is structured as a **purely additive layer** (`0` deleted upstream files, `0` edits under `engines/`). Pulling in new engines and fixes from `scummvm/scummvm` is a clean, low-friction rebase.

---

## Original Upstream [ScummVM README](https://www.scummvm.org/) · [![Translation status](https://translations.scummvm.org/widgets/scummvm/-/scummvm/svg-badge.svg)](https://translations.scummvm.org/engage/scummvm/?utm_source=widget) [![PRs Welcome](https://img.shields.io/badge/PRs-welcome-brightgreen.svg)](CONTRIBUTING.md#pull-requests)

## About ScummVM

ScummVM allows you to play classic graphic point-and-click adventure games, text adventure games, and RPGs, as long as you already have the game data files. ScummVM replaces the executable files shipped with the games, which means you can now play your favorite games on all your favorite devices.

So how did ScummVM get its name? Many of the famous LucasArts adventure games, such as Maniac Mansion and the Monkey Island series, were created using a utility called SCUMM (Script Creation Utility for Maniac Mansion). The ‘VM’ in ScummVM stands for Virtual Machine.

While ScummVM was originally designed to run LucasArts’ SCUMM games, over time support has been added for many other games: see the full list [on our wiki](https://wiki.scummvm.org/index.php?title=Category:Supported_Games). Noteworthy titles include Broken Sword, Myst and Blade Runner, although there are countless other hidden gems to explore.

For more information, compatibility lists, details on donating, the
latest release, progress reports and more, please visit the ScummVM [home
page](https://www.scummvm.org/).

## Quickstart

For the impatient among you, here is how to get ScummVM running in five simple steps.

1. Download ScummVM from [our website](https://www.scummvm.org/downloads/) and install it.

2. Create a directory on your hard drive and copy the game datafiles from the original media to this directory. Repeat this for every game you want to play.

3. Start ScummVM, choose 'Add game', select the directory containing the game datafiles (do not try to select the datafiles themselves!) and press Choose.

4. The Game Options dialog opens to allow configuration of various settings for the game. These can be reconfigured at any time, but for now everything should be OK at the default settings.

5. Select the game you want to play in the list, and press Start. To play a game next time, skip to step 5, unless you want to add more games.

>
> Hint:
>
> To add multiple games in one go, click the small arrow on the 'Add game' button and choose 'Mass Add'. You are again asked to select a directory, only this time ScummVM will search through all subdirectories for supported games.



## Reporting a bug

To report a bug, go to the ScummVM [Issue Tracker](https://bugs.scummvm.org/) and log in with your GitHub account.

Please make sure the bug is reproducible, and still occurs in the latest git/[Daily build](https://buildbot.scummvm.org/#/dailybuilds) version. Also check the [compatibility list](https://www.scummvm.org/compatibility/) for that game, to ensure the issue is not already known. Please do not report bugs for games that are not listed as completable on the [Supported Games](https://wiki.scummvm.org/index.php?title=Category:Supported_Games) wiki page, or on the compatibility list. We already know those games have bugs!

Please include the following information in the bug report:

- ScummVM version (test the latest git/[Daily build](https://buildbot.scummvm.org/#/dailybuilds))
- Bug details, including instructions for how to reproduce the bug. If possible, include log files, screenshots, and any other relevant information.
- Game language
- Game version (for example, talkie or floppy)
- Platform and Compiler (for example, Win32, Linux or FreeBSD)
- An attached saved game, if possible.
- If this bug only occurred recently, include the last version without the bug, and the first version with the bug. That way we can fix it quicker by looking at the changes made.

Finally, please report each issue separately; do not file multiple issues on the same ticket. It is difficult to track the status of each individual bug when they aren't on their own tickets.

## Documentation

### User documentation

For everything you need to know about how to use ScummVM, see our [user documentation](https://docs.scummvm.org/).

### The ScummVM Wiki

[The wiki](https://wiki.scummvm.org/) is the place to go for information about every game supported by ScummVM. If you're a developer, there's also some very handy information in the Developer section.

### Changelog

Our extensive change log is available [here](NEWS.md).

## SAST Tools

[PVS-Studio](https://pvs-studio.com/en/pvs-studio/?utm_source=github&utm_medium=organic&utm_campaign=open_source) - static analyzer for C, C++, C#, and Java code.

## Credits

A massive thank you to the entire team for making the ScummVM project possible. See the credits [here](AUTHORS)!

-----

> Good Luck and Happy Adventuring\!
> The ScummVM team.
> <https://www.scummvm.org/>

---

> [!NOTE]
> **AI Disclosure:** All StammVM additions in this fork (the headless backend, CMake/vcpkg build system, Flutter frontend, mobile/WebAssembly ports, and this StammVM README section) were **entirely and fully AI-coded** on top of upstream ScummVM.
