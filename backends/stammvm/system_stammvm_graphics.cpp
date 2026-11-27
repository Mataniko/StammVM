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

#include "common/config-manager.h"
#include "common/list.h"
#include "common/rect.h"
#include "graphics/pixelformat.h"
#include "graphics/surface.h"

#include <SDL3/SDL.h>
#include <algorithm>
#include <cstddef>
#include <cstdint>
#include <cstring>
#include <filesystem>
#include <fstream>
#include <mutex>
#include <string>
#include <system_error>
#include <vector>

namespace StammVM {

bool OSystem_StammVM::showMouse(bool visible) {
	bool prev = false;
	{
		std::lock_guard<std::recursive_mutex> lock(_screenMutex);
		prev = _cursorVisible;
		_cursorVisible = visible;
		refreshCursorFrameLocked();
	}
	return prev;
}

void OSystem_StammVM::setMouseCursor(const void *buf, uint w, uint h, int hotspotX, int hotspotY, uint32 keycolor, const Graphics::PixelFormat *format, const byte *mask, frac_t /*scaleX*/, frac_t /*scaleY*/) {
	std::lock_guard<std::recursive_mutex> lock(_screenMutex);
	_cursorW = w;
	_cursorH = h;
	_cursorHotX = hotspotX;
	_cursorHotY = hotspotY;
	_cursorKeycolor = keycolor;
	_cursorFormat = format ? *format : Graphics::PixelFormat::createFormatCLUT8();

	const size_t bpp = _cursorFormat.bytesPerPixel > 0 ? _cursorFormat.bytesPerPixel : 1;
	const size_t totalBytes = static_cast<size_t>(w) * h * bpp;
	if (buf && totalBytes > 0) {
		_cursorBuffer.assign(static_cast<const byte *>(buf), static_cast<const byte *>(buf) + totalBytes);
	} else {
		_cursorBuffer.clear();
	}

	if (mask && w > 0 && h > 0) {
		_cursorMask.assign(mask, mask + static_cast<size_t>(w) * h);
	} else {
		_cursorMask.clear();
	}

	refreshCursorFrameLocked();
}

void OSystem_StammVM::setCursorPalette(const byte *colors, uint start, uint num) {
	std::lock_guard<std::recursive_mutex> lock(_screenMutex);
	if (colors) {
		uint end = std::min(start + num, 256u);
		for (uint i = start; i < end; i++) {
			_cursorPaletteRgb[i * 3 + 0] = colors[(i - start) * 3 + 0];
			_cursorPaletteRgb[i * 3 + 1] = colors[(i - start) * 3 + 1];
			_cursorPaletteRgb[i * 3 + 2] = colors[(i - start) * 3 + 2];
		}
	}
	_cursorPaletteEnabled = true;
	refreshCursorFrameLocked();
}

void OSystem_StammVM::warpMouse(int x, int y) {
	if (_eventManager) {
		static_cast<StammVMEventManager *>(_eventManager)->setMousePos(Common::Point(static_cast<int16>(x), static_cast<int16>(y)));
	}
}

Graphics::PixelFormat OSystem_StammVM::getScreenFormat() const {
	return _screenFormat;
}

Common::List<Graphics::PixelFormat> OSystem_StammVM::getSupportedFormats() const {
	Common::List<Graphics::PixelFormat> formats;
	formats.push_back(Graphics::PixelFormat(4, 8, 8, 8, 8, 0, 8, 16, 24));
	formats.push_back(Graphics::PixelFormat(3, 8, 8, 8, 0, 0, 8, 16, 0));
	formats.push_back(Graphics::PixelFormat(2, 5, 6, 5, 0, 11, 5, 0, 0));
	formats.push_back(Graphics::PixelFormat(2, 5, 5, 5, 0, 10, 5, 0, 0));
	formats.push_back(Graphics::PixelFormat::createFormatCLUT8());
	return formats;
}

void OSystem_StammVM::initSize(uint width, uint height, const Graphics::PixelFormat *format) {
	if (!_headless && !_frameCallback && !_window) {
		ensureWindowAndGPU();
	}
	if (_window && ConfMan.getActiveDomain()) {
		std::string title = "StammVM - " + std::string(ConfMan.getActiveDomainName().c_str());
		SDL_SetWindowTitle(_window, title.c_str());
	}
	std::lock_guard<std::recursive_mutex> lock(_screenMutex);
	_width = width;
	_height = height;
	if (format)
		_screenFormat = *format;
	else
		_screenFormat = Graphics::PixelFormat::createFormatCLUT8();

	_screenSurface.create(_width, _height, _screenFormat);
	_overlaySurface.create(_width, _height, Graphics::PixelFormat::createFormatRGBA32());
	_cleanRgbaBuffer.resize(_width * _height, 0xFF000000);
	_rgbaBuffer.resize(_width * _height, 0xFF000000);
	_screenChangeId++;
	_frameDirty = true;
}

void OSystem_StammVM::showOverlay(bool /*inGUI*/) {
	std::lock_guard<std::recursive_mutex> lock(_screenMutex);
	_overlayVisible = true;
	if (!_overlaySurface.getPixels()) {
		_overlaySurface.create(_width, _height, Graphics::PixelFormat::createFormatRGBA32());
	}
	refreshCursorFrameLocked();
}

void OSystem_StammVM::hideOverlay() {
	std::lock_guard<std::recursive_mutex> lock(_screenMutex);
	_overlayVisible = false;
	refreshCursorFrameLocked();
}

bool OSystem_StammVM::isOverlayVisible() const {
	return _overlayVisible;
}

void OSystem_StammVM::clearOverlay() {
	std::lock_guard<std::recursive_mutex> lock(_screenMutex);
	if (_overlaySurface.getPixels()) {
		std::memset(_overlaySurface.getPixels(), 0, static_cast<size_t>(_overlaySurface.pitch) * _overlaySurface.h);
	}
}

void OSystem_StammVM::grabOverlay(Graphics::Surface &surface) {
	std::lock_guard<std::recursive_mutex> lock(_screenMutex);
	if (!_overlaySurface.getPixels() || !surface.getPixels())
		return;
	int copyW = std::min<int>(surface.w, _overlaySurface.w);
	int copyH = std::min<int>(surface.h, _overlaySurface.h);
	int bpp = _overlaySurface.format.bytesPerPixel;
	for (int y = 0; y < copyH; ++y) {
		std::memcpy(surface.getBasePtr(0, y), _overlaySurface.getBasePtr(0, y), static_cast<size_t>(copyW) * bpp);
	}
}

void OSystem_StammVM::copyRectToOverlay(const void *buf, int pitch, int x, int y, int w, int h) {
	std::lock_guard<std::recursive_mutex> lock(_screenMutex);
	if (!_overlaySurface.getPixels() || !buf)
		return;
	const byte *src = static_cast<const byte *>(buf);
	int bpp = _overlaySurface.format.bytesPerPixel;
	if (x < 0) {
		w += x;
		src -= x * bpp;
		x = 0;
	}
	if (y < 0) {
		h += y;
		src -= y * pitch;
		y = 0;
	}
	if (x + w > _overlaySurface.w)
		w = _overlaySurface.w - x;
	if (y + h > _overlaySurface.h)
		h = _overlaySurface.h - y;
	if (w <= 0 || h <= 0)
		return;
	for (int row = 0; row < h; ++row) {
		std::memcpy(_overlaySurface.getBasePtr(x, y + row), src + row * pitch, static_cast<size_t>(w) * bpp);
	}
}

Graphics::Surface *OSystem_StammVM::lockScreen() {
	_screenMutex.lock();
	return &_screenSurface;
}

void OSystem_StammVM::unlockScreen() {
	_screenMutex.unlock();
}

void OSystem_StammVM::fillScreen(uint32 col) {
	std::lock_guard<std::recursive_mutex> lock(_screenMutex);
	if (_screenSurface.getPixels()) {
		if (_screenFormat.bytesPerPixel == 1) {
			std::memset(_screenSurface.getPixels(), static_cast<byte>(col), _screenSurface.pitch * _screenSurface.h);
		} else {
			_screenSurface.fillRect(Common::Rect(0, 0, _width, _height), col);
		}
	}
}

void OSystem_StammVM::fillScreen(const Common::Rect &r, uint32 col) {
	std::lock_guard<std::recursive_mutex> lock(_screenMutex);
	if (_screenSurface.getPixels()) {
		_screenSurface.fillRect(r, col);
	}
}

void OSystem_StammVM::copyRectToScreen(const void *buf, int pitch, int x, int y, int w, int h) {
	std::lock_guard<std::recursive_mutex> lock(_screenMutex);
	if (!_screenSurface.getPixels() || !buf)
		return;

	const byte *src = static_cast<const byte *>(buf);
	int bytesPerPixel = _screenFormat.bytesPerPixel;
	if (x < 0) {
		w += x;
		src -= x * bytesPerPixel;
		x = 0;
	}
	if (y < 0) {
		h += y;
		src -= y * pitch;
		y = 0;
	}
	if (x + w > static_cast<int>(_width))
		w = static_cast<int>(_width) - x;
	if (y + h > static_cast<int>(_height))
		h = static_cast<int>(_height) - y;
	if (w <= 0 || h <= 0)
		return;

	for (int row = 0; row < h; row++) {
		const byte *srcRow = src + row * pitch;
		byte *dstRow = static_cast<byte *>(_screenSurface.getBasePtr(x, y + row));
		std::memcpy(dstRow, srcRow, static_cast<size_t>(w) * bytesPerPixel);
	}
}

void OSystem_StammVM::setPalette(const byte *colors, uint start, uint num) {
	std::lock_guard<std::recursive_mutex> lock(_screenMutex);
	uint end = std::min(start + num, 256u);
	for (uint i = start; i < end; i++) {
		_paletteRgb[i * 3 + 0] = colors[(i - start) * 3 + 0];
		_paletteRgb[i * 3 + 1] = colors[(i - start) * 3 + 1];
		_paletteRgb[i * 3 + 2] = colors[(i - start) * 3 + 2];
	}
	convertScreenToRgba();
	if (_frameCallback && !_rgbaBuffer.empty()) {
		StammVM_FrameDimensions dim = {
			static_cast<int>(_width),
			static_cast<int>(_height),
			static_cast<int>(_width * sizeof(uint32_t))};
		_frameCallback(_rgbaBuffer.data(), dim, _frameUserData);
	}
}

void OSystem_StammVM::getPalette(byte *colors, uint start, uint num) const {
	uint end = std::min(start + num, 256u);
	for (uint i = start; i < end; i++) {
		colors[(i - start) * 3 + 0] = _paletteRgb[i * 3 + 0];
		colors[(i - start) * 3 + 1] = _paletteRgb[i * 3 + 1];
		colors[(i - start) * 3 + 2] = _paletteRgb[i * 3 + 2];
	}
}

void OSystem_StammVM::convertScreenToRgba() {
	if (!_screenSurface.getPixels() || _cleanRgbaBuffer.empty())
		return;

	const byte *src = static_cast<const byte *>(_screenSurface.getPixels());
	uint32 *dst = _cleanRgbaBuffer.data();
	uint count = _width * _height;

	if (_screenFormat.bytesPerPixel == 1) {
		for (uint i = 0; i < count; i++) {
			byte idx = src[i];
			uint8 r = _paletteRgb[idx * 3 + 0];
			uint8 g = _paletteRgb[idx * 3 + 1];
			uint8 b = _paletteRgb[idx * 3 + 2];
			// 0xAABBGGRR in little endian produces RGBA bytes in memory
			dst[i] = 0xFF000000 | (static_cast<uint32>(b) << 16) | (static_cast<uint32>(g) << 8) | static_cast<uint32>(r);
		}
	} else if (_screenFormat.bytesPerPixel == 2) {
		const uint16 *src16 = reinterpret_cast<const uint16 *>(src);
		for (uint i = 0; i < count; i++) {
			uint16 val = src16[i];
			byte r, g, b, a;
			_screenFormat.colorToARGB(val, a, r, g, b);
			dst[i] = 0xFF000000 | (static_cast<uint32>(b) << 16) | (static_cast<uint32>(g) << 8) | static_cast<uint32>(r);
		}
	} else if (_screenFormat.bytesPerPixel == 3) {
		for (uint i = 0; i < count; i++) {
			const byte *p = src + i * 3;
			uint32 val = static_cast<uint32>(p[0]) | (static_cast<uint32>(p[1]) << 8) | (static_cast<uint32>(p[2]) << 16);
			byte r, g, b, a;
			_screenFormat.colorToARGB(val, a, r, g, b);
			dst[i] = 0xFF000000 | (static_cast<uint32>(b) << 16) | (static_cast<uint32>(g) << 8) | static_cast<uint32>(r);
		}
	} else if (_screenFormat.bytesPerPixel == 4) {
		const uint32 *src32 = reinterpret_cast<const uint32 *>(src);
		for (uint i = 0; i < count; i++) {
			uint32 val = src32[i];
			byte r, g, b, a;
			_screenFormat.colorToARGB(val, a, r, g, b);
			dst[i] = 0xFF000000 | (static_cast<uint32>(b) << 16) | (static_cast<uint32>(g) << 8) | static_cast<uint32>(r);
		}
	}

	if ((_shakeXOffset != 0 || _shakeYOffset != 0) && _width > 0 && _height > 0) {
		std::vector<uint32_t> unshaken = _cleanRgbaBuffer;
		std::fill(_cleanRgbaBuffer.begin(), _cleanRgbaBuffer.end(), 0xFF000000u);
		for (int y = 0; y < static_cast<int>(_height); ++y) {
			int srcY = y - _shakeYOffset;
			if (srcY < 0 || srcY >= static_cast<int>(_height))
				continue;
			for (int x = 0; x < static_cast<int>(_width); ++x) {
				int srcX = x - _shakeXOffset;
				if (srcX < 0 || srcX >= static_cast<int>(_width))
					continue;
				_cleanRgbaBuffer[static_cast<size_t>(y) * _width + x] =
					unshaken[static_cast<size_t>(srcY) * _width + srcX];
			}
		}
	}

	compositeCursorToRgba();
}

void OSystem_StammVM::compositeCursorToRgba() {
	if (_cleanRgbaBuffer.empty())
		return;

	if (_rgbaBuffer.size() != _cleanRgbaBuffer.size()) {
		_rgbaBuffer.resize(_cleanRgbaBuffer.size());
	}
	std::memcpy(_rgbaBuffer.data(), _cleanRgbaBuffer.data(), _cleanRgbaBuffer.size() * sizeof(uint32_t));

	if (_cursorVisible && _cursorW > 0 && _cursorH > 0 && !_cursorBuffer.empty() && _eventManager) {
		Common::Point mousePos = _eventManager->getMousePos();
		int startX = mousePos.x - _cursorHotX;
		int startY = mousePos.y - _cursorHotY;
		const uint8 *pal = _cursorPaletteEnabled ? _cursorPaletteRgb : _paletteRgb;
		const int bpp = _cursorFormat.bytesPerPixel > 0 ? _cursorFormat.bytesPerPixel : 1;

		for (uint cy = 0; cy < _cursorH; ++cy) {
			int dstY = startY + static_cast<int>(cy);
			if (dstY < 0 || dstY >= static_cast<int>(_height))
				continue;

			for (uint cx = 0; cx < _cursorW; ++cx) {
				int dstX = startX + static_cast<int>(cx);
				if (dstX < 0 || dstX >= static_cast<int>(_width))
					continue;

				size_t pixIdx = static_cast<size_t>(cy) * _cursorW + cx;
				if (!_cursorMask.empty()) {
					byte maskVal = _cursorMask[pixIdx];
					if (maskVal == kCursorMaskTransparent)
						continue;
					if (maskVal == kCursorMaskInvert) {
						uint32 &dstPix = _rgbaBuffer[static_cast<size_t>(dstY) * _width + dstX];
						dstPix = 0xFF000000 | (~dstPix & 0x00FFFFFF);
						continue;
					}
				}

				if (bpp == 1) {
					byte idx = _cursorBuffer[pixIdx];
					if (_cursorMask.empty() && idx == static_cast<byte>(_cursorKeycolor))
						continue;
					uint8 r = pal[idx * 3 + 0];
					uint8 g = pal[idx * 3 + 1];
					uint8 b = pal[idx * 3 + 2];
					_rgbaBuffer[static_cast<size_t>(dstY) * _width + dstX] =
						0xFF000000 | (static_cast<uint32>(b) << 16) | (static_cast<uint32>(g) << 8) | static_cast<uint32>(r);
				} else if (bpp == 2) {
					uint16 val = reinterpret_cast<const uint16 *>(_cursorBuffer.data())[pixIdx];
					if (_cursorMask.empty() && val == static_cast<uint16>(_cursorKeycolor))
						continue;
					byte r, g, b, a;
					_cursorFormat.colorToARGB(val, a, r, g, b);
					_rgbaBuffer[static_cast<size_t>(dstY) * _width + dstX] =
						0xFF000000 | (static_cast<uint32>(b) << 16) | (static_cast<uint32>(g) << 8) | static_cast<uint32>(r);
				} else if (bpp == 4) {
					uint32 val = reinterpret_cast<const uint32 *>(_cursorBuffer.data())[pixIdx];
					if (_cursorMask.empty() && val == _cursorKeycolor)
						continue;
					byte r, g, b, a;
					_cursorFormat.colorToARGB(val, a, r, g, b);
					if (a == 0 && _cursorFormat.aLoss == 0)
						continue;
					if (a < 255 && _cursorFormat.aLoss == 0) {
						uint32 dstPix = _rgbaBuffer[static_cast<size_t>(dstY) * _width + dstX];
						uint8 dstR = static_cast<uint8>(dstPix & 0xFF);
						uint8 dstG = static_cast<uint8>((dstPix >> 8) & 0xFF);
						uint8 dstB = static_cast<uint8>((dstPix >> 16) & 0xFF);
						uint8 outR = static_cast<uint8>((static_cast<uint32>(r) * a + static_cast<uint32>(dstR) * (255 - a)) / 255);
						uint8 outG = static_cast<uint8>((static_cast<uint32>(g) * a + static_cast<uint32>(dstG) * (255 - a)) / 255);
						uint8 outB = static_cast<uint8>((static_cast<uint32>(b) * a + static_cast<uint32>(dstB) * (255 - a)) / 255);
						_rgbaBuffer[static_cast<size_t>(dstY) * _width + dstX] =
							0xFF000000 | (static_cast<uint32>(outB) << 16) | (static_cast<uint32>(outG) << 8) | static_cast<uint32>(outR);
					} else {
						_rgbaBuffer[static_cast<size_t>(dstY) * _width + dstX] =
							0xFF000000 | (static_cast<uint32>(b) << 16) | (static_cast<uint32>(g) << 8) | static_cast<uint32>(r);
					}
				}
			}
		}
	}

	if (_hasRenderedFrame) {
		_frameDirty = true;
		_frameSerial.fetch_add(1);
	}
}

void OSystem_StammVM::refreshCursorFrameLocked() {
	if (!_hasRenderedFrame || _cleanRgbaBuffer.empty())
		return;
	compositeCursorToRgba();
	if (_frameCallback && !_rgbaBuffer.empty()) {
		StammVM_FrameDimensions dim = {
			static_cast<int>(_width),
			static_cast<int>(_height),
			static_cast<int>(_width * sizeof(uint32_t))};
		_frameCallback(_rgbaBuffer.data(), dim, _frameUserData);
	}
}

void OSystem_StammVM::notifyMouseMoved() {
	std::lock_guard<std::recursive_mutex> lock(_screenMutex);
	if (!_cursorVisible)
		return;
	refreshCursorFrameLocked();
}

void OSystem_StammVM::updateScreen() {
	if (_engineTickCallback) {
		_engineTickCallback(false);
	}
	{
		std::lock_guard<std::recursive_mutex> lock(_screenMutex);
		_hasRenderedFrame = true;
		convertScreenToRgba();
		if (_frameCallback && !_rgbaBuffer.empty()) {
			StammVM_FrameDimensions dim = {
				static_cast<int>(_width),
				static_cast<int>(_height),
				static_cast<int>(_width * sizeof(uint32_t))};
			_frameCallback(_rgbaBuffer.data(), dim, _frameUserData);
		}
	}

	pumpEvents();
	renderToWindow();
}

bool OSystem_StammVM::lockFrameTexture(std::vector<uint32_t> &outRgba, int &outWidth, int &outHeight) {
	if (!_frameDirty)
		return false;

	std::lock_guard<std::recursive_mutex> lock(_screenMutex);
	outWidth = static_cast<int>(_width);
	outHeight = static_cast<int>(_height);
	outRgba = _rgbaBuffer;
	_frameDirty = false;
	return true;
}

bool OSystem_StammVM::pollFrame(uint32_t *outPixels, int maxPixels, int *outWidth, int *outHeight, uint32_t *inoutFrameSerial) {
	if (!outPixels || maxPixels <= 0)
		return false;

	uint32_t currentSerial = _frameSerial.load();
	if (inoutFrameSerial && *inoutFrameSerial == currentSerial && currentSerial != 0)
		return false;

	std::lock_guard<std::recursive_mutex> lock(_screenMutex);
	if (_rgbaBuffer.empty() || _width == 0 || _height == 0)
		return false;

	int totalPixels = static_cast<int>(_width * _height);
	if (totalPixels > maxPixels)
		return false;

	std::memcpy(outPixels, _rgbaBuffer.data(), static_cast<size_t>(totalPixels) * sizeof(uint32_t));
	if (outWidth)
		*outWidth = static_cast<int>(_width);
	if (outHeight)
		*outHeight = static_cast<int>(_height);
	if (inoutFrameSerial)
		*inoutFrameSerial = _frameSerial.load();
	return true;
}

bool OSystem_StammVM::saveScreenshotBmp(const std::string &filePath) {
	std::vector<uint32_t> pixels;
	int w = 0;
	int h = 0;
	{
		std::lock_guard<std::recursive_mutex> lock(_screenMutex);
		if (_cleanRgbaBuffer.empty() || _width == 0 || _height == 0)
			return false;
		pixels = _cleanRgbaBuffer;
		w = static_cast<int>(_width);
		h = static_cast<int>(_height);
	}

	std::error_code ec;
	std::filesystem::path p(filePath);
	if (p.has_parent_path()) {
		std::filesystem::create_directories(p.parent_path(), ec);
	}

	std::ofstream out(filePath, std::ios::binary | std::ios::trunc);
	if (!out.is_open())
		return false;

	const int rowStride = (w * 3 + 3) & ~3;
	const uint32_t imageSize = static_cast<uint32_t>(rowStride * h);
	const uint32_t fileSize = 54u + imageSize;

	uint8_t header[54] = {};
	header[0] = 'B';
	header[1] = 'M';
	std::memcpy(&header[2], &fileSize, 4);
	const uint32_t dataOffset = 54u;
	std::memcpy(&header[10], &dataOffset, 4);
	const uint32_t dibSize = 40u;
	std::memcpy(&header[14], &dibSize, 4);
	std::memcpy(&header[18], &w, 4);
	std::memcpy(&header[22], &h, 4); // Bottom-up BMP
	const uint16_t planes = 1;
	std::memcpy(&header[26], &planes, 2);
	const uint16_t bpp = 24;
	std::memcpy(&header[28], &bpp, 2);
	std::memcpy(&header[34], &imageSize, 4);

	out.write(reinterpret_cast<const char *>(header), sizeof(header));

	std::vector<uint8_t> rowBuf(static_cast<size_t>(rowStride), 0);
	for (int y = h - 1; y >= 0; --y) {
		const uint32_t *srcRow = &pixels[static_cast<size_t>(y) * w];
		for (int x = 0; x < w; ++x) {
			uint32_t px = srcRow[x];
			uint8_t r = static_cast<uint8_t>(px & 0xFF);
			uint8_t g = static_cast<uint8_t>((px >> 8) & 0xFF);
			uint8_t b = static_cast<uint8_t>((px >> 16) & 0xFF);
			rowBuf[static_cast<size_t>(x) * 3 + 0] = b;
			rowBuf[static_cast<size_t>(x) * 3 + 1] = g;
			rowBuf[static_cast<size_t>(x) * 3 + 2] = r;
		}
		out.write(reinterpret_cast<const char *>(rowBuf.data()), rowStride);
	}

	return out.good();
}

} // namespace StammVM
