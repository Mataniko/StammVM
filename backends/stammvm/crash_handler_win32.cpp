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

#ifdef _WIN32

#ifndef NOMINMAX
#define NOMINMAX 1
#endif

#include "backends/stammvm/crash_handler.h"
#include <windows.h>
#include <dbghelp.h>
#include <cstdio>
#include <cstdint>

#pragma comment(lib, "dbghelp.lib")

namespace StammVM {

namespace {

LONG WINAPI StammVMCrashHandler(EXCEPTION_POINTERS *pExceptionInfo) {
	FILE *cf = fopen("crash.txt", "w");
	if (cf) {
		fprintf(cf, "==================== CRASH REPORT ====================\n");
		fprintf(cf, "ExceptionCode: 0x%08X\n", pExceptionInfo->ExceptionRecord->ExceptionCode);
		fprintf(cf, "ExceptionAddress: 0x%p\n", pExceptionInfo->ExceptionRecord->ExceptionAddress);
		fflush(cf);
	}
	fprintf(stderr, "\n==================== CRASH REPORT ====================\n");
	fprintf(stderr, "ExceptionCode: 0x%08X\n", pExceptionInfo->ExceptionRecord->ExceptionCode);
	fprintf(stderr, "ExceptionAddress: 0x%p\n", pExceptionInfo->ExceptionRecord->ExceptionAddress);

	HANDLE hProcess = GetCurrentProcess();
	HANDLE hThread = GetCurrentThread();
	SymInitialize(hProcess, nullptr, TRUE);

	CONTEXT ctx = *pExceptionInfo->ContextRecord;
	STACKFRAME64 stackFrame = {};
	DWORD imageType = IMAGE_FILE_MACHINE_AMD64;
	stackFrame.AddrPC.Offset = ctx.Rip;
	stackFrame.AddrPC.Mode = AddrModeFlat;
	stackFrame.AddrFrame.Offset = ctx.Rbp;
	stackFrame.AddrFrame.Mode = AddrModeFlat;
	stackFrame.AddrStack.Offset = ctx.Rsp;
	stackFrame.AddrStack.Mode = AddrModeFlat;

	char buffer[sizeof(SYMBOL_INFO) + MAX_SYM_NAME * sizeof(TCHAR)];
	PSYMBOL_INFO pSymbol = reinterpret_cast<PSYMBOL_INFO>(buffer);
	pSymbol->SizeOfStruct = sizeof(SYMBOL_INFO);
	pSymbol->MaxNameLen = MAX_SYM_NAME;

	fprintf(stderr, "Callstack:\n");
	for (int frame = 0; frame < 32; frame++) {
		if (!StackWalk64(imageType, hProcess, hThread, &stackFrame, &ctx, nullptr, SymFunctionTableAccess64, SymGetModuleBase64, nullptr))
			break;
		if (stackFrame.AddrPC.Offset == 0)
			break;

		DWORD64 displacement = 0;
		if (SymFromAddr(hProcess, stackFrame.AddrPC.Offset, &displacement, pSymbol)) {
			IMAGEHLP_LINE64 line = {};
			line.SizeOfStruct = sizeof(IMAGEHLP_LINE64);
			DWORD lineDisplacement = 0;
			if (SymGetLineFromAddr64(hProcess, stackFrame.AddrPC.Offset, &lineDisplacement, &line)) {
				fprintf(stderr, "  [%d] %s (%s:%d)\n", frame, pSymbol->Name, line.FileName, static_cast<int>(line.LineNumber));
				if (cf) fprintf(cf, "  [%d] %s (%s:%d)\n", frame, pSymbol->Name, line.FileName, static_cast<int>(line.LineNumber));
			} else {
				fprintf(stderr, "  [%d] %s + 0x%llX\n", frame, pSymbol->Name, displacement);
				if (cf) fprintf(cf, "  [%d] %s + 0x%llX\n", frame, pSymbol->Name, displacement);
			}
		} else {
			fprintf(stderr, "  [%d] 0x%llX\n", frame, stackFrame.AddrPC.Offset);
			if (cf) fprintf(cf, "  [%d] 0x%llX\n", frame, stackFrame.AddrPC.Offset);
		}
	}

	HANDLE hFile = CreateFileA("crash.dmp", GENERIC_WRITE, FILE_SHARE_READ, nullptr, CREATE_ALWAYS, FILE_ATTRIBUTE_NORMAL, nullptr);
	if (hFile != INVALID_HANDLE_VALUE) {
		MINIDUMP_EXCEPTION_INFORMATION mdei;
		mdei.ThreadId = GetCurrentThreadId();
		mdei.ExceptionPointers = pExceptionInfo;
		mdei.ClientPointers = FALSE;
		MiniDumpWriteDump(GetCurrentProcess(), GetCurrentProcessId(), hFile, MiniDumpNormal, &mdei, nullptr, nullptr);
		CloseHandle(hFile);
		fprintf(stderr, "Wrote crash.dmp\n");
		if (cf) fprintf(cf, "Wrote crash.dmp\n");
	}
	fprintf(stderr, "======================================================\n");
	fflush(stderr);
	if (cf) {
		fprintf(cf, "======================================================\n");
		fclose(cf);
	}
	return EXCEPTION_EXECUTE_HANDLER;
}

} // namespace

void installCrashHandler() {
	SetUnhandledExceptionFilter(StammVMCrashHandler);
}

} // namespace StammVM

#endif // _WIN32
