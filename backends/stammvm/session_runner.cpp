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

#include "backends/keymapper/action.h"
#include "backends/keymapper/keymap.h"
#include "backends/keymapper/keymapper.h"
#include "backends/stammvm/session_data_paths.h"
#include "base/plugins.h"
#include "common/archive.h"
#include "common/config-manager.h"
#include "common/error.h"
#include "common/events.h"
#include "common/fs.h"
#include "common/keyboard.h"
#include "common/language.h"
#include "common/path.h"
#include "common/platform.h"
#include "common/rect.h"
#include "common/str.h"
#include "common/system.h"
#include "common/textconsole.h"
#include "engines/engine.h"
#include "engines/metaengine.h"
#include "graphics/cursorman.h"
#include "gui/gui-manager.h"

#include <algorithm>
#include <chrono>
#include <cstdint>
#include <exception>
#include <memory>
#include <mutex>
#include <string>
#include <thread>

#if defined(__EMSCRIPTEN__)
#include <emscripten.h>
#endif

namespace StammVM {

namespace {

bool isKnownGamepadEngine(const std::string &engineId) {
	if (engineId.empty())
		return false;
	const Common::String id(engineId.c_str());
	return id.equalsIgnoreCase("grim") ||
		id.equalsIgnoreCase("twine") ||
		id.equalsIgnoreCase("freescape") ||
		id.equalsIgnoreCase("ultima") ||
		id.equalsIgnoreCase("hdb") ||
		id.equalsIgnoreCase("crab") ||
		id.equalsIgnoreCase("stark");
}

bool isDirectionalActionId(const char *actionId) {
	if (!actionId || !*actionId)
		return false;
	const Common::String id(actionId);
	return id.equalsIgnoreCase("UP") ||
		id.equalsIgnoreCase("DOWN") ||
		id.equalsIgnoreCase("LEFT") ||
		id.equalsIgnoreCase("RIGHT") ||
		id.equalsIgnoreCase("MOVEUP") ||
		id.equalsIgnoreCase("MOVEDOWN") ||
		id.equalsIgnoreCase("MOVELEFT") ||
		id.equalsIgnoreCase("MOVERIGHT") ||
		id.equalsIgnoreCase("MOVE_UP") ||
		id.equalsIgnoreCase("MOVE_DOWN") ||
		id.equalsIgnoreCase("MOVE_LEFT") ||
		id.equalsIgnoreCase("MOVE_RIGHT") ||
		id.equalsIgnoreCase("FORWARD") ||
		id.equalsIgnoreCase("BACKWARD") ||
		id.equalsIgnoreCase("TURNLEFT") ||
		id.equalsIgnoreCase("TURNRIGHT") ||
		id.equalsIgnoreCase("WALK_UP") ||
		id.equalsIgnoreCase("WALK_DOWN") ||
		id.equalsIgnoreCase("WALK_LEFT") ||
		id.equalsIgnoreCase("WALK_RIGHT");
}

bool keymapsHaveDirectionalMovement(const Common::Keymapper *keymapper) {
	if (!keymapper)
		return false;
	int directionalHits = 0;
	for (const Common::Keymap *km : keymapper->getKeymaps()) {
		if (!km || km->getType() != Common::Keymap::kKeymapTypeGame)
			continue;
		for (const Common::Action *act : km->getActions()) {
			if (!act)
				continue;
			if (isDirectionalActionId(act->id)) {
				++directionalHits;
				if (directionalHits >= 2)
					return true;
			}
			for (const Common::String &mapping : act->getDefaultInputMapping()) {
				if (mapping.equalsIgnoreCase("JOY_UP") ||
					mapping.equalsIgnoreCase("JOY_DOWN") ||
					mapping.equalsIgnoreCase("JOY_LEFT") ||
					mapping.equalsIgnoreCase("JOY_RIGHT") ||
					mapping.equalsIgnoreCase("JOY_LEFT_STICK_X+") ||
					mapping.equalsIgnoreCase("JOY_LEFT_STICK_X-") ||
					mapping.equalsIgnoreCase("JOY_LEFT_STICK_Y+") ||
					mapping.equalsIgnoreCase("JOY_LEFT_STICK_Y-")) {
					++directionalHits;
					if (directionalHits >= 2)
						return true;
					break;
				}
			}
		}
	}
	return false;
}

} // anonymous namespace

SessionRunner::SessionRunner(const StammVM_LaunchConfig &config) :
	_gameId(config.gameId ? config.gameId : ""),
	_engineId(config.engineId ? config.engineId : ""),
	_gamePath(config.gamePath ? config.gamePath : ""),
	_platform(config.platform ? config.platform : "DOS"),
	_extra(config.extra ? config.extra : ""),
	_configPath(config.configPath ? config.configPath : ""),
	_loadInitialSaveSlot(config.loadInitialSaveSlot),
	_initialSaveSlot(config.initialSaveSlot),
	_hostSystem(g_system) {

	_prefersGamepad.store(isKnownGamepadEngine(_engineId));

	_system = std::make_unique<OSystem_StammVM>();
	_system->setHeadless(true);
	_system->setGamePath(_gamePath);
	if (!_configPath.empty()) {
		_system->setConfigPath(_configPath);
	}
	_system->setEngineTickCallback([this](bool inPollEvent) {
		processPendingEngineCommands(inPollEvent);
	});
	_system->setQuitInterceptCallback([this]() {
		return onEngineQuitIntercepted();
	});
}

SessionRunner::~SessionRunner() {
	stop();
	if (g_system == _system.get()) {
		g_system = _hostSystem;
	}
}

void SessionRunner::setFrameCallback(StammVM_FrameCallback cb, void *userData) {
	_frameCb = cb;
	_frameUserData = userData;
	if (_system) {
		_system->setFrameCallback(reinterpret_cast<OSystem_StammVM::FrameCallback>(cb), userData);
	}
}

void SessionRunner::setAudioCallback(StammVM_AudioCallback cb, void *userData) {
	_audioCb = cb;
	_audioUserData = userData;
	if (_system) {
		_system->setExternalMixCallback([](byte *buf, uint len, void *ud) {
			auto *session = static_cast<SessionRunner *>(ud);
			if (session && session->_audioCb) {
				session->_audioCb(reinterpret_cast<int16_t *>(buf), static_cast<uint32_t>(len), session->_audioUserData);
			}
		}, this);
	}
}

void SessionRunner::setLogCallback(StammVM_LogCallback cb, void *userData) {
	_logCb = cb;
	_logUserData = userData;
	if (_system) {
		_system->setLogCallback(reinterpret_cast<OSystem_StammVM::LogCallback>(cb), userData);
	}
}

bool SessionRunner::pollFrame(uint32_t *outPixels, int maxPixels, int *outWidth, int *outHeight, uint32_t *inoutFrameSerial) {
	if (!_system)
		return false;
	return _system->pollFrame(outPixels, maxPixels, outWidth, outHeight, inoutFrameSerial);
}

void SessionRunner::setPaused(bool paused) {
	if (_isPaused.exchange(paused) == paused)
		return;
	{
		std::lock_guard<std::mutex> lock(_cmdMutex);
		_pollTicksSincePause = 0;
	}
	if (!paused) {
		_unpausePumpTicks.store(0);
	}
	if (_system) {
		Audio::Mixer *mixer = _system->getMixer();
		if (mixer && mixer->isReady()) {
			mixer->pauseAll(paused);
		}
		_system->setAudioPaused(paused);
	}
}

void SessionRunner::sendInput(const StammVM_InputEvent &event) {
	if (!_system)
		return;

	Common::EventManager *evMgr = _system->getEventManager();
	if (!evMgr)
		return;

	auto *stammEvMgr = static_cast<StammVMEventManager *>(evMgr);

	byte kbdFlags = 0;
	if (event.modifiers & 1) kbdFlags |= Common::KBD_SHIFT;
	if (event.modifiers & 2) kbdFlags |= Common::KBD_CTRL;
	if (event.modifiers & 4) kbdFlags |= Common::KBD_ALT;

	if (event.type == STAMMVM_EVENT_MOUSE_MOVE) {
		Common::Event scummEv;
		scummEv.type = Common::EVENT_MOUSEMOVE;
		scummEv.mouse = Common::Point(static_cast<int16>(event.x), static_cast<int16>(event.y));
		evMgr->pushEvent(scummEv);
	} else if (event.type == STAMMVM_EVENT_MOUSE_DOWN) {
		Common::Point pt(static_cast<int16>(event.x), static_cast<int16>(event.y));
		Common::Event moveEv;
		moveEv.type = Common::EVENT_MOUSEMOVE;
		moveEv.mouse = pt;
		evMgr->pushEvent(moveEv);

		Common::Event scummEv;
		scummEv.type = (event.button == 2) ? Common::EVENT_RBUTTONDOWN : Common::EVENT_LBUTTONDOWN;
		scummEv.mouse = pt;
		evMgr->pushEvent(scummEv);
	} else if (event.type == STAMMVM_EVENT_MOUSE_UP) {
		Common::Point pt(static_cast<int16>(event.x), static_cast<int16>(event.y));
		Common::Event scummEv;
		scummEv.type = (event.button == 2) ? Common::EVENT_RBUTTONUP : Common::EVENT_LBUTTONUP;
		scummEv.mouse = pt;
		evMgr->pushEvent(scummEv);
	} else if (event.type == STAMMVM_EVENT_MOUSE_WHEEL) {
		Common::Event scummEv;
		scummEv.mouse = stammEvMgr->getMousePos();
		scummEv.type = (event.button > 0) ? Common::EVENT_WHEELUP : Common::EVENT_WHEELDOWN;
		evMgr->pushEvent(scummEv);
	} else if (event.type == STAMMVM_EVENT_KEY_DOWN) {
		Common::Event scummEv;
		scummEv.type = Common::EVENT_KEYDOWN;
		scummEv.kbd.keycode = static_cast<Common::KeyCode>(event.keycode);
		scummEv.kbd.ascii = static_cast<uint16>(event.ascii);
		scummEv.kbd.flags = kbdFlags;
		evMgr->pushEvent(scummEv);
	} else if (event.type == STAMMVM_EVENT_KEY_UP) {
		Common::Event scummEv;
		scummEv.type = Common::EVENT_KEYUP;
		scummEv.kbd.keycode = static_cast<Common::KeyCode>(event.keycode);
		scummEv.kbd.ascii = static_cast<uint16>(event.ascii);
		scummEv.kbd.flags = kbdFlags;
		evMgr->pushEvent(scummEv);
	} else if (event.type == STAMMVM_EVENT_JOYBUTTON_DOWN) {
		Common::Event scummEv;
		scummEv.type = Common::EVENT_JOYBUTTON_DOWN;
		scummEv.joystick.button = static_cast<uint8>(event.button);
		evMgr->pushEvent(scummEv);
	} else if (event.type == STAMMVM_EVENT_JOYBUTTON_UP) {
		Common::Event scummEv;
		scummEv.type = Common::EVENT_JOYBUTTON_UP;
		scummEv.joystick.button = static_cast<uint8>(event.button);
		evMgr->pushEvent(scummEv);
	} else if (event.type == STAMMVM_EVENT_JOYAXIS_MOTION) {
		Common::Event scummEv;
		scummEv.type = Common::EVENT_JOYAXIS_MOTION;
		scummEv.joystick.axis = static_cast<byte>(event.button);
		scummEv.joystick.position = static_cast<int16>(std::clamp(event.x, -32768, 32767));
		evMgr->pushEvent(scummEv);
	}
}

bool SessionRunner::start() {
	if (_isRunning.load())
		return true;

	_stopRequested.store(false);
	_hasAutoSavedOnExit = false;
	_exitAutosavePendingFlush = false;
	_exitAutosaveSlot = -1;
	_exitFlushTicks = 0;
	_exitQuitSentTick.store(-1);
	_isRunning.store(true);
#if defined(__EMSCRIPTEN__) && !defined(__EMSCRIPTEN_PTHREADS__)
	emscripten_async_call([](void *arg) {
		static_cast<SessionRunner *>(arg)->threadEntry();
	}, this, 0);
#else
	_workerThread = std::thread(&SessionRunner::threadEntry, this);
#endif
	return true;
}

void SessionRunner::stop() {
	if (!_isRunning.load() && !_workerThread.joinable())
		return;

	_stopRequested.store(true);
	_isPaused.store(false);
	if (_system) {
		_system->resolveModalRequest(-1, "");
	}

#if !defined(__EMSCRIPTEN__) || defined(__EMSCRIPTEN_PTHREADS__)
	// Give the worker thread up to ~600ms to dismiss any open in-game menu,
	// save, and flush deferred saves (e.g. ScummEngine) before forcing quit.
	for (int i = 0; i < 300 && _isRunning.load() && _exitQuitSentTick.load() < 0; ++i) {
		std::this_thread::sleep_for(std::chrono::milliseconds(2));
	}
#endif

	if (_isRunning.load() && _system) {
		Common::EventManager *evMgr = _system->getEventManager();
		if (evMgr) {
			static_cast<StammVMEventManager *>(evMgr)->setForceQuit(true);
			Common::Event ev{};
			ev.type = Common::EVENT_QUIT;
			evMgr->pushEvent(ev);
		}
	}

	if (_workerThread.joinable()) {
		_workerThread.join();
	}

	_isRunning.store(false);
}

void SessionRunner::threadEntry() {
	_hasPolledEvent = false;
	_pollEventCount = 0;
	_stopTicksAfterRequest = 0;
	_stopNonPollTicks = 0;
	OSystem *prevSystem = nullptr;
	const Plugin *enginePlugin = nullptr;
	DetectedGame detectedGame;
	const void *meDescriptor = nullptr;
	Common::Keymapper *keymapper = nullptr;
	Common::FSNode gameNode(Common::Path(_gamePath.c_str(), Common::Path::kNativeSeparator));
	Engine *engine = nullptr;

	auto installErrorHandler = []() {
		Common::setErrorHandler([](const char *msg) -> bool {
			throw EngineFatalException(msg ? msg : "Unknown ScummVM engine fatal error");
		});
	};

	auto cleanupWorkerSubsystems = [&](bool systemInitialized, Engine *engineToDelete) {
		if (systemInitialized && _system) {
			_system->setEngineTickCallback(nullptr);
			_system->setQuitInterceptCallback(nullptr);
			_system->shutdown();
			if (_system->getEventManager()) {
				static_cast<StammVMEventManager *>(_system->getEventManager())->clearEvents();
			}
			if (_system->getMixer()) {
				_system->getMixer()->stopAll();
			}
			if (_system->getTimerManager()) {
				static_cast<StammVMTimerManager *>(_system->getTimerManager())->clearTimers();
			}
		}

		if (GUI::GuiManager::hasInstance()) {
			GUI::GuiManager::destroy();
		}

		if (keymapper) {
			keymapper->cleanupGameKeymaps();
		}

		if (engineToDelete && enginePlugin) {
			MetaEngine &metaEngine = enginePlugin->get<MetaEngine>();
			metaEngine.deleteInstance(engineToDelete, detectedGame, meDescriptor);
		}
		CursorMan.popAllCursors();

		SearchMan.clear();
		if (auto *transDom = ConfMan.getDomain(Common::ConfigManager::kTransientDomain)) {
			transDom->clear();
		}
		if (auto *sessDom = ConfMan.getDomain(Common::ConfigManager::kSessionDomain)) {
			sessDom->clear();
		}
		ConfMan.setActiveDomain("");

		if (g_system == _system.get()) {
			g_system = prevSystem ? prevSystem : _hostSystem;
		}
		_isRunning.store(false);
	};

	{
		std::lock_guard<std::recursive_mutex> subLock(ffiSubsystemMutex());
		if (_stopRequested.load()) {
			_isRunning.store(false);
			return;
		}

		if (auto *transDom = ConfMan.getDomain(Common::ConfigManager::kTransientDomain)) {
			transDom->clear();
		}
		if (auto *sessDom = ConfMan.getDomain(Common::ConfigManager::kSessionDomain)) {
			sessDom->clear();
		}

		prevSystem = g_system;
		_system->init();
		g_system = _system.get();
		SearchMan.clear();
		installErrorHandler();

		_system->setGamePath(_gamePath);

		Common::String targetName;
		Common::String actualGameId;
		configureSessionConfDomain(_system.get(), _configPath, _gameId, _engineId, _gamePath, _platform, _extra, targetName, actualGameId);

		// Configure initial save slot if requested (e.g. from CONTINUE Polaroid button)
		if (_loadInitialSaveSlot && _initialSaveSlot >= 0) {
			ConfMan.setInt("save_slot", _initialSaveSlot, Common::ConfigManager::kTransientDomain);
		} else {
			ConfMan.removeKey("save_slot", Common::ConfigManager::kTransientDomain);
		}

		// Apply any pending runtime settings prior to engine creation
		processPendingEngineCommands(false);
		_system->applyBackendSettings();

		// Locate the engine plugin
		enginePlugin = findPluginForEngineOrGame(_engineId, targetName, actualGameId);
		if (!enginePlugin) {
			if (_logCb) {
				_logCb(2, "Failed to locate matching engine plugin", _logUserData);
			}
			cleanupWorkerSubsystems(true, nullptr);
			return;
		}

		// Normalize music_driver in kTransientDomain now that _engineId is resolved
		if (ConfMan.hasKey("music_driver")) {
			std::string curMd = ConfMan.get("music_driver").c_str();
			std::string normMd = normalizeMusicDriverForEngine(curMd, _engineId);
			if (!normMd.empty() && normMd != curMd) {
				ConfMan.set("music_driver", Common::String(normMd.c_str()), Common::ConfigManager::kTransientDomain);
			}
		} else if (_engineId == "agi") {
			ConfMan.set("music_driver", "auto", Common::ConfigManager::kTransientDomain);
		}

		// Prepare the DetectedGame descriptor for createInstance
		Common::String platStr = ConfMan.hasKey("platform", targetName) ? ConfMan.get("platform", targetName) : Common::String(_platform.c_str());
		Common::Platform plat = Common::parsePlatform(platStr);
		Common::Language lang = Common::parseLanguage(ConfMan.get("language", targetName));
		Common::String descStr = ConfMan.get("description", targetName);
		if (descStr.empty()) {
			descStr = actualGameId;
		}
		Common::String extraStr = ConfMan.hasKey("extra", targetName) ? ConfMan.get("extra", targetName) : Common::String(_extra.c_str());
		detectedGame = DetectedGame(_engineId.c_str(), actualGameId, descStr, lang, plat, extraStr);

		const Plugin *detectionPlugin = EngineMan.findDetectionPlugin(_engineId.c_str());
		if (detectionPlugin) {
			MetaEngineDetection &metaDetection = detectionPlugin->get<MetaEngineDetection>();
			metaDetection.identifyGame(detectedGame, &meDescriptor);
			if (!meDescriptor && gameNode.exists()) {
				Common::FSList files;
				gameNode.getChildren(files, Common::FSNode::kListAll);
				DetectedGames games = metaDetection.detectGames(files);
				for (const auto &g : games) {
					if (g.gameId == actualGameId) {
						detectedGame = g;
						metaDetection.identifyGame(detectedGame, &meDescriptor);
						break;
					}
				}
				if (!meDescriptor && !games.empty()) {
					detectedGame = games[0];
					metaDetection.identifyGame(detectedGame, &meDescriptor);
				}
			}
		}

		if (detectedGame.language != Common::UNK_LANG) {
			const char *langCode = Common::getLanguageCode(detectedGame.language);
			if (langCode && *langCode) {
				ConfMan.set("language", langCode, targetName);
			}
		}
		if (!ConfMan.hasKey("guioptions", targetName) && !detectedGame.getGUIOptions().empty()) {
			ConfMan.set("guioptions", detectedGame.getGUIOptions(), targetName);
		}

		MetaEngine &metaEngine = enginePlugin->get<MetaEngine>();
		metaEngine.registerDefaultSettings(targetName);

		keymapper = _system->getEventManager()->getKeymapper();
		if (keymapper) {
			keymapper->cleanupGameKeymaps();
			try {
				Common::KeymapArray gameKeymaps = metaEngine.initKeymaps(targetName.c_str());
				for (auto &gameKeymap : gameKeymaps) {
					keymapper->addGameKeymap(gameKeymap);
				}
			} catch (...) {
			}
		}
		_prefersGamepad.store(isKnownGamepadEngine(_engineId) || keymapsHaveDirectionalMovement(keymapper));

		if (_stopRequested.load()) {
			cleanupWorkerSubsystems(true, nullptr);
			return;
		}

		_system->initSize(320, 200);
		_system->fillScreen(0);

		Common::Error err = Common::kNoError;
		try {
			err = metaEngine.createInstance(_system.get(), &engine, detectedGame, meDescriptor);
		} catch (const std::exception &ex) {
			if (_logCb) {
				_logCb(2, ex.what(), _logUserData);
			}
			engine = nullptr;
		}

		// Re-install our error handler because Engine::Engine() resets Common::setErrorHandler(defaultErrorHandler)!
		installErrorHandler();

		if (err.getCode() != Common::kNoError || !engine) {
			if (_logCb) {
				_logCb(2, "Failed to instantiate engine", _logUserData);
			}
			cleanupWorkerSubsystems(true, nullptr);
			return;
		}

		engine->setMetaEngine(&metaEngine);
		engine->initializePath(gameNode);
		registerConfiguredExtraPaths();

		if (_loadInitialSaveSlot && _initialSaveSlot >= 0) {
			const int autoSlot = metaEngine.getAutosaveSlot();
			const int resolvedInitialSlot = (_initialSaveSlot == 0 && autoSlot >= 0) ? autoSlot : _initialSaveSlot;
			ConfMan.setInt("save_slot", resolvedInitialSlot, Common::ConfigManager::kTransientDomain);
			if (!metaEngine.hasFeature(MetaEngine::kSupportsLoadingDuringStartup)) {
				std::lock_guard<std::mutex> cmdLock(_cmdMutex);
				_pendingLoadSlot = resolvedInitialSlot;
			}
		}
	}

	{
		std::lock_guard<std::mutex> lock(_sessionMutex);
		_activeEngine = engine;
	}

	try {
		if (_system) {
			_system->engineInit();
			if (_system->getEventManager()) {
				_system->getEventManager()->purgeKeyboardEvents();
				_system->getEventManager()->purgeMouseEvents();
			}
		}
		engine->run();
		performPostRunExitAutosave(engine);
		if (_system) {
			_system->engineDone();
		}
	} catch (const EngineFatalException &ex) {
		if (_logCb) {
			_logCb(2, ex.what(), _logUserData);
		}
	} catch (const std::exception &ex) {
		if (_logCb) {
			_logCb(2, ex.what(), _logUserData);
		}
	} catch (...) {
		if (_logCb) {
			_logCb(2, "Session worker caught unexpected exception during engine execution", _logUserData);
		}
	}

	{
		std::lock_guard<std::mutex> lock(_sessionMutex);
		_activeEngine = nullptr;
		_canSaveCached.store(false);
		_canLoadCached.store(false);
	}

	{
		std::lock_guard<std::recursive_mutex> subLock(ffiSubsystemMutex());
		cleanupWorkerSubsystems(true, engine);
	}
}

} // namespace StammVM
