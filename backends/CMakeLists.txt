add_library(stammvm_backends OBJECT
    stammvm/system_stammvm.cpp
    stammvm/system_stammvm_graphics.cpp
    stammvm/system_stammvm_window.cpp
    stammvm/stammvm_events.cpp
    stammvm/session_data_paths.cpp
    stammvm/session_runner.cpp
    stammvm/session_runner_commands.cpp
    stammvm/stammvm_c_api.cpp
    stammvm/stammvm_extra_options.cpp
    stammvm/stammvm_launcher_dialog.cpp
    audiocd/default/default-audiocd.cpp
    fs/abstract-fs.cpp
    fs/stdiostream.cpp
    fs/stdfs/stdfs-factory.cpp
    saves/default/default-saves.cpp
    saves/savefile.cpp
    keymapper/action.cpp
    keymapper/keymap.cpp
    keymapper/keymapper.cpp
    keymapper/standard-actions.cpp
    keymapper/hardware-input.cpp
)

if(APPLE)
    target_sources(stammvm_backends PRIVATE
        stammvm/crash_handler_posix.cpp
        platform/sdl/macosx/macosx_wrapper.mm
    )
    target_link_libraries(stammvm_backends PRIVATE
        "-framework Cocoa"
        "-framework IOKit"
    )
elseif(WIN32)
    target_sources(stammvm_backends PRIVATE
        stammvm/crash_handler_win32.cpp
        platform/sdl/win32/win32_wrapper.cpp
    )
elseif(EMSCRIPTEN)
    target_sources(stammvm_backends PRIVATE
        stammvm/crash_handler_posix.cpp
        timer/emscripten/emscripten-timer.cpp
    )
elseif(UNIX AND NOT ANDROID)
    target_sources(stammvm_backends PRIVATE
        stammvm/crash_handler_posix.cpp
        platform/sdl/posix/posix.cpp
    )
else()
    target_sources(stammvm_backends PRIVATE
        stammvm/crash_handler_posix.cpp
    )
endif()

add_library(StammVM::Backends ALIAS stammvm_backends)
target_compile_features(stammvm_backends PUBLIC cxx_std_20)
target_compile_definitions(stammvm_backends PRIVATE STAMMVM_CORE_EXPORTS)
target_link_libraries(stammvm_backends PRIVATE
    StammVM::Includes
)
if(TARGET SDL3::SDL3)
    target_link_libraries(stammvm_backends PRIVATE SDL3::SDL3)
endif()
if(ANDROID)
    target_link_libraries(stammvm_backends PRIVATE aaudio)
endif()
