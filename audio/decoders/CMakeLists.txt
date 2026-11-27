add_library(scummvm_audio_codecs OBJECT
    3do.cpp
    adpcm.cpp
    aiff.cpp
    apc.cpp
    flac.cpp
    g711.cpp
    iff_sound.cpp
    mac_snd.cpp
    mac_snd_mace.cpp
    mp3.cpp
    quicktime.cpp
    raw.cpp
    voc.cpp
    vorbis.cpp
    wave.cpp
    wma.cpp
    xa.cpp
    xan_dpcm.cpp
)

add_library(StammVM::AudioCodecs ALIAS scummvm_audio_codecs)
target_compile_features(scummvm_audio_codecs PUBLIC cxx_std_20)
target_link_libraries(scummvm_audio_codecs PRIVATE StammVM::Includes)

