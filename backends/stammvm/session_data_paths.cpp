/* ScummVM - Graphic Adventure Engine
 *
 * ScummVM is the legal property of its developers, whose names
 * are too numerous to list here. Please refer to the COPYRIGHT
 * file distributed with this source distribution.
 *
 * This program is free software: you can redistribute it and/or modify
 * it under the terms of the GNU General Public License as published by
 * the Free Software Foundation, either version 3 of the License, or
 * (at your option) any later version.
 *
 * This program is distributed in the hope that it will be useful,
 * but WITHOUT ANY WARRANTY; without even the implied warranty of
 * MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
 * GNU General Public License for more details.
 *
 * You should have received a copy of the GNU General Public License
 * along with this program.  If not, see <http://www.gnu.org/licenses/>.
 *
 */

#include "backends/stammvm/session_data_paths.h"

#include "backends/stammvm/system_stammvm.h"
#include "base/plugins.h"
#include "common/archive.h"
#include "common/config-manager.h"
#include "common/fs.h"
#include "common/path.h"
#include "common/platform.h"
#include "common/savefile.h"
#include "common/system.h"
#include "engines/engine.h"
#include "engines/metaengine.h"
#include "graphics/paletteman.h"
#include "graphics/surface.h"

#include <SDL3/SDL.h>
#include <cstdint>
#include <cstdlib>
#include <cstring>
#include <filesystem>
#include <fstream>
#include <mutex>
#include <string>
#include <system_error>
#include <vector>

namespace StammVM {

std::recursive_mutex &ffiSubsystemMutex() {
	static std::recursive_mutex s_mutex;
	return s_mutex;
}

std::string resolveDefaultConfigFilePath() {
	std::error_code ec;
#if defined(_WIN32)
	if (const char *appdata = std::getenv("APPDATA")) {
		std::filesystem::path scummDir = std::filesystem::path(appdata) / "ScummVM";
		std::filesystem::path scummIni = scummDir / "scummvm.ini";
		if (std::filesystem::exists(scummIni, ec) || std::filesystem::exists(scummDir, ec)) {
			std::filesystem::create_directories(scummDir, ec);
			return scummIni.make_preferred().string();
		}
	}
#elif defined(__APPLE__)
	if (const char *home = std::getenv("HOME")) {
		std::filesystem::path prefFile = std::filesystem::path(home) / "Library" / "Preferences" / "ScummVM Preferences";
		if (std::filesystem::exists(prefFile, ec)) {
			return prefFile.string();
		}
	}
#else
	if (const char *xdg = std::getenv("XDG_CONFIG_HOME")) {
		std::filesystem::path xdgIni = std::filesystem::path(xdg) / "scummvm" / "scummvm.ini";
		if (std::filesystem::exists(xdgIni, ec)) {
			return xdgIni.string();
		}
	} else if (const char *home = std::getenv("HOME")) {
		std::filesystem::path homeIni = std::filesystem::path(home) / ".config" / "scummvm" / "scummvm.ini";
		if (std::filesystem::exists(homeIni, ec)) {
			return homeIni.string();
		}
	}
#endif
	const char *candidates[] = {
		"scummvm.ini",
		"../scummvm.ini",
		"../../scummvm.ini",
		"stammvm.ini",
		"../stammvm.ini",
		"../../stammvm.ini"};
	for (const char *cand : candidates) {
		if (std::filesystem::exists(cand, ec)) {
			return std::filesystem::absolute(cand, ec).make_preferred().string();
		}
	}
	if (const char *basePath = SDL_GetBasePath()) {
		std::filesystem::path baseDir(basePath);
		for (const char *iniName : {"scummvm.ini", "stammvm.ini"}) {
			if (std::filesystem::exists(baseDir / iniName, ec)) {
				return (baseDir / iniName).make_preferred().string();
			}
			if (baseDir.has_parent_path() && std::filesystem::exists(baseDir.parent_path() / iniName, ec)) {
				return (baseDir.parent_path() / iniName).make_preferred().string();
			}
		}
	}
#if defined(_WIN32)
	if (const char *appdata = std::getenv("APPDATA")) {
		std::filesystem::path scummDir = std::filesystem::path(appdata) / "ScummVM";
		std::filesystem::create_directories(scummDir, ec);
		return (scummDir / "scummvm.ini").make_preferred().string();
	}
#endif
	return "scummvm.ini";
}

std::string resolveDefaultSavePath() {
	std::error_code ec;
#if defined(_WIN32)
	if (const char *appdata = std::getenv("APPDATA")) {
		std::filesystem::path saveDir = std::filesystem::path(appdata) / "ScummVM" / "Saved games";
		std::filesystem::create_directories(saveDir, ec);
		if (std::filesystem::exists(saveDir, ec)) {
			return saveDir.make_preferred().string();
		}
	}
#elif defined(__APPLE__)
	if (const char *home = std::getenv("HOME")) {
		std::filesystem::path saveDir = std::filesystem::path(home) / "Documents" / "ScummVM Savegames";
		std::filesystem::create_directories(saveDir, ec);
		if (std::filesystem::exists(saveDir, ec)) {
			return saveDir.string();
		}
	}
#else
	if (const char *xdg = std::getenv("XDG_DATA_HOME")) {
		std::filesystem::path saveDir = std::filesystem::path(xdg) / "scummvm" / "saves";
		std::filesystem::create_directories(saveDir, ec);
		if (std::filesystem::exists(saveDir, ec)) {
			return saveDir.string();
		}
	} else if (const char *home = std::getenv("HOME")) {
		std::filesystem::path saveDir = std::filesystem::path(home) / ".local" / "share" / "scummvm" / "saves";
		std::filesystem::create_directories(saveDir, ec);
		if (std::filesystem::exists(saveDir, ec)) {
			return saveDir.string();
		}
	}
#endif
	std::filesystem::path localSaves = std::filesystem::current_path(ec) / "saves";
	std::filesystem::create_directories(localSaves, ec);
	return localSaves.make_preferred().string();
}

void registerBundledEngineExtraPaths(Common::SearchSet &s, int priority, const std::string &configPath) {
	std::error_code ec;
	std::vector<std::filesystem::path> bases;
	bases.push_back(std::filesystem::current_path(ec));
	if (!configPath.empty()) {
		std::filesystem::path cp(configPath);
		if (cp.has_parent_path()) {
			bases.push_back(cp.parent_path());
		}
	}
	if (const char *basePath = SDL_GetBasePath()) {
		bases.emplace_back(basePath);
	}

	auto tryAddDir = [&s, priority](const std::filesystem::path &dir) {
		std::error_code dirEc;
		if (std::filesystem::exists(dir, dirEc) && std::filesystem::is_directory(dir, dirEc)) {
			std::string dirStr = dir.string();
			Common::FSNode node(Common::Path(dirStr.c_str(), Common::Path::kNativeSeparator));
			if (node.exists() && node.isDirectory()) {
				s.addDirectory(node, priority, 2);
			}
		}
	};

	for (const auto &base : bases) {
		if (base.empty())
			continue;
		std::filesystem::path cur = base;
		for (int depth = 0; depth < 6; ++depth) {
			if (depth == 0) {
				tryAddDir(cur);
			}
			tryAddDir(cur / "dists" / "engine-data");
			tryAddDir(cur / "engine-data");
			tryAddDir(cur / "data");
			if (!cur.has_parent_path() || cur.parent_path() == cur)
				break;
			cur = cur.parent_path();
		}
	}
}

void registerConfiguredExtraPaths() {
	if (ConfMan.hasKey("extrapath")) {
		Common::FSNode extraDir(ConfMan.getPath("extrapath"));
		if (extraDir.exists() && extraDir.isDirectory()) {
			SearchMan.addDirectory(extraDir);
		}
	}
	if (ConfMan.hasKey("extrapath", Common::ConfigManager::kApplicationDomain)) {
		Common::FSNode appExtraDir(ConfMan.getPath("extrapath", Common::ConfigManager::kApplicationDomain));
		if (appExtraDir.exists() && appExtraDir.isDirectory() &&
			!SearchMan.hasArchive(appExtraDir.getPath().toString(Common::Path::kNativeSeparator))) {
			SearchMan.addDirectory(appExtraDir);
		}
	}
}

std::string normalizeMusicDriverForEngine(const std::string &rawDriver, const std::string &engineId) {
	if (rawDriver.empty()) {
		return rawDriver;
	}
	if (engineId == "agi") {
		if (rawDriver == "adlib" || rawDriver == "gm" || rawDriver == "windows" ||
			rawDriver == "coreaudio" || rawDriver == "alsa" || rawDriver == "fluidsynth" ||
			rawDriver == "mt32") {
			return "auto";
		}
	}
	if (rawDriver == "gm"
#if !defined(USE_FLUIDSYNTH)
		|| rawDriver == "fluidsynth"
#endif
	) {
#if defined(_WIN32)
		return "windows";
#elif defined(__APPLE__)
		return "coreaudio";
#else
		return "alsa";
#endif
	}
	return rawDriver;
}

std::string resolveSaveScreenshotPath(const std::string &saveDir, const std::string &gamePath, const std::string &gameId, int slot) {
	const std::string fileName = gameId + "_save_" + std::to_string(slot) + ".bmp";
	if (!saveDir.empty()) {
		std::filesystem::path p = std::filesystem::path(saveDir) / fileName;
		return p.string();
	}
	if (!gamePath.empty()) {
		std::filesystem::path p = std::filesystem::path(gamePath) / fileName;
		return p.string();
	}
	return fileName;
}

bool saveSurfaceToBmp(const Graphics::Surface *surf, const std::string &filePath) {
	if (!surf || !surf->getPixels() || surf->w <= 0 || surf->h <= 0 || filePath.empty()) {
		return false;
	}
	const int w = surf->w;
	const int h = surf->h;
	const uint32_t rowStride = ((static_cast<uint32_t>(w) * 3u + 3u) & ~3u);
	const uint32_t pixelDataSize = rowStride * static_cast<uint32_t>(h);
	const uint32_t fileSize = 54u + pixelDataSize;

	std::error_code ec;
	std::filesystem::path outPath(filePath);
	if (outPath.has_parent_path()) {
		std::filesystem::create_directories(outPath.parent_path(), ec);
	}

	std::ofstream out(outPath, std::ios::binary | std::ios::trunc);
	if (!out.is_open()) {
		return false;
	}

	uint8_t header[54];
	std::memset(header, 0, sizeof(header));
	header[0] = 'B';
	header[1] = 'M';
	auto writeLe32 = [&](int offset, uint32_t val) {
		header[offset + 0] = static_cast<uint8_t>(val & 0xFFu);
		header[offset + 1] = static_cast<uint8_t>((val >> 8) & 0xFFu);
		header[offset + 2] = static_cast<uint8_t>((val >> 16) & 0xFFu);
		header[offset + 3] = static_cast<uint8_t>((val >> 24) & 0xFFu);
	};
	writeLe32(2, fileSize);
	writeLe32(10, 54u);
	writeLe32(14, 40u);
	writeLe32(18, static_cast<uint32_t>(w));
	writeLe32(22, static_cast<uint32_t>(h));
	header[26] = 1;
	header[27] = 0;
	header[28] = 24;
	header[29] = 0;
	writeLe32(34, pixelDataSize);

	out.write(reinterpret_cast<const char *>(header), sizeof(header));

	std::vector<uint8_t> rowBuf(rowStride, 0);
	for (int y = h - 1; y >= 0; --y) {
		for (int x = 0; x < w; ++x) {
			uint8 r = 0, g = 0, b = 0;
			const void *ptr = surf->getBasePtr(x, y);
			uint32 color = 0;
			if (surf->format.bytesPerPixel == 2) {
				color = *static_cast<const uint16 *>(ptr);
				surf->format.colorToRGB(color, r, g, b);
			} else if (surf->format.bytesPerPixel == 4) {
				color = *static_cast<const uint32 *>(ptr);
				surf->format.colorToRGB(color, r, g, b);
			} else if (surf->format.bytesPerPixel == 3) {
				const uint8 *p = static_cast<const uint8 *>(ptr);
				r = p[0];
				g = p[1];
				b = p[2];
			} else if (surf->format.bytesPerPixel == 1) {
				const uint8 idx = *static_cast<const uint8 *>(ptr);
				if (g_system && g_system->getPaletteManager()) {
					byte rgb[3] = {0, 0, 0};
					g_system->getPaletteManager()->grabPalette(rgb, idx, 1);
					r = rgb[0];
					g = rgb[1];
					b = rgb[2];
				} else {
					r = g = b = idx;
				}
			}
			rowBuf[static_cast<size_t>(x) * 3u + 0u] = b;
			rowBuf[static_cast<size_t>(x) * 3u + 1u] = g;
			rowBuf[static_cast<size_t>(x) * 3u + 2u] = r;
		}
		out.write(reinterpret_cast<const char *>(rowBuf.data()), static_cast<std::streamsize>(rowStride));
	}
	out.flush();
	return out.good();
}

bool isSaveSlotFlushedOnDisk(OSystem_StammVM *system,
							 Engine *activeEngine,
							 const std::string &gameId,
							 int autoSlot,
							 int saveSlot,
							 const std::string &saveDesc) {
	if (system && system->getSavefileManager()) {
		Common::StringArray lockedFiles;
		system->getSavefileManager()->updateSavefilesList(lockedFiles);
	}
	if (!activeEngine || !activeEngine->getMetaEngine()) {
		return true;
	}
	Common::String target = ConfMan.getActiveDomainName();
	if (target.empty()) {
		target = gameId.c_str();
	}
	SaveStateList list = activeEngine->getMetaEngine()->listSaves(target.c_str());
	for (const auto &item : list) {
		if (item.getSaveSlot() == saveSlot) {
			if (saveSlot == autoSlot || saveDesc.empty() || item.getDescription() == saveDesc.c_str() ||
				item.getDescription().hasPrefix(saveDesc.c_str()) ||
				saveDesc.rfind(item.getDescription().c_str(), 0) == 0) {
				return true;
			}
		}
	}
	return false;
}

Common::String resolveConfDomain(const char *domain) {
	if (!domain || !*domain || std::strcmp(domain, "scummvm") == 0) {
		return Common::ConfigManager::kApplicationDomain;
	}
	return Common::String(domain);
}

const Plugin *findPluginForEngineOrGame(std::string &inoutEngineId,
										const Common::String &targetName,
										const Common::String &actualGameId) {
	if (inoutEngineId.empty() && !targetName.empty() && ConfMan.hasKey("engineid", targetName)) {
		inoutEngineId = ConfMan.get("engineid", targetName).c_str();
	}
	const Plugin *enginePlugin = nullptr;
	if (!inoutEngineId.empty()) {
		enginePlugin = PluginMan.findEnginePlugin(inoutEngineId.c_str());
	}
	if (!enginePlugin) {
		QualifiedGameList matches = EngineMan.findGamesMatching("", actualGameId.c_str());
		if (!matches.empty()) {
			inoutEngineId = matches[0].engineId.c_str();
			enginePlugin = PluginMan.findEnginePlugin(inoutEngineId.c_str());
		}
	}
	return enginePlugin;
}

void configureSessionConfDomain(OSystem_StammVM *system,
								std::string &inoutConfigPath,
								const std::string &gameId,
								const std::string &engineId,
								const std::string &gamePath,
								const std::string &platform,
								const std::string &extra,
								Common::String &outTargetName,
								Common::String &outActualGameId) {
	std::error_code ec;
	if (!inoutConfigPath.empty() && std::filesystem::exists(inoutConfigPath, ec)) {
		std::string absCfg = std::filesystem::absolute(inoutConfigPath, ec).make_preferred().string();
		inoutConfigPath = absCfg;
		system->setConfigPath(absCfg);
		if (ConfMan.getGameDomains().empty()) {
			ConfMan.loadConfigFile(Common::Path(absCfg.c_str(), Common::Path::kNativeSeparator), "");
		}
	} else {
		std::string defaultCfg = system->getConfigPath();
		if (!defaultCfg.empty() && std::filesystem::exists(defaultCfg, ec)) {
			inoutConfigPath = defaultCfg;
			if (ConfMan.getGameDomains().empty()) {
				ConfMan.loadConfigFile(Common::Path(defaultCfg.c_str(), Common::Path::kNativeSeparator), "");
			}
		}
	}

	// Configure ConfMan domain for the target game while preserving existing scummvm.ini keys
	outTargetName = gameId.c_str();
	if (!ConfMan.hasGameDomain(outTargetName)) {
		ConfMan.addGameDomain(outTargetName);
	}
	if (!ConfMan.hasKey("gameid", outTargetName)) {
		ConfMan.set("gameid", outTargetName, outTargetName);
	}
	outActualGameId = ConfMan.get("gameid", outTargetName);
	if (outActualGameId.empty()) {
		outActualGameId = outTargetName;
	}

	if (!gamePath.empty()) {
		ConfMan.set("path", Common::String(gamePath.c_str()), outTargetName);
	}
	if (!platform.empty() && !ConfMan.hasKey("platform", outTargetName)) {
		Common::Platform parsedPlat = Common::parsePlatform(platform.c_str());
		if (parsedPlat != Common::kPlatformUnknown) {
			ConfMan.set("platform", Common::getPlatformCode(parsedPlat), outTargetName);
		} else {
			ConfMan.set("platform", Common::String(platform.c_str()), outTargetName);
		}
	}
	if (!extra.empty() && !ConfMan.hasKey("extra", outTargetName)) {
		ConfMan.set("extra", Common::String(extra.c_str()), outTargetName);
	}
	if (!engineId.empty() && !ConfMan.hasKey("engineid", outTargetName)) {
		ConfMan.set("engineid", Common::String(engineId.c_str()), outTargetName);
	}
	if (!ConfMan.hasKey("language", outTargetName)) {
		ConfMan.set("language", "en", outTargetName);
	}
	ConfMan.registerDefault("check_gamedata", false);
	ConfMan.registerDefault("enable_unsupported_game_warning", false);
	ConfMan.registerDefault("talkspeed", 60);
	ConfMan.registerDefault("music_volume", 192);
	ConfMan.registerDefault("sfx_volume", 192);
	ConfMan.registerDefault("speech_volume", 192);
	ConfMan.registerDefault("subtitles", false);
	ConfMan.registerDefault("speech_mute", false);
	ConfMan.registerDefault("mute", false);
	ConfMan.registerDefault("aspect_ratio", false);
	ConfMan.registerDefault("fullscreen", false);
	ConfMan.registerDefault("filtering", false);
	ConfMan.registerDefault("autosave_period", 300);
	if (!ConfMan.hasKey("autosave_period", outTargetName) && !ConfMan.hasKey("autosave_period")) {
		ConfMan.setInt("autosave_period", 300, Common::ConfigManager::kTransientDomain);
	}
	ConfMan.setActiveDomain(outTargetName);
	EngineMan.upgradeTargetIfNecessary(outTargetName);
	outActualGameId = ConfMan.get("gameid", outTargetName);
	if (outActualGameId.empty()) {
		outActualGameId = outTargetName;
	}

	// Ensure savepath is configured on OSystem_StammVM (using ScummVM's default or configured savepath)
	if (ConfMan.hasKey("savepath")) {
		Common::Path sp = ConfMan.getPath("savepath");
		std::string spStr = sp.toString(Common::Path::kNativeSeparator).c_str();
		if (!spStr.empty()) {
			std::filesystem::create_directories(spStr, ec);
			system->setSavePath(spStr);
		}
	} else {
		std::string defaultSaves = system->getSavePath();
		if (!defaultSaves.empty()) {
			std::filesystem::create_directories(defaultSaves, ec);
			system->setSavePath(defaultSaves);
		}
	}
}

} // namespace StammVM
