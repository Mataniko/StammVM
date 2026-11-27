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

#include "backends/stammvm/stammvm_sdl_keymap.h"
#include "backends/stammvm/system_stammvm.h"

#include "backends/keymapper/action.h"
#include "backends/keymapper/hardware-input.h"
#include "backends/keymapper/keymap.h"
#include "backends/keymapper/keymapper.h"
#include "common/config-manager.h"
#include "common/events.h"
#include "common/keyboard.h"
#include "common/list.h"
#include "common/queue.h"
#include "common/rect.h"
#include "common/str.h"
#include "common/ustr.h"
#include "engines/engine.h"

#include <SDL3/SDL.h>
#include <algorithm>
#include <chrono>
#include <cstdint>
#include <mutex>
#include <vector>

namespace StammVM {

Common::KeyCode mapSDLKeyToScummVM(SDL_Keycode key) {
	switch (key) {
	case SDLK_BACKSPACE: return Common::KEYCODE_BACKSPACE;
	case SDLK_TAB: return Common::KEYCODE_TAB;
	case SDLK_CLEAR: return Common::KEYCODE_CLEAR;
	case SDLK_RETURN: return Common::KEYCODE_RETURN;
	case SDLK_PAUSE: return Common::KEYCODE_PAUSE;
	case SDLK_ESCAPE: return Common::KEYCODE_ESCAPE;
	case SDLK_SPACE: return Common::KEYCODE_SPACE;
	case SDLK_EXCLAIM: return Common::KEYCODE_EXCLAIM;
	case SDLK_DBLAPOSTROPHE: return Common::KEYCODE_QUOTEDBL;
	case SDLK_HASH: return Common::KEYCODE_HASH;
	case SDLK_DOLLAR: return Common::KEYCODE_DOLLAR;
	case SDLK_AMPERSAND: return Common::KEYCODE_AMPERSAND;
	case SDLK_APOSTROPHE: return Common::KEYCODE_QUOTE;
	case SDLK_LEFTPAREN: return Common::KEYCODE_LEFTPAREN;
	case SDLK_RIGHTPAREN: return Common::KEYCODE_RIGHTPAREN;
	case SDLK_ASTERISK: return Common::KEYCODE_ASTERISK;
	case SDLK_PLUS: return Common::KEYCODE_PLUS;
	case SDLK_COMMA: return Common::KEYCODE_COMMA;
	case SDLK_MINUS: return Common::KEYCODE_MINUS;
	case SDLK_PERIOD: return Common::KEYCODE_PERIOD;
	case SDLK_SLASH: return Common::KEYCODE_SLASH;
	case SDLK_0: return Common::KEYCODE_0;
	case SDLK_1: return Common::KEYCODE_1;
	case SDLK_2: return Common::KEYCODE_2;
	case SDLK_3: return Common::KEYCODE_3;
	case SDLK_4: return Common::KEYCODE_4;
	case SDLK_5: return Common::KEYCODE_5;
	case SDLK_6: return Common::KEYCODE_6;
	case SDLK_7: return Common::KEYCODE_7;
	case SDLK_8: return Common::KEYCODE_8;
	case SDLK_9: return Common::KEYCODE_9;
	case SDLK_COLON: return Common::KEYCODE_COLON;
	case SDLK_SEMICOLON: return Common::KEYCODE_SEMICOLON;
	case SDLK_LESS: return Common::KEYCODE_LESS;
	case SDLK_EQUALS: return Common::KEYCODE_EQUALS;
	case SDLK_GREATER: return Common::KEYCODE_GREATER;
	case SDLK_QUESTION: return Common::KEYCODE_QUESTION;
	case SDLK_AT: return Common::KEYCODE_AT;
	case SDLK_LEFTBRACKET: return Common::KEYCODE_LEFTBRACKET;
	case SDLK_BACKSLASH: return Common::KEYCODE_BACKSLASH;
	case SDLK_RIGHTBRACKET: return Common::KEYCODE_RIGHTBRACKET;
	case SDLK_CARET: return Common::KEYCODE_CARET;
	case SDLK_UNDERSCORE: return Common::KEYCODE_UNDERSCORE;
	case SDLK_GRAVE: return Common::KEYCODE_BACKQUOTE;
	case SDLK_A: return Common::KEYCODE_a;
	case SDLK_B: return Common::KEYCODE_b;
	case SDLK_C: return Common::KEYCODE_c;
	case SDLK_D: return Common::KEYCODE_d;
	case SDLK_E: return Common::KEYCODE_e;
	case SDLK_F: return Common::KEYCODE_f;
	case SDLK_G: return Common::KEYCODE_g;
	case SDLK_H: return Common::KEYCODE_h;
	case SDLK_I: return Common::KEYCODE_i;
	case SDLK_J: return Common::KEYCODE_j;
	case SDLK_K: return Common::KEYCODE_k;
	case SDLK_L: return Common::KEYCODE_l;
	case SDLK_M: return Common::KEYCODE_m;
	case SDLK_N: return Common::KEYCODE_n;
	case SDLK_O: return Common::KEYCODE_o;
	case SDLK_P: return Common::KEYCODE_p;
	case SDLK_Q: return Common::KEYCODE_q;
	case SDLK_R: return Common::KEYCODE_r;
	case SDLK_S: return Common::KEYCODE_s;
	case SDLK_T: return Common::KEYCODE_t;
	case SDLK_U: return Common::KEYCODE_u;
	case SDLK_V: return Common::KEYCODE_v;
	case SDLK_W: return Common::KEYCODE_w;
	case SDLK_X: return Common::KEYCODE_x;
	case SDLK_Y: return Common::KEYCODE_y;
	case SDLK_Z: return Common::KEYCODE_z;
	case SDLK_DELETE: return Common::KEYCODE_DELETE;
	case SDLK_KP_0: return Common::KEYCODE_KP0;
	case SDLK_KP_1: return Common::KEYCODE_KP1;
	case SDLK_KP_2: return Common::KEYCODE_KP2;
	case SDLK_KP_3: return Common::KEYCODE_KP3;
	case SDLK_KP_4: return Common::KEYCODE_KP4;
	case SDLK_KP_5: return Common::KEYCODE_KP5;
	case SDLK_KP_6: return Common::KEYCODE_KP6;
	case SDLK_KP_7: return Common::KEYCODE_KP7;
	case SDLK_KP_8: return Common::KEYCODE_KP8;
	case SDLK_KP_9: return Common::KEYCODE_KP9;
	case SDLK_KP_PERIOD: return Common::KEYCODE_KP_PERIOD;
	case SDLK_KP_DIVIDE: return Common::KEYCODE_KP_DIVIDE;
	case SDLK_KP_MULTIPLY: return Common::KEYCODE_KP_MULTIPLY;
	case SDLK_KP_MINUS: return Common::KEYCODE_KP_MINUS;
	case SDLK_KP_PLUS: return Common::KEYCODE_KP_PLUS;
	case SDLK_KP_ENTER: return Common::KEYCODE_KP_ENTER;
	case SDLK_KP_EQUALS: return Common::KEYCODE_KP_EQUALS;
	case SDLK_UP: return Common::KEYCODE_UP;
	case SDLK_DOWN: return Common::KEYCODE_DOWN;
	case SDLK_RIGHT: return Common::KEYCODE_RIGHT;
	case SDLK_LEFT: return Common::KEYCODE_LEFT;
	case SDLK_INSERT: return Common::KEYCODE_INSERT;
	case SDLK_HOME: return Common::KEYCODE_HOME;
	case SDLK_END: return Common::KEYCODE_END;
	case SDLK_PAGEUP: return Common::KEYCODE_PAGEUP;
	case SDLK_PAGEDOWN: return Common::KEYCODE_PAGEDOWN;
	case SDLK_F1: return Common::KEYCODE_F1;
	case SDLK_F2: return Common::KEYCODE_F2;
	case SDLK_F3: return Common::KEYCODE_F3;
	case SDLK_F4: return Common::KEYCODE_F4;
	case SDLK_F5: return Common::KEYCODE_F5;
	case SDLK_F6: return Common::KEYCODE_F6;
	case SDLK_F7: return Common::KEYCODE_F7;
	case SDLK_F8: return Common::KEYCODE_F8;
	case SDLK_F9: return Common::KEYCODE_F9;
	case SDLK_F10: return Common::KEYCODE_F10;
	case SDLK_F11: return Common::KEYCODE_F11;
	case SDLK_F12: return Common::KEYCODE_F12;
	case SDLK_CAPSLOCK: return Common::KEYCODE_CAPSLOCK;
	case SDLK_RSHIFT: return Common::KEYCODE_RSHIFT;
	case SDLK_LSHIFT: return Common::KEYCODE_LSHIFT;
	case SDLK_RCTRL: return Common::KEYCODE_RCTRL;
	case SDLK_LCTRL: return Common::KEYCODE_LCTRL;
	case SDLK_RALT: return Common::KEYCODE_RALT;
	case SDLK_LALT: return Common::KEYCODE_LALT;
	case SDLK_MODE: return Common::KEYCODE_MODE;
	case SDLK_HELP: return Common::KEYCODE_HELP;
	case SDLK_SYSREQ: return Common::KEYCODE_SYSREQ;
	case SDLK_MENU: return Common::KEYCODE_MENU;
	case SDLK_POWER: return Common::KEYCODE_POWER;
	case SDLK_UNDO: return Common::KEYCODE_UNDO;
	case SDLK_SCROLLLOCK: return Common::KEYCODE_SCROLLOCK;
	case SDLK_NUMLOCKCLEAR: return Common::KEYCODE_NUMLOCK;
	default:
		if (key >= 0 && key < 128) {
			return static_cast<Common::KeyCode>(key);
		}
		return Common::KEYCODE_INVALID;
	}
}

// --- Palette Manager ---
StammVMPaletteManager::StammVMPaletteManager(OSystem_StammVM *sys) : _sys(sys) {}

void StammVMPaletteManager::setPalette(const byte *colors, uint start, uint num) {
	_sys->setPalette(colors, start, num);
}

void StammVMPaletteManager::grabPalette(byte *colors, uint start, uint num) const {
	_sys->getPalette(colors, start, num);
}

// --- Event Manager ---
StammVMEventManager::StammVMEventManager(OSystem_StammVM *sys)
	: _sys(sys), _mousePos(160, 100), _buttonState(0), _modifierState(0), _shouldQuit(false), _shouldReturnToLauncher(false) {
	_dispatcher.registerObserver(this, kEventManPriority, false);
	_keymapper = new Common::Keymapper(this);
	auto *inputSet = new Common::CompositeHardwareInputSet();
	inputSet->addHardwareInputSet(new Common::KeyboardHardwareInputSet(Common::defaultKeys, Common::defaultModifiers));
	inputSet->addHardwareInputSet(new Common::MouseHardwareInputSet(Common::defaultMouseButtons));
	inputSet->addHardwareInputSet(new Common::JoystickHardwareInputSet(Common::defaultJoystickButtons, Common::defaultJoystickAxes));
	_keymapper->registerHardwareInputSet(inputSet, nullptr);
	if (Common::Keymap *globalKeymap = getGlobalKeymap()) {
		if (!_keymapper->getKeymap(Common::kGlobalKeymapName)) {
			_keymapper->addGlobalKeymap(globalKeymap);
		}
	}
}

StammVMEventManager::~StammVMEventManager() {
	delete _keymapper;
}

bool StammVMEventManager::notifyEvent(const Common::Event &ev) {
	std::lock_guard<std::recursive_mutex> lock(_eventMutex);
	_eventQueue.push(ev);
	return true;
}

Common::Keymap *StammVMEventManager::getGlobalKeymap() {
	if (_keymapper) {
		if (Common::Keymap *existing = _keymapper->getKeymap(Common::kGlobalKeymapName)) {
			return existing;
		}
	}
	auto *globalKeymap = new Common::Keymap(Common::Keymap::kKeymapTypeGlobal, Common::kGlobalKeymapName, "Global");

	auto *menuAct = new Common::Action("MENU", Common::U32String("Global Main Menu"));
	menuAct->addDefaultInputMapping("C+F5");
	menuAct->addDefaultInputMapping("JOY_START");
	menuAct->setEvent(Common::EVENT_MAINMENU);
	globalKeymap->addAction(menuAct);

	auto *muteAct = new Common::Action("MUTE", Common::U32String("Toggle mute"));
	muteAct->addDefaultInputMapping("C+u");
	muteAct->setEvent(Common::EVENT_MUTE);
	globalKeymap->addAction(muteAct);

	auto *quitAct = new Common::Action("QUIT", Common::U32String("Quit"));
	quitAct->addDefaultInputMapping("C+q");
	quitAct->addDefaultInputMapping("C+z");
	quitAct->setEvent(Common::EVENT_QUIT);
	globalKeymap->addAction(quitAct);

	return globalKeymap;
}

bool StammVMEventManager::pollEvent(Common::Event &event) {
	if (_sys) {
		_sys->notifyPollEvent();
		_sys->pumpEvents();
	}
	bool hasEvent = false;
	{
		std::lock_guard<std::recursive_mutex> lock(_eventMutex);
		_dispatcher.dispatch();
		if (_eventQueue.empty())
			return false;
		event = _eventQueue.pop();
		hasEvent = true;

		switch (event.type) {
		case Common::EVENT_MOUSEMOVE:
			_mousePos = event.mouse;
			break;
		case Common::EVENT_LBUTTONDOWN:
			_mousePos = event.mouse;
			_buttonState |= Common::EventManager::LBUTTON;
			break;
		case Common::EVENT_LBUTTONUP:
			_mousePos = event.mouse;
			_buttonState &= ~Common::EventManager::LBUTTON;
			break;
		case Common::EVENT_RBUTTONDOWN:
			_mousePos = event.mouse;
			_buttonState |= Common::EventManager::RBUTTON;
			break;
		case Common::EVENT_RBUTTONUP:
			_mousePos = event.mouse;
			_buttonState &= ~Common::EventManager::RBUTTON;
			break;
		case Common::EVENT_KEYDOWN:
		case Common::EVENT_KEYUP:
			_modifierState = event.kbd.flags;
			if (event.type == Common::EVENT_KEYDOWN) {
				const bool isQuitCombo =
					(event.kbd.keycode == Common::KEYCODE_x && (event.kbd.flags & Common::KBD_ALT) != 0) ||
					(event.kbd.keycode == Common::KEYCODE_c && (event.kbd.flags & Common::KBD_CTRL) != 0);
				if (isQuitCombo) {
					_lastKeyWasQuitCombo = true;
				} else if (!_shouldQuit && event.kbd.keycode != Common::KEYCODE_y) {
					_lastKeyWasQuitCombo = false;
					_passedConfirmPrompt = false;
				}
			}
			if (event.kbd.ascii == 0 && (event.kbd.flags & (Common::KBD_CTRL | Common::KBD_ALT)) == 0) {
				if (event.kbd.keycode == Common::KEYCODE_BACKSPACE) {
					event.kbd.ascii = 8;
				} else if (event.kbd.keycode == Common::KEYCODE_TAB) {
					event.kbd.ascii = 9;
				} else if (event.kbd.keycode == Common::KEYCODE_RETURN || event.kbd.keycode == Common::KEYCODE_KP_ENTER) {
					event.kbd.ascii = 13;
				} else if (event.kbd.keycode == Common::KEYCODE_ESCAPE) {
					event.kbd.ascii = 27;
				} else if (event.kbd.keycode >= Common::KEYCODE_F1 && event.kbd.keycode <= Common::KEYCODE_F12) {
					event.kbd.ascii = static_cast<uint16>(Common::ASCII_F1 + (event.kbd.keycode - Common::KEYCODE_F1));
				} else if (event.kbd.keycode >= 32 && event.kbd.keycode <= 126) {
					event.kbd.ascii = static_cast<uint16>(event.kbd.keycode);
				}
			}
			break;
		case Common::EVENT_QUIT:
		case Common::EVENT_RETURN_TO_LAUNCHER:
			if (!_forceQuit) {
				const bool confirmExitEnabled = ConfMan.hasKey("confirm_exit") && ConfMan.getBool("confirm_exit");
				if (_lastKeyWasQuitCombo && confirmExitEnabled && !_passedConfirmPrompt) {
					_passedConfirmPrompt = true;
					_shouldQuit = true;
					if (event.type == Common::EVENT_RETURN_TO_LAUNCHER) {
						_shouldReturnToLauncher = true;
					}
					break;
				}
				if (_quitInterceptCallback && _quitInterceptCallback()) {
					return false;
				}
			}
			_shouldQuit = true;
			if (event.type == Common::EVENT_RETURN_TO_LAUNCHER) {
				_shouldReturnToLauncher = true;
			}
			break;
		default:
			break;
		}
	}

	if (hasEvent && event.type == Common::EVENT_MUTE) {
		if (g_engine) {
			g_engine->flipMute();
		}
	}
	if (hasEvent && event.type == Common::EVENT_MAINMENU) {
		if (g_engine && !g_engine->isPaused()) {
			g_engine->openMainMenuDialog();
		}
	}
	return hasEvent;
}

void StammVMEventManager::pushEvent(const Common::Event &event) {
	std::lock_guard<std::recursive_mutex> lock(_eventMutex);
	Common::List<Common::Event> mappedEvents;
	if (_keymapper && _keymapper->isEnabled() &&
		(event.type == Common::EVENT_KEYDOWN || event.type == Common::EVENT_KEYUP ||
		 event.type == Common::EVENT_LBUTTONDOWN || event.type == Common::EVENT_LBUTTONUP ||
		 event.type == Common::EVENT_RBUTTONDOWN || event.type == Common::EVENT_RBUTTONUP ||
		 event.type == Common::EVENT_MBUTTONDOWN || event.type == Common::EVENT_MBUTTONUP ||
		 event.type == Common::EVENT_WHEELUP || event.type == Common::EVENT_WHEELDOWN ||
		 event.type == Common::EVENT_JOYBUTTON_DOWN || event.type == Common::EVENT_JOYBUTTON_UP ||
		 event.type == Common::EVENT_JOYAXIS_MOTION)) {
		_keymapper->mapEvent(event, mappedEvents);
	}
	if (mappedEvents.empty()) {
		mappedEvents.push_back(event);
	}

	for (const auto &ev : mappedEvents) {
		if (ev.type == Common::EVENT_QUIT || ev.type == Common::EVENT_RETURN_TO_LAUNCHER) {
			if (!_forceQuit && _shouldQuit && _quitInterceptCallback && _quitInterceptCallback()) {
				_shouldQuit = false;
				continue;
			}
			if (_shouldQuit) {
				continue;
			}
		}
		_eventQueue.push(ev);
	}
}

Common::Point StammVMEventManager::getMousePos() const {
	std::lock_guard<std::recursive_mutex> lock(_eventMutex);
	return _mousePos;
}

void StammVMEventManager::setMousePos(const Common::Point &p) {
	bool changed = false;
	{
		std::lock_guard<std::recursive_mutex> lock(_eventMutex);
		if (_mousePos != p) {
			_mousePos = p;
			changed = true;
		}
	}
	if (changed && _sys) {
		_sys->notifyMouseMoved();
	}
}

void StammVMEventManager::purgeMouseEvents() {
	std::lock_guard<std::recursive_mutex> lock(_eventMutex);
	_dispatcher.dispatch();
	Common::Queue<Common::Event> filteredQueue;
	while (!_eventQueue.empty()) {
		Common::Event event = _eventQueue.pop();
		switch (event.type) {
		case Common::EVENT_LBUTTONDOWN:
			_mousePos = event.mouse;
			_buttonState |= Common::EventManager::LBUTTON;
			break;
		case Common::EVENT_LBUTTONUP:
			_mousePos = event.mouse;
			_buttonState &= ~Common::EventManager::LBUTTON;
			break;
		case Common::EVENT_RBUTTONDOWN:
			_mousePos = event.mouse;
			_buttonState |= Common::EventManager::RBUTTON;
			break;
		case Common::EVENT_RBUTTONUP:
			_mousePos = event.mouse;
			_buttonState &= ~Common::EventManager::RBUTTON;
			break;
		case Common::EVENT_WHEELUP:
		case Common::EVENT_WHEELDOWN:
		case Common::EVENT_MBUTTONDOWN:
		case Common::EVENT_MBUTTONUP:
		case Common::EVENT_X1BUTTONDOWN:
		case Common::EVENT_X1BUTTONUP:
		case Common::EVENT_X2BUTTONDOWN:
		case Common::EVENT_X2BUTTONUP:
		case Common::EVENT_MOUSEMOVE:
			break;
		default:
			filteredQueue.push(event);
			break;
		}
	}
	_eventQueue = filteredQueue;
}

void StammVMEventManager::purgeKeyboardEvents() {
	std::lock_guard<std::recursive_mutex> lock(_eventMutex);
	_dispatcher.dispatch();
	Common::Queue<Common::Event> filteredQueue;
	while (!_eventQueue.empty()) {
		Common::Event event = _eventQueue.pop();
		switch (event.type) {
		case Common::EVENT_KEYDOWN:
		case Common::EVENT_KEYUP:
			_modifierState = event.kbd.flags;
			break;
		default:
			filteredQueue.push(event);
			break;
		}
	}
	_eventQueue = filteredQueue;
}

void StammVMEventManager::clearEvents() {
	std::lock_guard<std::recursive_mutex> lock(_eventMutex);
	_eventQueue.clear();
}

// --- Timer Manager ---
StammVMTimerManager::StammVMTimerManager() {}
StammVMTimerManager::~StammVMTimerManager() {}

bool StammVMTimerManager::installTimerProc(TimerProc proc, int32 interval, void *refCon, const Common::String &id) {
	std::lock_guard<std::mutex> lock(_timerMutex);
	auto now = std::chrono::steady_clock::now();
	auto next = now + std::chrono::microseconds(interval);
	_timers.push_back({proc, refCon, interval, next, id});
	return true;
}

void StammVMTimerManager::removeTimerProc(TimerProc proc) {
	std::lock_guard<std::mutex> lock(_timerMutex);
	_timers.erase(std::remove_if(_timers.begin(), _timers.end(),
								 [proc](const TimerEntry &entry) { return entry.proc == proc; }),
				  _timers.end());
}

void StammVMTimerManager::checkTimers() {
	std::vector<TimerEntry> toFire;
	auto now = std::chrono::steady_clock::now();
	{
		std::lock_guard<std::mutex> lock(_timerMutex);
		for (auto &t : _timers) {
			if (now >= t.nextFire) {
				toFire.push_back(t);
				t.nextFire = now + std::chrono::microseconds(t.intervalUs);
			}
		}
	}
	for (auto &t : toFire) {
		if (t.proc)
			t.proc(t.refCon);
	}
}

void StammVMTimerManager::clearTimers() {
	std::lock_guard<std::mutex> lock(_timerMutex);
	_timers.clear();
}

} // namespace StammVM
