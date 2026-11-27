add_library(scummvm_math OBJECT
    angle.cpp
    cosinetables.cpp
    line2d.cpp
    matrix3.cpp
    matrix4.cpp
    quat.cpp
    rect2d.cpp
    sinetables.cpp
    vector2d.cpp
    vector3d.cpp
    vector4d.cpp
    aabb.cpp
    frustum.cpp
    glmath.cpp
    ray.cpp
    plane.cpp
    line3d.cpp
    dct.cpp
    rdft.cpp
    fft.cpp
    mdct.cpp
    sinewindows.cpp
)

add_library(StammVM::Math ALIAS scummvm_math)
target_compile_features(scummvm_math PUBLIC cxx_std_20)
target_link_libraries(scummvm_math PRIVATE StammVM::Includes)
