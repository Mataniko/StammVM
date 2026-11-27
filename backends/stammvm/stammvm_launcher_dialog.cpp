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
#include "common/config-manager.h"
#include "common/debug.h"

namespace StammVM {

int StammVMLauncherDialog::runModal() {
	OSystem_StammVM *sys = dynamic_cast<OSystem_StammVM *>(g_system);
	if (!sys) {
		warning("StammVMLauncherDialog::runModal: g_system is not an OSystem_StammVM instance");
		return -1;
	}

	std::string selectedGameId;
	bool launched = sys->runLauncher(selectedGameId);

	if (launched && !selectedGameId.empty()) {
		// Set active domain in ConfMan so base/main.cpp can launch the game
		ConfMan.setActiveDomain(selectedGameId.c_str());
		return 0;
	}

	return -1;
}

} // namespace StammVM
