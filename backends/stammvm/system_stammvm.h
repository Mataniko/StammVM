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

#ifndef BACKENDS_STAMMVM_SYSTEM_H
#define BACKENDS_STAMMVM_SYSTEM_H

#include "audio/mixer.h"
#include "audio/mixer_intern.h"
#include "common/events.h"
#include "common/list.h"
#include "common/mutex.h"
#include "common/queue.h"
#include "common/rect.h"
#include "common/str.h"
#include "common/system.h"
#include "common/timer.h"
#include "common/ustr.h"
#include "graphics/paletteman.h"
#include "graphics/pixelformat.h"
#include "graphics/surface.h"

#include "stammvm/stammvm_api.h"
#include <SDL3/SDL.h>
#include <atomic>
#include <chrono>
#include <cstdint>
#include <functional>
#include <mutex>
#include <string>
#include <utility>
#include <vector>

namespace StammVM {

class StammVMPaletteManager : public PaletteManager {
public:
	StammVMPaletteManager(class OSystem_StammVM *sys);
	void setPalette(const byte *colors, uint start, uint num) override;
	void grabPalette(byte *colors, uint start, uint num) const override;

private:
	class OSystem_StammVM *_sys;
};

class StammVMEventManager : public Common::EventManager, public Common::EventObserver {
public:
	StammVMEventManager(class OSystem_StammVM *sys);
	~StammVMEventManager() override;

	void init() override {}
	bool notifyEvent(const Common::Event &ev) override;
	bool pollEvent(Common::Event &event) override;
	void pushEvent(const Common::Event &event) override;
	void purgeMouseEvents() override;
	void purgeKeyboardEvents() override;
	Common::Point getMousePos() const override;
	int getButtonState() const override { return _buttonState; }
	int getModifierState() const override { return _modifierState; }
	int shouldQuit() const override { return (_shouldQuit || _forceQuit) ? 1 : 0; }
	int shouldReturnToLauncher() const override { return _shouldReturnToLauncher ? 1 : 0; }
	void resetQuit() override {
		if (!_forceQuit) {
			_shouldQuit = false;
		}
	}
	void resetReturnToLauncher() override { _shouldReturnToLauncher = false; }

	Common::Keymapper *getKeymapper() override { return _keymapper; }
	Common::Keymap *getGlobalKeymap() override;

	void setMousePos(const Common::Point &p);
	void setButtonState(int state) { _buttonState = state; }
	void setModifierState(int state) { _modifierState = state; }
	void setShouldQuit(bool q) { _shouldQuit = q; }
	void setForceQuit(bool f) {
		_forceQuit = f;
		if (f) {
			_shouldQuit = true;
		}
	}
	void setShouldReturnToLauncher(bool r) { _shouldReturnToLauncher = r; }
	void setQuitInterceptCallback(std::function<bool()> cb) { _quitInterceptCallback = std::move(cb); }
	void clearEvents();

private:
	class OSystem_StammVM *_sys;
	mutable std::recursive_mutex _eventMutex;
	Common::Queue<Common::Event> _eventQueue;
	Common::Point _mousePos;
	int _buttonState;
	int _modifierState;
	bool _shouldQuit;
	bool _forceQuit = false;
	bool _shouldReturnToLauncher;
	bool _lastKeyWasQuitCombo = false;
	bool _passedConfirmPrompt = false;
	std::function<bool()> _quitInterceptCallback;
	Common::Keymapper *_keymapper;
};

class StammVMTimerManager : public Common::TimerManager {
public:
	StammVMTimerManager();
	~StammVMTimerManager() override;

	bool installTimerProc(TimerProc proc, int32 interval, void *refCon, const Common::String &id) override;
	void removeTimerProc(TimerProc proc) override;
	void checkTimers();
	void clearTimers();

private:
	struct TimerEntry {
		TimerProc proc;
		void *refCon;
		int32 intervalUs;
		std::chrono::steady_clock::time_point nextFire;
		Common::String id;
	};

	std::mutex _timerMutex;
	std::vector<TimerEntry> _timers;
};

class OSystem_StammVM : public OSystem {
public:
	using LauncherCallback = std::function<bool(OSystem_StammVM *, std::string &)>;
	using EngineTickCallback = std::function<void(bool inPollEvent)>;

	OSystem_StammVM();
	~OSystem_StammVM() override;

	void init() override;
	void initBackend() override;
	void shutdown();
	static void warmAudioSubsystem();
	void engineInit() override;
	void engineDone() override {}

	bool hasFeature(Feature f) override;
	void setFeatureState(Feature f, bool enable) override;
	bool getFeatureState(Feature f) override;

	Graphics::PixelFormat getScreenFormat() const override;
	Common::List<Graphics::PixelFormat> getSupportedFormats() const override;

	void initSize(uint width, uint height, const Graphics::PixelFormat *format = nullptr) override;
	int getScreenChangeID() const override { return _screenChangeId; }
	int16 getWidth() override { return static_cast<int16>(_width); }
	int16 getHeight() override { return static_cast<int16>(_height); }
	Graphics::Surface *lockScreen() override;
	void unlockScreen() override;
	void fillScreen(uint32 col) override;
	void fillScreen(const Common::Rect &r, uint32 col) override;
	void updateScreen() override;
	void copyRectToScreen(const void *buf, int pitch, int x, int y, int w, int h) override;

	void setShakePos(int shakeXOffset, int shakeYOffset) override {
		_shakeXOffset = shakeXOffset;
		_shakeYOffset = shakeYOffset;
	}
	void showOverlay(bool inGUI) override;
	void hideOverlay() override;
	bool isOverlayVisible() const override;
	Graphics::PixelFormat getOverlayFormat() const override { return Graphics::PixelFormat::createFormatRGBA32(); }
	void clearOverlay() override;
	void grabOverlay(Graphics::Surface &surface) override;
	void copyRectToOverlay(const void *buf, int pitch, int x, int y, int w, int h) override;
	int16 getOverlayHeight() const override { return static_cast<int16>(_height); }
	int16 getOverlayWidth() const override { return static_cast<int16>(_width); }

	bool showMouse(bool visible) override;
	void setMouseCursor(const void *buf, uint w, uint h, int hotspotX, int hotspotY, uint32 keycolor, const Graphics::PixelFormat *format = nullptr, const byte *mask = nullptr, frac_t scaleX = 0, frac_t scaleY = 0) override;
	void setCursorPalette(const byte *colors, uint start, uint num) override;
	void warpMouse(int x, int y) override;

	Common::MutexInternal *createMutex() override;
	void quit() override;
	void fatalError() override;
	void addSysArchivesToSearchSet(Common::SearchSet &s, int priority = 0) override;
	void displayMessageOnOSD(const Common::U32String &msg) override {}
	void displayActivityIconOnOSD(const Graphics::Surface *icon) override {}

	Common::SeekableReadStream *createConfigReadStream() override;
	Common::WriteStream *createConfigWriteStream() override;

	PaletteManager *getPaletteManager() override { return _paletteManager; }
	Common::TimerManager *getTimerManager() override { return _timerManager; }
	Audio::Mixer *getMixer() override { return _mixer; }
	FilesystemFactory *getFilesystemFactory() override { return _fsFactory; }

	uint32 getMillis(bool skipRecord = false) override;
	void delayMillis(uint msecs) override;
	void getTimeAndDate(TimeDate &t, bool skipRecord = false) const override;
	void logMessage(LogMessageType::Type type, const char *message) override;

	void setPalette(const byte *colors, uint start, uint num);
	void getPalette(byte *colors, uint start, uint num) const;

	// Texture / ImGui / FFI frame synchronization
	bool lockFrameTexture(std::vector<uint32_t> &outRgba, int &outWidth, int &outHeight);
	bool pollFrame(uint32_t *outPixels, int maxPixels, int *outWidth, int *outHeight, uint32_t *inoutFrameSerial);
	uint32_t getFrameSerial() const { return _frameSerial.load(); }
	bool saveScreenshotBmp(const std::string &filePath);
	void notifyMouseMoved();
	void applyBackendSettings();
	void pumpAudio();
	void setAudioPaused(bool paused);
#if defined(__ANDROID__)
	bool isAudioPaused() const { return _aaudioPaused.load(); }
#endif

	typedef void (*AudioMixCallback)(byte *buf, uint len, void *userData);
	void setExternalMixCallback(AudioMixCallback cb, void *userData) {
		_externalMixCallback = cb;
		_externalMixUserData = userData;
	}
	AudioMixCallback getExternalMixCallback() const { return _externalMixCallback; }
	void *getExternalMixUserData() const { return _externalMixUserData; }

	typedef void (*FrameCallback)(const uint32_t *pixels, StammVM_FrameDimensions dim, void *userData);
	void setFrameCallback(FrameCallback cb, void *userData) {
		_frameCallback = cb;
		_frameUserData = userData;
	}

	typedef void (*LogCallback)(int level, const char *message, void *userData);
	void setLogCallback(LogCallback cb, void *userData) {
		_logCallback = cb;
		_logUserData = userData;
	}

	void setLauncherCallback(LauncherCallback cb) { _launcherCallback = std::move(cb); }
	void setEngineTickCallback(EngineTickCallback cb) { _engineTickCallback = std::move(cb); }
	void setQuitInterceptCallback(std::function<bool()> cb) {
		_quitInterceptCallback = cb;
		if (_eventManager) {
			static_cast<StammVMEventManager *>(_eventManager)->setQuitInterceptCallback(std::move(cb));
		}
	}
	void notifyPollEvent() {
		if (_engineTickCallback) {
			_engineTickCallback(true);
		}
	}

	// In-game modal dialog bridging (for F5 MainMenuDialog & SaveLoadChooser)
	int requestModalDialog(StammVM_ModalRequestType type, std::string &outSaveDesc);
	StammVM_ModalRequestType pollModalRequest() const { return _pendingModalRequest.load(); }
	void resolveModalRequest(int selectedSlot, const std::string &saveDesc);

	void setGamePath(const std::string &path) { _gamePath = path; }
	const std::string &getGamePath() const { return _gamePath; }

	void setConfigPath(const std::string &path) { _configPath = path; }
	const std::string &getConfigPath() const { return _configPath; }

	void setSavePath(const std::string &path);
	const std::string &getSavePath() const { return _savePath; }

	// Window & GPU management
	bool ensureWindowAndGPU();
	void destroyWindowAndGPU();
	SDL_Window *getWindow() const { return _window; }
	SDL_GPUDevice *getGPUDevice() const { return _gpuDevice; }

	void setHeadless(bool headless) { _headless = headless; }
	bool isHeadless() const { return _headless; }
	void fastForwardMillis(uint32_t ms) { _quitFastForwardMillis.fetch_add(ms); }

	void pumpEvents();
	void renderToWindow();
	void processWindowEvent(const SDL_Event &event);

	// Run launcher UI loop and return true if a game was chosen
	bool runLauncher(std::string &outSelectedGameId);

private:
	void convertScreenToRgba();
	void compositeCursorToRgba();
	void refreshCursorFrameLocked();
	void computeDisplayViewport(int winW, int winH, int &dstX, int &dstY, int &dstW, int &dstH) const;

	uint _width;
	uint _height;
	Graphics::PixelFormat _screenFormat;
	Graphics::Surface _screenSurface;
	bool _overlayVisible = false;
	Graphics::Surface _overlaySurface;
	int _screenChangeId;
	int _shakeXOffset = 0;
	int _shakeYOffset = 0;
	std::recursive_mutex _screenMutex;

	uint8 _paletteRgb[256 * 3];
	std::vector<uint32_t> _cleanRgbaBuffer;
	std::vector<uint32_t> _rgbaBuffer;
	std::atomic<bool> _frameDirty;
	std::atomic<uint32_t> _frameSerial{0};
	bool _hasRenderedFrame = false;
	std::atomic<uint32_t> _quitFastForwardMillis{0};

	// Software cursor state
	bool _cursorVisible = false;
	uint _cursorW = 0;
	uint _cursorH = 0;
	int _cursorHotX = 0;
	int _cursorHotY = 0;
	uint32 _cursorKeycolor = 0;
	Graphics::PixelFormat _cursorFormat;
	std::vector<byte> _cursorBuffer;
	std::vector<byte> _cursorMask;
	uint8 _cursorPaletteRgb[256 * 3];
	bool _cursorPaletteEnabled = false;

	// Feature states
	bool _fullscreenMode = false;
	bool _aspectRatioCorrection = true;
	bool _filteringMode = false;

	bool _headless;
	SDL_GPUTexture *_gpuScreenTexture;
	SDL_GPUTransferBuffer *_gpuTransferBuffer;
	uint _gpuTexWidth;
	uint _gpuTexHeight;

	SDL_AudioStream *_audioStream;
#if defined(__ANDROID__)
	void *_aaudioStream = nullptr;
	std::atomic<bool> _aaudioPaused{false};
#endif
	SDL_Window *_window;
	SDL_GPUDevice *_gpuDevice;
	bool _windowClaimed;
	std::string _gamePath;
	std::string _configPath;
	std::string _savePath;
	AudioMixCallback _externalMixCallback;
	void *_externalMixUserData;
	FrameCallback _frameCallback;
	void *_frameUserData;
	LogCallback _logCallback;
	void *_logUserData;
	LauncherCallback _launcherCallback;
	EngineTickCallback _engineTickCallback;
	std::function<bool()> _quitInterceptCallback;

	// Modal request state
	mutable std::mutex _modalMutex;
	std::atomic<StammVM_ModalRequestType> _pendingModalRequest{STAMMVM_MODAL_NONE};
	std::atomic<bool> _modalResolved{false};
	int _modalSelectedSlot = -1;
	std::string _modalSaveDesc;

	StammVMPaletteManager *_paletteManager;
	Audio::MixerImpl *_mixer;
};

} // namespace StammVM

#endif // BACKENDS_STAMMVM_SYSTEM_H
