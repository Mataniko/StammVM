add_library(scummvm_lua OBJECT
    double_serialization.cpp
    lapi.cpp
    lauxlib.cpp
    lbaselib.cpp
    lcode.cpp
    ldblib.cpp
    ldebug.cpp
    ldo.cpp
    lfunc.cpp
    lgc.cpp
    linit.cpp
    liolib.cpp
    llex.cpp
    lmathlib.cpp
    lmem.cpp
    loadlib.cpp
    lobject.cpp
    lopcodes.cpp
    loslib.cpp
    lparser.cpp
    lstate.cpp
    lstring.cpp
    lstrlib.cpp
    ltable.cpp
    ltablib.cpp
    ltm.cpp
    lua_persist.cpp
    lua_persistence_util.cpp
    lua_unpersist.cpp
    lvm.cpp
    lzio.cpp
    scummvm_file.cpp
)

add_library(StammVM::Lua ALIAS scummvm_lua)
target_compile_features(scummvm_lua PUBLIC cxx_std_20)
target_link_libraries(scummvm_lua PRIVATE StammVM::Includes)

