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

#ifndef BACKENDS_STAMMVM_STAMMVM_EXTRA_OPTIONS_H
#define BACKENDS_STAMMVM_STAMMVM_EXTRA_OPTIONS_H

#include "common/str.h"
#include "stammvm/stammvm_api.h"

#include <string>

namespace StammVM {

/**
 * Ensures the ConfMan target domain has its "guioptions" string populated.
 * Legacy or manually created stammvm.ini sections may omit "guioptions", which
 * MetaEngine::getExtraGuiOptions() relies upon to filter per-game options.
 * Caller must hold ffiSubsystemMutex().
 */
void ensureTargetGuiOptionsPopulated(const Common::String &targetName,
									 const Common::String &actualGameId,
									 const std::string &engineIdHint,
									 const std::string &gamePathHint);

/**
 * Queries per-game boolean ExtraGuiOptions via MetaEngine::getExtraGuiOptions()
 * and falls back to probing CheckboxWidgets built by MetaEngine::buildEngineOptionsWidget().
 * Caller must hold ffiSubsystemMutex().
 */
int queryTargetExtraGuiOptions(const Common::String &targetName,
							   const char *engineIdHint,
							   const char *gamePathHint,
							   StammVM_ExtraGuiOption *outOptions,
							   int maxOptions);

} // namespace StammVM

#endif // BACKENDS_STAMMVM_STAMMVM_EXTRA_OPTIONS_H

