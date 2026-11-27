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

#include "backends/stammvm/stammvm_launcher_dialog.h"
#include "backends/stammvm/system_stammvm.h"
#include "common/array.h"
#include "common/debug.h"
#include "common/error.h"
#include "common/events.h"
#include "common/keyboard.h"
#include "common/path.h"
#include "common/singleton.h"
#include "common/str.h"
#include "common/system.h"
#include "common/textconsole.h"
#include "common/ustr.h"
#include "engines/dialogs.h"
#include "engines/metaengine.h"
#include "graphics/font.h"
#include "graphics/managed_surface.h"
#include "gui/ThemeEngine.h"
#include "gui/about.h"
#include "gui/browser.h"
#include "gui/chooser.h"
#include "gui/console.h"
#include "gui/dump-all-dialogs.h"
#include "gui/filebrowser-dialog.h"
#include "gui/gui-manager.h"
#include "gui/imagealbum-dialog.h"
#include "gui/launcher.h"
#include "gui/message.h"
#include "gui/options.h"
#include "gui/predictivedialog.h"
#include "gui/saveload.h"
#include "gui/textviewer.h"
#include "gui/unknown-game-dialog.h"
#include "gui/widget.h"
#include "gui/widgets/list.h"

#include <cstdarg>
#include <cstdint>
#include <cstring>
#include <string>

// Define GuiManager singleton instance for engines linking dialog stubs
template<>
GUI::GuiManager *Common::Singleton<GUI::GuiManager>::_singleton = nullptr;

// --- PredictiveDialog stub ---
namespace GUI {
PredictiveDialog::PredictiveDialog()
	: Dialog("Predictive"),
	  _mode(0),
	  _lastButton(kNoAct),
	  _userDictHasChanged(false),
	  _wordNumber(0),
	  _numMatchingWords(0),
	  _curTime(0),
	  _lastTime(0),
	  _lastPressedButton(kNoAct),
	  _curPressedButton(kNoAct),
	  _numMemory(0),
	  _navigationWithKeys(false),
	  _needRefresh(false),
	  _isPressed(false),
	  _editText(nullptr) {
	std::memset(_predictiveResult, 0, sizeof(_predictiveResult));
	std::memset(_temp, 0, sizeof(_temp));
	std::memset(_repeatcount, 0, sizeof(_repeatcount));
	std::memset(_memoryList, 0, sizeof(_memoryList));
	std::memset(_button, 0, sizeof(_button));
}
PredictiveDialog::~PredictiveDialog() {}
void PredictiveDialog::reflowLayout() {}
void PredictiveDialog::handleCommand(GUI::CommandSender * /*sender*/, uint32 /*cmd*/, uint32 /*data*/) {}
void PredictiveDialog::handleKeyUp(Common::KeyState /*state*/) {}
void PredictiveDialog::handleKeyDown(Common::KeyState /*state*/) {}
} // namespace GUI

// --- MainMenuDialog stub ---
MainMenuDialog::MainMenuDialog(Engine *engine)
	: GUI::Dialog("GlobalMenu"),
	  _engine(engine),
	  _logo(nullptr),
	  _returnToLauncherButton(new GUI::ButtonWidget(this, 0, 0, 10, 10, Common::U32String())),
	  _helpButton(new GUI::ButtonWidget(this, 0, 0, 10, 10, Common::U32String())),
	  _aboutDialog(nullptr),
	  _loadDialog(nullptr),
	  _saveDialog(nullptr) {}

MainMenuDialog::~MainMenuDialog() {
	// _returnToLauncherButton and _helpButton have boss == this and are deleted by ~GuiObject()
	_returnToLauncherButton = nullptr;
	_helpButton = nullptr;
	delete _aboutDialog;
	delete _loadDialog;
	delete _saveDialog;
}
void MainMenuDialog::handleCommand(GUI::CommandSender * /*sender*/, uint32 /*cmd*/, uint32 /*data*/) {}
void MainMenuDialog::reflowLayout() {}
void MainMenuDialog::save() {}
void MainMenuDialog::load() {}

namespace GUI {

class SaveLoadChooserDialog {
public:
	Common::String resultString;
};

// --- ConsoleDialog stub ---
ConsoleDialog::ConsoleDialog(float widthPercent, float heightPercent)
	: Dialog("Console"),
	  _linesInBuffer(kBufferSize / kCharsPerLine),
	  _pageWidth(kCharsPerLine - 2),
	  _linesPerPage(16),
	  _currentPos(0),
	  _scrollLine(15),
	  _firstLineInBuffer(0),
	  _promptStartPos(0),
	  _promptEndPos(0),
	  _caretVisible(false),
	  _caretTime(0),
	  _selectionTime(0),
	  _slideMode(kNoSlideMode),
	  _slideTime(0),
	  _scrollBar(nullptr),
	  _callbackProc(nullptr),
	  _callbackRefCon(nullptr),
	  _completionCallbackProc(nullptr),
	  _completionCallbackRefCon(nullptr),
	  _historySize(0),
	  _historyIndex(0),
	  _historyLine(0),
	  _widthPercent(widthPercent),
	  _heightPercent(heightPercent),
	  _leftPadding(0),
	  _rightPadding(0),
	  _topPadding(0),
	  _bottomPadding(0),
	  _isDragging(false),
	  _selBegin(-1),
	  _selEnd(-1),
	  _scrollDirection(0) {
	std::memset(_buffer, ' ', sizeof(_buffer));
}
ConsoleDialog::~ConsoleDialog() {}
void ConsoleDialog::slideUpAndClose() { close(); }
void ConsoleDialog::open() {}
void ConsoleDialog::close() {}
void ConsoleDialog::drawDialog(DrawLayer /*layerToDraw*/, bool /*resetClipping*/) {}
void ConsoleDialog::handleTickle() {}
void ConsoleDialog::reflowLayout() {}
void ConsoleDialog::handleMouseWheel(int /*x*/, int /*y*/, int /*direction*/) {}
void ConsoleDialog::handleKeyDown(Common::KeyState /*state*/) {}
void ConsoleDialog::handleCommand(CommandSender * /*sender*/, uint32 /*cmd*/, uint32 /*data*/) {}
void ConsoleDialog::handleOtherEvent(const Common::Event & /*evt*/) {}
void ConsoleDialog::handleMouseDown(int /*x*/, int /*y*/, int /*button*/, int /*clickCount*/) {}
void ConsoleDialog::handleMouseMoved(int /*x*/, int /*y*/, int /*button*/) {}
void ConsoleDialog::handleMouseUp(int /*x*/, int /*y*/, int /*button*/, int /*clickCount*/) {}
int ConsoleDialog::printFormat(int dummy, const char *format, ...) {
	va_list argptr;
	va_start(argptr, format);
	int count = vprintFormat(dummy, format, argptr);
	va_end(argptr);
	return count;
}
int ConsoleDialog::vprintFormat(int /*dummy*/, const char *format, va_list argptr) {
	Common::String buf = Common::String::vformat(format, argptr);
	debugN("%s", buf.c_str());
	return static_cast<int>(buf.size());
}
void ConsoleDialog::printChar(int c) {
	char ch[2] = {static_cast<char>(c), '\0'};
	debugN("%s", ch);
}
void ConsoleDialog::setPrompt(Common::String prompt) { _prompt = prompt; }
void ConsoleDialog::resetPrompt() {}
void ConsoleDialog::clearBuffer() { std::memset(_buffer, ' ', sizeof(_buffer)); }
void ConsoleDialog::init() {}
void ConsoleDialog::drawLine(int /*line*/) {}
void ConsoleDialog::drawCaret(bool /*erase*/) {}
void ConsoleDialog::printCharIntern(int /*c*/) {}
void ConsoleDialog::insertIntoPrompt(const char * /*str*/) {}
void ConsoleDialog::print(const char *str) {
	if (str)
		debugN("%s", str);
}
void ConsoleDialog::updateScrollBuffer() {}
void ConsoleDialog::scrollToCurrent() {}
Common::String ConsoleDialog::getUserInput() { return Common::String(); }
void ConsoleDialog::defaultKeyDownHandler(Common::KeyState & /*state*/) {}
void ConsoleDialog::specialKeys(Common::KeyCode /*keycode*/) {}
void ConsoleDialog::nextLine() {}
void ConsoleDialog::killChar() {}
void ConsoleDialog::killLine() {}
void ConsoleDialog::killLastWord() {}
void ConsoleDialog::loadHistory() {}
void ConsoleDialog::saveHistory() {}
void ConsoleDialog::addToHistory(const Common::String & /*str*/) {}
void ConsoleDialog::historyScroll(int /*direction*/) {}
bool ConsoleDialog::clampSelection(int & /*sel*/) { return false; }

// --- AboutDialog stub ---
AboutDialog::AboutDialog(bool /*dummy*/) : Dialog("About") {}
AboutDialog::~AboutDialog() {}
void AboutDialog::open() {}
void AboutDialog::close() {}
void AboutDialog::drawDialog(DrawLayer /*layer*/, bool /*redrawing*/) {}
void AboutDialog::handleTickle() {}
void AboutDialog::handleMouseDown(int /*x*/, int /*y*/, int /*button*/, int /*clickCount*/) {}
void AboutDialog::handleMouseUp(int /*x*/, int /*y*/, int /*button*/, int /*clickCount*/) {}
void AboutDialog::handleMouseMoved(int /*x*/, int /*y*/, int /*button*/) {}
void AboutDialog::handleMouseWheel(int /*x*/, int /*y*/, int /*direction*/) {}
void AboutDialog::handleKeyDown(Common::KeyState /*state*/) {}
void AboutDialog::handleKeyUp(Common::KeyState /*state*/) {}
void AboutDialog::handleCommand(CommandSender * /*sender*/, uint32 /*cmd*/, uint32 /*data*/) {}
void AboutDialog::reflowLayout() {}

// --- GuiManager stubs ---
GuiManager::GuiManager()
	: CommandSender(nullptr),
	  _launched(true),
	  _system(g_system),
	  _theme(new ThemeEngine("stub", ThemeEngine::kGfxDisabled)),
	  _redrawStatus(kRedrawDisabled),
	  _lastScreenChangeID(0),
	  _baseWidth(320),
	  _baseHeight(200),
	  _scaleFactor(1.0f),
	  _stateIsSaved(false),
	  _useStdCursor(false),
	  _useRTL(false),
	  _displayTopDialogOnly(false),
	  _iconsSetChanged(false),
	  _wm(nullptr),
	  _tooltip(nullptr),
	  _cursorAnimateCounter(0),
	  _cursorAnimateTimer(0) {
	std::memset(_cursor, 0, sizeof(_cursor));
}
GuiManager::~GuiManager() {
	delete _theme;
	_theme = nullptr;
}
void GuiManager::runLoop() {}
void GuiManager::exitLoop() {}
void GuiManager::processEvent(const Common::Event & /*event*/, Dialog *const /*activeDialog*/) {}
Common::Keymap *GuiManager::getKeymap() const { return nullptr; }
void GuiManager::initTextToSpeech() {}
void GuiManager::scheduleTopDialogRedraw() {}
void GuiManager::scheduleFullRedraw() {}
bool GuiManager::loadNewTheme(Common::String /*id*/, ThemeEngine::GraphicsMode /*gfx*/, bool /*force*/) { return true; }
void GuiManager::computeScaleFactor() {}
void GuiManager::setLanguageRTL() {}
bool GuiManager::checkScreenChange() { return false; }
void GuiManager::addToTrash(GuiObject *object, Dialog * /*parent*/) { delete object; }
void GuiManager::redrawFull() {}
void GuiManager::initIconsSet() {}
void GuiManager::displayTopDialogOnly(bool mode) { _displayTopDialogOnly = mode; }
Graphics::MacWindowManager *GuiManager::getWM() { return _wm; }
Dialog *GuiManager::getTopDialog() const { return _dialogStack.empty() ? nullptr : _dialogStack.top(); }
void GuiManager::printImage(const Graphics::ManagedSurface & /*surf*/) {}
void GuiManager::printImage(const Graphics::ManagedSurface & /*surf*/, bool /*defaultFitToPage*/, bool /*defaultCenter*/, PageOrientation /*defaultOrientation*/) {}

void displayErrorDialog(const Common::U32String &message) {
	warning("GUI Error Dialog: %s", message.encode().c_str());
}
void displayErrorDialog(const Common::String &message) {
	warning("GUI Error Dialog: %s", message.c_str());
}
void displayErrorDialog(const Common::Error &error, const Common::U32String &extra) {
	warning("GUI Error Dialog: %s (%s)", error.getDesc().c_str(), extra.encode().c_str());
}

// --- MessageDialog stubs ---
MessageDialog::MessageDialog(const Common::U32String &message, const Common::U32String & /*defaultButton*/,
							 const Common::U32String & /*altButton*/, Graphics::TextAlign textAlignment, const char *url,
							 const Common::U32String & /*urlButton*/)
	: Dialog("Message"), _url(url), _message(message), _alignment(textAlignment), _extraMessage(nullptr) {
	setResult(kMessageOK);
	warning("GUI::MessageDialog: %s", message.encode().c_str());
}

MessageDialog::MessageDialog(const Common::String &message, const Common::String & /*defaultButton*/,
							 const Common::String & /*altButton*/, Graphics::TextAlign alignment, const char *url)
	: Dialog("Message"), _url(url), _message(Common::U32String(message)), _alignment(alignment), _extraMessage(nullptr) {
	setResult(kMessageOK);
	warning("GUI::MessageDialog: %s", message.c_str());
}

MessageDialog::MessageDialog(const Common::U32String &message, const Common::U32String & /*defaultButton*/,
							 const Common::Array<Common::U32String> & /*buttons*/, Graphics::TextAlign textAlignment)
	: Dialog("Message"), _url(nullptr), _message(message), _alignment(textAlignment), _extraMessage(nullptr) {
	setResult(kMessageOK);
	warning("GUI::MessageDialog: %s", message.encode().c_str());
}

MessageDialog::MessageDialog(const Common::String &message)
	: Dialog("Message"), _url(nullptr), _message(Common::U32String(message)), _alignment(Graphics::kTextAlignCenter), _extraMessage(nullptr) {
	setResult(kMessageOK);
	warning("GUI::MessageDialog: %s", message.c_str());
}

MessageDialog::MessageDialog(const Common::U32String &message)
	: Dialog("Message"), _url(nullptr), _message(message), _alignment(Graphics::kTextAlignCenter), _extraMessage(nullptr) {
	setResult(kMessageOK);
	warning("GUI::MessageDialog: %s", message.encode().c_str());
}

void MessageDialog::handleCommand(CommandSender * /*sender*/, uint32 /*cmd*/, uint32 /*data*/) {}
void MessageDialog::reflowLayout() {}

// --- TimedMessageDialog stub ---
TimedMessageDialog::TimedMessageDialog(const Common::U32String &message, uint32 /*duration*/) : MessageDialog(message), _timer(0) {}
void TimedMessageDialog::handleTickle() {}

// --- CountdownMessageDialog stub ---
CountdownMessageDialog::CountdownMessageDialog(const Common::U32String &message, uint32 duration)
	: MessageDialog(message), _timer(duration), _startTime(0), _countdownMessage() {}
CountdownMessageDialog::CountdownMessageDialog(const Common::U32String &message, uint32 duration,
											   const Common::U32String &defaultButton, const Common::U32String &altButton,
											   Graphics::TextAlign alignment, const Common::U32String &countdownMessage)
	: MessageDialog(message, defaultButton, altButton, alignment), _timer(duration), _startTime(0), _countdownMessage(countdownMessage) {}
void CountdownMessageDialog::handleTickle() {}
void CountdownMessageDialog::updateCountdown() {}

// --- MessageDialogWithURL stub ---
MessageDialogWithURL::MessageDialogWithURL(const Common::U32String &message, const char *url)
	: MessageDialog(message, Common::U32String("OK"), Common::U32String(), Graphics::kTextAlignCenter, url) {}
MessageDialogWithURL::MessageDialogWithURL(const Common::String &message, const char *url)
	: MessageDialog(message, Common::String("OK"), Common::String(), Graphics::kTextAlignCenter, url) {}
MessageDialogWithURL::MessageDialogWithURL(const Common::U32String &message, const char *url, const Common::U32String &defaultButton, Graphics::TextAlign alignment)
	: MessageDialog(message, defaultButton, Common::U32String(), alignment, url) {}
MessageDialogWithURL::MessageDialogWithURL(const Common::String &message, const char *url, const char *defaultButton, Graphics::TextAlign alignment)
	: MessageDialog(message, Common::String(defaultButton ? defaultButton : "OK"), Common::String(), alignment, url) {}

// --- SaveLoadChooser bridge ---
SaveLoadChooser::SaveLoadChooser(bool isSave) : _impl(new SaveLoadChooserDialog()), _saveMode(isSave) {}
SaveLoadChooser::SaveLoadChooser(const Common::U32String &title, const Common::U32String &buttonLabel, bool isSave)
	: _impl(new SaveLoadChooserDialog()), _title(title), _buttonLabel(buttonLabel), _saveMode(isSave) {}
SaveLoadChooser::~SaveLoadChooser() {
	delete _impl;
}

int SaveLoadChooser::runModalWithCurrentTarget() {
	if (auto *sys = dynamic_cast<StammVM::OSystem_StammVM *>(g_system)) {
		std::string saveDesc;
		int slot = sys->requestModalDialog(_saveMode ? STAMMVM_MODAL_SAVE : STAMMVM_MODAL_LOAD, saveDesc);
		if (_impl) {
			if (saveDesc.empty() && slot >= 0) {
				_impl->resultString = createDefaultSaveDescription(slot);
			} else {
				_impl->resultString = saveDesc.c_str();
			}
		}
		return slot;
	}
	return -1;
}

int SaveLoadChooser::runModalWithMetaEngineAndTarget(const MetaEngine * /*engine*/, const Common::String & /*target*/) {
	return runModalWithCurrentTarget();
}

const Common::String SaveLoadChooser::getResultString() const {
	return _impl ? _impl->resultString : Common::String();
}

Common::String SaveLoadChooser::createDefaultSaveDescription(int slot) const {
	return Common::String::format("Save %d", slot);
}

void SaveLoadChooser::selectChooser(const MetaEngine * /*engine*/) {}

// --- ChooserDialog stubs ---
ChooserDialog::ChooserDialog(const Common::U32String & /*title*/, Common::String dialogId)
	: Dialog(dialogId), _list(nullptr), _chooseButton(nullptr) {
	setResult(-1);
}
void ChooserDialog::setList(const Common::Array<Common::U32String> &list) {
	if (_list)
		_list->setList(list);
}
void ChooserDialog::handleCommand(CommandSender * /*sender*/, uint32 /*cmd*/, uint32 /*data*/) {}

// --- UnknownGameDialog stub ---
UnknownGameDialog::UnknownGameDialog(const DetectedGame &detectedGame)
	: Dialog(0, 0, 0, 0),
	  _detectedGame(detectedGame),
	  _textContainer(nullptr),
	  _openBugTrackerUrlButton(nullptr),
	  _copyToClipboardButton(nullptr),
	  _closeButton(nullptr),
	  _addAnywayButton(nullptr) {}

void UnknownGameDialog::handleMouseWheel(int /*x*/, int /*y*/, int /*direction*/) {}
void UnknownGameDialog::rebuild() {}
void UnknownGameDialog::handleCommand(CommandSender * /*sender*/, uint32 /*cmd*/, uint32 /*data*/) {}
void UnknownGameDialog::reflowLayout() {}
Common::String UnknownGameDialog::generateBugtrackerURL() { return Common::String(); }
Common::String UnknownGameDialog::encodeUrlString(const Common::String & /*string*/) { return Common::String(); }

// --- OptionsDialog stubs ---
OptionsDialog::OptionsDialog(const Common::String &domain, int x, int y, int w, int h) : Dialog(x, y, w, h), _domain(domain), _soundFontButton(nullptr), _soundFont(nullptr), _soundFontClearButton(nullptr) {}
OptionsDialog::OptionsDialog(const Common::String &domain, const Common::String & /*name*/) : Dialog(0, 0, 0, 0), _domain(domain), _soundFontButton(nullptr), _soundFont(nullptr), _soundFontClearButton(nullptr) {}
OptionsDialog::~OptionsDialog() {}
void OptionsDialog::init() {}
void OptionsDialog::open() {}
void OptionsDialog::apply() {}
void OptionsDialog::close() {}
void OptionsDialog::handleCommand(CommandSender * /*sender*/, uint32 /*cmd*/, uint32 /*data*/) {}
void OptionsDialog::handleTickle() {}
void OptionsDialog::handleOtherEvent(const Common::Event & /*event*/) {}
void OptionsDialog::reflowLayout() {}
void OptionsDialog::build() {}
void OptionsDialog::clean() {}
void OptionsDialog::rebuild() {}
bool OptionsDialog::testGraphicsSettings() { return true; }
void OptionsDialog::addControlControls(GuiObject * /*boss*/, const Common::String & /*prefix*/) {}
void OptionsDialog::addKeyMapperControls(GuiObject * /*boss*/, const Common::String & /*prefix*/, const Common::Array<Common::Keymap *> & /*keymaps*/, const Common::String & /*domain*/) {}
void OptionsDialog::addAchievementsControls(GuiObject * /*boss*/, const Common::String & /*prefix*/) {}
void OptionsDialog::addStatisticsControls(GuiObject * /*boss*/, const Common::String & /*prefix*/) {}
void OptionsDialog::addGraphicControls(GuiObject * /*boss*/, const Common::String & /*prefix*/) {}
void OptionsDialog::addAudioControls(GuiObject * /*boss*/, const Common::String & /*prefix*/) {}
void OptionsDialog::addMIDIControls(GuiObject * /*boss*/, const Common::String & /*prefix*/) {}
void OptionsDialog::addMT32Controls(GuiObject * /*boss*/, const Common::String & /*prefix*/) {}
void OptionsDialog::setupGraphicsTab() {}

// --- ConfigDialog stub ---
ConfigDialog::ConfigDialog() : OptionsDialog("ConfigDialog", "GlobalConfig") {}
ConfigDialog::~ConfigDialog() {}
void ConfigDialog::build() {}
void ConfigDialog::apply() {}

// --- FileBrowserDialog stub ---
FileBrowserDialog::FileBrowserDialog(const char * /*title*/, const char * /*fileExtension*/, int mode, const char * /*fileMask*/, const char * /*initialFilename*/) : Dialog("FileBrowser"), _fileName(nullptr), _fileList(nullptr), _mode(mode) {}
void FileBrowserDialog::open() {}
void FileBrowserDialog::handleCommand(CommandSender * /*sender*/, uint32 /*cmd*/, uint32 /*data*/) {}
void FileBrowserDialog::updateListing() {}
void FileBrowserDialog::normalieFileName() {}
bool FileBrowserDialog::isProceedSave() { return true; }

// --- ImageAlbumDialog stubs ---
ImageAlbumImageSupplier::~ImageAlbumImageSupplier() {}
Dialog *createImageAlbumDialog(const Common::U32String & /*title*/, ImageAlbumImageSupplier * /*imageSupplier*/, uint /*initialSlot*/) { return nullptr; }

// --- TextViewerDialog stubs ---
TextViewerDialog::TextViewerDialog(const Common::Path &fname)
	: Dialog(0, 0, 0, 0), _scrollBar(nullptr), _closeButton(nullptr), _fname(fname) {}
TextViewerDialog::~TextViewerDialog() {}
void TextViewerDialog::destroy() {}
void TextViewerDialog::open() {}
void TextViewerDialog::drawDialog(DrawLayer /*layerToDraw*/, bool /*resetClipping*/) {}
void TextViewerDialog::handleMouseWheel(int /*x*/, int /*y*/, int /*direction*/) {}
void TextViewerDialog::handleKeyDown(Common::KeyState /*state*/) {}
void TextViewerDialog::handleCommand(CommandSender * /*sender*/, uint32 /*cmd*/, uint32 /*data*/) {}
bool TextViewerDialog::loadFile(const Common::Path & /*fname*/) { return false; }
void TextViewerDialog::reflowLayout() {}

// --- BrowserDialog stubs ---
BrowserDialog::BrowserDialog(const Common::U32String &title, bool dirBrowser)
	: Dialog(0, 0, 0, 0), _fileList(nullptr), _currentPath(nullptr), _showHidden(false), _showHiddenWidget(nullptr), _choice(), _title(title), _isDirBrowser(dirBrowser) {}
int BrowserDialog::runModal() { return -1; }
void BrowserDialog::open() {}
void BrowserDialog::handleCommand(CommandSender * /*sender*/, uint32 /*cmd*/, uint32 /*data*/) {}
void BrowserDialog::updateListing() {}

// --- ExtraGuiOptionsWidget stub (used by upstream MetaEngine::buildEngineOptionsWidget) ---
ExtraGuiOptionsWidget::ExtraGuiOptionsWidget(GuiObject *widgetsBoss, const Common::String &name, const Common::String &domain, const ExtraGuiOptions &options)
	: OptionsContainerWidget(widgetsBoss, name, "ExtraGuiOptionsDialog", domain), _options(options) {
	for (uint i = 0; i < _options.size(); ++i) {
		const ExtraGuiOption &opt = _options[i];
		auto *cb = new CheckboxWidget(widgetsBoss, name + "." + opt.configOption,
			Common::U32String(opt.label ? opt.label : ""),
			Common::U32String(opt.tooltip ? opt.tooltip : ""));
		_checkboxes.push_back(cb);
	}
}
ExtraGuiOptionsWidget::~ExtraGuiOptionsWidget() {}
void ExtraGuiOptionsWidget::handleCommand(GUI::CommandSender * /*sender*/, uint32 /*cmd*/, uint32 /*data*/) {}
void ExtraGuiOptionsWidget::load() {
	for (uint i = 0; i < _options.size() && i < _checkboxes.size(); ++i) {
		_checkboxes[i]->setState(_options[i].defaultState);
	}
}
bool ExtraGuiOptionsWidget::save() { return true; }
void ExtraGuiOptionsWidget::defineLayout(ThemeEval & /*layouts*/, const Common::String & /*layoutName*/, const Common::String & /*overlayedLayout*/) const {}

// --- LauncherChooser & dumpAllDialogs stubs (allows upstream base/main.cpp to remain untouched) ---
LauncherChooser::LauncherChooser() : _impl(nullptr) {}
LauncherChooser::~LauncherChooser() {}
int LauncherChooser::runModal() {
	StammVM::StammVMLauncherDialog dlg;
	return dlg.runModal();
}
void LauncherChooser::selectLauncher() {}
void dumpAllDialogs(const Common::String & /*message*/) {}

} // namespace GUI
