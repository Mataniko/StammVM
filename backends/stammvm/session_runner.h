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

#ifndef BACKENDS_STAMMVM_SESSION_RUNNER_H
#define BACKENDS_STAMMVM_SESSION_RUNNER_H

#include "stammvm/stammvm_api.h"
#include "backends/stammvm/system_stammvm.h"
#include <atomic>
#include <cstdint>
#include <memory>
#include <mutex>
#include <stdexcept>
#include <string>
#include <thread>
#include <vector>

class Engine;

namespace StammVM {

/**
 * Exception thrown when ScummVM's error() is called, allowing graceful
 * recovery and notification without terminating the host process.
 */
class EngineFatalException : public std::runtime_error {
public:
	explicit EngineFatalException(const std::string &msg) : std::runtime_error(msg) {}
};

/**
 * In-Process Threaded Session Runner.
 * Implements the opaque StammVM_Session struct for stammvm_api.h.
 */
class SessionRunner {
public:
	SessionRunner(const StammVM_LaunchConfig &config);
	~SessionRunner();

	void setFrameCallback(StammVM_FrameCallback cb, void *userData);
	void setAudioCallback(StammVM_AudioCallback cb, void *userData);
	void setLogCallback(StammVM_LogCallback cb, void *userData);

	bool applyRuntimeSettings(const StammVM_RuntimeSettings &settings);
	bool pollFrame(uint32_t *outPixels, int maxPixels, int *outWidth, int *outHeight, uint32_t *inoutFrameSerial);

	bool start();
	void stop();
	void setPaused(bool paused);
	bool isPaused() const { return _isPaused.load(); }
	bool isRunning() const { return _isRunning.load(); }

	void sendInput(const StammVM_InputEvent &event);
	bool prefersGamepad() const { return _prefersGamepad.load(); }
	bool canSave() const;
	bool canLoad() const;
	void saveState(int slot, const std::string &desc);
	void loadState(int slot);

	int pollModalRequest() const;
	void resolveModalRequest(int selectedSlot, const std::string &saveDesc);

	// Direct access to backend for internal hosts (e.g. AppGUI)
	OSystem_StammVM *getSystem() { return _system.get(); }
	int getWidth() const { return _system ? _system->getWidth() : 0; }
	int getHeight() const { return _system ? _system->getHeight() : 0; }
	bool lockFrameTexture(std::vector<uint32_t> &outRgba, int &w, int &h) {
		return _system ? _system->lockFrameTexture(outRgba, w, h) : false;
	}

private:
	void threadEntry();
	void processPendingEngineCommands(bool inPollEvent = false);
	void handleStopRequestedTick();
	bool onEngineQuitIntercepted();
	void performPostRunExitAutosave(Engine *engine);
	void refreshCanSaveLoadCache(bool inPollEvent, bool isEngineReady);
	void maybeQueuePeriodicAutosave(bool isEngineReady);
	bool parkIfPaused(bool inPollEvent, bool isEngineReady);
	void applyRuntimeSettingsOnWorker(const StammVM_RuntimeSettings &settingsCopy,
									  const std::string &musicDriverCopy,
									  bool isEngineReady);
	void executePendingSaveTick(int saveSlot, const std::string &saveDesc, bool isEngineReady);
	void executePendingLoadTick(int loadSlot, bool isEngineReady);

	std::string _gameId;
	std::string _engineId;
	std::string _gamePath;
	std::string _platform;
	std::string _extra;
	std::string _configPath;
	bool _loadInitialSaveSlot = false;
	int _initialSaveSlot = -1;

	OSystem *_hostSystem = nullptr;
	std::unique_ptr<OSystem_StammVM> _system;
	Engine *_activeEngine = nullptr;

	std::atomic<bool> _isRunning{false};
	std::atomic<bool> _isPaused{false};
	std::atomic<bool> _stopRequested{false};
	std::atomic<bool> _canSaveCached{false};
	std::atomic<bool> _canLoadCached{false};
	std::atomic<bool> _prefersGamepad{false};
	std::atomic<int> _unpausePumpTicks{0};

	// Pending runtime settings & save/load commands executed safely on the engine worker thread
	mutable std::mutex _cmdMutex;
	bool _hasPendingSettings = false;
	StammVM_RuntimeSettings _pendingSettings{};
	std::string _pendingMusicDriver;
	int _pendingSaveSlot = -1;
	std::string _pendingSaveDesc;
	int _pendingSaveAttempts = 0;
	bool _saveDispatchedToEngine = false;
	int _savePostDispatchTicks = 0;
	int _pendingLoadSlot = -1;
	int _pendingLoadAttempts = 0;
	int _pollTicksSinceCmd = 0;
	int _pollTicksSincePause = 0;
	uint32_t _lastCanSaveTrueMs = 0;
	uint32_t _lastCanLoadTrueMs = 0;
	bool _hasPolledEvent = false;
	uint32_t _pollEventCount = 0;
	int _stopTicksAfterRequest = 0;
	int _stopNonPollTicks = 0;

	int resolveAutosaveSlot() const;
	uint32_t _lastAutosaveMillis = 0;
	uint32_t _lastExplicitAutosaveMs = 0;
	bool _hasAutoSavedOnExit = false;
	bool _exitAutosavePendingFlush = false;
	int _exitAutosaveSlot = -1;
	int _exitFlushTicks = 0;
	std::atomic<int> _exitQuitSentTick{-1};

	std::thread _workerThread;
	mutable std::mutex _sessionMutex;

	StammVM_FrameCallback _frameCb = nullptr;
	void *_frameUserData = nullptr;
	StammVM_AudioCallback _audioCb = nullptr;
	void *_audioUserData = nullptr;
	StammVM_LogCallback _logCb = nullptr;
	void *_logUserData = nullptr;
};

} // namespace StammVM

#endif // BACKENDS_STAMMVM_SESSION_RUNNER_H
