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

#ifndef BACKENDS_STAMMVM_SESSION_DATA_PATHS_H
#define BACKENDS_STAMMVM_SESSION_DATA_PATHS_H

#include "common/str.h"

#include <mutex>
#include <string>

class Engine;
class Plugin;

namespace Common {
class SearchSet;
} // namespace Common

namespace Graphics {
struct Surface;
} // namespace Graphics

namespace StammVM {

class OSystem_StammVM;

/**
 * Shared recursive mutex serializing FFI / session access to global ScummVM
 * singletons (ConfMan, PluginMan, EngineMan, SearchMan, g_system).
 */
std::recursive_mutex &ffiSubsystemMutex();

std::string resolveDefaultConfigFilePath();
std::string resolveDefaultSavePath();

void registerBundledEngineExtraPaths(Common::SearchSet &s, int priority, const std::string &configPath);
void registerConfiguredExtraPaths();

std::string normalizeMusicDriverForEngine(const std::string &rawDriver, const std::string &engineId);
std::string resolveSaveScreenshotPath(const std::string &saveDir, const std::string &gamePath, const std::string &gameId, int slot);
bool saveSurfaceToBmp(const Graphics::Surface *surf, const std::string &filePath);

bool isSaveSlotFlushedOnDisk(OSystem_StammVM *system,
							 Engine *activeEngine,
							 const std::string &gameId,
							 int autoSlot,
							 int saveSlot,
							 const std::string &saveDesc);

Common::String resolveConfDomain(const char *domain);
const Plugin *findPluginForEngineOrGame(std::string &inoutEngineId,
										const Common::String &targetName,
										const Common::String &actualGameId);

void configureSessionConfDomain(OSystem_StammVM *system,
								std::string &inoutConfigPath,
								const std::string &gameId,
								const std::string &engineId,
								const std::string &gamePath,
								const std::string &platform,
								const std::string &extra,
								Common::String &outTargetName,
								Common::String &outActualGameId);

} // namespace StammVM

#endif // BACKENDS_STAMMVM_SESSION_DATA_PATHS_H
