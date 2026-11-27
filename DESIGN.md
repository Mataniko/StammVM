# StammVM Design System (`DESIGN.md`)

**Direction**: *Dark Archival Stage + Borderless Hero Vapor Bleed (`C2`) / Sampled WCAG AAA Stage + Tilted 3-Card Polaroid Save Stack + Printed Spec Sticker (`GUIO_*` Capability-Driven)*  
**Target Surface**: Adaptive Unified Application (`ports/flutter` + `libstammvm` FFI + `backends/stammvm`)  
**Core Principle**: Unmistakable 1990s PC Big-Box collector's archive personality paired with a zero-friction critical user journey: **pick a game and click Play**.

---

## 1. Visual Motif & Adaptive Architecture

### 1.1 Obsidian Archival Sidebar & Mobile Library Shelf (`#141413` / `#111110`)
- **Responsive Breakpoints**:
  - **Desktop (`>= 900px`)**: `300px` wide obsidian archival left rail (`#141413` surface over `#111110` recessed well) alongside the main stage.
  - **Compact Landscape (`640px..899px`)**: `235px` compact obsidian left library rail alongside the main stage.
  - **Portrait Mobile (`< 640px`)**: Full-screen **Archival Library Shelf** when browsing the library; selecting a game transitions to the full-screen detail stage with a top-left `← Library` pill button (`Semantics(button: true, label: 'Back to Library')`).
- **Monochrome Archival Game Rows (No Rainbow Spines)**:
  - Displays a crisp game cover/icon thumbnail (`38×38px` desktop / `44×44px` mobile) or warm archival monogram badge (`SM`, `LT`, `DT`), bold game title (`#FAF8F4` active / `#D8D3C8` inactive), and compact `platform · shortMediaLabel` metadata (`DOS · CD`, `DOS · Floppy`) with optional save count badge (`1 SAVE`, `3 SAVES`) and gold `★` favorite indicator (`#E5C158`).
  - **Restrained Monochrome Selection**: Selected rows use a warm charcoal highlight (`#24221F` fill with subtle `#38342E` border and `#FAF8F4` cream ink) without rainbow left spines, keeping visual focus on the hero artwork and stage.
- **Footer Actions**: Warm ivory `+ Add Game` primary button (`#FAF8F4` fill, `#181715` dark ink text) paired with a tactile `⚙` Global Settings icon button (`40×40px`).

### 1.2 Top Hero Backdrop & Archival Cover Band
- **With Artwork (`fanart`, `hero`, `boxArt`)**:
  - Displays the game's authentic Box Art / Key Art edge-to-edge (`BoxFit.cover`, `Alignment(0.0, -0.25)`) with the official transparent Game Logo overlaid at bottom-left, grounded by a mode-tuned bottom-edge vignette.
- **No-Art Fallback (Editorial Deep-Ink Typographic Cover Band)**:
  - When no external box art or hero image is present (e.g., *Lure of the Temptress*, *King's Quest IV*), renders a deep WCAG AAA contrast cover band (`luminance <= 0.052`) with a top metadata strip (`ENGINE: <ID>` on the left, `<PLATFORM> · <MEDIA> · ENGLISH` on the right) and an archival monogram emblem (`ARCHIVE EDITION` / `Big-Box Collector’s Archive · <ShortMedia>`).

### 1.3 Dual Stage Color Modes (`StageColorMode`)
- **Neutral Dark Stage (`StageColorMode.neutralBleed`)**:
  - Grounds the detail view in a warm obsidian stage (`#1A1918`) with the **`C2` Borderless Vapor Melt** (`_buildNeutralStageBleed`): a vertically mirrored, saturation-boosted (`2.30×`), `58×48` sigma blurred reflection of the hero artwork (`315px` throw, `2px` seam overlap) that melts seamlessly into `#1A1918` with zero hard seam line.
- **Artwork-Sampled Stage (`StageColorMode.sampled`, Default)**:
  - Dynamically samples the hero or box artwork via `ArtworkStagePalette` to build a rich vertical gradient (`stageTop` $\rightarrow$ `stageBottom`) clamped to WCAG AAA dark luminance (`<= 0.068` top, `<= 0.035` bottom) so `#FAF8F4` stage titles and `#EDE8DF` metadata bylines always exceed `10.5:1` contrast.
- **Launch Deck (`▶ PLAY` + Edition Metadata + `★ FAVORITE`)**:
  - Tactile warm-ivory `▶ PLAY` CTA (`#FAF8F4` fill, `#181715` ink, hard offset shadow; switches to `#282624` `■ STOP GAME` while running) alongside the uppercase game title, platform/media stage pills, interactive `★ FAVORITE` toggle pill, and `Developer · Year · Engine` byline.

### 1.4 Tilted 3-Card Polaroid Save Stack (`SavePolaroidStack`)
- **When Save States Exist (`1..N` Saves)**:
  - Renders a tactile archival Polaroid card (`#FAF8F3` warm paper frame, subtle resting tilt `0.018 rad`, deep drop shadow) overlapping the right side of the hero seam.
  - When `2+` saves exist, up to 2 older save Polaroids (`#EFEBE0` and `#E5DFD0`) peek out underneath at natural counter-angles (`-0.072 rad` and `+0.078 rad`), with interactive hover/tap cycling, horizontal swipe gestures, and a bottom chin flipper (`< 1 / N · LATEST >`).
  - Displays the 4:3 save screenshot (or monogram fallback), `AUTO` badge when slot `0` / autosave, uppercase save description, canonical ScummVM save filename (`samnmax.s01`), and a dark `#181715` (hover `#9E2B06` terracotta) `▶ CONTINUE` (latest desktop slot) or `▶ LOAD` action button that launches directly into that save slot.
- **When No Save Exists**:
  - Completely omitted—never renders an empty placeholder frame.

### 1.5 Printed Box Spec Sticker (`SYSTEM & EDITION SPECIFICATIONS`)
- **Material & Header**:
  - Warm archival paper surface (`#FAF8F3` / `#F6F2E8`), rounded `10px` corners, and a dark charcoal `#181715` header strip displaying `SYSTEM & EDITION SPECIFICATIONS` on the left and live override status (`Using Global Defaults` or `● N Custom` + `↺ Reset Custom`) on the right.
- **Capability-Driven Stamped Inline Specs (`GUIO_*`)**:
  - **4-Column Row on Desktop (`>= 900px`), 2×2 Grid on Compact Landscape (`640..899px`) & Portrait Mobile (`< 640px`)**:
    1. **`GRAPHICS & ASPECT`**: `4:3 PIXEL · 4:3 CRT · STRETCH`
    2. **`SOUND HARDWARE`**: `AUTO · MT-32 · ADLIB · GM`
    3. **`DIALOGUE`**: `VOICE + SUBS · VOICE · SUBS` (or locked `Subtitles Only (Floppy)` badge when `GUIO_NOSPEECH` / `hasNoSpeech` is active)
    4. **`DISPLAY MODE` / `TOUCH INPUT`**: `WINDOWED · FULLSCREEN` on desktop, or `TOUCH INPUT: DIRECT · TRACKPAD` on mobile/compact viewports.
  - **Engine & Edition Extra Options Band (`ExtraEngineOptionsBand`, `#F5F1E6`)**:
    - Surfaces per-game `MetaEngine` boolean options (`Enable the original GUI and Menu`, `Load modded audio`, `Show alternative intro`, etc.) with `<kbd>` keycap hints (`F5 Original Menu`, `Ctrl+F5 StammVM Menu`).
  - **Interactive Ink Stamp States**:
    - Active global default choice is stamped in solid `#181715` charcoal ink with `#FAF8F4` cream text.
    - Per-game custom override is stamped in `#9E2B06` warm terracotta ink with `#FAF8F4` text and a `● CUSTOM` indicator badge.
- **Sticker Footer (`#EDE8DC`)**:
  - Displays the game folder path chip on the left (interactive `Open Folder ↗` on desktop/landscape; compact read-only path chip on mobile portrait) and a safe two-step inline `Remove Game` $\rightarrow$ `Confirm Remove? / Cancel` action on the right.

---

## 2. Canonical Color & Surface Tokens

| Token | Hex | Role |
| :--- | :--- | :--- |
| `sidebarBg` | `#141413` | Obsidian library sidebar & mobile shelf surface |
| `sidebarRecessed` | `#111110` | Recessed search input & footer bar well |
| `neutralStageBg` | `#1A1918` | Neutral dark stage canvas (`StageColorMode.neutralBleed`) |
| `stageTitleInk` | `#FAF8F4` | WCAG AAA stage title & primary button surface (`>= 10.5:1`) |
| `stageBylineInk` | `#EDE8DF` | Edition byline & secondary stage metadata |
| `polaroidPaper` | `#FAF8F3` | Front Polaroid frame & `PrintedSpecSticker` primary paper |
| `specBandPaper` | `#F5F1E6` | `ExtraEngineOptionsBand` warm archival paper strip |
| `specFooterPaper` | `#EDE8DC` | Spec Sticker recessed pill well & footer strip |
| `charcoalInk` | `#181715` | Spec Sticker header strip & active default stamp fill |
| `overrideTerracotta` | `#9E2B06` | Custom per-game override stamp fill & `● CUSTOM` badge |
| `dangerCrimson` | `#B91C1C` | Inline destructive confirmation (`Confirm Remove?`) |
| `favoriteGold` | `#E5C158` | `★` Favorite badge & hero favorite toggle accent |

---

## 3. Configuration & `GUIO_*` Capability Architecture

1. **Canonical `ConfMan` Domain Precedence**:
   - Global settings read and write `Common::ConfigManager::kApplicationDomain` (`[scummvm]`).
   - Per-game overrides read and write the game's target domain (`[<target>]`) and can be individually or globally reverted via `ConfMan.removeKey(key, domain)`.
2. **Canonical ScummVM Keys & Types**:
   - `aspect_ratio` (`bool`), `fullscreen` (`bool`), `filtering` (`bool`), `stretch_mode` (`String`: `"default"`, `"pixel-perfect"`, `"fit"`, `"stretch"`, `"center"`), `music_driver` (`String`: `"auto"`, `"mt32"`, `"adlib"`, `"fluidsynth"`, `"windows"`, `"pcspk"`, `"null"`), `opl_driver` (`String`: `"auto"`, `"db"`, `"nuked"`, `"mame"`).
   - **Dialogue Mode**: Stored as ScummVM's canonical pair `subtitles` (`bool`) + `speech_mute` (`bool`):
     - `VOICE + SUBS`: `subtitles = true`, `speech_mute = false`
     - `VOICE`: `subtitles = false`, `speech_mute = false`
     - `SUBS`: `subtitles = true`, `speech_mute = true`
   - **Audio Volumes**: UI sliders (`0..100%`) map linearly to ScummVM's mixer range `0..256` (`Audio::Mixer::kMaxMixerVolume = 256`).
   - **Capability Preservation**: Target domains preserve `guioptions` (`Common::getGameGUIOptionsDescription`) and `language` (`Common::getLanguageCode`) during game detection so `GUIO_NOSPEECH`, `GUIO_NOMIDI`, `GUIO_NOASPECT`, and `MetaEngine::getExtraGuiOptions` drive the UI automatically.
