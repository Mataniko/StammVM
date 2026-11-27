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

#ifndef STAMMVM_CONFIG_H
#define STAMMVM_CONFIG_H

#define SCUMMVM_VERSION "2.9.0git-stammvm"
#define SCUMMVM_BUILD "StammVM (SDL3 + Flutter)"

// Endianness
#if defined(__BYTE_ORDER__) && __BYTE_ORDER__ == __ORDER_BIG_ENDIAN__
#define SCUMM_BIG_ENDIAN
#else
#define SCUMM_LITTLE_ENDIAN
#endif

// Detection mode - static monolithic compilation
#define DETECTION_STATIC 1

// Feature switches
#define USE_RGB_COLOR 1
#define USE_HIGHRES 1
#define USE_TRANSLATION 1
#define USE_TINYGL 1
#define USE_HNM 1
#define USE_BINK 1
#define USE_SJIS 1
#define USE_COKTEL_DECODER 1
#ifndef FORBIDDEN_SYMBOL_ALLOW_ALL
#define FORBIDDEN_SYMBOL_ALLOW_ALL 1
#endif
#define DISABLE_SCALER_PLUGINS 1
#define USE_TEXT_CONSOLE_FOR_DEBUGGER 1

#endif // STAMMVM_CONFIG_H
