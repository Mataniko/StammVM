add_subdirectory(tinygl)
add_subdirectory(macgui)
add_subdirectory(mactoolbox)
add_subdirectory(mfc)

# Core Graphics (Surfaces, Blitters, Palettes, Primitives, Fonts, Scalers)
add_library(scummvm_graphics OBJECT
    surface.cpp
    screen.cpp
    dirtyrects.cpp
    pixelformat.cpp
    cursorman.cpp
    palette.cpp
    font.cpp
    fontman.cpp
    fonts/bdf.cpp
    fonts/bgifont.cpp
    fonts/consolefont.cpp
    fonts/newfont.cpp
    fonts/newfont_big.cpp
    fonts/winfont.cpp
    fonts/macfont.cpp
    fonts/amigafont.cpp
    fonts/dosfont.cpp
    korfont.cpp
    larryScale.cpp
    scalerplugin.cpp
    scaler/downscaler.cpp
    scaler/normal.cpp
    scaler/thumbnail_intern.cpp
    transform_struct.cpp
    transform_tools.cpp
    framelimiter.cpp
    managed_surface.cpp
    primitives.cpp
    pm5544.cpp
    thumbnail.cpp
    hotspot_renderer.cpp
    blit/blit.cpp
    blit/blit-alpha.cpp
    blit/blit-generic.cpp
    blit/blit-fast.cpp
    blit/blit-scale.cpp
    renderer.cpp
    sjis.cpp
    wincursor.cpp
    riscoscursor.cpp
    color_quantizer.cpp
    maccursor.cpp
    image-archive.cpp
    VectorRenderer.cpp
    VectorRendererSpec.cpp
    svg.cpp
    big5.cpp
    yuv_to_rgb.cpp
)

add_library(StammVM::Graphics ALIAS scummvm_graphics)
target_compile_features(scummvm_graphics PUBLIC cxx_std_20)
target_link_libraries(scummvm_graphics PRIVATE StammVM::Includes)
