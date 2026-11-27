add_library(scummvm_audio_trackers OBJECT
    rjp1.cpp
    paula.cpp
    tfmx.cpp
    desktoptracker.cpp
    infogrames.cpp
    maxtrax.cpp
    mod_xm_s3m.cpp
    module_mod_xm_s3m.cpp
    module.cpp
    protracker.cpp
    soundfx.cpp
    universaltracker.cpp
)

add_library(StammVM::AudioTrackers ALIAS scummvm_audio_trackers)
target_compile_features(scummvm_audio_trackers PUBLIC cxx_std_20)
target_compile_definitions(scummvm_audio_trackers PRIVATE ENABLE_SCUMM=1)
target_link_libraries(scummvm_audio_trackers PRIVATE StammVM::Includes)

