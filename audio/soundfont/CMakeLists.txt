# SoundFont / DLS / MIDI Synthesizer Subsystem
add_library(scummvm_audio_soundfont OBJECT
    rawfile.cpp
    rifffile.cpp
    sf2file.cpp
    synthfile.cpp
    vgmcoll.cpp
    vgminstrset.cpp
    vgmitem.cpp
    vgmsamp.cpp
    vab/psxspu.cpp
    vab/vab.cpp
)

add_library(StammVM::AudioSoundFont ALIAS scummvm_audio_soundfont)
target_compile_features(scummvm_audio_soundfont PUBLIC cxx_std_20)
target_compile_definitions(scummvm_audio_soundfont PUBLIC USE_VGMTRANS_AUDIO USE_SOUNDFONT USE_VGM)
target_link_libraries(scummvm_audio_soundfont PRIVATE StammVM::Includes)
