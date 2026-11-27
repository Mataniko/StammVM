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

#ifndef BACKENDS_STAMMVM_LAUNCHER_DIALOG_H
#define BACKENDS_STAMMVM_LAUNCHER_DIALOG_H

namespace StammVM {

/**
 * StammVMLauncherDialog provides the entrypoint for ScummVM's launcherDialog()
 * hook when running on the STAMMVM platform backend.
 *
 * Mirrors the Dreamcast DCLauncherDialog precedent in upstream base/main.cpp.
 */
class StammVMLauncherDialog {
public:
	StammVMLauncherDialog() = default;
	~StammVMLauncherDialog() = default;

	int runModal();
};

} // namespace StammVM

#endif // BACKENDS_STAMMVM_LAUNCHER_DIALOG_H
