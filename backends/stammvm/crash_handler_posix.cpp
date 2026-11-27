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

#ifndef _WIN32

#include "backends/stammvm/crash_handler.h"
#include <csignal>
#include <cstdio>
#include <cstdlib>

namespace StammVM {

namespace {

void posixSignalHandler(int sig) {
	fprintf(stderr, "\n==================== CRASH REPORT ====================\n");
	fprintf(stderr, "Fatal signal received: %d\n", sig);
	fprintf(stderr, "======================================================\n");
	fflush(stderr);
	_Exit(128 + sig);
}

} // namespace

void installCrashHandler() {
	std::signal(SIGSEGV, posixSignalHandler);
	std::signal(SIGABRT, posixSignalHandler);
	std::signal(SIGFPE, posixSignalHandler);
	std::signal(SIGILL, posixSignalHandler);
}

} // namespace StammVM

#endif // !_WIN32
