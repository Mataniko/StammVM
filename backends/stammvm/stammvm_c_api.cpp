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

#include "stammvm/stammvm_api.h"

#include "backends/stammvm/session_data_paths.h"
#include "backends/stammvm/session_runner.h"
#include "backends/stammvm/stammvm_extra_options.h"
#include "backends/stammvm/system_stammvm.h"
#include "base/commandLine.h"
#include "base/plugins.h"
#include "base/version.h"
#include "common/config-manager.h"
#include "common/fs.h"
#include "common/gui_options.h"
#include "common/language.h"
#include "common/path.h"
#include "common/platform.h"
#include "common/savefile.h"
#include "common/str.h"
#include "common/system.h"
#include "engines/metaengine.h"
#include "graphics/surface.h"

#include <cstdint>
#include <cstring>
#include <filesystem>
#include <memory>
#include <mutex>
#include <string>
#include <system_error>

struct StammVM_Session {
	std::unique_ptr<StammVM::SessionRunner> runner;
};

namespace {

std::unique_ptr<StammVM::OSystem_StammVM> g_ffiHostSystem;
bool g_ffiConfigLoaded = false;
std::string g_ffiLoadedConfigPath;

void detectGamesInDirRecursive(const std::filesystem::path &dirPath, StammVM_DetectedGame *outGames, int maxGames, int &count, int depth) {
	if (depth > 5 || count >= maxGames)
		return;

	std::error_code ec;
	if (!std::filesystem::exists(dirPath, ec) || !std::filesystem::is_directory(dirPath, ec))
		return;

	std::string pathStr = dirPath.string();
	Common::FSNode rootNode(Common::Path(pathStr.c_str(), Common::Path::kNativeSeparator));
	Common::FSList subFiles;
	if (rootNode.getChildren(subFiles, Common::FSNode::kListAll)) {
		DetectionResults results = EngineMan.detectGames(subFiles, 0, false);
		::DetectedGames detected = results.listDetectedGames();

		for (const auto &g : detected) {
			if (!g.canBeAdded || g.gameId.empty())
				continue;
			if (count >= maxGames)
				break;

			bool alreadyAdded = false;
			for (int i = 0; i < count; ++i) {
				if (std::strcmp(outGames[i].gameId, g.gameId.c_str()) == 0 &&
					std::strcmp(outGames[i].path, pathStr.c_str()) == 0) {
					alreadyAdded = true;
					break;
				}
			}
			if (alreadyAdded)
				continue;

			StammVM_DetectedGame &dst = outGames[count++];
			std::memset(&dst, 0, sizeof(dst));
			std::strncpy(dst.gameId, g.gameId.c_str(), sizeof(dst.gameId) - 1);
			std::strncpy(dst.engineId, g.engineId.c_str(), sizeof(dst.engineId) - 1);
			std::strncpy(dst.description, g.description.c_str(), sizeof(dst.description) - 1);
			std::strncpy(dst.path, pathStr.c_str(), sizeof(dst.path) - 1);
			std::string plat = Common::getPlatformDescription(g.platform);
			std::strncpy(dst.platform, plat.c_str(), sizeof(dst.platform) - 1);
			std::strncpy(dst.extra, g.extra.c_str(), sizeof(dst.extra) - 1);

			const char *langCode = (g.language != Common::UNK_LANG) ? Common::getLanguageCode(g.language) : "en";
			std::strncpy(dst.language, langCode ? langCode : "en", sizeof(dst.language) - 1);

			Common::String rawGuio = g.getGUIOptions();
			Common::String descGuio = Common::getGameGUIOptionsDescription(rawGuio);
			const Common::String &finalGuio = !descGuio.empty() ? descGuio : rawGuio;
			std::strncpy(dst.guiOptions, finalGuio.c_str(), sizeof(dst.guiOptions) - 1);
		}
	}

	for (const auto &entry : std::filesystem::directory_iterator(dirPath, std::filesystem::directory_options::skip_permission_denied, ec)) {
		if (count >= maxGames)
			break;
		if (entry.is_directory(ec)) {
			std::string folderName = entry.path().filename().string();
			if (!folderName.empty() && folderName[0] != '.' && folderName != "build" && folderName != "vcpkg_installed") {
				detectGamesInDirRecursive(entry.path(), outGames, maxGames, count, depth + 1);
			}
		}
	}
}

void ensureFfiRuntimeInitialized(const char *configPath = nullptr) {
	std::lock_guard<std::recursive_mutex> lock(StammVM::ffiSubsystemMutex());
	std::error_code ec;
	std::string normPath;
	if (configPath && *configPath) {
		normPath = std::filesystem::absolute(configPath, ec).make_preferred().string();
	}

	if (!g_system) {
		g_ffiHostSystem = std::make_unique<StammVM::OSystem_StammVM>();
		g_ffiHostSystem->setHeadless(true);
		if (!normPath.empty()) {
			g_ffiHostSystem->setConfigPath(normPath);
		}
		g_system = g_ffiHostSystem.get();
	} else if (!normPath.empty()) {
		if (auto *stammSys = dynamic_cast<StammVM::OSystem_StammVM *>(g_system)) {
			stammSys->setConfigPath(normPath);
		}
	}
	static bool s_ffiPluginsInitialized = false;
	if (!s_ffiPluginsInitialized) {
		s_ffiPluginsInitialized = true;
		StammVM::OSystem_StammVM::warmAudioSubsystem();
		Base::registerDefaults();
		if (auto *stammSys = dynamic_cast<StammVM::OSystem_StammVM *>(g_system)) {
			if (!stammSys->getSavePath().empty()) {
				ConfMan.registerDefault("savepath", Common::Path(stammSys->getSavePath().c_str(), Common::Path::kNativeSeparator));
			}
		}
		if (PluginManager::instance().getPlugins(PLUGIN_TYPE_ENGINE).empty()) {
			PluginManager::instance().init();
			PluginManager::instance().loadAllPlugins();
		}
	}
	if (!g_ffiConfigLoaded || (!normPath.empty() && g_ffiLoadedConfigPath != normPath)) {
		g_ffiConfigLoaded = true;
		if (!normPath.empty()) {
			g_ffiLoadedConfigPath = normPath;
			ConfMan.loadConfigFile(Common::Path(normPath.c_str(), Common::Path::kNativeSeparator), "");
		} else {
			ConfMan.loadDefaultConfigFile("");
		}
	}
}

} // anonymous namespace

// C ABI Implementation for stammvm_api.h
extern "C" {

STAMMVM_API bool stammvm_init(const StammVM_Config *config) {
	std::lock_guard<std::recursive_mutex> lock(StammVM::ffiSubsystemMutex());
	const char *cfgPath = (config && config->configPath) ? config->configPath : nullptr;
	ensureFfiRuntimeInitialized(cfgPath);
	if (config && config->savePath && *config->savePath) {
		std::error_code ec;
		std::string absSavePath = std::filesystem::absolute(config->savePath, ec).make_preferred().string();
		Common::Path sp(absSavePath.c_str(), Common::Path::kNativeSeparator);
		ConfMan.registerDefault("savepath", sp);
		ConfMan.setPath("savepath", sp, Common::ConfigManager::kApplicationDomain);
		if (auto *stammSys = dynamic_cast<StammVM::OSystem_StammVM *>(g_system)) {
			stammSys->setSavePath(absSavePath);
		}
	}
	return true;
}

STAMMVM_API void stammvm_shutdown(void) {
}

STAMMVM_API const char *stammvm_get_version(void) {
	return gScummVMVersion;
}

STAMMVM_API int stammvm_detect_games(const char *scanPath, StammVM_DetectedGame *outGames, int maxGames) {
	if (!scanPath || !outGames || maxGames <= 0)
		return 0;

	std::lock_guard<std::recursive_mutex> lock(StammVM::ffiSubsystemMutex());
	ensureFfiRuntimeInitialized();

	int count = 0;
	detectGamesInDirRecursive(std::filesystem::path(scanPath), outGames, maxGames, count, 0);
	return count;
}

STAMMVM_API int stammvm_list_targets(StammVM_DetectedGame *outTargets, int maxTargets) {
	if (!outTargets || maxTargets <= 0)
		return 0;

	std::lock_guard<std::recursive_mutex> lock(StammVM::ffiSubsystemMutex());
	ensureFfiRuntimeInitialized();

	int count = 0;
	for (const auto &it : ConfMan.getGameDomains()) {
		if (count >= maxTargets)
			break;
		const Common::String &domainKey = it._key;
		if (domainKey == "stammvm" || domainKey == Common::ConfigManager::kApplicationDomain)
			continue;

		if (!it._value.contains("engineid") && it._value.contains("path")) {
			std::error_code ec;
			if (std::filesystem::exists(it._value.getVal("path").c_str(), ec)) {
				EngineMan.upgradeTargetIfNecessary(domainKey);
			}
		}

		const Common::ConfigManager::Domain *dom = ConfMan.getDomain(domainKey);
		if (!dom)
			continue;

		StammVM_DetectedGame &dst = outTargets[count++];
		std::memset(&dst, 0, sizeof(dst));

		Common::String engineId = dom->contains("engineid") ? dom->getVal("engineid") : "";
		Common::String desc = dom->contains("description") ? dom->getVal("description") : domainKey;
		Common::String path = dom->contains("path") ? dom->getVal("path") : "";
		Common::String rawPlat = dom->contains("platform") ? dom->getVal("platform") : "DOS";
		Common::Platform parsedPlat = Common::parsePlatform(rawPlat);
		std::string platDesc = (parsedPlat != Common::kPlatformUnknown) ? Common::getPlatformDescription(parsedPlat) : rawPlat.c_str();
		Common::String extra = dom->contains("extra") ? dom->getVal("extra") : "";
		Common::String lang = dom->contains("language") ? dom->getVal("language") : "en";
		Common::String guio = dom->contains("guioptions") ? dom->getVal("guioptions") : "";
		if (guio.empty() && !path.empty()) {
			const Common::String actualGid = dom->contains("gameid") ? dom->getVal("gameid") : domainKey;
			StammVM::ensureTargetGuiOptionsPopulated(domainKey, actualGid, engineId.c_str(), path.c_str());
			dom = ConfMan.getDomain(domainKey);
			if (dom && dom->contains("guioptions")) {
				guio = dom->getVal("guioptions");
			}
		}

		std::strncpy(dst.gameId, domainKey.c_str(), sizeof(dst.gameId) - 1);
		std::strncpy(dst.engineId, engineId.c_str(), sizeof(dst.engineId) - 1);
		std::strncpy(dst.description, desc.c_str(), sizeof(dst.description) - 1);
		std::strncpy(dst.path, path.c_str(), sizeof(dst.path) - 1);
		std::strncpy(dst.platform, platDesc.c_str(), sizeof(dst.platform) - 1);
		std::strncpy(dst.extra, extra.c_str(), sizeof(dst.extra) - 1);
		std::strncpy(dst.language, lang.c_str(), sizeof(dst.language) - 1);
		std::strncpy(dst.guiOptions, guio.c_str(), sizeof(dst.guiOptions) - 1);
	}
	return count;
}

STAMMVM_API bool stammvm_add_game_target(const StammVM_DetectedGame *game) {
	if (!game || !game->gameId[0])
		return false;

	std::lock_guard<std::recursive_mutex> lock(StammVM::ffiSubsystemMutex());
	ensureFfiRuntimeInitialized();

	Common::String domainName(game->gameId);
	if (game->path[0]) {
		std::filesystem::path incomingPath = std::filesystem::path(game->path).lexically_normal();
		bool matchedExistingPath = false;
		for (const auto &it : ConfMan.getGameDomains()) {
			if (it._value.contains("path")) {
				std::filesystem::path existingPath = std::filesystem::path(it._value.getVal("path").c_str()).lexically_normal();
				if (existingPath == incomingPath) {
					domainName = it._key;
					matchedExistingPath = true;
					break;
				}
			}
		}
		if (!matchedExistingPath && ConfMan.hasGameDomain(domainName)) {
			const auto *existingDom = ConfMan.getDomain(domainName);
			if (existingDom && existingDom->contains("path")) {
				std::filesystem::path existingPath = std::filesystem::path(existingDom->getVal("path").c_str()).lexically_normal();
				if (existingPath != incomingPath) {
					int suffix = 1;
					while (ConfMan.hasGameDomain(Common::String::format("%s-%d", game->gameId, suffix))) {
						++suffix;
					}
					domainName = Common::String::format("%s-%d", game->gameId, suffix);
				}
			}
		}
	}
	if (!ConfMan.hasGameDomain(domainName)) {
		ConfMan.addGameDomain(domainName);
	}
	if (!ConfMan.hasKey("gameid", domainName)) {
		ConfMan.set("gameid", Common::String(game->gameId), domainName);
	}
	if (game->engineId[0]) {
		ConfMan.set("engineid", Common::String(game->engineId), domainName);
	}
	if (game->description[0]) {
		ConfMan.set("description", Common::String(game->description), domainName);
	}
	if (game->path[0]) {
		ConfMan.set("path", Common::String(game->path), domainName);
	}
	if (game->platform[0]) {
		Common::Platform parsedPlat = Common::parsePlatform(game->platform);
		if (parsedPlat != Common::kPlatformUnknown) {
			ConfMan.set("platform", Common::getPlatformCode(parsedPlat), domainName);
		} else {
			ConfMan.set("platform", Common::String(game->platform), domainName);
		}
	}
	if (game->extra[0]) {
		ConfMan.set("extra", Common::String(game->extra), domainName);
	}
	if (game->language[0]) {
		ConfMan.set("language", Common::String(game->language), domainName);
	}
	if (game->guiOptions[0]) {
		ConfMan.set("guioptions", Common::String(game->guiOptions), domainName);
	}
	ConfMan.flushToDisk();
	return true;
}

STAMMVM_API bool stammvm_remove_game_target(const char *targetId) {
	if (!targetId || !*targetId)
		return false;

	std::lock_guard<std::recursive_mutex> lock(StammVM::ffiSubsystemMutex());
	ensureFfiRuntimeInitialized();

	Common::String domainName(targetId);
	if (ConfMan.hasGameDomain(domainName)) {
		ConfMan.removeGameDomain(domainName);
		ConfMan.flushToDisk();
		return true;
	}
	return false;
}

STAMMVM_API bool stammvm_config_has_key(const char *domain, const char *key) {
	if (!key || !*key)
		return false;

	std::lock_guard<std::recursive_mutex> lock(StammVM::ffiSubsystemMutex());
	ensureFfiRuntimeInitialized();

	Common::String domName = StammVM::resolveConfDomain(domain);
	const Common::ConfigManager::Domain *dom = ConfMan.getDomain(domName);
	return dom ? dom->contains(key) : false;
}

STAMMVM_API bool stammvm_config_get(const char *domain, const char *key, char *outValue, int maxLen) {
	if (!key || !*key || !outValue || maxLen <= 0)
		return false;

	std::lock_guard<std::recursive_mutex> lock(StammVM::ffiSubsystemMutex());
	ensureFfiRuntimeInitialized();

	Common::String domName = StammVM::resolveConfDomain(domain);
	if (!ConfMan.hasKey(key, domName)) {
		outValue[0] = '\0';
		return false;
	}
	Common::String val = ConfMan.get(key, domName);
	std::strncpy(outValue, val.c_str(), static_cast<size_t>(maxLen - 1));
	outValue[maxLen - 1] = '\0';
	return true;
}

STAMMVM_API void stammvm_config_set(const char *domain, const char *key, const char *value) {
	if (!key || !*key || !value)
		return;

	std::lock_guard<std::recursive_mutex> lock(StammVM::ffiSubsystemMutex());
	ensureFfiRuntimeInitialized();

	Common::String domName = StammVM::resolveConfDomain(domain);
	if (domName != Common::ConfigManager::kApplicationDomain && !ConfMan.hasGameDomain(domName) && !ConfMan.hasMiscDomain(domName)) {
		ConfMan.addGameDomain(domName);
	}
	ConfMan.set(key, Common::String(value), domName);
}

STAMMVM_API void stammvm_config_remove_key(const char *domain, const char *key) {
	if (!key || !*key)
		return;

	std::lock_guard<std::recursive_mutex> lock(StammVM::ffiSubsystemMutex());
	ensureFfiRuntimeInitialized();

	Common::String domName = StammVM::resolveConfDomain(domain);
	if (ConfMan.hasKey(key, domName)) {
		ConfMan.removeKey(key, domName);
	}
}

STAMMVM_API void stammvm_config_flush(void) {
	std::lock_guard<std::recursive_mutex> lock(StammVM::ffiSubsystemMutex());
	ensureFfiRuntimeInitialized();
	ConfMan.flushToDisk();
}

STAMMVM_API int stammvm_list_saves(const char *configPath, const char *gameId, const char *engineId, const char *gamePath, StammVM_SaveSlotInfo *outSlots, int maxSlots) {
	if (!gameId || !*gameId || !outSlots || maxSlots <= 0)
		return 0;

	std::lock_guard<std::recursive_mutex> lock(StammVM::ffiSubsystemMutex());
	ensureFfiRuntimeInitialized(configPath);

	std::error_code ec;
	Common::String targetName = gameId;

	std::string saveDir;
	if (auto *stammSys = dynamic_cast<StammVM::OSystem_StammVM *>(g_system)) {
		if (ConfMan.hasKey("savepath", targetName)) {
			Common::Path sp = ConfMan.getPath("savepath", targetName);
			saveDir = sp.toString(Common::Path::kNativeSeparator).c_str();
		} else if (ConfMan.hasKey("savepath", Common::ConfigManager::kApplicationDomain)) {
			Common::Path sp = ConfMan.getPath("savepath", Common::ConfigManager::kApplicationDomain);
			saveDir = sp.toString(Common::Path::kNativeSeparator).c_str();
		} else if (ConfMan.hasDefault("savepath")) {
			Common::Path sp = ConfMan.getPath("savepath");
			saveDir = sp.toString(Common::Path::kNativeSeparator).c_str();
		} else {
			saveDir = stammSys->getSavePath();
		}
		if (!saveDir.empty()) {
			stammSys->setSavePath(saveDir);
		}
	}

	if (!ConfMan.hasGameDomain(targetName)) {
		ConfMan.addGameDomain(targetName);
	}
	if (!ConfMan.hasKey("gameid", targetName)) {
		ConfMan.set("gameid", targetName, targetName);
	}
	Common::String actualGameId = ConfMan.get("gameid", targetName);
	if (actualGameId.empty()) {
		actualGameId = targetName;
	}
	if (gamePath && *gamePath && !ConfMan.hasKey("path", targetName)) {
		ConfMan.set("path", Common::String(gamePath), targetName);
	}
	if (engineId && *engineId && !ConfMan.hasKey("engineid", targetName)) {
		ConfMan.set("engineid", Common::String(engineId), targetName);
	}

	std::string resolvedEngineId = (engineId && *engineId) ? engineId : "";
	const Plugin *enginePlugin = StammVM::findPluginForEngineOrGame(resolvedEngineId, targetName, actualGameId);
	if (!enginePlugin)
		return 0;

	if (g_system && g_system->getSavefileManager()) {
		Common::StringArray lockedFiles;
		g_system->getSavefileManager()->updateSavefilesList(lockedFiles);
	}

	MetaEngine &metaEngine = enginePlugin->get<MetaEngine>();
	const int autoSlot = metaEngine.getAutosaveSlot();
	SaveStateList saves = metaEngine.listSaves(targetName.c_str());

	int count = 0;
	for (const auto &desc : saves) {
		int slot = desc.getSaveSlot();
		if (slot < 0)
			continue;
		if (desc.getDescription().equalsIgnoreCase("Autosave on") ||
			desc.getDescription().equalsIgnoreCase("Autosave off") ||
			(resolvedEngineId == "kyra" && slot == 0 && desc.getDescription().equalsIgnoreCase("New Game")))
			continue;
		if (count >= maxSlots)
			break;

		StammVM_SaveSlotInfo &dst = outSlots[count++];
		std::memset(&dst, 0, sizeof(dst));
		dst.slot = slot;
		Common::String saveName = desc.getDescription();
		if (saveName.empty() || ((slot == 0 || slot == autoSlot) && saveName.equalsIgnoreCase("Slot 0"))) {
			saveName = (slot == autoSlot || slot == 0 || desc.isAutosave()) ? "Autosave" : Common::String::format("Slot %d", slot);
		}
		std::strncpy(dst.description, saveName.c_str(), sizeof(dst.description) - 1);

		std::string bmpFile = std::string(gameId) + "_save_" + std::to_string(slot) + ".bmp";
		std::string altBmpFile = std::string(actualGameId.c_str()) + "_save_" + std::to_string(slot) + ".bmp";

		std::filesystem::path resolvedBmpPath;
		if (!saveDir.empty() && std::filesystem::exists(std::filesystem::path(saveDir) / bmpFile, ec)) {
			resolvedBmpPath = std::filesystem::path(saveDir) / bmpFile;
		} else if (!saveDir.empty() && std::filesystem::exists(std::filesystem::path(saveDir) / altBmpFile, ec)) {
			resolvedBmpPath = std::filesystem::path(saveDir) / altBmpFile;
		} else if (gamePath && *gamePath && std::filesystem::exists(std::filesystem::path(gamePath) / bmpFile, ec)) {
			resolvedBmpPath = std::filesystem::path(gamePath) / bmpFile;
		}

		bool bmpStale = resolvedBmpPath.empty();
		if (!bmpStale && !saveDir.empty() && metaEngine.hasFeature(MetaEngine::kSavesSupportMetaInfo)) {
			Common::String sfName = metaEngine.getSavegameFile(slot, targetName.c_str());
			if (!sfName.empty()) {
				std::filesystem::path sfPath = std::filesystem::path(saveDir) / sfName.c_str();
				if (std::filesystem::exists(sfPath, ec)) {
					auto sfTime = std::filesystem::last_write_time(sfPath, ec);
					auto bmpTime = std::filesystem::last_write_time(resolvedBmpPath, ec);
					if (!ec && sfTime > bmpTime) {
						bmpStale = true;
					}
				}
			}
		}

		if (!bmpStale) {
			std::string p = resolvedBmpPath.string();
			std::strncpy(dst.thumbnailPath, p.c_str(), sizeof(dst.thumbnailPath) - 1);
		} else if (metaEngine.hasFeature(MetaEngine::kSavesSupportMetaInfo)) {
			try {
				SaveStateDescriptor metaDesc = metaEngine.querySaveMetaInfos(targetName.c_str(), slot);
				if (const Graphics::Surface *thumb = metaDesc.getThumbnail()) {
					std::string outBmp = !saveDir.empty()
						? (std::filesystem::path(saveDir) / bmpFile).string()
						: ((gamePath && *gamePath) ? (std::filesystem::path(gamePath) / bmpFile).string() : bmpFile);
					if (StammVM::saveSurfaceToBmp(thumb, outBmp)) {
						if (!saveDir.empty()) {
							Common::String sfName = metaEngine.getSavegameFile(slot, targetName.c_str());
							if (!sfName.empty()) {
								std::filesystem::path sfPath = std::filesystem::path(saveDir) / sfName.c_str();
								if (std::filesystem::exists(sfPath, ec)) {
									auto sfTime = std::filesystem::last_write_time(sfPath, ec);
									if (!ec) {
										std::filesystem::last_write_time(outBmp, sfTime, ec);
									}
								}
							}
						}
						std::strncpy(dst.thumbnailPath, outBmp.c_str(), sizeof(dst.thumbnailPath) - 1);
					}
				}
			} catch (...) {
			}
			if (dst.thumbnailPath[0] == '\0' && !resolvedBmpPath.empty()) {
				std::string p = resolvedBmpPath.string();
				std::strncpy(dst.thumbnailPath, p.c_str(), sizeof(dst.thumbnailPath) - 1);
			}
		}
	}

	return count;
}

STAMMVM_API int stammvm_get_extra_gui_options(const char *configPath, const char *targetId, const char *engineId, const char *gamePath, StammVM_ExtraGuiOption *outOptions, int maxOptions) {
	if (!targetId || !*targetId || !outOptions || maxOptions <= 0)
		return 0;

	std::lock_guard<std::recursive_mutex> lock(StammVM::ffiSubsystemMutex());
	ensureFfiRuntimeInitialized(configPath);

	return StammVM::queryTargetExtraGuiOptions(Common::String(targetId), engineId, gamePath, outOptions, maxOptions);
}

STAMMVM_API StammVM_Session *stammvm_session_create(const StammVM_LaunchConfig *launchConfig) {
	if (!launchConfig)
		return nullptr;

	std::lock_guard<std::recursive_mutex> lock(StammVM::ffiSubsystemMutex());
	ensureFfiRuntimeInitialized(launchConfig->configPath);

	auto *session = new StammVM_Session();
	session->runner = std::make_unique<StammVM::SessionRunner>(*launchConfig);
	return session;
}

STAMMVM_API bool stammvm_session_apply_settings(StammVM_Session *session, const StammVM_RuntimeSettings *settings) {
	if (!session || !session->runner || !settings)
		return false;
	return session->runner->applyRuntimeSettings(*settings);
}

STAMMVM_API void stammvm_session_set_frame_callback(StammVM_Session *session, StammVM_FrameCallback callback, void *userData) {
	if (session && session->runner) {
		session->runner->setFrameCallback(callback, userData);
	}
}

STAMMVM_API bool stammvm_session_poll_frame(StammVM_Session *session, uint32_t *outPixels, int maxPixels, int *outWidth, int *outHeight, uint32_t *inoutFrameSerial) {
	if (!session || !session->runner)
		return false;
	return session->runner->pollFrame(outPixels, maxPixels, outWidth, outHeight, inoutFrameSerial);
}

STAMMVM_API void stammvm_session_set_audio_callback(StammVM_Session *session, StammVM_AudioCallback callback, void *userData) {
	if (session && session->runner) {
		session->runner->setAudioCallback(callback, userData);
	}
}

STAMMVM_API void stammvm_session_set_log_callback(StammVM_Session *session, StammVM_LogCallback callback, void *userData) {
	if (session && session->runner) {
		session->runner->setLogCallback(callback, userData);
	}
}

STAMMVM_API bool stammvm_session_start(StammVM_Session *session) {
	return (session && session->runner) ? session->runner->start() : false;
}

STAMMVM_API void stammvm_session_set_paused(StammVM_Session *session, bool paused) {
	if (session && session->runner) {
		session->runner->setPaused(paused);
	}
}

STAMMVM_API bool stammvm_session_is_paused(const StammVM_Session *session) {
	return (session && session->runner) ? session->runner->isPaused() : false;
}

STAMMVM_API bool stammvm_session_is_running(const StammVM_Session *session) {
	return (session && session->runner) ? session->runner->isRunning() : false;
}

STAMMVM_API void stammvm_session_send_input(StammVM_Session *session, const StammVM_InputEvent *event) {
	if (session && session->runner && event) {
		session->runner->sendInput(*event);
	}
}

STAMMVM_API bool stammvm_session_prefers_gamepad(StammVM_Session *session) {
	return (session && session->runner) ? session->runner->prefersGamepad() : false;
}

STAMMVM_API bool stammvm_session_can_save(StammVM_Session *session) {
	return (session && session->runner) ? session->runner->canSave() : false;
}

STAMMVM_API bool stammvm_session_can_load(StammVM_Session *session) {
	return (session && session->runner) ? session->runner->canLoad() : false;
}

STAMMVM_API void stammvm_session_save_state(StammVM_Session *session, int slot, const char *desc) {
	if (session && session->runner) {
		session->runner->saveState(slot, desc ? desc : "");
	}
}

STAMMVM_API void stammvm_session_load_state(StammVM_Session *session, int slot) {
	if (session && session->runner) {
		session->runner->loadState(slot);
	}
}

STAMMVM_API int stammvm_session_poll_modal_request(StammVM_Session *session) {
	if (!session || !session->runner)
		return static_cast<int>(STAMMVM_MODAL_NONE);
	return session->runner->pollModalRequest();
}

STAMMVM_API void stammvm_session_resolve_modal_request(StammVM_Session *session, int selectedSlot, const char *saveDescription) {
	if (session && session->runner) {
		session->runner->resolveModalRequest(selectedSlot, saveDescription ? saveDescription : "");
	}
}

STAMMVM_API void stammvm_session_stop(StammVM_Session *session) {
	if (session && session->runner) {
		session->runner->stop();
	}
}

STAMMVM_API void stammvm_session_destroy(StammVM_Session *session) {
	if (session) {
		if (session->runner) {
			session->runner->stop();
		}
		delete session;
	}
}

} // extern "C"
