#ifndef STAMMVM_DEBUGGER_NONBLOCK_H
#define STAMMVM_DEBUGGER_NONBLOCK_H

#include <cstdio>

inline char *stammvm_nonblocking_fgets(char * /*buf*/, int /*size*/, FILE * /*stream*/) {
	return nullptr;
}

#define fgets(buf, size, stream) stammvm_nonblocking_fgets(buf, size, stream)

#endif // STAMMVM_DEBUGGER_NONBLOCK_H

