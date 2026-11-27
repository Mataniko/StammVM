add_library(scummvm_tinygl OBJECT
    api.cpp
    arrays.cpp
    clear.cpp
    clip.cpp
    fog.cpp
    get.cpp
    init.cpp
    light.cpp
    list.cpp
    matrix.cpp
    memory.cpp
    misc.cpp
    pixelbuffer.cpp
    select.cpp
    specbuf.cpp
    texelbuffer.cpp
    texture.cpp
    vertex.cpp
    zblit.cpp
    zbuffer.cpp
    zdirtyrect.cpp
    zline.cpp
    zmath.cpp
    ztriangle.cpp
)

add_library(StammVM::TinyGL ALIAS scummvm_tinygl)
target_compile_features(scummvm_tinygl PUBLIC cxx_std_20)
target_compile_definitions(scummvm_tinygl PUBLIC USE_TINYGL)
target_link_libraries(scummvm_tinygl PRIVATE StammVM::Includes)
