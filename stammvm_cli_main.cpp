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

#ifndef NOMINMAX
#define NOMINMAX 1
#endif

#include <SDL3/SDL.h>
#include <SDL3/SDL_main.h>

#include "backends/stammvm/crash_handler.h"
#include "backends/stammvm/system_stammvm.h"

extern "C" int scummvm_main(int argc, const char * const argv[]);

int main(int argc, char *argv[]) {
	// 1. Install OS-level crash filters (MiniDump on Win32, sigaction on POSIX)
	StammVM::installCrashHandler();

	// 2. Initialize default StammVM multiplatform backend and assign to g_system
	StammVM::OSystem_StammVM system_backend;
	g_system = &system_backend;
	system_backend.init();

	// 3. Delegate execution directly to the canonical ScummVM main orchestrator
	int res = scummvm_main(argc, argv);

	// 4. Teardown backend subsystems and return exit code
	system_backend.shutdown();
	g_system = nullptr;

	return res;
}
