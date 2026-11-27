# FM-Towns / PC-98 / Sega Audio Subsystem
add_library(scummvm_audio_fmtowns OBJECT
    pc98_audio.cpp
    pcm_common.cpp
    sega_audio.cpp
    towns_audio.cpp
    towns_euphony.cpp
    towns_pc98_driver.cpp
    towns_pc98_fmsynth.cpp
    towns_pc98_plugins.cpp
)
add_library(StammVM::AudioFMTowns ALIAS scummvm_audio_fmtowns)
target_compile_features(scummvm_audio_fmtowns PUBLIC cxx_std_20)
target_compile_definitions(scummvm_audio_fmtowns PUBLIC USE_FMTOWNS_PC98_AUDIO)
target_link_libraries(scummvm_audio_fmtowns PRIVATE StammVM::Includes)
