add_subdirectory(codecs)

add_library(scummvm_image OBJECT
    ani.cpp
    bmp.cpp
    cel_3do.cpp
    cgbi.cpp
    cicn.cpp
    icocur.cpp
    iff.cpp
    jpeg.cpp
    neo.cpp
    pcx.cpp
    pict.cpp
    png.cpp
    scr.cpp
    tga.cpp
    xbm.cpp
)

add_library(StammVM::Image ALIAS scummvm_image)
target_compile_features(scummvm_image PUBLIC cxx_std_20)
target_link_libraries(scummvm_image PRIVATE StammVM::Includes)
