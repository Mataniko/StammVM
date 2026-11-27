add_subdirectory(softsynth)
add_subdirectory(mods)
add_subdirectory(decoders)
add_subdirectory(soundfont)

# Core Audio Subsystem (Mixer, Streams, Base Types)
add_library(scummvm_audio OBJECT
    mixer.cpp
    audiostream.cpp
    rate.cpp
    timestamp.cpp
    chip.cpp
    musicplugin.cpp
    null.cpp
)
add_library(StammVM::Audio ALIAS scummvm_audio)
target_compile_features(scummvm_audio PUBLIC cxx_std_20)
target_link_libraries(scummvm_audio PRIVATE StammVM::Includes)

# MIDI Subsystem & Platform Drivers
add_library(scummvm_audio_midi OBJECT
    mididrv.cpp
    mididrv_ms.cpp
    midiparser.cpp
    midiparser_smf.cpp
    midiparser_qt.cpp
    midiparser_hmp.cpp
    midiparser_xmidi.cpp
    midiplayer.cpp
    mpu401.cpp
    miles_midi.cpp
    mt32gm.cpp
    mac_plugin.cpp
    casio.cpp
    ym2149.cpp
)
add_library(StammVM::AudioMIDI ALIAS scummvm_audio_midi)
target_compile_features(scummvm_audio_midi PUBLIC cxx_std_20)
target_link_libraries(scummvm_audio_midi PRIVATE StammVM::Includes)

if(APPLE)
    target_sources(scummvm_audio_midi PRIVATE
        ${CMAKE_SOURCE_DIR}/backends/midi/coreaudio.cpp
    )
    find_library(COREAUDIO_LIB CoreAudio REQUIRED)
    find_library(COREMIDI_LIB CoreMIDI REQUIRED)
    find_library(AUDIOTOOLBOX_LIB AudioToolbox REQUIRED)
    target_link_libraries(scummvm_audio_midi PUBLIC
        ${COREAUDIO_LIB}
        ${COREMIDI_LIB}
        ${AUDIOTOOLBOX_LIB}
    )
elseif(WIN32)
    target_sources(scummvm_audio_midi PRIVATE
        ${CMAKE_SOURCE_DIR}/backends/midi/winmm.cpp
    )
    target_link_libraries(scummvm_audio_midi PUBLIC winmm)
elseif(UNIX AND NOT ANDROID)
    find_package(ALSA QUIET)
    if(ALSA_FOUND)
        target_sources(scummvm_audio_midi PRIVATE
            ${CMAKE_SOURCE_DIR}/backends/midi/alsa.cpp
            ${CMAKE_SOURCE_DIR}/backends/midi/seq.cpp
        )
        target_compile_definitions(scummvm_audio_midi PUBLIC USE_ALSA)
        target_link_libraries(scummvm_audio_midi PUBLIC ALSA::ALSA)
    endif()
endif()

# AdLib & OPL Synthesizer Subsystem
add_library(scummvm_audio_opl OBJECT
    adlib.cpp
    adlib_ctmidi.cpp
    adlib_hmisos.cpp
    adlib_ms.cpp
    fmopl.cpp
    miles_adlib.cpp
    softsynth/opl/dbopl.cpp
    softsynth/opl/dosbox.cpp
    softsynth/opl/mame.cpp
    softsynth/opl/nuked.cpp
)
add_library(StammVM::AudioOPL ALIAS scummvm_audio_opl)
target_compile_features(scummvm_audio_opl PUBLIC cxx_std_20)
target_link_libraries(scummvm_audio_opl PRIVATE StammVM::Includes)

# Basic Software Synthesizers (PC Speaker, CMS, AY8912, Apple IIgs, YM2149)
add_library(scummvm_audio_softsynth OBJECT
    cms.cpp
    softsynth/cms.cpp
    softsynth/pcspk.cpp
    softsynth/appleiigs.cpp
    softsynth/ay8912.cpp
    softsynth/ym2149.cpp
)
add_library(StammVM::AudioSoftSynth ALIAS scummvm_audio_softsynth)
target_compile_features(scummvm_audio_softsynth PUBLIC cxx_std_20)
target_link_libraries(scummvm_audio_softsynth PRIVATE StammVM::Includes)

# Commodore 64 SID Audio
add_library(scummvm_audio_sid OBJECT
    sid.cpp
    softsynth/sid.cpp
    softsynth/wave6581.cpp
)
add_library(StammVM::AudioSID ALIAS scummvm_audio_sid)
target_compile_features(scummvm_audio_sid PUBLIC cxx_std_20)
target_compile_definitions(scummvm_audio_sid PUBLIC USE_SID_AUDIO)
target_link_libraries(scummvm_audio_sid PRIVATE StammVM::Includes)
