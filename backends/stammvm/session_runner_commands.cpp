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

#include "backends/stammvm/session_runner.h"

#include "backends/stammvm/session_data_paths.h"
#include "base/plugins.h"
#include "common/config-manager.h"
#include "common/error.h"
#include "common/events.h"
#include "common/keyboard.h"
#include "common/str.h"
#include "engines/engine.h"
#include "engines/metaengine.h"

#include <algorithm>
#include <chrono>
#include <cstdint>
#include <exception>
#include <mutex>
#include <string>
#include <thread>

namespace StammVM {

bool SessionRunner::applyRuntimeSettings(const StammVM_RuntimeSettings &settings) {
	std::lock_guard<std::mutex> lock(_cmdMutex);
	_pendingSettings = settings;
	_pendingMusicDriver = settings.musicDriver ? settings.musicDriver : "";
	_pendingSettings.musicDriver = nullptr;
	_hasPendingSettings = true;
	return true;
}

bool SessionRunner::canSave() const {
	if (!_isRunning.load() || !_system || _system->getFrameSerial() < 1)
		return false;
	return _canSaveCached.load();
}

bool SessionRunner::canLoad() const {
	if (!_isRunning.load() || !_system || _system->getFrameSerial() < 1)
		return false;
	return _canLoadCached.load();
}

int SessionRunner::resolveAutosaveSlot() const {
	if (_activeEngine && _activeEngine->getMetaEngine()) {
		int s = _activeEngine->getMetaEngine()->getAutosaveSlot();
		if (s >= 0)
			return s;
	}
	const Plugin *plugin = PluginMan.findEnginePlugin(_engineId.c_str());
	if (plugin) {
		MetaEngine &meta = plugin->get<MetaEngine>();
		int s = meta.getAutosaveSlot();
		if (s >= 0)
			return s;
	}
	return 0;
}

void SessionRunner::saveState(int slot, const std::string &desc) {
	const int autoSlot = resolveAutosaveSlot();
	const int resolvedSlot = (slot <= 0) ? autoSlot : slot;
	std::string finalDesc;
	if (resolvedSlot == autoSlot) {
		if (desc.empty() || desc == "Autosave") {
			finalDesc = "Autosave";
		} else if (desc.rfind("Autosave", 0) == 0 || desc.rfind("autosave", 0) == 0) {
			finalDesc = desc;
		} else {
			finalDesc = "Autosave · " + desc;
		}
	} else {
		finalDesc = desc.empty() ? ("Slot " + std::to_string(resolvedSlot)) : desc;
	}
	{
		std::lock_guard<std::mutex> lock(_cmdMutex);
		_pendingSaveSlot = resolvedSlot;
		_pendingSaveDesc = finalDesc;
		_pendingSaveAttempts = 0;
		_saveDispatchedToEngine = false;
		_savePostDispatchTicks = 0;
		_pollTicksSinceCmd = 0;
	}
	// Wait up to ~800ms for the worker thread to execute saveGameState, flush deferred engine saves (e.g. ScummEngine), and write the thumbnail
	for (int i = 0; i < 400 && _isRunning.load() && !_stopRequested.load(); ++i) {
		{
			std::lock_guard<std::mutex> lock(_cmdMutex);
			if (_pendingSaveSlot < 0 && _unpausePumpTicks.load() <= 0) {
				break;
			}
		}
		std::this_thread::sleep_for(std::chrono::milliseconds(2));
	}
}

void SessionRunner::loadState(int slot) {
	const int autoSlot = resolveAutosaveSlot();
	const int resolvedSlot = (slot <= 0) ? autoSlot : slot;
	{
		std::lock_guard<std::mutex> lock(_cmdMutex);
		_pendingLoadSlot = resolvedSlot;
		_pendingLoadAttempts = 0;
		_pollTicksSinceCmd = 0;
	}
	// Wait up to ~400ms for the worker thread to execute loadGameState and pump deferred engine ticks (e.g. ScummEngine while paused)
	for (int i = 0; i < 200 && _isRunning.load() && !_stopRequested.load(); ++i) {
		{
			std::lock_guard<std::mutex> lock(_cmdMutex);
			if (_pendingLoadSlot < 0 && _unpausePumpTicks.load() <= 0) {
				break;
			}
		}
		std::this_thread::sleep_for(std::chrono::milliseconds(2));
	}
}

int SessionRunner::pollModalRequest() const {
	if (!_system)
		return static_cast<int>(STAMMVM_MODAL_NONE);
	return static_cast<int>(_system->pollModalRequest());
}

void SessionRunner::resolveModalRequest(int selectedSlot, const std::string &saveDesc) {
	if (_system) {
		if (_system->pollModalRequest() == STAMMVM_MODAL_SAVE && selectedSlot >= 0 && _canSaveCached.load()) {
			std::string bmpPath = resolveSaveScreenshotPath(_system->getSavePath(), _gamePath, _gameId, selectedSlot);
			_system->saveScreenshotBmp(bmpPath);
		}
		_system->resolveModalRequest(selectedSlot, saveDesc);
	}
}

bool SessionRunner::onEngineQuitIntercepted() {
	if (_hasAutoSavedOnExit && !_exitAutosavePendingFlush) {
		return false;
	}
	_stopRequested.store(true);
	_isPaused.store(false);
	return true;
}

void SessionRunner::performPostRunExitAutosave(Engine *engine) {
	if (_hasAutoSavedOnExit || !engine || !_system || _engineId == "scumm") {
		return;
	}
	const uint32_t nowMs = _system->getMillis(true);
	if (_lastExplicitAutosaveMs > 0 && (nowMs - _lastExplicitAutosaveMs) < 3000) {
		_hasAutoSavedOnExit = true;
		return;
	}
	try {
		std::lock_guard<std::recursive_mutex> subLock(ffiSubsystemMutex());
		if (engine->canSaveGameStateCurrently()) {
			_hasAutoSavedOnExit = true;
			const int autoSlot = resolveAutosaveSlot();
			Common::Error err = engine->saveGameState(autoSlot, "Autosave", true);
			if (err.getCode() == Common::kNoError &&
				isSaveSlotFlushedOnDisk(_system.get(), engine, _gameId, autoSlot, autoSlot, "Autosave")) {
				std::string bmpPath = resolveSaveScreenshotPath(_system->getSavePath(), _gamePath, _gameId, autoSlot);
				_system->saveScreenshotBmp(bmpPath);
				if (_logCb) {
					_logCb(1, "Autosaved game state on exit", _logUserData);
				}
			}
		}
	} catch (...) {
	}
}

void SessionRunner::handleStopRequestedTick() {
	if (!_hasAutoSavedOnExit && _activeEngine && _system) {
		const uint32_t nowMs = _system->getMillis(true);
		const bool justSavedAutosave = (_lastExplicitAutosaveMs > 0 && (nowMs - _lastExplicitAutosaveMs) < 3000);
		if (justSavedAutosave) {
			_hasAutoSavedOnExit = true;
		} else {
			std::lock_guard<std::recursive_mutex> subLock(ffiSubsystemMutex());
			ConfMan.setBool("confirm_exit", false, Common::ConfigManager::kTransientDomain);

			bool canSaveNow = false;
			try {
				canSaveNow = _activeEngine->canSaveGameStateCurrently();
			} catch (...) {
				canSaveNow = false;
			}
			if (canSaveNow) {
				_hasAutoSavedOnExit = true;
				try {
					const int autoSlot = resolveAutosaveSlot();
					Common::Error err = _activeEngine->saveGameState(autoSlot, "Autosave", true);
					if (err.getCode() == Common::kNoError) {
						if (_engineId != "scumm" &&
							isSaveSlotFlushedOnDisk(_system.get(), _activeEngine, _gameId, autoSlot, autoSlot, "Autosave")) {
							std::string bmpPath = resolveSaveScreenshotPath(_system->getSavePath(), _gamePath, _gameId, autoSlot);
							_system->saveScreenshotBmp(bmpPath);
							if (_logCb) {
								_logCb(1, "Autosaved game state on exit", _logUserData);
							}
						} else {
							_exitAutosavePendingFlush = true;
							_exitAutosaveSlot = autoSlot;
							_exitFlushTicks = 0;
						}
					}
				} catch (...) {
				}
			} else if (_canSaveCached.load() && _stopTicksAfterRequest < 12) {
				// Dismiss any open in-game menu or pause banner (e.g. SCUMM F5 original GUI) so saving can proceed.
				if (_stopTicksAfterRequest == 0 && _system->getEventManager()) {
					Common::Event downEv{};
					downEv.type = Common::EVENT_KEYDOWN;
					downEv.kbd.keycode = Common::KEYCODE_ESCAPE;
					downEv.kbd.ascii = 27;
					_system->getEventManager()->pushEvent(downEv);
					Common::Event upEv{};
					upEv.type = Common::EVENT_KEYUP;
					upEv.kbd.keycode = Common::KEYCODE_ESCAPE;
					upEv.kbd.ascii = 27;
					_system->getEventManager()->pushEvent(upEv);
				} else if (_stopTicksAfterRequest == 2 && _engineId == "scumm" && _system->getEventManager()) {
					static_cast<StammVMEventManager *>(_system->getEventManager())->setShouldQuit(true);
				}
				_system->fastForwardMillis(50);
				++_stopTicksAfterRequest;
				return;
			} else {
				_hasAutoSavedOnExit = true;
			}
		}
	}

	if (_exitAutosavePendingFlush && _activeEngine && _system) {
		std::lock_guard<std::recursive_mutex> subLock(ffiSubsystemMutex());
		const int minFlushTicks = (_engineId == "scumm") ? 2 : 1;
		if (_exitFlushTicks >= minFlushTicks &&
			isSaveSlotFlushedOnDisk(_system.get(), _activeEngine, _gameId, _exitAutosaveSlot, _exitAutosaveSlot, "Autosave")) {
			std::string bmpPath = resolveSaveScreenshotPath(_system->getSavePath(), _gamePath, _gameId, _exitAutosaveSlot);
			_system->saveScreenshotBmp(bmpPath);
			if (_logCb) {
				_logCb(1, "Autosaved game state on exit", _logUserData);
			}
			_exitAutosavePendingFlush = false;
		} else if (_exitFlushTicks < 12) {
			_system->fastForwardMillis(100);
			++_exitFlushTicks;
			++_stopTicksAfterRequest;
			return;
		} else {
			_exitAutosavePendingFlush = false;
		}
	}

	if (_system && _system->getEventManager()) {
		auto *evMgr = static_cast<StammVMEventManager *>(_system->getEventManager());
		evMgr->setForceQuit(true);
		if (_exitQuitSentTick.load() < 0) {
			_exitQuitSentTick.store(_stopTicksAfterRequest);
			Common::Event upEv{};
			upEv.type = Common::EVENT_LBUTTONUP;
			evMgr->pushEvent(upEv);
			Common::Event escEv{};
			escEv.type = Common::EVENT_KEYDOWN;
			escEv.kbd.keycode = Common::KEYCODE_ESCAPE;
			escEv.kbd.ascii = 27;
			evMgr->pushEvent(escEv);
			Common::Event ev{};
			ev.type = Common::EVENT_QUIT;
			evMgr->pushEvent(ev);
		}
	}
	++_stopTicksAfterRequest;
	if (_stopTicksAfterRequest > 120) {
		throw EngineFatalException("Session stop requested");
	}
}

void SessionRunner::refreshCanSaveLoadCache(bool inPollEvent, bool isEngineReady) {
	if (!isEngineReady) {
		_canSaveCached.store(false);
		_canLoadCached.store(false);
		return;
	}
	if (!inPollEvent) {
		return;
	}
	try {
		const uint32_t nowMs = _system->getMillis(true);
		const bool canSaveNow = _activeEngine->canSaveGameStateCurrently();
		const bool canLoadNow = _activeEngine->canLoadGameStateCurrently();
		if (canSaveNow) {
			_lastCanSaveTrueMs = nowMs;
			_canSaveCached.store(true);
		} else if (_isPaused.load()) {
			if (_canSaveCached.load()) {
				_lastCanSaveTrueMs = nowMs;
			}
		} else if (_lastCanSaveTrueMs > 0 && (nowMs - _lastCanSaveTrueMs) > 2500) {
			_canSaveCached.store(false);
		}

		if (canLoadNow) {
			_lastCanLoadTrueMs = nowMs;
			_canLoadCached.store(true);
		} else if (_isPaused.load()) {
			if (_canLoadCached.load()) {
				_lastCanLoadTrueMs = nowMs;
			}
		} else if (_lastCanLoadTrueMs > 0 && (nowMs - _lastCanLoadTrueMs) > 2500) {
			_canLoadCached.store(false);
		}
	} catch (...) {
		_canSaveCached.store(false);
		_canLoadCached.store(false);
	}
}

void SessionRunner::maybeQueuePeriodicAutosave(bool isEngineReady) {
	if (!isEngineReady || _isPaused.load() || _stopRequested.load()) {
		return;
	}
	const uint32_t nowMs = _system->getMillis(true);
	if (_lastAutosaveMillis == 0) {
		_lastAutosaveMillis = nowMs;
		return;
	}
	if ((nowMs - _lastAutosaveMillis) < 300000) { // 5 minutes = 300,000 ms
		return;
	}
	_lastAutosaveMillis = nowMs;
	if (!_canSaveCached.load() || !_activeEngine || !_activeEngine->canSaveGameStateCurrently()) {
		return;
	}

	bool hasPending = false;
	{
		std::lock_guard<std::mutex> lock(_cmdMutex);
		hasPending = (_pendingSaveSlot >= 0 || _pendingLoadSlot >= 0);
	}
	if (!hasPending) {
		const int autoSlot = resolveAutosaveSlot();
		std::lock_guard<std::mutex> lock(_cmdMutex);
		_pendingSaveSlot = autoSlot;
		_pendingSaveDesc = "Autosave";
		_pendingSaveAttempts = 0;
		_saveDispatchedToEngine = false;
		_savePostDispatchTicks = 0;
		_pollTicksSinceCmd = 0;
		if (_logCb) {
			_logCb(1, "Periodic autosave triggered (5-minute interval)", _logUserData);
		}
	}
}

bool SessionRunner::parkIfPaused(bool inPollEvent, bool isEngineReady) {
	if (!inPollEvent || !_isPaused.load() || _unpausePumpTicks.load() > 0 || _stopRequested.load()) {
		return true;
	}
	if (!isEngineReady) {
		return false;
	}
	bool hasPendingCmd = false;
	int pollTicksSincePause = 0;
	{
		std::lock_guard<std::mutex> lock(_cmdMutex);
		hasPendingCmd = (_pendingSaveSlot >= 0 || _pendingLoadSlot >= 0 || _hasPendingSettings);
		pollTicksSincePause = _pollTicksSincePause;
	}
	const bool canParkHere = (_activeEngine == nullptr ||
							  _activeEngine->canSaveGameStateCurrently() ||
							  _activeEngine->canLoadGameStateCurrently() ||
							  pollTicksSincePause >= 8);
	if (!canParkHere) {
		{
			std::lock_guard<std::mutex> lock(_cmdMutex);
			++_pollTicksSincePause;
		}
		if (_system) {
			_system->fastForwardMillis(25);
		}
		return false;
	}
	if (!hasPendingCmd) {
		refreshCanSaveLoadCache(inPollEvent, isEngineReady);
		PauseToken enginePauseToken;
		if (_activeEngine) {
			enginePauseToken = _activeEngine->pauseEngine();
		}
		while (_isPaused.load() && _unpausePumpTicks.load() <= 0 && !_stopRequested.load()) {
			if (_system && _system->getEventManager() && _system->getEventManager()->shouldQuit()) {
				break;
			}
			{
				std::lock_guard<std::mutex> lock(_cmdMutex);
				if (_pendingSaveSlot >= 0 || _pendingLoadSlot >= 0 || _hasPendingSettings) {
					break;
				}
			}
			std::this_thread::sleep_for(std::chrono::milliseconds(5));
		}
		if (enginePauseToken.isActive()) {
			enginePauseToken.clear();
		}
	}
	return true;
}

void SessionRunner::applyRuntimeSettingsOnWorker(const StammVM_RuntimeSettings &settingsCopy,
												 const std::string &musicDriverCopy,
												 bool isEngineReady) {
	std::lock_guard<std::recursive_mutex> subLock(ffiSubsystemMutex());
	const Common::String &targetDom = Common::ConfigManager::kTransientDomain;
	const bool muteAll = settingsCopy.muteAll || settingsCopy.masterVolume <= 0;
	const int masterScale = std::clamp(settingsCopy.masterVolume, 0, 256);
	const int musicVol = (std::clamp(settingsCopy.musicVolume, 0, 256) * masterScale) / 256;
	const int sfxVol = (std::clamp(settingsCopy.sfxVolume, 0, 256) * masterScale) / 256;
	const int speechVol = (std::clamp(settingsCopy.speechVolume, 0, 256) * masterScale) / 256;

	ConfMan.setBool("mute", muteAll, targetDom);
	ConfMan.setBool("subtitles", settingsCopy.subtitles, targetDom);
	ConfMan.setBool("speech_mute", settingsCopy.speechMute, targetDom);
	ConfMan.setInt("talkspeed", std::clamp(settingsCopy.talkspeed, 0, 255), targetDom);
	ConfMan.setInt("music_volume", musicVol, targetDom);
	ConfMan.setInt("sfx_volume", sfxVol, targetDom);
	ConfMan.setInt("speech_volume", speechVol, targetDom);
	ConfMan.setBool("aspect_ratio", settingsCopy.aspectRatioCorrection, targetDom);
	ConfMan.setBool("fullscreen", settingsCopy.fullscreen, targetDom);
	ConfMan.setBool("filtering", settingsCopy.filtering, targetDom);
	if (!musicDriverCopy.empty()) {
		std::string normMd = normalizeMusicDriverForEngine(musicDriverCopy, _engineId);
		ConfMan.set("music_driver", Common::String(normMd.c_str()), targetDom);
	}

	if (_system) {
		_system->applyBackendSettings();
	}

	std::lock_guard<std::mutex> lock(_sessionMutex);
	if (isEngineReady) {
		_activeEngine->syncSoundSettings();
	}
}

void SessionRunner::executePendingSaveTick(int saveSlot, const std::string &saveDesc, bool isEngineReady) {
	bool consumeSaveRequest = false;
	int attemptNum = 0;
	bool alreadyDispatched = false;
	{
		std::lock_guard<std::mutex> cmdLock(_cmdMutex);
		attemptNum = ++_pendingSaveAttempts;
		alreadyDispatched = _saveDispatchedToEngine;
	}
	{
		std::lock_guard<std::recursive_mutex> subLock(ffiSubsystemMutex());
		std::lock_guard<std::mutex> lock(_sessionMutex);
		if (isEngineReady) {
			const int autoSlot = resolveAutosaveSlot();
			try {
				if (!alreadyDispatched) {
					if (_activeEngine->canSaveGameStateCurrently()) {
						Common::Error err = _activeEngine->saveGameState(saveSlot, Common::String(saveDesc.c_str()));
						if (err.getCode() == Common::kNoError) {
							if (_engineId != "scumm" && isSaveSlotFlushedOnDisk(_system.get(), _activeEngine, _gameId, autoSlot, saveSlot, saveDesc)) {
								std::string bmpPath = resolveSaveScreenshotPath(_system->getSavePath(), _gamePath, _gameId, saveSlot);
								_system->saveScreenshotBmp(bmpPath);
								if (saveSlot == autoSlot) {
									_lastExplicitAutosaveMs = _system->getMillis(true);
								}
								consumeSaveRequest = true;
							} else {
								std::lock_guard<std::mutex> cmdLock(_cmdMutex);
								_saveDispatchedToEngine = true;
								_savePostDispatchTicks = 0;
								_unpausePumpTicks.store(6);
								_pollTicksSincePause = 0;
								_system->fastForwardMillis(100);
							}
						} else {
							consumeSaveRequest = true;
						}
					} else if (_engineId == "queen" && (attemptNum % 20) == 1 && _system->getEventManager()) {
						Common::Event downEv{};
						downEv.type = Common::EVENT_KEYDOWN;
						downEv.kbd.keycode = Common::KEYCODE_ESCAPE;
						downEv.kbd.ascii = 27;
						_system->getEventManager()->pushEvent(downEv);
						Common::Event upEv{};
						upEv.type = Common::EVENT_KEYUP;
						upEv.kbd.keycode = Common::KEYCODE_ESCAPE;
						upEv.kbd.ascii = 27;
						_system->getEventManager()->pushEvent(upEv);
					}
				} else {
					int postTicks = 0;
					{
						std::lock_guard<std::mutex> cmdLock(_cmdMutex);
						postTicks = ++_savePostDispatchTicks;
					}
					const int minPostTicks = (_engineId == "scumm") ? 3 : 1;
					if (postTicks >= minPostTicks && isSaveSlotFlushedOnDisk(_system.get(), _activeEngine, _gameId, autoSlot, saveSlot, saveDesc)) {
						std::string bmpPath = resolveSaveScreenshotPath(_system->getSavePath(), _gamePath, _gameId, saveSlot);
						_system->saveScreenshotBmp(bmpPath);
						if (saveSlot == autoSlot) {
							_lastExplicitAutosaveMs = _system->getMillis(true);
						}
						consumeSaveRequest = true;
						if (_isPaused.load()) {
							_unpausePumpTicks.store(0);
						}
					} else if (postTicks >= 60) {
						if (_logCb) {
							_logCb(1, "Timed out waiting for savegame file flush on disk", _logUserData);
						}
						consumeSaveRequest = true;
						if (_isPaused.load()) {
							_unpausePumpTicks.store(0);
						}
					} else {
						_system->fastForwardMillis(100);
					}
				}
			} catch (const std::exception &ex) {
				if (_logCb) {
					_logCb(2, ex.what(), _logUserData);
				}
				consumeSaveRequest = true;
			} catch (...) {
				consumeSaveRequest = true;
			}
		}
	}
	std::lock_guard<std::mutex> cmdLock(_cmdMutex);
	const bool timedOut = (_pendingSaveAttempts >= 300);
	if (consumeSaveRequest || timedOut) {
		if (!consumeSaveRequest && _logCb) {
			_logCb(1, "Engine does not allow saving game state at this moment.", _logUserData);
		}
		_pendingSaveSlot = -1;
		_pendingSaveAttempts = 0;
		_saveDispatchedToEngine = false;
		_savePostDispatchTicks = 0;
		_pollTicksSinceCmd = 0;
	}
}

void SessionRunner::executePendingLoadTick(int loadSlot, bool isEngineReady) {
	bool consumeLoadRequest = false;
	int attemptNum = 0;
	{
		std::lock_guard<std::mutex> cmdLock(_cmdMutex);
		attemptNum = ++_pendingLoadAttempts;
	}
	{
		std::lock_guard<std::recursive_mutex> subLock(ffiSubsystemMutex());
		std::lock_guard<std::mutex> lock(_sessionMutex);
		if (isEngineReady) {
			try {
				if (_activeEngine->canLoadGameStateCurrently()) {
					_activeEngine->loadGameState(loadSlot);
					consumeLoadRequest = true;
					_unpausePumpTicks.store(4);
					std::lock_guard<std::mutex> cmdLock(_cmdMutex);
					_pollTicksSincePause = 0;
					_system->fastForwardMillis(100);
				} else if (_engineId == "queen" && (attemptNum % 20) == 1 && _system->getEventManager()) {
					Common::Event downEv{};
					downEv.type = Common::EVENT_KEYDOWN;
					downEv.kbd.keycode = Common::KEYCODE_ESCAPE;
					downEv.kbd.ascii = 27;
					_system->getEventManager()->pushEvent(downEv);
					Common::Event upEv{};
					upEv.type = Common::EVENT_KEYUP;
					upEv.kbd.keycode = Common::KEYCODE_ESCAPE;
					upEv.kbd.ascii = 27;
					_system->getEventManager()->pushEvent(upEv);
				}
			} catch (const std::exception &ex) {
				if (_logCb) {
					_logCb(2, ex.what(), _logUserData);
				}
				consumeLoadRequest = true;
			} catch (...) {
				consumeLoadRequest = true;
			}
		}
	}
	std::lock_guard<std::mutex> cmdLock(_cmdMutex);
	const bool timedOut = (_pendingLoadAttempts >= 300);
	if (consumeLoadRequest || timedOut) {
		if (!consumeLoadRequest && _logCb) {
			_logCb(1, "Engine does not allow loading game state at this moment.", _logUserData);
		}
		_pendingLoadSlot = -1;
		_pendingLoadAttempts = 0;
		_pollTicksSinceCmd = 0;
	}
}

void SessionRunner::processPendingEngineCommands(bool inPollEvent) {
	if (std::this_thread::get_id() != _workerThread.get_id()) {
		return;
	}
	if (_stopRequested.load()) {
		if (inPollEvent) {
			_stopNonPollTicks = 0;
			handleStopRequestedTick();
		} else {
			if (_system) {
				_system->fastForwardMillis(25);
			}
			if (++_stopNonPollTicks > 400) {
				throw EngineFatalException("Session stop requested");
			}
		}
		return;
	}

	if (inPollEvent) {
		_hasPolledEvent = true;
		++_pollEventCount;
		if (_unpausePumpTicks.load() > 0) {
			_unpausePumpTicks.fetch_sub(1);
			if (_system) {
				_system->fastForwardMillis(50);
			}
		}
	} else {
		std::lock_guard<std::mutex> lock(_cmdMutex);
		if ((_unpausePumpTicks.load() > 0 || (_pendingSaveSlot >= 0 && _saveDispatchedToEngine)) && _system) {
			_system->fastForwardMillis(25);
		}
	}

	const bool isEngineReady = (_activeEngine != nullptr &&
								_system != nullptr &&
								_system->getFrameSerial() >= 2 &&
								_pollEventCount >= 2 &&
								!_stopRequested.load());

	if (inPollEvent) {
		refreshCanSaveLoadCache(inPollEvent, isEngineReady);
		maybeQueuePeriodicAutosave(isEngineReady);
	}

	for (;;) {
		if (!parkIfPaused(inPollEvent, isEngineReady)) {
			break;
		}

		bool applySettingsNow = false;
		StammVM_RuntimeSettings settingsCopy{};
		std::string musicDriverCopy;
		int saveSlot = -1;
		std::string saveDesc;
		int loadSlot = -1;
		bool deferSaveLoadForNextPoll = false;

		{
			std::lock_guard<std::mutex> lock(_cmdMutex);
			if (_hasPendingSettings) {
				applySettingsNow = true;
				settingsCopy = _pendingSettings;
				musicDriverCopy = _pendingMusicDriver;
				_hasPendingSettings = false;
			}
			if (inPollEvent && (_pendingSaveSlot >= 0 || _pendingLoadSlot >= 0)) {
				if (!isEngineReady) {
					deferSaveLoadForNextPoll = true;
				} else {
					const bool canProcessCmdHere = (_activeEngine == nullptr ||
													_activeEngine->canSaveGameStateCurrently() ||
													_activeEngine->canLoadGameStateCurrently() ||
													_saveDispatchedToEngine ||
													_pollTicksSinceCmd >= 8);
					if (canProcessCmdHere) {
						if (_pendingSaveSlot >= 0) {
							saveSlot = _pendingSaveSlot;
							saveDesc = _pendingSaveDesc;
						}
						if (_pendingLoadSlot >= 0) {
							loadSlot = _pendingLoadSlot;
						}
					} else {
						++_pollTicksSinceCmd;
						deferSaveLoadForNextPoll = true;
					}
				}
			}
		}

		if (applySettingsNow) {
			applyRuntimeSettingsOnWorker(settingsCopy, musicDriverCopy, isEngineReady);
		}

		if (deferSaveLoadForNextPoll) {
			if (_system) {
				_system->fastForwardMillis(25);
			}
			break;
		}

		if (saveSlot >= 0 && inPollEvent) {
			executePendingSaveTick(saveSlot, saveDesc, isEngineReady);
		}

		if (loadSlot >= 0 && inPollEvent) {
			executePendingLoadTick(loadSlot, isEngineReady);
		}

		if (inPollEvent) {
			refreshCanSaveLoadCache(inPollEvent, isEngineReady);
		}

		if (!inPollEvent || !_isPaused.load() || _unpausePumpTicks.load() > 0 || _stopRequested.load()) {
			break;
		}
		if (_system && _system->getEventManager() && _system->getEventManager()->shouldQuit()) {
			break;
		}
		{
			std::lock_guard<std::mutex> lock(_cmdMutex);
			if (_pendingSaveSlot >= 0 || _pendingLoadSlot >= 0) {
				if (_system) {
					_system->fastForwardMillis(25);
				}
				break;
			}
		}
	}
}

} // namespace StammVM

