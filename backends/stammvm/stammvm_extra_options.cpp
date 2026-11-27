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

#include "backends/stammvm/stammvm_extra_options.h"

#include "backends/stammvm/session_data_paths.h"
#include "base/plugins.h"
#include "common/config-manager.h"
#include "common/fs.h"
#include "common/gui_options.h"
#include "common/path.h"
#include "common/str.h"
#include "common/ustr.h"
#include "engines/game.h"
#include "engines/metaengine.h"
#include "gui/object.h"
#include "gui/widget.h"

#include <algorithm>
#include <cstddef>
#include <cstring>
#include <filesystem>
#include <string>
#include <system_error>
#include <unordered_map>
#include <unordered_set>
#include <vector>

namespace StammVM {

namespace {

std::unordered_set<std::string> g_probedEmptyGuiOptionTargets;

std::string cleanHotkeyLabel(const std::string &raw) {
	std::string out;
	out.reserve(raw.size());
	for (std::size_t i = 0; i < raw.size(); ++i) {
		if (raw[i] == '~' && i + 2 < raw.size() && raw[i + 2] == '~') {
			out.push_back(raw[i + 1]);
			i += 2;
		} else {
			out.push_back(raw[i]);
		}
	}
	return out;
}

class MetaEngineExtraOptionsAccessor : public MetaEngine {
public:
	static ExtraGuiOptions query(const MetaEngine &meta, const Common::String &target) {
		return (meta.*(&MetaEngineExtraOptionsAccessor::getExtraGuiOptions))(target);
	}
};

class ProbeGuiBoss : public GUI::GuiObject {
public:
	ProbeGuiBoss() : GUI::GuiObject(0, 0, 640, 480, false) {}
	bool isVisible() const override { return false; }

protected:
	void handleMouseWheel(int, int, int) override {}
	void releaseFocus() override {}
	void registerTickleWidget(GUI::Widget *) override {}
};

class GuiObjectChildrenAccessor : public GUI::GuiObject {
public:
	static GUI::Widget *firstChild(GUI::GuiObject *obj) {
		return obj ? (obj->*(&GuiObjectChildrenAccessor::_firstWidget)) : nullptr;
	}
};

void collectCheckboxesInOrder(GUI::GuiObject *parent, std::vector<GUI::CheckboxWidget *> &out) {
	GUI::Widget *cur = GuiObjectChildrenAccessor::firstChild(parent);
	std::vector<GUI::Widget *> siblings;
	while (cur != nullptr) {
		siblings.push_back(cur);
		cur = cur->next();
	}
	// GuiObject::addChild prepends to _firstWidget; reverse to restore creation order.
	std::reverse(siblings.begin(), siblings.end());

	for (GUI::Widget *child : siblings) {
		if (auto *cb = dynamic_cast<GUI::CheckboxWidget *>(child)) {
			out.push_back(cb);
		} else {
			collectCheckboxesInOrder(child, out);
		}
	}
}

bool isIdentityDomainKey(const Common::String &key) {
	return key == "gameid" ||
		   key == "engineid" ||
		   key == "platform" ||
		   key == "language" ||
		   key == "extra" ||
		   key == "guioptions" ||
		   key == "path" ||
		   key == "description";
}

} // anonymous namespace

void ensureTargetGuiOptionsPopulated(const Common::String &targetName,
									 const Common::String &actualGameId,
									 const std::string &engineIdHint,
									 const std::string &gamePathHint) {
	if (targetName.empty())
		return;

	const Common::ConfigManager::Domain *dom = ConfMan.getDomain(targetName);
	if (dom && dom->contains("guioptions") && !dom->getVal("guioptions").empty())
		return;

	std::string resolvedPath = gamePathHint;
	if (resolvedPath.empty() && dom && dom->contains("path")) {
		resolvedPath = dom->getVal("path").c_str();
	}
	if (resolvedPath.empty())
		return;

	std::error_code ec;
	std::filesystem::path dirPath(resolvedPath);
	if (!std::filesystem::exists(dirPath, ec) || !std::filesystem::is_directory(dirPath, ec))
		return;

	const std::string cacheKey = std::string(targetName.c_str()) + "|" + dirPath.lexically_normal().string();
	if (g_probedEmptyGuiOptionTargets.find(cacheKey) != g_probedEmptyGuiOptionTargets.end())
		return;

	Common::FSNode rootNode(Common::Path(resolvedPath.c_str(), Common::Path::kNativeSeparator));
	Common::FSList files;
	if (!rootNode.getChildren(files, Common::FSNode::kListAll)) {
		g_probedEmptyGuiOptionTargets.insert(cacheKey);
		return;
	}

	std::string engId = engineIdHint;
	if (engId.empty() && dom && dom->contains("engineid")) {
		engId = dom->getVal("engineid").c_str();
	}

	::DetectedGames detected;
	if (!engId.empty()) {
		const Plugin *detPlugin = EngineMan.findDetectionPlugin(engId.c_str());
		if (detPlugin) {
			detected = detPlugin->get<MetaEngineDetection>().detectGames(files);
		}
	}
	if (detected.empty()) {
		DetectionResults results = EngineMan.detectGames(files, 0, false);
		detected = results.listDetectedGames();
	}

	Common::String matchedGuio;
	for (const auto &g : detected) {
		if (!actualGameId.empty() && g.gameId == actualGameId) {
			Common::String rawGuio = g.getGUIOptions();
			Common::String descGuio = Common::getGameGUIOptionsDescription(rawGuio);
			matchedGuio = !descGuio.empty() ? descGuio : rawGuio;
			break;
		}
	}
	if (matchedGuio.empty() && detected.size() == 1) {
		Common::String rawGuio = detected[0].getGUIOptions();
		Common::String descGuio = Common::getGameGUIOptionsDescription(rawGuio);
		matchedGuio = !descGuio.empty() ? descGuio : rawGuio;
	}

	if (!matchedGuio.empty()) {
		ConfMan.set("guioptions", matchedGuio, targetName);
	} else {
		g_probedEmptyGuiOptionTargets.insert(cacheKey);
	}
}

int queryTargetExtraGuiOptions(const Common::String &targetName,
							   const char *engineIdHint,
							   const char *gamePathHint,
							   StammVM_ExtraGuiOption *outOptions,
							   int maxOptions) {
	if (targetName.empty() || !outOptions || maxOptions <= 0)
		return 0;

	const bool createdTempDomain = !ConfMan.hasGameDomain(targetName);
	if (createdTempDomain) {
		ConfMan.addGameDomain(targetName);
		ConfMan.set("gameid", targetName, targetName);
		if (engineIdHint && *engineIdHint) {
			ConfMan.set("engineid", Common::String(engineIdHint), targetName);
		}
		if (gamePathHint && *gamePathHint) {
			ConfMan.set("path", Common::String(gamePathHint), targetName);
		}
	}

	auto cleanupTempDomain = [&]() {
		if (createdTempDomain && ConfMan.hasGameDomain(targetName)) {
			ConfMan.removeGameDomain(targetName);
		}
	};

	Common::String actualGameId = ConfMan.get("gameid", targetName);
	if (actualGameId.empty()) {
		actualGameId = targetName;
	}

	std::string resolvedEngineId = (engineIdHint && *engineIdHint) ? engineIdHint : "";
	if (resolvedEngineId.empty() && ConfMan.hasKey("engineid", targetName)) {
		resolvedEngineId = ConfMan.get("engineid", targetName).c_str();
	}
	std::string resolvedPath = (gamePathHint && *gamePathHint) ? gamePathHint : "";
	if (resolvedPath.empty() && ConfMan.hasKey("path", targetName)) {
		resolvedPath = ConfMan.get("path", targetName).c_str();
	}

	ensureTargetGuiOptionsPopulated(targetName, actualGameId, resolvedEngineId, resolvedPath);

	const Plugin *enginePlugin = findPluginForEngineOrGame(resolvedEngineId, targetName, actualGameId);
	if (!enginePlugin) {
		cleanupTempDomain();
		return 0;
	}

	MetaEngine &metaEngine = enginePlugin->get<MetaEngine>();
	const Common::ConfigManager::Domain *targetDom = ConfMan.getDomain(targetName);

	int count = 0;
	const ExtraGuiOptions extraOpts = MetaEngineExtraOptionsAccessor::query(metaEngine, targetName);
	for (uint i = 0; i < extraOpts.size() && count < maxOptions; ++i) {
		const ExtraGuiOption &opt = extraOpts[i];
		if (!opt.configOption || !opt.configOption[0] || !opt.label || !opt.label[0])
			continue;

		StammVM_ExtraGuiOption &dst = outOptions[count++];
		std::memset(&dst, 0, sizeof(dst));

		const std::string cleanLabel = cleanHotkeyLabel(opt.label);
		const std::string cleanTooltip = opt.tooltip ? opt.tooltip : "";

		std::strncpy(dst.configKey, opt.configOption, sizeof(dst.configKey) - 1);
		std::strncpy(dst.label, cleanLabel.c_str(), sizeof(dst.label) - 1);
		std::strncpy(dst.tooltip, cleanTooltip.c_str(), sizeof(dst.tooltip) - 1);

		const bool isOverridden = (!createdTempDomain && targetDom != nullptr && targetDom->contains(opt.configOption));
		dst.defaultState = opt.defaultState;
		dst.isOverridden = isOverridden;
		dst.currentValue = isOverridden ? ConfMan.getBool(opt.configOption, targetName) : opt.defaultState;
		dst.groupId = opt.groupId;
		dst.groupLeaderId = opt.groupLeaderId;
	}

	if (count > 0) {
		cleanupTempDomain();
		return count;
	}

	// Fallback for engines (e.g. SCI, Sword1, AGOS, Neverhood) that build custom
	// CheckboxWidgets in MetaEngine::buildEngineOptionsWidget() instead of getExtraGuiOptions().
	const Common::String probeDomain("__stammvm_opt_probe__");
	if (ConfMan.hasGameDomain(probeDomain)) {
		ConfMan.removeGameDomain(probeDomain);
	}
	ConfMan.addGameDomain(probeDomain);

	static const char *const kIdentityKeys[] = {
		"gameid", "engineid", "platform", "language", "extra", "guioptions", "path"
	};
	if (targetDom) {
		for (const char *key : kIdentityKeys) {
			if (targetDom->contains(key)) {
				ConfMan.set(key, targetDom->getVal(key), probeDomain);
			}
		}
	}
	metaEngine.registerDefaultSettings(probeDomain);

	{
		ProbeGuiBoss probeBoss;
		GUI::OptionsContainerWidget *optWidget = metaEngine.buildEngineOptionsWidget(&probeBoss, "ProbeEngineOptions", probeDomain);
		if (optWidget != nullptr) {
			optWidget->load();

			std::vector<GUI::CheckboxWidget *> checkboxes;
			collectCheckboxesInOrder(optWidget, checkboxes);

			if (!checkboxes.empty()) {
				std::vector<bool> defaultStates;
				defaultStates.reserve(checkboxes.size());
				for (GUI::CheckboxWidget *cb : checkboxes) {
					defaultStates.push_back(cb->getState());
				}

				optWidget->save();

				std::unordered_map<std::string, std::string> baseline;
				if (const Common::ConfigManager::Domain *probeDom = ConfMan.getDomain(probeDomain)) {
					for (const auto &kv : *probeDom) {
						baseline[kv._key.c_str()] = kv._value.c_str();
					}
				}

				std::unordered_set<std::string> seenKeys;
				for (std::size_t i = 0; i < checkboxes.size() && count < maxOptions; ++i) {
					GUI::CheckboxWidget *cb = checkboxes[i];
					const bool defState = defaultStates[i];

					cb->setState(!defState);
					optWidget->save();

					std::string matchedKey;
					if (const Common::ConfigManager::Domain *probeDom = ConfMan.getDomain(probeDomain)) {
						for (const auto &kv : *probeDom) {
							if (isIdentityDomainKey(kv._key))
								continue;
							const std::string k = kv._key.c_str();
							const std::string v = kv._value.c_str();
							auto it = baseline.find(k);
							if (it == baseline.end() || it->second != v) {
								matchedKey = k;
								break;
							}
						}
					}

					cb->setState(defState);
					optWidget->save();

					if (matchedKey.empty() || seenKeys.find(matchedKey) != seenKeys.end())
						continue;

					const Common::String encodedLabel = cb->getLabel().encode();
					if (encodedLabel.empty())
						continue;

					seenKeys.insert(matchedKey);
					const Common::String encodedTooltip = cb->getTooltip().encode();
					const std::string cleanLabel = cleanHotkeyLabel(encodedLabel.c_str());

					StammVM_ExtraGuiOption &dst = outOptions[count++];
					std::memset(&dst, 0, sizeof(dst));
					std::strncpy(dst.configKey, matchedKey.c_str(), sizeof(dst.configKey) - 1);
					std::strncpy(dst.label, cleanLabel.c_str(), sizeof(dst.label) - 1);
					std::strncpy(dst.tooltip, encodedTooltip.c_str(), sizeof(dst.tooltip) - 1);

					const bool isOverridden = (!createdTempDomain && targetDom != nullptr && targetDom->contains(matchedKey.c_str()));
					dst.defaultState = defState;
					dst.isOverridden = isOverridden;
					dst.currentValue = isOverridden ? ConfMan.getBool(matchedKey.c_str(), targetName) : defState;
					dst.groupId = 0;
					dst.groupLeaderId = 0;
				}
			}
		}
	}

	if (ConfMan.hasGameDomain(probeDomain)) {
		ConfMan.removeGameDomain(probeDomain);
	}
	cleanupTempDomain();
	return count;
}

} // namespace StammVM

