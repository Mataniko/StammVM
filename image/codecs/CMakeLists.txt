add_library(scummvm_image_codecs OBJECT
    bmp_raw.cpp
    cinepak.cpp
    codec.cpp
    dither.cpp
    msrle.cpp
    msrle4.cpp
    msvideo1.cpp
    qtrle.cpp
    rpza.cpp
    smc.cpp
    hlz.cpp
    hnm.cpp
)

add_library(StammVM::ImageCodecs ALIAS scummvm_image_codecs)
target_compile_features(scummvm_image_codecs PUBLIC cxx_std_20)
target_link_libraries(scummvm_image_codecs PRIVATE StammVM::Includes)

