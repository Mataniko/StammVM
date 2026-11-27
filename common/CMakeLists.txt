add_subdirectory(lua)
add_subdirectory(compression)
add_subdirectory(formats)

add_library(scummvm_common OBJECT
    archive.cpp
    base64.cpp
    btea.cpp
    concatstream.cpp
    config-manager.cpp
    coroutines.cpp
    dbcs-str.cpp
    debug.cpp
    engine_data.cpp
    error.cpp
    events.cpp
    file.cpp
    fs.cpp
    gui_options.cpp
    hashmap.cpp
    language.cpp
    localization.cpp
    macresman.cpp
    md5.cpp
    memory.cpp
    memorypool.cpp
    mutex.cpp
    osd_message_queue.cpp
    path.cpp
    platform.cpp
    printman.cpp
    punycode.cpp
    random.cpp
    rational.cpp
    rendermode.cpp
    rotationmode.cpp
    str.cpp
    str-base.cpp
    str-enc.cpp
    stream.cpp
    streamdebug.cpp
    system.cpp
    text-to-speech.cpp
    textconsole.cpp
    tokenizer.cpp
    translation.cpp
    unicode-bidi.cpp
    ustr.cpp
    util.cpp
    xpfloat.cpp
    zip-set.cpp
    encodings/singlebyte.cpp
)

add_library(StammVM::Common ALIAS scummvm_common)
target_compile_features(scummvm_common PUBLIC cxx_std_20)
target_link_libraries(scummvm_common PRIVATE
    StammVM::Includes
)
