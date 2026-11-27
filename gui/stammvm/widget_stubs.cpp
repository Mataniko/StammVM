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
#include "common/array.h"
#include "common/events.h"
#include "common/keyboard.h"
#include "common/language.h"
#include "common/ptr.h"
#include "common/rect.h"
#include "common/str.h"
#include "common/system.h"
#include "common/ustr.h"
#include "graphics/font.h"
#include "graphics/managed_surface.h"
#include "graphics/surface.h"
#include "gui/ThemeEngine.h"
#include "gui/dialog.h"
#include "gui/object.h"
#include "gui/options.h"
#include "gui/widget.h"
#include "gui/widgets/editable.h"
#include "gui/widgets/edittext.h"
#include "gui/widgets/list.h"
#include "gui/widgets/popup.h"
#include "gui/widgets/richtext.h"
#include "gui/widgets/scrollcontainer.h"
#include "gui/widgets/tab.h"

#include <cstdint>
#include <cstring>
#include <string>

namespace GUI {

// --- Dialog and GuiObject base class methods ---
Dialog::Dialog(int x, int y, int w, int h, bool scale)
	: GuiObject(x, y, w, h, scale),
	  _mouseWidget(nullptr),
	  _focusedWidget(nullptr),
	  _dragWidget(nullptr),
	  _tickleWidget(nullptr),
	  _visible(false),
	  _backgroundType(ThemeEngine::kDialogBackgroundDefault),
	  _result(0),
	  _handlingMouseWheel(false) {}

Dialog::Dialog(const Common::String &name)
	: GuiObject(name),
	  _mouseWidget(nullptr),
	  _focusedWidget(nullptr),
	  _dragWidget(nullptr),
	  _tickleWidget(nullptr),
	  _visible(false),
	  _backgroundType(ThemeEngine::kDialogBackgroundDefault),
	  _result(0),
	  _handlingMouseWheel(false) {}

int Dialog::runModal() {
	if (_name == "GlobalMenu") {
		if (auto *sys = dynamic_cast<StammVM::OSystem_StammVM *>(g_system)) {
			std::string unusedDesc;
			sys->requestModalDialog(STAMMVM_MODAL_MAIN_MENU, unusedDesc);
		}
		return 0;
	}
	if (_name == "MD5CheckDialog") {
		return 1;
	}
	open();
	close();
	return _result;
}
void Dialog::open() { _visible = true; }
void Dialog::close() { _visible = false; }
void Dialog::releaseFocus() {}
void Dialog::lostFocus() {}
void Dialog::reflowLayout() {}
void Dialog::drawDialog(DrawLayer /*layer*/, bool /*resetClipping*/) {}
void Dialog::drawWidgets() {}
void Dialog::markWidgetsAsDirty() {}
Common::Rect Dialog::getMaxDirtyRect() const { return Common::Rect(); }
void Dialog::handleTickle() {}
void Dialog::handleMouseDown(int /*x*/, int /*y*/, int /*button*/, int /*clickCount*/) {}
void Dialog::handleMouseUp(int /*x*/, int /*y*/, int /*button*/, int /*clickCount*/) {}
void Dialog::handleMouseWheel(int /*x*/, int /*y*/, int /*direction*/) {}
void Dialog::handleKeyDown(Common::KeyState /*state*/) {}
void Dialog::handleKeyUp(Common::KeyState /*state*/) {}
void Dialog::handleMouseMoved(int /*x*/, int /*y*/, int /*button*/) {}
void Dialog::handleOtherEvent(const Common::Event & /*evt*/) {}
void Dialog::handleCommand(CommandSender * /*sender*/, uint32 cmd, uint32 data) {
	if (cmd == kCloseWithResultCmd) {
		setResult(static_cast<int>(data));
		close();
	} else if (cmd == kCloseCmd) {
		close();
	}
}
void Dialog::removeWidget(Widget *widget) {
	if (widget == _mouseWidget)
		_mouseWidget = nullptr;
	if (widget == _focusedWidget)
		_focusedWidget = nullptr;
	if (widget == _dragWidget)
		_dragWidget = nullptr;
	GuiObject::removeWidget(widget);
}
void Dialog::setFocusWidget(Widget *widget) { _focusedWidget = widget; }
Widget *Dialog::findWidget(uint32 type) { return Widget::findWidgetInChain(_firstWidget, type); }
Widget *Dialog::findWidget(int x, int y) { return Widget::findWidgetInChain(_firstWidget, x, y); }
Widget *Dialog::findWidget(const char *name) { return Widget::findWidgetInChain(_firstWidget, name); }
void Dialog::setDefaultFocusedWidget() {}

GuiObject::GuiObject(int x, int y, int w, int h, bool /*scale*/)
	: _x(static_cast<int16>(x)),
	  _y(static_cast<int16>(y)),
	  _w(static_cast<uint16>(w >= 0 ? w : 0)),
	  _h(static_cast<uint16>(h >= 0 ? h : 0)),
	  _useRTL(false),
	  _firstWidget(nullptr) {}

GuiObject::GuiObject(const Common::String &name)
	: _x(0), _y(0), _w(0), _h(0), _useRTL(false), _name(name), _firstWidget(nullptr) {}

GuiObject::~GuiObject() {
	delete _firstWidget;
	_firstWidget = nullptr;
}
void GuiObject::resize(int x, int y, int w, int h, bool /*scale*/) {
	_x = static_cast<int16>(x);
	_y = static_cast<int16>(y);
	_w = static_cast<uint16>(w >= 0 ? w : 0);
	_h = static_cast<uint16>(h >= 0 ? h : 0);
}
Widget *GuiObject::addChild(Widget *newChild) {
	if (newChild) {
		newChild->setNext(_firstWidget);
		_firstWidget = newChild;
	}
	return newChild;
}
void GuiObject::removeWidget(Widget *del) {
	if (!del)
		return;
	if (del == _firstWidget) {
		_firstWidget = del->next();
		del->setNext(nullptr);
		return;
	}
	Widget *w = _firstWidget;
	while (w) {
		if (w->next() == del) {
			w->setNext(del->next());
			del->setNext(nullptr);
			return;
		}
		w = w->next();
	}
}
void GuiObject::reflowLayout() {}
Common::Rect GuiObject::getClipRect() const { return Common::Rect(_x, _y, _x + _w, _y + _h); }

// --- Widget base methods ---
Widget::Widget(GuiObject *boss, int x, int y, int w, int h, bool scale, const Common::U32String &tooltip)
	: GuiObject(x, y, w, h, scale), _type(0), _boss(boss), _next(nullptr), _hasFocus(false), _state(ThemeEngine::kStateEnabled), _tooltip(tooltip), _flags(WIDGET_ENABLED), _needsRedraw(false) {
	init();
}
Widget::Widget(GuiObject *boss, int x, int y, int w, int h, const Common::U32String &tooltip)
	: GuiObject(x, y, w, h, true), _type(0), _boss(boss), _next(nullptr), _hasFocus(false), _state(ThemeEngine::kStateEnabled), _tooltip(tooltip), _flags(WIDGET_ENABLED), _needsRedraw(false) {
	init();
}
Widget::Widget(GuiObject *boss, const Common::String &name, const Common::U32String &tooltip)
	: GuiObject(name), _type(0), _boss(boss), _next(nullptr), _hasFocus(false), _state(ThemeEngine::kStateEnabled), _tooltip(tooltip), _flags(WIDGET_ENABLED), _needsRedraw(false) {
	init();
}
Widget::~Widget() {
	delete _next;
	_next = nullptr;
}
void Widget::init() {
	if (_boss) {
		_boss->addChild(this);
	}
}
void Widget::read(const Common::U32String & /*str*/) {}
void Widget::draw() {}
void Widget::clearFlags(int flags) { _flags &= ~flags; }
void Widget::setFlags(int flags) { _flags |= flags; }
void Widget::markAsDirty() {}
void Widget::setEnabled(bool e) {
	if (e)
		setFlags(WIDGET_ENABLED);
	else
		clearFlags(WIDGET_ENABLED);
}
bool Widget::isEnabled() const { return (_flags & WIDGET_ENABLED) != 0; }
void Widget::setVisible(bool e) {
	if (e)
		clearFlags(WIDGET_INVISIBLE);
	else
		setFlags(WIDGET_INVISIBLE);
}
bool Widget::isVisible() const { return (_flags & WIDGET_INVISIBLE) == 0; }
bool Widget::useRTL() const { return _useRTL; }
void Widget::updateState(int /*oldFlags*/, int /*newFlags*/) {}
uint8 Widget::parseHotkey(const Common::U32String & /*label*/) { return 0; }
Common::U32String Widget::cleanupHotkey(const Common::U32String &label) { return label; }
Widget *Widget::findWidgetInChain(Widget *w, int x, int y) {
	while (w) {
		if (!(w->_flags & WIDGET_INVISIBLE) && w->isPointIn(x, y))
			return w;
		w = w->_next;
	}
	return nullptr;
}
Widget *Widget::findWidgetInChain(Widget *w, const char *name) {
	while (w) {
		if (w->_name == name)
			return w;
		w = w->_next;
	}
	return nullptr;
}
Widget *Widget::findWidgetInChain(Widget *w, uint32 type) {
	while (w) {
		if (w->_type == type)
			return w;
		w = w->_next;
	}
	return nullptr;
}
bool Widget::containsWidgetInChain(Widget *w, Widget *search) {
	while (w) {
		if (w == search || w->containsWidget(search))
			return true;
		w = w->_next;
	}
	return false;
}

// --- StaticTextWidget ---
StaticTextWidget::StaticTextWidget(GuiObject *boss, int x, int y, int w, int h, bool scale, const Common::U32String &text, Graphics::TextAlign align, const Common::U32String &tooltip, ThemeEngine::FontStyle font, Common::Language /*lang*/, bool useEllipsis)
	: Widget(boss, x, y, w, h, scale, tooltip), _label(text), _align(align), _font(font), _fontColor(ThemeEngine::kFontColorNormal), _useEllipsis(useEllipsis) {}
StaticTextWidget::StaticTextWidget(GuiObject *boss, int x, int y, int w, int h, const Common::U32String &text, Graphics::TextAlign align, const Common::U32String &tooltip, ThemeEngine::FontStyle font, Common::Language /*lang*/, bool useEllipsis)
	: Widget(boss, x, y, w, h, tooltip), _label(text), _align(align), _font(font), _fontColor(ThemeEngine::kFontColorNormal), _useEllipsis(useEllipsis) {}
StaticTextWidget::StaticTextWidget(GuiObject *boss, const Common::String &name, const Common::U32String &text, const Common::U32String &tooltip, ThemeEngine::FontStyle font, Common::Language /*lang*/, bool useEllipsis)
	: Widget(boss, name, tooltip), _label(text), _align(Graphics::kTextAlignStart), _font(font), _fontColor(ThemeEngine::kFontColorNormal), _useEllipsis(useEllipsis) {}
void StaticTextWidget::setValue(int value) { _label = Common::U32String::format("%d", value); }
void StaticTextWidget::setLabel(const Common::U32String &label) { _label = label; }
void StaticTextWidget::setAlign(Graphics::TextAlign align) { _align = align; }
void StaticTextWidget::setFontColor(ThemeEngine::FontColor color) { _fontColor = color; }
void StaticTextWidget::reflowLayout() {}
void StaticTextWidget::drawWidget() {}
void StaticTextWidget::setFont(ThemeEngine::FontStyle font, Common::Language /*lang*/) { _font = font; }

// --- ButtonWidget ---
ButtonWidget::ButtonWidget(GuiObject *boss, int x, int y, int w, int h, bool scale, const Common::U32String &label, const Common::U32String &tooltip, uint32 cmd, uint8 /*hotkey*/, const Common::U32String &lowresLabel)
	: StaticTextWidget(boss, x, y, w, h, scale, label, Graphics::kTextAlignCenter, tooltip), CommandSender(boss), _cmd(cmd), _hotkey(0), _highresHotkey(0), _lowresHotkey(0), _lowresLabel(lowresLabel), _duringPress(false) {}
ButtonWidget::ButtonWidget(GuiObject *boss, int x, int y, int w, int h, const Common::U32String &label, const Common::U32String &tooltip, uint32 cmd, uint8 /*hotkey*/, const Common::U32String &lowresLabel)
	: StaticTextWidget(boss, x, y, w, h, label, Graphics::kTextAlignCenter, tooltip), CommandSender(boss), _cmd(cmd), _hotkey(0), _highresHotkey(0), _lowresHotkey(0), _lowresLabel(lowresLabel), _duringPress(false) {}
ButtonWidget::ButtonWidget(GuiObject *boss, const Common::String &name, const Common::U32String &label, const Common::U32String &tooltip, uint32 cmd, uint8 /*hotkey*/, const Common::U32String &lowresLabel)
	: StaticTextWidget(boss, name, label, tooltip), CommandSender(boss), _cmd(cmd), _hotkey(0), _highresHotkey(0), _lowresHotkey(0), _lowresLabel(lowresLabel), _duringPress(false) {}
void ButtonWidget::getMinSize(int &minWidth, int &minHeight) {
	minWidth = 10;
	minHeight = 10;
}
void ButtonWidget::setLabel(const Common::U32String &label) { StaticTextWidget::setLabel(label); }
void ButtonWidget::setLabel(const Common::String &label) { StaticTextWidget::setLabel(Common::U32String(label)); }
void ButtonWidget::setLowresLabel(const Common::U32String &label) { _lowresLabel = label; }
const Common::U32String &ButtonWidget::getLabel() { return _label; }
void ButtonWidget::handleMouseUp(int /*x*/, int /*y*/, int /*button*/, int /*clickCount*/) {}
void ButtonWidget::handleMouseDown(int /*x*/, int /*y*/, int /*button*/, int /*clickCount*/) {}
void ButtonWidget::drawWidget() {}

// --- PicButtonWidget stub ---
PicButtonWidget::PicButtonWidget(GuiObject *boss, int x, int y, int w, int h, bool scale, const Common::U32String &tooltip, uint32 cmd, uint8 hotkey)
	: ButtonWidget(boss, x, y, w, h, scale, Common::U32String(), tooltip, cmd, hotkey), _showButton(true) {
	std::memset(_alphaType, 0, sizeof(_alphaType));
}
PicButtonWidget::PicButtonWidget(GuiObject *boss, int x, int y, int w, int h, const Common::U32String &tooltip, uint32 cmd, uint8 hotkey)
	: ButtonWidget(boss, x, y, w, h, Common::U32String(), tooltip, cmd, hotkey), _showButton(true) {
	std::memset(_alphaType, 0, sizeof(_alphaType));
}
PicButtonWidget::PicButtonWidget(GuiObject *boss, const Common::String &name, const Common::U32String &tooltip, uint32 cmd, uint8 hotkey)
	: ButtonWidget(boss, name, Common::U32String(), tooltip, cmd, hotkey), _showButton(true) {
	std::memset(_alphaType, 0, sizeof(_alphaType));
}
PicButtonWidget::~PicButtonWidget() {}
void PicButtonWidget::setGfx(Common::SharedPtr<Graphics::ManagedSurface> & /*gfx*/, int /*statenum*/) {}
void PicButtonWidget::setGfx(const Graphics::Surface * /*gfx*/, int /*statenum*/, bool /*scale*/) {}
void PicButtonWidget::setGfxFromTheme(const char * /*name*/, int /*statenum*/) {}
void PicButtonWidget::setGfx(int /*w*/, int /*h*/, int /*r*/, int /*g*/, int /*b*/, int /*statenum*/) {}
void PicButtonWidget::drawWidget() {}

// --- CheckboxWidget ---
CheckboxWidget::CheckboxWidget(GuiObject *boss, int x, int y, int w, int h, bool scale, const Common::U32String &label, const Common::U32String &tooltip, uint32 cmd, uint8 hotkey)
	: ButtonWidget(boss, x, y, w, h, scale, label, tooltip, cmd, hotkey), _state(false), _overrideText(false), _spacing(0) {}
CheckboxWidget::CheckboxWidget(GuiObject *boss, int x, int y, int w, int h, const Common::U32String &label, const Common::U32String &tooltip, uint32 cmd, uint8 hotkey)
	: ButtonWidget(boss, x, y, w, h, label, tooltip, cmd, hotkey), _state(false), _overrideText(false), _spacing(0) {}
CheckboxWidget::CheckboxWidget(GuiObject *boss, const Common::String &name, const Common::U32String &label, const Common::U32String &tooltip, uint32 cmd, uint8 hotkey)
	: ButtonWidget(boss, name, label, tooltip, cmd, hotkey), _state(false), _overrideText(false), _spacing(0) {}
void CheckboxWidget::handleMouseUp(int /*x*/, int /*y*/, int /*button*/, int /*clickCount*/) {}
void CheckboxWidget::setState(bool state) { _state = state; }
void CheckboxWidget::setOverride(bool enable) { _overrideText = enable; }
void CheckboxWidget::drawWidget() {}

// --- RadiobuttonGroup and RadiobuttonWidget ---
RadiobuttonGroup::RadiobuttonGroup(GuiObject *boss, uint32 cmd) : CommandSender(boss), _value(-1), _cmd(cmd) {}
void RadiobuttonGroup::setValue(int state) { _value = state; }
void RadiobuttonGroup::setEnabled(bool /*ena*/) {}

RadiobuttonWidget::RadiobuttonWidget(GuiObject *boss, int x, int y, int w, int h, bool scale, RadiobuttonGroup *group, int value, const Common::U32String &label, const Common::U32String &tooltip, uint8 hotkey)
	: ButtonWidget(boss, x, y, w, h, scale, label, tooltip, 0, hotkey), _state(false), _spacing(0), _value(value), _group(group) {}
RadiobuttonWidget::RadiobuttonWidget(GuiObject *boss, int x, int y, int w, int h, RadiobuttonGroup *group, int value, const Common::U32String &label, const Common::U32String &tooltip, uint8 hotkey)
	: ButtonWidget(boss, x, y, w, h, label, tooltip, 0, hotkey), _state(false), _spacing(0), _value(value), _group(group) {}
RadiobuttonWidget::RadiobuttonWidget(GuiObject *boss, const Common::String &name, RadiobuttonGroup *group, int value, const Common::U32String &label, const Common::U32String &tooltip, uint8 hotkey)
	: ButtonWidget(boss, name, label, tooltip, 0, hotkey), _state(false), _spacing(0), _value(value), _group(group) {}
void RadiobuttonWidget::handleMouseUp(int /*x*/, int /*y*/, int /*button*/, int /*clickCount*/) {}
void RadiobuttonWidget::setState(bool state, bool setGroup) {
	_state = state;
	if (setGroup && state && _group)
		_group->setValue(_value);
}
void RadiobuttonWidget::drawWidget() {}

// --- SliderWidget ---
SliderWidget::SliderWidget(GuiObject *boss, int x, int y, int w, int h, bool scale, const Common::U32String &tooltip, uint32 cmd)
	: Widget(boss, x, y, w, h, scale, tooltip), CommandSender(boss), _cmd(cmd), _value(0), _oldValue(0), _valueMin(0), _valueMax(100), _isDragging(false), _labelWidth(0) {}
SliderWidget::SliderWidget(GuiObject *boss, int x, int y, int w, int h, const Common::U32String &tooltip, uint32 cmd)
	: Widget(boss, x, y, w, h, tooltip), CommandSender(boss), _cmd(cmd), _value(0), _oldValue(0), _valueMin(0), _valueMax(100), _isDragging(false), _labelWidth(0) {}
SliderWidget::SliderWidget(GuiObject *boss, const Common::String &name, const Common::U32String &tooltip, uint32 cmd)
	: Widget(boss, name, tooltip), CommandSender(boss), _cmd(cmd), _value(0), _oldValue(0), _valueMin(0), _valueMax(100), _isDragging(false), _labelWidth(0) {}
void SliderWidget::handleMouseMoved(int /*x*/, int /*y*/, int /*button*/) {}
void SliderWidget::handleMouseDown(int /*x*/, int /*y*/, int /*button*/, int /*clickCount*/) {}
void SliderWidget::handleMouseUp(int /*x*/, int /*y*/, int /*button*/, int /*clickCount*/) {}
void SliderWidget::handleMouseWheel(int /*x*/, int /*y*/, int /*direction*/) {}
void SliderWidget::drawWidget() {}
int SliderWidget::valueToPos(int /*value*/) { return 0; }
int SliderWidget::posToValue(int /*pos*/) { return 0; }
int SliderWidget::valueToBarWidth(int /*value*/) { return 0; }

// --- PopUpWidget stub ---
PopUpWidget::PopUpWidget(GuiObject *boss, const Common::String &name, const Common::U32String &tooltip, uint32 cmd)
	: Widget(boss, name, tooltip), CommandSender(boss), _selectedItem(-1), _leftPadding(0), _rightPadding(0), _cmd(cmd) {}
PopUpWidget::PopUpWidget(GuiObject *boss, int x, int y, int w, int h, const Common::U32String &tooltip, uint32 cmd)
	: Widget(boss, x, y, w, h, tooltip), CommandSender(boss), _selectedItem(-1), _leftPadding(0), _rightPadding(0), _cmd(cmd) {}
void PopUpWidget::appendEntry(const Common::U32String &entry, uint32 tag) {
	Entry e;
	e.name = entry;
	e.tag = tag;
	_entries.push_back(e);
}
void PopUpWidget::appendEntry(const Common::String &entry, uint32 tag) {
	appendEntry(Common::U32String(entry), tag);
}
void PopUpWidget::clearEntries() {
	_entries.clear();
	_selectedItem = -1;
}
void PopUpWidget::setSelected(int item) {
	if (item >= 0 && item < static_cast<int>(_entries.size())) {
		_selectedItem = item;
	} else {
		_selectedItem = -1;
	}
}
void PopUpWidget::setSelectedTag(uint32 tag) {
	for (uint i = 0; i < _entries.size(); ++i) {
		if (_entries[i].tag == tag) {
			_selectedItem = static_cast<int>(i);
			return;
		}
	}
	_selectedItem = -1;
}
void PopUpWidget::handleMouseDown(int /*x*/, int /*y*/, int /*button*/, int /*clickCount*/) {}
void PopUpWidget::handleMouseWheel(int /*x*/, int /*y*/, int /*direction*/) {}
void PopUpWidget::reflowLayout() {}
void PopUpWidget::drawWidget() {}

// --- EditableWidget stubs ---
EditableWidget::EditableWidget(GuiObject *boss, int x, int y, int w, int h, bool scale, const Common::U32String &tooltip, uint32 cmd)
	: Widget(boss, x, y, w, h, scale, tooltip), CommandSender(boss), _cmd(cmd), _caretVisible(false), _caretTime(0), _caretPos(0), _caretInverse(false), _editScrollOffset(0), _selCaretPos(0), _selOffset(0), _shiftPressed(false), _isDragging(false), _disableSelection(false), _align(Graphics::kTextAlignLeft), _drawAlign(Graphics::kTextAlignLeft), _font(ThemeEngine::kFontStyleNormal), _inversion(ThemeEngine::kTextInversionNone) {}
EditableWidget::EditableWidget(GuiObject *boss, int x, int y, int w, int h, const Common::U32String &tooltip, uint32 cmd)
	: Widget(boss, x, y, w, h, tooltip), CommandSender(boss), _cmd(cmd), _caretVisible(false), _caretTime(0), _caretPos(0), _caretInverse(false), _editScrollOffset(0), _selCaretPos(0), _selOffset(0), _shiftPressed(false), _isDragging(false), _disableSelection(false), _align(Graphics::kTextAlignLeft), _drawAlign(Graphics::kTextAlignLeft), _font(ThemeEngine::kFontStyleNormal), _inversion(ThemeEngine::kTextInversionNone) {}
EditableWidget::EditableWidget(GuiObject *boss, const Common::String &name, const Common::U32String &tooltip, uint32 cmd)
	: Widget(boss, name, tooltip), CommandSender(boss), _cmd(cmd), _caretVisible(false), _caretTime(0), _caretPos(0), _caretInverse(false), _editScrollOffset(0), _selCaretPos(0), _selOffset(0), _shiftPressed(false), _isDragging(false), _disableSelection(false), _align(Graphics::kTextAlignLeft), _drawAlign(Graphics::kTextAlignLeft), _font(ThemeEngine::kFontStyleNormal), _inversion(ThemeEngine::kTextInversionNone) {}
EditableWidget::~EditableWidget() {}
void EditableWidget::init() {}
void EditableWidget::setEditString(const Common::U32String &str) { _editString = str; }
void EditableWidget::handleTickle() {}
void EditableWidget::handleMouseDown(int /*x*/, int /*y*/, int /*button*/, int /*clickCount*/) {}
void EditableWidget::handleMouseUp(int /*x*/, int /*y*/, int /*button*/, int /*clickCount*/) {}
void EditableWidget::handleMouseMoved(int /*x*/, int /*y*/, int /*button*/) {}
bool EditableWidget::handleKeyDown(Common::KeyState /*state*/) { return false; }
bool EditableWidget::handleKeyUp(Common::KeyState /*state*/) { return false; }
void EditableWidget::handleOtherEvent(const Common::Event & /*evt*/) {}
void EditableWidget::reflowLayout() {}
void EditableWidget::moveCaretToStart(bool /*shiftPressed*/) {}
void EditableWidget::moveCaretToEnd(bool /*shiftPressed*/) {}
bool EditableWidget::setCaretPos(int newPos) {
	_caretPos = newPos;
	return true;
}
void EditableWidget::setSelectionOffset(int newOffset) { _selOffset = newOffset; }
void EditableWidget::drawWidget() {}
int EditableWidget::getCaretOffset() const { return 0; }
int EditableWidget::getSelectionCarretOffset() const { return 0; }
void EditableWidget::drawCaret(bool /*erase*/, bool /*useRelativeCoordinates*/) {}
bool EditableWidget::adjustOffset() { return false; }
void EditableWidget::makeCaretVisible() {}
void EditableWidget::defaultKeyDownHandler(Common::KeyState & /*state*/, bool &dirty, bool &forcecaret, bool &handled) {
	dirty = false;
	forcecaret = false;
	handled = false;
}
bool EditableWidget::isCharAllowed(Common::u32char_type_t /*c*/) const { return true; }
bool EditableWidget::tryInsertChar(Common::u32char_type_t /*c*/, int /*pos*/) { return true; }
int EditableWidget::caretVisualPos(int logicalPos) const { return logicalPos; }
int EditableWidget::caretLogicalPos() const { return _caretPos; }
void EditableWidget::clearSelection() { _selOffset = 0; }

// --- EditTextWidget stubs ---
EditTextWidget::EditTextWidget(GuiObject *boss, int x, int y, int w, int h, bool scale, const Common::U32String &text, const Common::U32String &tooltip, uint32 cmd, uint32 finishCmd, ThemeEngine::FontStyle font)
	: EditableWidget(boss, x, y, w, h, scale, tooltip, cmd), _leftPadding(0), _rightPadding(0), _finishCmd(finishCmd) {
	_editString = text;
	_backupString = text;
	_font = font;
}
EditTextWidget::EditTextWidget(GuiObject *boss, int x, int y, int w, int h, const Common::U32String &text, const Common::U32String &tooltip, uint32 cmd, uint32 finishCmd, ThemeEngine::FontStyle font)
	: EditableWidget(boss, x, y, w, h, tooltip, cmd), _leftPadding(0), _rightPadding(0), _finishCmd(finishCmd) {
	_editString = text;
	_backupString = text;
	_font = font;
}
EditTextWidget::EditTextWidget(GuiObject *boss, const Common::String &name, const Common::U32String &text, const Common::U32String &tooltip, uint32 cmd, uint32 finishCmd, ThemeEngine::FontStyle font)
	: EditableWidget(boss, name, tooltip, cmd), _leftPadding(0), _rightPadding(0), _finishCmd(finishCmd) {
	_editString = text;
	_backupString = text;
	_font = font;
}
void EditTextWidget::setEditString(const Common::U32String &str) {
	EditableWidget::setEditString(str);
	_backupString = str;
}
void EditTextWidget::reflowLayout() {}
void EditTextWidget::drawWidget() {}
void EditTextWidget::receivedFocusWidget() {}
void EditTextWidget::lostFocusWidget() {}
void EditTextWidget::startEditMode() {}
void EditTextWidget::endEditMode() {}
void EditTextWidget::abortEditMode() {}
Common::Rect EditTextWidget::getEditRect() const { return Common::Rect(); }

// --- ContainerWidget ---
ContainerWidget::ContainerWidget(GuiObject *boss, int x, int y, int w, int h, bool scale)
	: Widget(boss, x, y, w, h, scale), _backgroundType(ThemeEngine::kWidgetBackgroundNo) {}
ContainerWidget::ContainerWidget(GuiObject *boss, const Common::String &name)
	: Widget(boss, name), _backgroundType(ThemeEngine::kWidgetBackgroundNo) {}
ContainerWidget::~ContainerWidget() {}
bool ContainerWidget::containsWidget(Widget *w) const { return Widget::containsWidgetInChain(_firstWidget, w); }
Widget *ContainerWidget::findWidget(int x, int y) { return Widget::findWidgetInChain(_firstWidget, x, y); }
void ContainerWidget::removeWidget(Widget *widget) { GuiObject::removeWidget(widget); }
void ContainerWidget::setBackgroundType(ThemeEngine::WidgetBackground backgroundType) { _backgroundType = backgroundType; }
void ContainerWidget::drawWidget() {}

// --- OptionsContainerWidget ---
OptionsContainerWidget::OptionsContainerWidget(GuiObject *boss, const Common::String &name, const Common::String &dialogLayout, const Common::String &domain)
	: Widget(boss, name), _domain(domain), _dialogLayout(dialogLayout), _parentDialog(nullptr) {}
OptionsContainerWidget::~OptionsContainerWidget() {}
void OptionsContainerWidget::reflowLayout() {}
Common::Rect OptionsContainerWidget::getClipRect() const { return Common::Rect(); }
bool OptionsContainerWidget::containsWidget(Widget *widget) const { return Widget::containsWidgetInChain(_firstWidget, widget); }
Widget *OptionsContainerWidget::findWidget(int x, int y) { return Widget::findWidgetInChain(_firstWidget, x, y); }
void OptionsContainerWidget::removeWidget(Widget *widget) { GuiObject::removeWidget(widget); }

// --- TabWidget stubs ---
TabWidget::TabWidget(GuiObject *boss, int x, int y, int w, int h, ThemeEngine::TextAlignVertical alignV)
	: Widget(boss, x, y, w, h),
	  _activeTab(-1),
	  _firstVisibleTab(0),
	  _lastVisibleTab(0),
	  _tabHeight(16),
	  _minTabWidth(40),
	  _titleSpacing(2),
	  _alignV(alignV),
	  _bodyRP(0),
	  _bodyTP(0),
	  _bodyLP(0),
	  _bodyBP(0),
	  _bodyBackgroundType(ThemeEngine::kDialogBackgroundDefault),
	  _titleVPad(2),
	  _butRP(0),
	  _butTP(0),
	  _butW(10),
	  _butH(10),
	  _navLeft(nullptr),
	  _navRight(nullptr),
	  _navButtonsVisible(false),
	  _lastRead(-1) {}

TabWidget::TabWidget(GuiObject *boss, const Common::String &name, ThemeEngine::TextAlignVertical alignV)
	: Widget(boss, name),
	  _activeTab(-1),
	  _firstVisibleTab(0),
	  _lastVisibleTab(0),
	  _tabHeight(16),
	  _minTabWidth(40),
	  _titleSpacing(2),
	  _alignV(alignV),
	  _bodyRP(0),
	  _bodyTP(0),
	  _bodyLP(0),
	  _bodyBP(0),
	  _bodyBackgroundType(ThemeEngine::kDialogBackgroundDefault),
	  _titleVPad(2),
	  _butRP(0),
	  _butTP(0),
	  _butW(10),
	  _butH(10),
	  _navLeft(nullptr),
	  _navRight(nullptr),
	  _navButtonsVisible(false),
	  _lastRead(-1) {}

TabWidget::~TabWidget() {
	_firstWidget = nullptr;
	for (uint i = 0; i < _tabs.size(); ++i) {
		delete _tabs[i].firstWidget;
		_tabs[i].firstWidget = nullptr;
	}
	_tabs.clear();
}
void TabWidget::init() {}
void TabWidget::recalc() {}
int TabWidget::addTab(const Common::U32String &title, const Common::String &dialogName) {
	if (_activeTab >= 0 && _activeTab < static_cast<int>(_tabs.size())) {
		_tabs[_activeTab].firstWidget = _firstWidget;
	}
	Tab newTab;
	newTab.title = title;
	newTab.dialogName = dialogName;
	newTab.firstWidget = nullptr;
	newTab._tabWidth = _minTabWidth;
	_tabs.push_back(newTab);
	int newId = static_cast<int>(_tabs.size()) - 1;
	setActiveTab(newId);
	return newId;
}
void TabWidget::removeTab(int tabID) {
	if (tabID < 0 || tabID >= static_cast<int>(_tabs.size()))
		return;
	if (tabID == _activeTab)
		_firstWidget = nullptr;
	delete _tabs[tabID].firstWidget;
	_tabs.remove_at(tabID);
	if (_tabs.empty()) {
		_activeTab = -1;
		_firstWidget = nullptr;
	} else {
		if (_activeTab >= static_cast<int>(_tabs.size()))
			_activeTab = static_cast<int>(_tabs.size()) - 1;
		_firstWidget = _tabs[_activeTab].firstWidget;
	}
}
void TabWidget::setActiveTab(int tabID) {
	if (tabID < 0 || tabID >= static_cast<int>(_tabs.size()))
		return;
	if (_activeTab >= 0 && _activeTab < static_cast<int>(_tabs.size())) {
		_tabs[_activeTab].firstWidget = _firstWidget;
	}
	_activeTab = tabID;
	_firstWidget = _tabs[tabID].firstWidget;
}
int TabWidget::getTabCount() { return static_cast<int>(_tabs.size()); }
void TabWidget::handleMouseDown(int /*x*/, int /*y*/, int /*button*/, int /*clickCount*/) {}
void TabWidget::handleMouseMoved(int /*x*/, int /*y*/, int /*button*/) {}
bool TabWidget::handleKeyDown(Common::KeyState /*state*/) { return false; }
void TabWidget::handleMouseWheel(int /*x*/, int /*y*/, int /*direction*/) {}
void TabWidget::handleCommand(CommandSender * /*sender*/, uint32 /*cmd*/, uint32 /*data*/) {}
int TabWidget::getFirstVisible() const { return _firstVisibleTab; }
void TabWidget::setFirstVisible(int tabID, bool /*adjustIfRoom*/) { _firstVisibleTab = tabID; }
bool TabWidget::containsWidget(Widget *w) const {
	for (uint i = 0; i < _tabs.size(); ++i) {
		if (Widget::containsWidgetInChain(_tabs[i].firstWidget, w))
			return true;
	}
	return false;
}
void TabWidget::reflowLayout() {}
void TabWidget::draw() {}
void TabWidget::markAsDirty() {}
int16 TabWidget::getChildY() const { return static_cast<int16>(getAbsY() + _tabHeight); }
uint16 TabWidget::getHeight() const { return _h; }
void TabWidget::drawWidget() {}
Widget *TabWidget::findWidget(int x, int y) { return Widget::findWidgetInChain(_firstWidget, x, y); }
void TabWidget::adjustTabs(int /*value*/) {}
void TabWidget::computeLastVisibleTab(bool /*adjustFirstIfRoom*/) {}

// --- ListWidget stubs ---
ListWidget::ListWidget(Dialog *boss, const Common::String &name, const Common::U32String &tooltip, uint32 cmd)
	: EditableWidget(boss, name, tooltip, cmd),
	  _editable(false),
	  _editMode(false),
	  _numberingMode(kListNumberingOff),
	  _currentPos(0),
	  _entriesPerPage(10),
	  _selectedItem(-1),
	  _multiSelectEnabled(false),
	  _scrollBar(nullptr),
	  _currentKeyDown(0),
	  _scrollPos(0.0f),
	  _fluidScroller(nullptr),
	  _wasAnimating(false),
	  _isMouseDown(false),
	  _isDragging(false),
	  _dragStartY(0),
	  _dragLastY(0),
	  _quickSelectTime(0),
	  _hlLeftPadding(0),
	  _hlRightPadding(0),
	  _leftPadding(0),
	  _rightPadding(0),
	  _topPadding(0),
	  _bottomPadding(0),
	  _itemSpacing(0),
	  _scrollBarWidth(0),
	  _quickSelect(false),
	  _dictionarySelect(false),
	  _cmd(cmd),
	  _editColor(ThemeEngine::kFontColorNormal),
	  _lastRead(-1),
	  _filterMatcher(nullptr),
	  _filterMatcherArg(nullptr),
	  _lastSelectionStartItem(-1) {}

ListWidget::ListWidget(Dialog *boss, int x, int y, int w, int h, bool scale, const Common::U32String &tooltip, uint32 cmd)
	: EditableWidget(boss, x, y, w, h, scale, tooltip, cmd),
	  _editable(false),
	  _editMode(false),
	  _numberingMode(kListNumberingOff),
	  _currentPos(0),
	  _entriesPerPage(10),
	  _selectedItem(-1),
	  _multiSelectEnabled(false),
	  _scrollBar(nullptr),
	  _currentKeyDown(0),
	  _scrollPos(0.0f),
	  _fluidScroller(nullptr),
	  _wasAnimating(false),
	  _isMouseDown(false),
	  _isDragging(false),
	  _dragStartY(0),
	  _dragLastY(0),
	  _quickSelectTime(0),
	  _hlLeftPadding(0),
	  _hlRightPadding(0),
	  _leftPadding(0),
	  _rightPadding(0),
	  _topPadding(0),
	  _bottomPadding(0),
	  _itemSpacing(0),
	  _scrollBarWidth(0),
	  _quickSelect(false),
	  _dictionarySelect(false),
	  _cmd(cmd),
	  _editColor(ThemeEngine::kFontColorNormal),
	  _lastRead(-1),
	  _filterMatcher(nullptr),
	  _filterMatcherArg(nullptr),
	  _lastSelectionStartItem(-1) {}

ListWidget::ListWidget(Dialog *boss, int x, int y, int w, int h, const Common::U32String &tooltip, uint32 cmd)
	: EditableWidget(boss, x, y, w, h, tooltip, cmd),
	  _editable(false),
	  _editMode(false),
	  _numberingMode(kListNumberingOff),
	  _currentPos(0),
	  _entriesPerPage(10),
	  _selectedItem(-1),
	  _multiSelectEnabled(false),
	  _scrollBar(nullptr),
	  _currentKeyDown(0),
	  _scrollPos(0.0f),
	  _fluidScroller(nullptr),
	  _wasAnimating(false),
	  _isMouseDown(false),
	  _isDragging(false),
	  _dragStartY(0),
	  _dragLastY(0),
	  _quickSelectTime(0),
	  _hlLeftPadding(0),
	  _hlRightPadding(0),
	  _leftPadding(0),
	  _rightPadding(0),
	  _topPadding(0),
	  _bottomPadding(0),
	  _itemSpacing(0),
	  _scrollBarWidth(0),
	  _quickSelect(false),
	  _dictionarySelect(false),
	  _cmd(cmd),
	  _editColor(ThemeEngine::kFontColorNormal),
	  _lastRead(-1),
	  _filterMatcher(nullptr),
	  _filterMatcherArg(nullptr),
	  _lastSelectionStartItem(-1) {}

ListWidget::~ListWidget() {}
void ListWidget::setList(const Common::U32StringArray &list) {
	_list = list;
	_cleanedList = list;
	_dataList.clear();
	_listIndex.clear();
	for (uint i = 0; i < list.size(); ++i) {
		_dataList.push_back(ListData(list[i], list[i]));
		_listIndex.push_back(static_cast<int>(i));
	}
	_selectedItem = -1;
	_selectedItems.clear();
	_selectedItems.resize(list.size(), false);
}
Common::U32String ListWidget::getThemeColor(byte /*r*/, byte /*g*/, byte /*b*/) { return Common::U32String(); }
Common::U32String ListWidget::getThemeColor(ThemeEngine::FontColor /*color*/) { return Common::U32String(); }
ThemeEngine::FontColor ListWidget::getThemeColor(const Common::U32String & /*color*/) { return ThemeEngine::kFontColorNormal; }
Common::U32String ListWidget::stripGUIformatting(const Common::U32String &str) { return str; }
Common::U32String ListWidget::escapeString(const Common::U32String &str) { return str; }
bool ListWidget::containsWidget(Widget *) const { return false; }
Widget *ListWidget::findWidget(int /*x*/, int /*y*/) { return nullptr; }
void ListWidget::append(const Common::String &s) {
	Common::U32String u(s);
	int idx = static_cast<int>(_list.size());
	_list.push_back(u);
	_cleanedList.push_back(u);
	_dataList.push_back(ListData(u, u));
	_listIndex.push_back(idx);
	_selectedItems.push_back(false);
}
void ListWidget::setSelected(int item) {
	if (item >= -1 && item < static_cast<int>(_list.size())) {
		_selectedItem = item;
	} else {
		_selectedItem = -1;
	}
}
int ListWidget::getVisualPos(int dataIndex) const { return dataIndex; }
bool ListWidget::isItemSelected(int item) const {
	return (item >= 0 && item < static_cast<int>(_selectedItems.size())) ? _selectedItems[item] : false;
}
void ListWidget::markSelectedItem(int item, bool state) {
	if (item >= 0 && item < static_cast<int>(_selectedItems.size()))
		_selectedItems[item] = state;
}
void ListWidget::clearSelection() {
	for (uint i = 0; i < _selectedItems.size(); ++i)
		_selectedItems[i] = false;
}
void ListWidget::selectItemRange(int from, int to) {
	if (from > to) {
		int tmp = from;
		from = to;
		to = tmp;
	}
	for (int i = from; i <= to; ++i)
		markSelectedItem(i, true);
}
void ListWidget::scrollTo(int /*item*/) {}
void ListWidget::scrollToEnd() {}
void ListWidget::setFilter(const Common::U32String &filter, bool /*redraw*/) { _filter = filter; }
void ListWidget::applyScrollPos() {}
void ListWidget::startEditMode() {}
void ListWidget::endEditMode() {}
void ListWidget::handleTickle() {}
void ListWidget::handleMouseDown(int /*x*/, int /*y*/, int /*button*/, int /*clickCount*/) {}
void ListWidget::handleMouseUp(int /*x*/, int /*y*/, int /*button*/, int /*clickCount*/) {}
void ListWidget::handleMouseWheel(int /*x*/, int /*y*/, int /*direction*/) {}
void ListWidget::handleMouseMoved(int /*x*/, int /*y*/, int /*button*/) {}
void ListWidget::handleMouseLeft(int /*button*/) {}
bool ListWidget::handleKeyDown(Common::KeyState /*state*/) { return false; }
bool ListWidget::handleKeyUp(Common::KeyState /*state*/) { return false; }
void ListWidget::handleCommand(CommandSender * /*sender*/, uint32 /*cmd*/, uint32 /*data*/) {}
void ListWidget::reflowLayout() {}
void ListWidget::drawWidget() {}
void ListWidget::abortEditMode() {}
Common::Rect ListWidget::getEditRect() const { return Common::Rect(); }
int ListWidget::getCaretOffset() const { return 0; }
void ListWidget::receivedFocusWidget() {}
void ListWidget::lostFocusWidget() {}

// --- ScrollContainerWidget stubs ---
ScrollContainerWidget::ScrollContainerWidget(GuiObject *boss, int x, int y, int w, int h, uint32 reflowCmd)
	: Widget(boss, x, y, w, h), CommandSender(boss), _verticalScroll(nullptr), _scrolledX(0), _scrolledY(0), _scrollbarWidth(0), _limitH(0), _reflowCmd(reflowCmd), _backgroundType(ThemeEngine::kWidgetBackgroundNo) {}
ScrollContainerWidget::ScrollContainerWidget(GuiObject *boss, const Common::String &name, const Common::String & /*dialogName*/, uint32 reflowCmd)
	: Widget(boss, name), CommandSender(boss), _verticalScroll(nullptr), _scrolledX(0), _scrolledY(0), _scrollbarWidth(0), _limitH(0), _reflowCmd(reflowCmd), _backgroundType(ThemeEngine::kWidgetBackgroundNo) {}
ScrollContainerWidget::~ScrollContainerWidget() {}
void ScrollContainerWidget::init() {}
void ScrollContainerWidget::handleCommand(CommandSender * /*sender*/, uint32 /*cmd*/, uint32 /*data*/) {}
void ScrollContainerWidget::reflowLayout() {}
void ScrollContainerWidget::setBackgroundType(ThemeEngine::WidgetBackground bg) { _backgroundType = bg; }
bool ScrollContainerWidget::containsWidget(Widget *w) const { return Widget::containsWidgetInChain(_firstWidget, w); }
void ScrollContainerWidget::handleMouseWheel(int /*x*/, int /*y*/, int /*direction*/) {}
void ScrollContainerWidget::handleMouseDown(int /*x*/, int /*y*/, int /*button*/, int /*clickCount*/) {}
void ScrollContainerWidget::handleMouseUp(int /*x*/, int /*y*/, int /*button*/, int /*clickCount*/) {}
void ScrollContainerWidget::handleMouseMoved(int /*x*/, int /*y*/, int /*button*/) {}
void ScrollContainerWidget::handleTickle() {}
int16 ScrollContainerWidget::getChildX() const { return 0; }
int16 ScrollContainerWidget::getChildY() const { return 0; }
uint16 ScrollContainerWidget::getWidth() const { return _w; }
uint16 ScrollContainerWidget::getHeight() const { return _h; }
void ScrollContainerWidget::draw() {}
void ScrollContainerWidget::markAsDirty() {}
void ScrollContainerWidget::drawWidget() {}
Widget *ScrollContainerWidget::findWidget(int x, int y) { return Widget::findWidgetInChain(_firstWidget, x, y); }

// --- RichTextWidget stubs ---
RichTextWidget::RichTextWidget(GuiObject *boss, int x, int y, int w, int h, bool scale, const Common::U32String &text, const Common::U32String &tooltip)
	: Widget(boss, x, y, w, h, scale, tooltip), CommandSender(boss), _text(text), _verticalScroll(nullptr), _scrolledX(0), _scrolledY(0), _innerMargin(0), _scrollbarWidth(0), _limitH(0), _textWidth(0), _textHeight(0), _scrollPos(0.0f), _fluidScroller(nullptr), _isDragging(false) {}
RichTextWidget::RichTextWidget(GuiObject *boss, int x, int y, int w, int h, const Common::U32String &text, const Common::U32String &tooltip)
	: Widget(boss, x, y, w, h, tooltip), CommandSender(boss), _text(text), _verticalScroll(nullptr), _scrolledX(0), _scrolledY(0), _innerMargin(0), _scrollbarWidth(0), _limitH(0), _textWidth(0), _textHeight(0), _scrollPos(0.0f), _fluidScroller(nullptr), _isDragging(false) {}
RichTextWidget::RichTextWidget(GuiObject *boss, const Common::String &name, const Common::U32String &text, const Common::U32String &tooltip)
	: Widget(boss, name, tooltip), CommandSender(boss), _text(text), _verticalScroll(nullptr), _scrolledX(0), _scrolledY(0), _innerMargin(0), _scrollbarWidth(0), _limitH(0), _textWidth(0), _textHeight(0), _scrollPos(0.0f), _fluidScroller(nullptr), _isDragging(false) {}
RichTextWidget::~RichTextWidget() {}
void RichTextWidget::reflowLayout() {}
void RichTextWidget::draw() {}
void RichTextWidget::handleCommand(CommandSender * /*sender*/, uint32 /*cmd*/, uint32 /*data*/) {}
void RichTextWidget::handleMouseWheel(int /*x*/, int /*y*/, int /*direction*/) {}
void RichTextWidget::handleMouseDown(int /*x*/, int /*y*/, int /*button*/, int /*clickCount*/) {}
void RichTextWidget::handleMouseUp(int /*x*/, int /*y*/, int /*button*/, int /*clickCount*/) {}
void RichTextWidget::handleMouseMoved(int /*x*/, int /*y*/, int /*button*/) {}
void RichTextWidget::handleTickle() {}
void RichTextWidget::handleTooltipUpdate(int /*x*/, int /*y*/) {}
void RichTextWidget::markAsDirty() {}
bool RichTextWidget::containsWidget(Widget *) const { return false; }
void RichTextWidget::init() {}
void RichTextWidget::recalc() {}
void RichTextWidget::applyScrollPos() {}
void RichTextWidget::drawWidget() {}
void RichTextWidget::createWidget() {}
void RichTextWidget::ensureWidget() {}
Widget *RichTextWidget::findWidget(int /*x*/, int /*y*/) { return nullptr; }

// --- Upstream ScummVM GUI virtual method additions ---
void Dialog::registerTickleWidget(Widget *widget) { _tickleWidget = widget; }
void Dialog::unregisterTickleWidget(Widget *widget) {
	if (_tickleWidget == widget)
		_tickleWidget = nullptr;
}
Common::U32String ButtonWidget::getSpokenDescription() const { return _label; }
Common::U32String CheckboxWidget::getSpokenDescription() const { return _label; }
Common::U32String RadiobuttonWidget::getSpokenDescription() const { return _label; }
Common::U32String SliderWidget::getSpokenDescription() const { return Common::U32String(); }
Common::U32String EditTextWidget::getSpokenDescription() const { return _editString; }
Common::U32String ListWidget::getSpokenDescription() const { return Common::U32String(); }
void ListWidget::cancelDrag() {}
void ListWidget::cancelTickle() {}
Common::U32String PopUpWidget::getSpokenDescription() const { return Common::U32String(); }
void RichTextWidget::cancelDrag() {}
void RichTextWidget::cancelTickle() {}
bool ScrollContainerWidget::handleDragHook(Widget * /*w*/, int /*x*/, int /*y*/, int /*dx*/, int /*dy*/) { return false; }
void ScrollContainerWidget::cancelDrag() {}
void ScrollContainerWidget::cancelTickle() {}
Common::U32String TabWidget::getSpokenDescription() const { return Common::U32String(); }

} // namespace GUI
