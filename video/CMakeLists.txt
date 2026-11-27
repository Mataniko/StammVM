# Core Video Decoder Infrastructure & Subtitles
add_library(scummvm_video OBJECT
    video_decoder.cpp
    subtitles.cpp
)
add_library(StammVM::Video ALIAS scummvm_video)
target_compile_features(scummvm_video PUBLIC cxx_std_20)
target_link_libraries(scummvm_video PRIVATE StammVM::Includes)

# Retro Game Video Decoders (Smacker, HNM, DXA, FLIC, MVE, 4XM, PSX STR, Coktel, Paco, 3DO)
add_library(scummvm_video_game OBJECT
    3do_decoder.cpp
    coktel_decoder.cpp
    dxa_decoder.cpp
    flic_decoder.cpp
    psx_decoder.cpp
    smk_decoder.cpp
    hnm_decoder.cpp
    paco_decoder.cpp
    mve_decoder.cpp
    4xm_decoder.cpp
    4xm_utils.cpp
)
add_library(StammVM::VideoGame ALIAS scummvm_video_game)
target_compile_features(scummvm_video_game PUBLIC cxx_std_20)
target_link_libraries(scummvm_video_game PRIVATE StammVM::Includes)

# Extended Media Video Decoders (Bink, QuickTime, AVI, MPEG-PS)
add_library(scummvm_video_media OBJECT
    avi_decoder.cpp
    bink_decoder.cpp
    mpegps_decoder.cpp
    qt_decoder.cpp
    qtvr_decoder.cpp
)
add_library(StammVM::VideoMedia ALIAS scummvm_video_media)
target_compile_features(scummvm_video_media PUBLIC cxx_std_20)
target_compile_definitions(scummvm_video_media PUBLIC USE_BINK)
target_link_libraries(scummvm_video_media PRIVATE StammVM::Includes)
