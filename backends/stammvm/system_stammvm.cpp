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

#include "backends/stammvm/system_stammvm.h"

#if defined(__EMSCRIPTEN__)
#include <emscripten.h>
#endif
#if defined(__ANDROID__)
#include <aaudio/AAudio.h>
#endif

#include "audio/mixer.h"
#include "audio/mixer_intern.h"
#include "backends/audiocd/default/default-audiocd.h"
#include "backends/fs/stdfs/stdfs-factory.h"
#include "backends/saves/default/default-saves.h"
#include "backends/stammvm/session_data_paths.h"
#include "backends/stammvm/session_runner.h"
#include "common/archive.h"
#include "common/config-manager.h"
#include "common/events.h"
#include "common/file.h"
#include "common/fs.h"
#include "common/mutex.h"
#include "common/path.h"
#include "common/stream.h"
#include "graphics/pixelformat.h"

#include <SDL3/SDL.h>
#include <algorithm>
#include <chrono>
#include <cstdint>
#include <cstdio>
#include <cstring>
#include <ctime>
#include <filesystem>
#include <mutex>
#include <string>
#include <system_error>
#include <thread>
#include <vector>

namespace StammVM {

namespace {

class StammVMMutex : public Common::MutexInternal {
public:
	bool lock() override {
		_mutex.lock();
		++_lockDepth;
		return true;
	}
	bool unlock() override {
		if (_lockDepth <= 0) {
			return false;
		}
		--_lockDepth;
		_mutex.unlock();
		return true;
	}

private:
	std::recursive_mutex _mutex;
	int _lockDepth = 0;
};

void SDLCALL stammvmAudioCallback(void *userdata, SDL_AudioStream *stream, int additional_amount, int /*total_amount*/) {
	if (additional_amount <= 0)
		return;

	OSystem_StammVM *sys = static_cast<OSystem_StammVM *>(userdata);
	if (!sys)
		return;

	int bytes = (additional_amount / 4) * 4;
	if (bytes <= 0)
		return;

	const int kStackSize = 4096;
	if (bytes <= kStackSize) {
		byte buf[kStackSize];
		std::memset(buf, 0, bytes);
		if (sys->getExternalMixCallback()) {
			sys->getExternalMixCallback()(buf, static_cast<uint>(bytes), sys->getExternalMixUserData());
		} else {
			Audio::MixerImpl *mixer = static_cast<Audio::MixerImpl *>(sys->getMixer());
			if (mixer && mixer->isReady()) {
				mixer->mixCallback(buf, static_cast<uint>(bytes));
			}
		}
		SDL_PutAudioStreamData(stream, buf, bytes);
	} else {
		std::vector<byte> buf(bytes, 0);
		if (sys->getExternalMixCallback()) {
			sys->getExternalMixCallback()(buf.data(), static_cast<uint>(bytes), sys->getExternalMixUserData());
		} else {
			Audio::MixerImpl *mixer = static_cast<Audio::MixerImpl *>(sys->getMixer());
			if (mixer && mixer->isReady()) {
				mixer->mixCallback(buf.data(), static_cast<uint>(bytes));
			}
		}
		SDL_PutAudioStreamData(stream, buf.data(), bytes);
	}
}

#if defined(__ANDROID__)
aaudio_data_callback_result_t stammvmAAudioCallback(
	AAudioStream * /*stream*/,
	void *userdata,
	void *audioData,
	int32_t numFrames) {
	if (!audioData || numFrames <= 0)
		return AAUDIO_CALLBACK_RESULT_CONTINUE;

	const uint bytes = static_cast<uint>(numFrames) * 4u;
	std::memset(audioData, 0, bytes);

	auto *sys = static_cast<OSystem_StammVM *>(userdata);
	if (!sys || sys->isAudioPaused())
		return AAUDIO_CALLBACK_RESULT_CONTINUE;

	if (sys->getExternalMixCallback()) {
		sys->getExternalMixCallback()(static_cast<byte *>(audioData), bytes, sys->getExternalMixUserData());
	} else {
		auto *mixer = static_cast<Audio::MixerImpl *>(sys->getMixer());
		if (mixer && mixer->isReady()) {
			mixer->mixCallback(static_cast<byte *>(audioData), bytes);
		}
	}
	return AAUDIO_CALLBACK_RESULT_CONTINUE;
}
#endif

} // anonymous namespace

Common::MutexInternal *OSystem_StammVM::createMutex() {
	return new StammVMMutex();
}

OSystem_StammVM::OSystem_StammVM() : _width(640), _height(480), _screenChangeId(1), _frameDirty(false),
									 _headless(false), _gpuScreenTexture(nullptr), _gpuTransferBuffer(nullptr),
									 _gpuTexWidth(0), _gpuTexHeight(0), _audioStream(nullptr),
									 _window(nullptr), _gpuDevice(nullptr), _windowClaimed(false),
									 _externalMixCallback(nullptr), _externalMixUserData(nullptr),
									 _frameCallback(nullptr), _frameUserData(nullptr),
									 _logCallback(nullptr), _logUserData(nullptr) {
	if (!g_system) {
		g_system = this;
	}
	std::memset(_paletteRgb, 0, sizeof(_paletteRgb));
	std::memset(_cursorPaletteRgb, 0, sizeof(_cursorPaletteRgb));
	_screenFormat = Graphics::PixelFormat::createFormatCLUT8();
	_cursorFormat = Graphics::PixelFormat::createFormatCLUT8();

	_fsFactory = new StdFilesystemFactory();
	_timerManager = new StammVMTimerManager();
	_mixer = new Audio::MixerImpl(44100, true);
	_mixer->setReady(true);
	_savefileManager = new DefaultSaveFileManager();
	_audiocdManager = new DefaultAudioCDManager();
	_paletteManager = new StammVMPaletteManager(this);
	_eventManager = new StammVMEventManager(this);

	OSystem::initBackend();

	if (ConfMan.hasKey("savepath", Common::ConfigManager::kApplicationDomain)) {
		_savePath = ConfMan.getPath("savepath", Common::ConfigManager::kApplicationDomain).toString(Common::Path::kNativeSeparator).c_str();
	} else if (ConfMan.hasDefault("savepath")) {
		_savePath = ConfMan.getPath("savepath").toString(Common::Path::kNativeSeparator).c_str();
	}
	if (_savePath.empty()) {
		_savePath = resolveDefaultSavePath();
	}
	_configPath = resolveDefaultConfigFilePath();

	_screenSurface.create(_width, _height, _screenFormat);
	_overlaySurface.create(_width, _height, Graphics::PixelFormat::createFormatRGBA32());
	_cleanRgbaBuffer.resize(_width * _height, 0xFF000000);
	_rgbaBuffer.resize(_width * _height, 0xFF000000);

	ConfMan.registerDefault("savepath", Common::Path(_savePath.c_str(), Common::Path::kNativeSeparator));
}

void OSystem_StammVM::shutdown() {
#if defined(__ANDROID__)
	if (_aaudioStream) {
		auto *stream = static_cast<AAudioStream *>(_aaudioStream);
		AAudioStream_requestStop(stream);
		AAudioStream_close(stream);
		_aaudioStream = nullptr;
	}
#endif
	if (_audioStream) {
		SDL_SetAudioStreamGetCallback(_audioStream, nullptr, nullptr);
		SDL_PauseAudioStreamDevice(_audioStream);
		SDL_DestroyAudioStream(_audioStream);
		_audioStream = nullptr;
	}
	destroyWindowAndGPU();
}

OSystem_StammVM::~OSystem_StammVM() {
	shutdown();
	delete _mixer;
	_mixer = nullptr;
	delete _paletteManager;
	_paletteManager = nullptr;
	_screenSurface.free();
	_overlaySurface.free();
}

void OSystem_StammVM::init() {
	g_system = this;
	initBackend();
}

void OSystem_StammVM::engineInit() {
	applyBackendSettings();
}

void OSystem_StammVM::setSavePath(const std::string &path) {
	if (path.empty())
		return;
	_savePath = path;
	std::error_code ec;
	std::filesystem::create_directories(path, ec);
	ConfMan.registerDefault("savepath", Common::Path(path.c_str(), Common::Path::kNativeSeparator));
}

Common::SeekableReadStream *OSystem_StammVM::createConfigReadStream() {
	if (_configPath.empty()) {
		_configPath = resolveDefaultConfigFilePath();
	}
	const char *target = _configPath.c_str();
	Common::FSNode node(Common::Path(target, Common::Path::kNativeSeparator));
	if (!node.exists() || node.isDirectory())
		return nullptr;
	return node.createReadStream();
}

Common::WriteStream *OSystem_StammVM::createConfigWriteStream() {
	if (_configPath.empty()) {
		_configPath = resolveDefaultConfigFilePath();
	}
	std::error_code ec;
	std::filesystem::path p(_configPath);
	if (p.has_parent_path()) {
		std::filesystem::create_directories(p.parent_path(), ec);
	}
	const char *target = _configPath.c_str();
	Common::DumpFile *dump = new Common::DumpFile();
	if (dump->open(Common::Path(target, Common::Path::kNativeSeparator))) {
		return dump;
	}
	delete dump;
	return nullptr;
}

void OSystem_StammVM::applyBackendSettings() {
	if (_mixer) {
		bool muteAll = ConfMan.hasKey("mute") && ConfMan.getBool("mute");
		bool speechMute = ConfMan.hasKey("speech_mute") && ConfMan.getBool("speech_mute");
		int musicVol = ConfMan.hasKey("music_volume") ? std::clamp(ConfMan.getInt("music_volume"), 0, 256) : static_cast<int>(Audio::Mixer::kMaxMixerVolume);
		int sfxVol = ConfMan.hasKey("sfx_volume") ? std::clamp(ConfMan.getInt("sfx_volume"), 0, 256) : static_cast<int>(Audio::Mixer::kMaxMixerVolume);
		int speechVol = ConfMan.hasKey("speech_volume") ? std::clamp(ConfMan.getInt("speech_volume"), 0, 256) : static_cast<int>(Audio::Mixer::kMaxMixerVolume);

		_mixer->muteSoundType(Audio::Mixer::kPlainSoundType, muteAll);
		_mixer->muteSoundType(Audio::Mixer::kMusicSoundType, muteAll);
		_mixer->muteSoundType(Audio::Mixer::kSFXSoundType, muteAll);
		_mixer->muteSoundType(Audio::Mixer::kSpeechSoundType, muteAll || speechMute);

		_mixer->setVolumeForSoundType(Audio::Mixer::kPlainSoundType, muteAll ? 0 : musicVol);
		_mixer->setVolumeForSoundType(Audio::Mixer::kMusicSoundType, muteAll ? 0 : musicVol);
		_mixer->setVolumeForSoundType(Audio::Mixer::kSFXSoundType, muteAll ? 0 : sfxVol);
		_mixer->setVolumeForSoundType(Audio::Mixer::kSpeechSoundType, (muteAll || speechMute) ? 0 : speechVol);
		_mixer->setReady(true);
	}

	if (ConfMan.hasKey("fullscreen")) {
		_fullscreenMode = ConfMan.getBool("fullscreen");
	}
	if (ConfMan.hasKey("aspect_ratio")) {
		_aspectRatioCorrection = ConfMan.getBool("aspect_ratio");
	}
	if (ConfMan.hasKey("filtering")) {
		_filteringMode = ConfMan.getBool("filtering");
	}
	if (ConfMan.hasKey("savepath")) {
		Common::Path sp = ConfMan.getPath("savepath");
		std::string spStr = sp.toString(Common::Path::kNativeSeparator).c_str();
		if (!spStr.empty() && spStr != _savePath) {
			setSavePath(spStr);
		}
	}
}

void OSystem_StammVM::warmAudioSubsystem() {
#if defined(__ANDROID__)
	return;
#else
	if (!SDL_WasInit(SDL_INIT_AUDIO)) {
		SDL_InitSubSystem(SDL_INIT_AUDIO);
	}
	static SDL_AudioDeviceID s_warmAudioDev = 0;
	if (s_warmAudioDev == 0) {
		SDL_AudioSpec spec{};
		spec.format = SDL_AUDIO_S16LE;
		spec.channels = 2;
		spec.freq = 44100;
		s_warmAudioDev = SDL_OpenAudioDevice(SDL_AUDIO_DEVICE_DEFAULT_PLAYBACK, &spec);
		if (s_warmAudioDev != 0) {
			SDL_PauseAudioDevice(s_warmAudioDev);
		}
	}
#endif
}

void OSystem_StammVM::initBackend() {
	applyBackendSettings();
	warmAudioSubsystem();

#if defined(__ANDROID__)
	if (!_aaudioStream) {
		AAudioStreamBuilder *builder = nullptr;
		if (AAudio_createStreamBuilder(&builder) == AAUDIO_OK && builder) {
			AAudioStreamBuilder_setDirection(builder, AAUDIO_DIRECTION_OUTPUT);
			AAudioStreamBuilder_setSharingMode(builder, AAUDIO_SHARING_MODE_SHARED);
			AAudioStreamBuilder_setSampleRate(builder, 44100);
			AAudioStreamBuilder_setChannelCount(builder, 2);
			AAudioStreamBuilder_setFormat(builder, AAUDIO_FORMAT_PCM_I16);
			AAudioStreamBuilder_setPerformanceMode(builder, AAUDIO_PERFORMANCE_MODE_LOW_LATENCY);
			AAudioStreamBuilder_setDataCallback(builder, stammvmAAudioCallback, this);
			AAudioStream *stream = nullptr;
			if (AAudioStreamBuilder_openStream(builder, &stream) == AAUDIO_OK && stream) {
				_aaudioPaused.store(false);
				AAudioStream_requestStart(stream);
				_aaudioStream = stream;
			}
			AAudioStreamBuilder_delete(builder);
		}
	}
#else
	if (!_audioStream) {
		SDL_AudioSpec spec{};
		spec.format = SDL_AUDIO_S16LE;
		spec.channels = 2;
		spec.freq = 44100;

		_audioStream = SDL_OpenAudioDeviceStream(SDL_AUDIO_DEVICE_DEFAULT_PLAYBACK, &spec, stammvmAudioCallback, this);
		if (_audioStream) {
			SDL_ResumeAudioStreamDevice(_audioStream);
			SDL_AudioDeviceID dev = SDL_GetAudioStreamDevice(_audioStream);
			if (dev != 0) {
				SDL_ResumeAudioDevice(dev);
			}
		}
	}
#endif

	if (!_headless && !_frameCallback && !_window) {
		ensureWindowAndGPU();
	}

	{
		std::lock_guard<std::recursive_mutex> lock(_screenMutex);
		if (!_screenSurface.getPixels()) {
			_screenSurface.create(_width, _height, _screenFormat);
			_cleanRgbaBuffer.resize(_width * _height, 0xFF000000);
			_rgbaBuffer.resize(_width * _height, 0xFF000000);
		}
		if (!_overlaySurface.getPixels()) {
			_overlaySurface.create(_width, _height, Graphics::PixelFormat::createFormatRGBA32());
		}
	}

	OSystem::initBackend();
}

void OSystem_StammVM::setAudioPaused(bool paused) {
#if defined(__ANDROID__)
	_aaudioPaused.store(paused);
#endif
	if (!_audioStream)
		return;
	if (paused) {
		SDL_PauseAudioStreamDevice(_audioStream);
	} else {
		SDL_ResumeAudioStreamDevice(_audioStream);
	}
}

bool OSystem_StammVM::hasFeature(Feature f) {
	switch (f) {
	case kFeatureCursorMask:
	case kFeatureCursorMaskInvert:
	case kFeatureCursorAlpha:
	case kFeatureCursorPalette:
	case kFeatureOverlaySupportsAlpha:
	case kFeatureFullscreenMode:
	case kFeatureAspectRatioCorrection:
	case kFeatureFilteringMode:
	case kFeatureTouchpadMode:
	case kFeatureIconifyWindow:
		return true;
	default:
		return false;
	}
}

void OSystem_StammVM::setFeatureState(Feature f, bool enable) {
	switch (f) {
	case kFeatureCursorPalette: {
		std::lock_guard<std::recursive_mutex> lock(_screenMutex);
		_cursorPaletteEnabled = enable;
		refreshCursorFrameLocked();
		break;
	}
	case kFeatureFullscreenMode:
		_fullscreenMode = enable;
		if (_window && !_headless) {
			SDL_SetWindowFullscreen(_window, enable);
		}
		break;
	case kFeatureAspectRatioCorrection:
		_aspectRatioCorrection = enable;
		break;
	case kFeatureFilteringMode:
		_filteringMode = enable;
		break;
	default:
		break;
	}
}

bool OSystem_StammVM::getFeatureState(Feature f) {
	switch (f) {
	case kFeatureCursorPalette:
		return _cursorPaletteEnabled;
	case kFeatureFullscreenMode:
		return _fullscreenMode;
	case kFeatureAspectRatioCorrection:
		return _aspectRatioCorrection;
	case kFeatureFilteringMode:
		return _filteringMode;
	default:
		return false;
	}
}

void OSystem_StammVM::quit() {
	if (_quitInterceptCallback && _quitInterceptCallback()) {
		return;
	}
	if (_eventManager) {
		Common::Event ev;
		ev.type = Common::EVENT_QUIT;
		_eventManager->pushEvent(ev);
		static_cast<StammVMEventManager *>(_eventManager)->setShouldQuit(true);
	}
}

void OSystem_StammVM::fatalError() {
	if (_headless) {
		throw EngineFatalException("Engine invoked OSystem::fatalError()");
	}
	quit();
	OSystem::fatalError();
}

void OSystem_StammVM::addSysArchivesToSearchSet(Common::SearchSet &s, int priority) {
	registerBundledEngineExtraPaths(s, priority, _configPath);
}

int OSystem_StammVM::requestModalDialog(StammVM_ModalRequestType type, std::string &outSaveDesc) {
	if (!_headless) {
		return -1;
	}

	{
		std::lock_guard<std::mutex> lock(_modalMutex);
		_modalSelectedSlot = -1;
		_modalSaveDesc.clear();
		_modalResolved.store(false);
		_pendingModalRequest.store(type);
	}

	if (_mixer && _mixer->isReady()) {
		_mixer->pauseAll(true);
	}

	while (!_modalResolved.load()) {
		if (_eventManager && _eventManager->shouldQuit()) {
			break;
		}
		if (_engineTickCallback) {
			_engineTickCallback(false);
		}
#if defined(__EMSCRIPTEN__) && !defined(__EMSCRIPTEN_PTHREADS__)
		emscripten_sleep(15);
#else
		std::this_thread::sleep_for(std::chrono::milliseconds(15));
#endif
	}

	if (_mixer && _mixer->isReady()) {
		_mixer->pauseAll(false);
	}

	std::lock_guard<std::mutex> lock(_modalMutex);
	_pendingModalRequest.store(STAMMVM_MODAL_NONE);
	outSaveDesc = _modalSaveDesc;
	return _modalSelectedSlot;
}

void OSystem_StammVM::resolveModalRequest(int selectedSlot, const std::string &saveDesc) {
	std::lock_guard<std::mutex> lock(_modalMutex);
	_modalSelectedSlot = selectedSlot;
	_modalSaveDesc = saveDesc;
	_pendingModalRequest.store(STAMMVM_MODAL_NONE);
	_modalResolved.store(true);
}

void OSystem_StammVM::pumpAudio() {
	// Audio is fed on-demand by stammvmAudioCallback
}

uint32 OSystem_StammVM::getMillis(bool /*skipRecord*/) {
	if (_eventManager && _eventManager->shouldQuit()) {
		_quitFastForwardMillis.fetch_add(50);
		if (_engineTickCallback) {
			_engineTickCallback(false);
		}
	}
	return static_cast<uint32>(SDL_GetTicks()) + _quitFastForwardMillis.load();
}

void OSystem_StammVM::delayMillis(uint msecs) {
	if (_engineTickCallback) {
		_engineTickCallback(false);
	}
	if (_eventManager && _eventManager->shouldQuit()) {
		_quitFastForwardMillis.fetch_add(std::max<uint32_t>(msecs, 50u));
		return;
	}
	uint start = getMillis();
#if defined(__EMSCRIPTEN__) && !defined(__EMSCRIPTEN_PTHREADS__)
	pumpEvents();
	if (_timerManager) {
		static_cast<StammVMTimerManager *>(_timerManager)->checkTimers();
	}
	emscripten_sleep(msecs > 0 ? msecs : 1);
	(void)start;
#else
	while (getMillis() - start < msecs) {
		if (_eventManager && _eventManager->shouldQuit()) {
			_quitFastForwardMillis.fetch_add(std::max<uint32_t>(msecs, 50u));
			break;
		}
		if (_engineTickCallback) {
			_engineTickCallback(false);
		}
		pumpEvents();
		if (_timerManager) {
			static_cast<StammVMTimerManager *>(_timerManager)->checkTimers();
		}
		std::this_thread::sleep_for(std::chrono::milliseconds(1));
	}
#endif
}

void OSystem_StammVM::getTimeAndDate(TimeDate &t, bool /*skipRecord*/) const {
	time_t now = std::time(nullptr);
	struct tm *lt = std::localtime(&now);
	if (lt) {
		t.tm_sec = lt->tm_sec;
		t.tm_min = lt->tm_min;
		t.tm_hour = lt->tm_hour;
		t.tm_mday = lt->tm_mday;
		t.tm_mon = lt->tm_mon;
		t.tm_year = lt->tm_year;
		t.tm_wday = lt->tm_wday;
	}
}

void OSystem_StammVM::logMessage(LogMessageType::Type type, const char *message) {
	if (_logCallback && message) {
		_logCallback(static_cast<int>(type), message, _logUserData);
	}
	if (type == LogMessageType::kError) {
		std::fputs(message, stderr);
		std::fputc('\n', stderr);
		std::fflush(stderr);
	} else {
		std::fputs(message, stdout);
		std::fputc('\n', stdout);
		std::fflush(stdout);
	}
}

} // namespace StammVM
