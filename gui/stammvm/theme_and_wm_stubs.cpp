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

#include "common/archive.h"
#include "common/fs.h"
#include "common/list.h"
#include "common/rect.h"
#include "common/str.h"
#include "common/ustr.h"
#include "graphics/font.h"
#include "graphics/surface.h"
#include "gui/ThemeEngine.h"
#include "gui/ThemeEval.h"
#include "gui/widget.h"

#include <cstdint>

namespace GUI {

namespace {

class StubFont final : public Graphics::Font {
public:
	int getFontHeight() const override { return 10; }
	int getMaxCharWidth() const override { return 8; }
	int getCharWidth(uint32 /*chr*/) const override { return 6; }
	void drawChar(Graphics::Surface * /*dst*/, uint32 /*chr*/, int /*x*/, int /*y*/, uint32 /*color*/) const override {}
};

} // anonymous namespace

// --- ThemeEngine stubs ---
ThemeEngine::ThemeEngine(Common::String id, GraphicsMode mode)
	: _system(nullptr), _vectorRenderer(nullptr), _parser(nullptr), _themeEval(new ThemeEval()),
	  _layerToDraw(kDrawLayerBackground), _bytesPerPixel(0), _graphicsMode(mode),
	  _baseWidth(320), _baseHeight(200), _scaleFactor(1.0f), _font(nullptr),
	  _initOk(false), _themeOk(false), _enabled(false), _themeName(id), _themeId(id),
	  _themeArchive(nullptr), _cursorHotspotX(0), _cursorHotspotY(0),
	  _cursorTransparent(0), _cursor(nullptr), _cursorWidth(0), _cursorHeight(0) {
	for (int i = 0; i < kDrawDataMAX; ++i)
		_widgets[i] = nullptr;
	for (int i = 0; i < kTextDataMAX; ++i)
		_texts[i] = nullptr;
	for (int i = 0; i < kTextColorMAX; ++i)
		_textColors[i] = nullptr;
}

ThemeEngine::~ThemeEngine() {
	delete _themeEval;
	_themeEval = nullptr;
}

void ThemeEngine::listUsableThemes(Common::List<ThemeDescriptor> & /*list*/) {}
void ThemeEngine::listUsableThemes(const Common::FSNode & /*node*/, Common::List<ThemeDescriptor> & /*list*/, int /*depth*/) {}
void ThemeEngine::listUsableThemes(Common::Archive & /*archive*/, Common::List<ThemeDescriptor> & /*list*/) {}
int ThemeEngine::getFontHeight(FontStyle) const { return 10; }
int ThemeEngine::getStringWidth(const Common::U32String &str, FontStyle) const { return static_cast<int>(str.size()) * 6; }
int ThemeEngine::getCharWidth(uint32 /*c*/, FontStyle) const { return 6; }
int ThemeEngine::getKerningOffset(uint32 /*left*/, uint32 /*right*/, FontStyle) const { return 0; }
void ThemeEngine::drawSlider(const Common::Rect &, int, State, bool) {}
void ThemeEngine::drawText(const Common::Rect &, const Common::U32String &, State, Graphics::TextAlign, TextInversionState, int, bool, FontStyle, FontColor, bool, const Common::Rect &) {}
const Graphics::Font *ThemeEngine::getFont(ThemeEngine::FontStyle /*font*/) const {
	static const StubFont s_stubFont;
	return &s_stubFont;
}
void ThemeEngine::updateScreen() {}

// --- ThemeEval stubs ---
ThemeEval::~ThemeEval() {}
void ThemeEval::buildBuiltinVars() {
	_builtin["kThumbnailWidth"] = 160;
	_builtin["kThumbnailHeight"] = 100;
	_builtin["kThumbnailHeight2"] = 120;
	_builtin["Globals.Line.Height"] = 16;
	_builtin["Globals.Font.Height"] = 14;
	_builtin["Globals.Font.Width"] = 8;
	_builtin["Globals.Button.Width"] = 80;
	_builtin["Globals.Button.Height"] = 20;
	_builtin["Globals.Scrollbar.Width"] = 12;
	_builtin["Globals.PopUpWidget.Padding.Left"] = 4;
	_builtin["Globals.PopUpWidget.Padding.Right"] = 4;
	_builtin["Globals.Predictive.ShowDeletePic"] = 0;
}
ThemeEval &ThemeEval::addDialog(const Common::String & /*name*/, const Common::String & /*overlays*/, int16 /*maxWidth*/, int16 /*maxHeight*/, int /*inset*/) {
	_curLayout.push(nullptr);
	return *this;
}
ThemeEval &ThemeEval::addLayout(ThemeLayout::LayoutType /*type*/, int /*spacing*/, ThemeLayout::ItemAlign /*itemAlign*/) {
	_curLayout.push(nullptr);
	return *this;
}
ThemeEval &ThemeEval::addWidget(const Common::String & /*name*/, const Common::String & /*type*/, int /*w*/, int /*h*/, Graphics::TextAlign /*align*/, bool /*useRTL*/) { return *this; }
ThemeEval &ThemeEval::addImportedLayout(const Common::String & /*name*/) { return *this; }
ThemeEval &ThemeEval::addSpace(int /*size*/) { return *this; }
ThemeEval &ThemeEval::addPadding(int16 /*l*/, int16 /*r*/, int16 /*t*/, int16 /*b*/) { return *this; }
bool ThemeEval::hasDialog(const Common::String & /*name*/) { return false; }
void ThemeEval::reflowDialogLayout(const Common::String & /*name*/, Widget * /*widgetChain*/) {}
bool ThemeEval::getWidgetData(const Common::String & /*widget*/, int16 &outX, int16 &outY, int16 &outW, int16 &outH) {
	outX = 0;
	outY = 0;
	outW = 100;
	outH = 20;
	return true;
}
bool ThemeEval::getWidgetData(const Common::String & /*widget*/, int16 &outX, int16 &outY, int16 &outW, int16 &outH, bool &outUseRTL) {
	outX = 0;
	outY = 0;
	outW = 100;
	outH = 20;
	outUseRTL = false;
	return true;
}
Graphics::TextAlign ThemeEval::getWidgetTextHAlign(const Common::String & /*widget*/) { return Graphics::kTextAlignStart; }

} // namespace GUI

namespace Macs2 {
bool shouldDrawPathfindingOverlay() { return false; }
bool shouldDrawDebugOutputOverlay() { return false; }
bool shouldDrawPathOverlay() { return false; }
} // namespace Macs2


