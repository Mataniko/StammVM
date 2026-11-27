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

#include "backends/stammvm/stammvm_sdl_keymap.h"
#include "common/events.h"
#include "common/keyboard.h"
#include "common/rect.h"
#include "common/textconsole.h"

#include <SDL3/SDL.h>
#include <algorithm>
#include <cstdint>
#include <cstring>
#include <mutex>
#include <string>

namespace StammVM {

bool OSystem_StammVM::ensureWindowAndGPU() {
	if (_window && _gpuDevice) {
		return true;
	}

	if (!SDL_Init(SDL_INIT_VIDEO | SDL_INIT_AUDIO | SDL_INIT_GAMEPAD)) {
		warning("OSystem_StammVM::ensureWindowAndGPU: SDL_Init failed: %s", SDL_GetError());
		return false;
	}

	float main_scale = SDL_GetDisplayContentScale(SDL_GetPrimaryDisplay());
	if (main_scale <= 0.0f) {
		main_scale = 1.0f;
	}

	SDL_WindowFlags window_flags = SDL_WINDOW_RESIZABLE | SDL_WINDOW_HIGH_PIXEL_DENSITY;
	_window = SDL_CreateWindow("StammVM - Modern ScummVM Fork",
							   static_cast<int>(1280 * main_scale),
							   static_cast<int>(800 * main_scale),
							   window_flags);
	if (!_window) {
		warning("OSystem_StammVM::ensureWindowAndGPU: SDL_CreateWindow failed: %s", SDL_GetError());
		return false;
	}
	SDL_SetWindowPosition(_window, SDL_WINDOWPOS_CENTERED, SDL_WINDOWPOS_CENTERED);

	_gpuDevice = SDL_CreateGPUDevice(
		SDL_GPU_SHADERFORMAT_SPIRV | SDL_GPU_SHADERFORMAT_DXIL |
			SDL_GPU_SHADERFORMAT_MSL | SDL_GPU_SHADERFORMAT_METALLIB,
		false, nullptr);
	if (!_gpuDevice) {
		warning("OSystem_StammVM::ensureWindowAndGPU: SDL_CreateGPUDevice failed: %s", SDL_GetError());
		SDL_DestroyWindow(_window);
		_window = nullptr;
		return false;
	}

	if (SDL_ClaimWindowForGPUDevice(_gpuDevice, _window)) {
		_windowClaimed = true;
		SDL_SetGPUSwapchainParameters(_gpuDevice, _window,
									  SDL_GPU_SWAPCHAINCOMPOSITION_SDR,
									  SDL_GPU_PRESENTMODE_VSYNC);
		SDL_ShowWindow(_window);
		SDL_RaiseWindow(_window);
		SDL_HideCursor();
	} else {
		_windowClaimed = false;
	}

	return true;
}

void OSystem_StammVM::destroyWindowAndGPU() {
	if (_gpuTransferBuffer && _gpuDevice) {
		SDL_ReleaseGPUTransferBuffer(_gpuDevice, _gpuTransferBuffer);
		_gpuTransferBuffer = nullptr;
	}
	if (_gpuScreenTexture && _gpuDevice) {
		SDL_ReleaseGPUTexture(_gpuDevice, _gpuScreenTexture);
		_gpuScreenTexture = nullptr;
	}
	_gpuTexWidth = 0;
	_gpuTexHeight = 0;

	if (_windowClaimed && _gpuDevice && _window) {
		SDL_ReleaseWindowFromGPUDevice(_gpuDevice, _window);
		_windowClaimed = false;
	}
	if (_gpuDevice) {
		SDL_DestroyGPUDevice(_gpuDevice);
		_gpuDevice = nullptr;
	}
	if (_window) {
		SDL_DestroyWindow(_window);
		_window = nullptr;
	}
}

bool OSystem_StammVM::runLauncher(std::string &outSelectedGameId) {
	if (_launcherCallback) {
		return _launcherCallback(this, outSelectedGameId);
	}
	return false;
}

void OSystem_StammVM::pumpEvents() {
	if (_headless || !_window)
		return;

	SDL_Event event;
	while (SDL_PollEvent(&event)) {
		processWindowEvent(event);
	}
}

void OSystem_StammVM::computeDisplayViewport(int winW, int winH, int &dstX, int &dstY, int &dstW, int &dstH) const {
	if (winW <= 0) winW = 1280;
	if (winH <= 0) winH = 800;

	const uint gameW = _width > 0 ? _width : 320;
	const uint gameH = _height > 0 ? _height : 200;
	const float aspectW = static_cast<float>(gameW);
	// When aspect ratio correction is enabled, 320x200 / 640x400 games use 4:3 display aspect (equivalent to 320x240 / 640x480)
	const float aspectH = _aspectRatioCorrection ? (aspectW * 3.0f / 4.0f) : static_cast<float>(gameH);

	const float scale = std::min(static_cast<float>(winW) / aspectW, static_cast<float>(winH) / aspectH);
	dstW = std::max(1, static_cast<int>(aspectW * scale));
	dstH = std::max(1, static_cast<int>(aspectH * scale));
	dstX = (winW - dstW) / 2;
	dstY = (winH - dstH) / 2;
}

void OSystem_StammVM::processWindowEvent(const SDL_Event &event) {
	if (event.type == SDL_EVENT_QUIT) {
		Common::Event scummEv;
		scummEv.type = Common::EVENT_QUIT;
		_eventManager->pushEvent(scummEv);
		static_cast<StammVMEventManager *>(_eventManager)->setShouldQuit(true);
		return;
	}

	if (event.type == SDL_EVENT_WINDOW_CLOSE_REQUESTED &&
		event.window.windowID == SDL_GetWindowID(_window)) {
		Common::Event scummEv;
		scummEv.type = Common::EVENT_QUIT;
		_eventManager->pushEvent(scummEv);
		static_cast<StammVMEventManager *>(_eventManager)->setShouldQuit(true);
		return;
	}

	if (event.type == SDL_EVENT_MOUSE_MOTION) {
		int winW = 0, winH = 0;
		SDL_GetWindowSizeInPixels(_window, &winW, &winH);
		uint gameW = _width > 0 ? _width : 320;
		uint gameH = _height > 0 ? _height : 200;
		int dstX = 0, dstY = 0, dstW = 1, dstH = 1;
		computeDisplayViewport(winW, winH, dstX, dstY, dstW, dstH);

		int gameX = static_cast<int>((event.motion.x - dstX) * gameW / dstW);
		int gameY = static_cast<int>((event.motion.y - dstY) * gameH / dstH);
		gameX = std::clamp(gameX, 0, static_cast<int>(gameW) - 1);
		gameY = std::clamp(gameY, 0, static_cast<int>(gameH) - 1);

		Common::Event scummEv;
		scummEv.type = Common::EVENT_MOUSEMOVE;
		scummEv.mouse = Common::Point(static_cast<int16>(gameX), static_cast<int16>(gameY));
		static_cast<StammVMEventManager *>(_eventManager)->setMousePos(scummEv.mouse);
		_eventManager->pushEvent(scummEv);
		return;
	}

	if (event.type == SDL_EVENT_MOUSE_BUTTON_DOWN || event.type == SDL_EVENT_MOUSE_BUTTON_UP) {
		int winW = 0, winH = 0;
		SDL_GetWindowSizeInPixels(_window, &winW, &winH);
		uint gameW = _width > 0 ? _width : 320;
		uint gameH = _height > 0 ? _height : 200;
		int dstX = 0, dstY = 0, dstW = 1, dstH = 1;
		computeDisplayViewport(winW, winH, dstX, dstY, dstW, dstH);

		int gameX = static_cast<int>((event.button.x - dstX) * gameW / dstW);
		int gameY = static_cast<int>((event.button.y - dstY) * gameH / dstH);
		gameX = std::clamp(gameX, 0, static_cast<int>(gameW) - 1);
		gameY = std::clamp(gameY, 0, static_cast<int>(gameH) - 1);

		Common::Event scummEv;
		scummEv.mouse = Common::Point(static_cast<int16>(gameX), static_cast<int16>(gameY));
		auto *stammEvMgr = static_cast<StammVMEventManager *>(_eventManager);

		int btnMask = 0;
		if (event.button.button == SDL_BUTTON_LEFT) {
			scummEv.type = (event.type == SDL_EVENT_MOUSE_BUTTON_DOWN) ? Common::EVENT_LBUTTONDOWN : Common::EVENT_LBUTTONUP;
			btnMask = 1;
		} else if (event.button.button == SDL_BUTTON_RIGHT) {
			scummEv.type = (event.type == SDL_EVENT_MOUSE_BUTTON_DOWN) ? Common::EVENT_RBUTTONDOWN : Common::EVENT_RBUTTONUP;
			btnMask = 2;
		} else if (event.button.button == SDL_BUTTON_MIDDLE) {
			scummEv.type = (event.type == SDL_EVENT_MOUSE_BUTTON_DOWN) ? Common::EVENT_MBUTTONDOWN : Common::EVENT_MBUTTONUP;
			btnMask = 4;
		}

		if (btnMask != 0) {
			if (event.type == SDL_EVENT_MOUSE_BUTTON_DOWN) {
				stammEvMgr->setButtonState(stammEvMgr->getButtonState() | btnMask);
			} else {
				stammEvMgr->setButtonState(stammEvMgr->getButtonState() & ~btnMask);
			}
			_eventManager->pushEvent(scummEv);
		}
		return;
	}

	if (event.type == SDL_EVENT_FINGER_MOTION || event.type == SDL_EVENT_FINGER_DOWN || event.type == SDL_EVENT_FINGER_UP) {
		int winW = 0, winH = 0;
		SDL_GetWindowSizeInPixels(_window, &winW, &winH);
		if (winW <= 0) winW = 1280;
		if (winH <= 0) winH = 800;

		uint gameW = _width > 0 ? _width : 320;
		uint gameH = _height > 0 ? _height : 200;
		int dstX = 0, dstY = 0, dstW = 1, dstH = 1;
		computeDisplayViewport(winW, winH, dstX, dstY, dstW, dstH);

		const float px = event.tfinger.x * static_cast<float>(winW);
		const float py = event.tfinger.y * static_cast<float>(winH);
		int gameX = static_cast<int>((px - dstX) * gameW / dstW);
		int gameY = static_cast<int>((py - dstY) * gameH / dstH);
		gameX = std::clamp(gameX, 0, static_cast<int>(gameW) - 1);
		gameY = std::clamp(gameY, 0, static_cast<int>(gameH) - 1);

		auto *stammEvMgr = static_cast<StammVMEventManager *>(_eventManager);
		Common::Point pt(static_cast<int16>(gameX), static_cast<int16>(gameY));
		stammEvMgr->setMousePos(pt);

		if (event.type == SDL_EVENT_FINGER_MOTION) {
			Common::Event scummEv;
			scummEv.type = Common::EVENT_MOUSEMOVE;
			scummEv.mouse = pt;
			_eventManager->pushEvent(scummEv);
		} else if (event.type == SDL_EVENT_FINGER_DOWN) {
			Common::Event moveEv;
			moveEv.type = Common::EVENT_MOUSEMOVE;
			moveEv.mouse = pt;
			_eventManager->pushEvent(moveEv);

			stammEvMgr->setButtonState(stammEvMgr->getButtonState() | 1);
			Common::Event downEv;
			downEv.type = Common::EVENT_LBUTTONDOWN;
			downEv.mouse = pt;
			_eventManager->pushEvent(downEv);
		} else if (event.type == SDL_EVENT_FINGER_UP) {
			stammEvMgr->setButtonState(stammEvMgr->getButtonState() & ~1);
			Common::Event upEv;
			upEv.type = Common::EVENT_LBUTTONUP;
			upEv.mouse = pt;
			_eventManager->pushEvent(upEv);
		}
		return;
	}

	if (event.type == SDL_EVENT_MOUSE_WHEEL) {
		Common::Event scummEv;
		scummEv.mouse = static_cast<StammVMEventManager *>(_eventManager)->getMousePos();
		if (event.wheel.y > 0) {
			scummEv.type = Common::EVENT_WHEELUP;
			_eventManager->pushEvent(scummEv);
		} else if (event.wheel.y < 0) {
			scummEv.type = Common::EVENT_WHEELDOWN;
			_eventManager->pushEvent(scummEv);
		}
		return;
	}

	if (event.type == SDL_EVENT_KEY_DOWN || event.type == SDL_EVENT_KEY_UP) {
		Common::Event scummEv;
		scummEv.type = (event.type == SDL_EVENT_KEY_DOWN) ? Common::EVENT_KEYDOWN : Common::EVENT_KEYUP;
		SDL_Keycode key = event.key.key;
		SDL_Keymod mod = event.key.mod;

		scummEv.kbd.keycode = mapSDLKeyToScummVM(key);

		uint16 ascii = 0;
		if (key >= 32 && key <= 126) {
			ascii = static_cast<uint16>(key);
			if ((mod & SDL_KMOD_SHIFT) && (key >= 'a' && key <= 'z')) {
				ascii = static_cast<uint16>(key - 'a' + 'A');
			}
		} else if (key == SDLK_RETURN || key == SDLK_KP_ENTER) {
			ascii = 13;
		} else if (key == SDLK_ESCAPE) {
			ascii = 27;
		} else if (key == SDLK_BACKSPACE) {
			ascii = 8;
		} else if (key == SDLK_TAB) {
			ascii = 9;
		}
		scummEv.kbd.ascii = ascii;

		byte flags = 0;
		if (mod & SDL_KMOD_SHIFT) flags |= Common::KBD_SHIFT;
		if (mod & SDL_KMOD_CTRL)  flags |= Common::KBD_CTRL;
		if (mod & SDL_KMOD_ALT)   flags |= Common::KBD_ALT;
		scummEv.kbd.flags = flags;

		_eventManager->pushEvent(scummEv);
		return;
	}
}

void OSystem_StammVM::renderToWindow() {
	if (_headless || !_gpuDevice || !_window || !_windowClaimed) {
		return;
	}

	if (SDL_GetWindowFlags(_window) & SDL_WINDOW_MINIMIZED) {
		return;
	}

	uint w = 0, h = 0;
	{
		std::lock_guard<std::recursive_mutex> lock(_screenMutex);
		w = _width;
		h = _height;
		if (_rgbaBuffer.empty() || w == 0 || h == 0) {
			return;
		}

		if (!_gpuScreenTexture || _gpuTexWidth != w || _gpuTexHeight != h) {
			if (_gpuTransferBuffer) {
				SDL_ReleaseGPUTransferBuffer(_gpuDevice, _gpuTransferBuffer);
				_gpuTransferBuffer = nullptr;
			}
			if (_gpuScreenTexture) {
				SDL_ReleaseGPUTexture(_gpuDevice, _gpuScreenTexture);
				_gpuScreenTexture = nullptr;
			}

			_gpuTexWidth = w;
			_gpuTexHeight = h;

			SDL_GPUTextureCreateInfo texInfo = {};
			texInfo.type = SDL_GPU_TEXTURETYPE_2D;
			texInfo.format = SDL_GPU_TEXTUREFORMAT_R8G8B8A8_UNORM;
			texInfo.usage = SDL_GPU_TEXTUREUSAGE_SAMPLER;
			texInfo.width = _gpuTexWidth;
			texInfo.height = _gpuTexHeight;
			texInfo.layer_count_or_depth = 1;
			texInfo.num_levels = 1;
			texInfo.sample_count = SDL_GPU_SAMPLECOUNT_1;
			_gpuScreenTexture = SDL_CreateGPUTexture(_gpuDevice, &texInfo);

			SDL_GPUTransferBufferCreateInfo bufInfo = {};
			bufInfo.usage = SDL_GPU_TRANSFERBUFFERUSAGE_UPLOAD;
			bufInfo.size = static_cast<Uint32>(_gpuTexWidth * _gpuTexHeight * sizeof(uint32_t));
			_gpuTransferBuffer = SDL_CreateGPUTransferBuffer(_gpuDevice, &bufInfo);
		}

		if (!_gpuScreenTexture || !_gpuTransferBuffer) {
			return;
		}

		void *map = SDL_MapGPUTransferBuffer(_gpuDevice, _gpuTransferBuffer, false);
		if (!map) {
			return;
		}
		std::memcpy(map, _rgbaBuffer.data(), _gpuTexWidth * _gpuTexHeight * sizeof(uint32_t));
		SDL_UnmapGPUTransferBuffer(_gpuDevice, _gpuTransferBuffer);
	}

	SDL_GPUCommandBuffer *cmdBuf = SDL_AcquireGPUCommandBuffer(_gpuDevice);
	if (!cmdBuf) {
		return;
	}

	SDL_GPUCopyPass *copyPass = SDL_BeginGPUCopyPass(cmdBuf);
	SDL_GPUTextureTransferInfo srcInfo = {};
	srcInfo.transfer_buffer = _gpuTransferBuffer;
	srcInfo.offset = 0;
	srcInfo.pixels_per_row = _gpuTexWidth;
	srcInfo.rows_per_layer = _gpuTexHeight;

	SDL_GPUTextureRegion dstRegion = {};
	dstRegion.texture = _gpuScreenTexture;
	dstRegion.w = _gpuTexWidth;
	dstRegion.h = _gpuTexHeight;
	dstRegion.d = 1;

	SDL_UploadToGPUTexture(copyPass, &srcInfo, &dstRegion, false);
	SDL_EndGPUCopyPass(copyPass);

	SDL_GPUTexture *renderTarget = nullptr;
	SDL_WaitAndAcquireGPUSwapchainTexture(cmdBuf, _window, &renderTarget, nullptr, nullptr);

	if (renderTarget) {
		int winW = 0, winH = 0;
		SDL_GetWindowSizeInPixels(_window, &winW, &winH);
		int dstX = 0, dstY = 0, dstW = 1, dstH = 1;
		computeDisplayViewport(winW, winH, dstX, dstY, dstW, dstH);

		if (dstX > 0 || dstY > 0) {
			SDL_GPUColorTargetInfo colorTarget = {};
			colorTarget.texture = renderTarget;
			colorTarget.load_op = SDL_GPU_LOADOP_CLEAR;
			colorTarget.store_op = SDL_GPU_STOREOP_STORE;
			colorTarget.clear_color = SDL_FColor{0.0f, 0.0f, 0.0f, 1.0f};
			SDL_GPURenderPass *clearPass = SDL_BeginGPURenderPass(cmdBuf, &colorTarget, 1, nullptr);
			SDL_EndGPURenderPass(clearPass);
		}

		SDL_GPUBlitInfo blitInfo = {};
		blitInfo.source.texture = _gpuScreenTexture;
		blitInfo.source.w = _gpuTexWidth;
		blitInfo.source.h = _gpuTexHeight;

		blitInfo.destination.texture = renderTarget;
		blitInfo.destination.x = static_cast<Uint32>(dstX);
		blitInfo.destination.y = static_cast<Uint32>(dstY);
		blitInfo.destination.w = static_cast<Uint32>(dstW);
		blitInfo.destination.h = static_cast<Uint32>(dstH);

		blitInfo.load_op = (dstX == 0 && dstY == 0) ? SDL_GPU_LOADOP_DONT_CARE : SDL_GPU_LOADOP_LOAD;
		blitInfo.filter = _filteringMode ? SDL_GPU_FILTER_LINEAR : SDL_GPU_FILTER_NEAREST;

		SDL_BlitGPUTexture(cmdBuf, &blitInfo);
	}

	SDL_SubmitGPUCommandBuffer(cmdBuf);
}

} // namespace StammVM
