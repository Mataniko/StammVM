add_library(scummvm_compression OBJECT
    clickteam.cpp
    dcl.cpp
    gentee_installer.cpp
    gzio.cpp
    installshield_cab.cpp
    installshieldv3_archive.cpp
    packice.cpp
    powerpacker.cpp
    rnc_deco.cpp
    stuffit.cpp
    unarj.cpp
    unzip.cpp
    vise.cpp
    zlib.cpp
)

add_library(StammVM::Compression ALIAS scummvm_compression)
target_compile_features(scummvm_compression PUBLIC cxx_std_20)
target_link_libraries(scummvm_compression PRIVATE
    StammVM::Includes
    ZLIB::ZLIB
)