# ==============================================================================
# StammVM WebAssembly (Emscripten) Build Module
# Included by root CMakeLists.txt when EMSCRIPTEN is active.
# ==============================================================================

if(NOT EMSCRIPTEN)
    return()
endif()

# ------------------------------------------------------------------------------
# WebAssembly Build Options
# ------------------------------------------------------------------------------
set(STAMMVM_WASM_PRELOAD_GAME_DIR "" CACHE PATH
    "Optional local game data directory to bundle into stammvm_core.data at /game")
option(STAMMVM_WASM_PTHREADS
    "Enable WebAssembly pthreads (requires COOP/COEP headers); OFF uses ASYNCIFY" OFF)

# Provide Emscripten port-backed INTERFACE targets for subdirectories expecting SDL3/ZLIB
if(NOT TARGET SDL3::SDL3)
    add_library(stammvm_emscripten_sdl3 INTERFACE)
    target_compile_options(stammvm_emscripten_sdl3 INTERFACE -sUSE_SDL=3)
    target_link_options(stammvm_emscripten_sdl3 INTERFACE -sUSE_SDL=3)
    add_library(SDL3::SDL3 ALIAS stammvm_emscripten_sdl3)
endif()

if(NOT TARGET ZLIB::ZLIB)
    add_library(stammvm_emscripten_zlib INTERFACE)
    target_compile_options(stammvm_emscripten_zlib INTERFACE -sUSE_ZLIB=1)
    target_link_options(stammvm_emscripten_zlib INTERFACE -sUSE_ZLIB=1)
    add_library(ZLIB::ZLIB ALIAS stammvm_emscripten_zlib)
endif()

add_compile_options(-sUSE_SDL=3 -sUSE_ZLIB=1)
if(STAMMVM_WASM_PTHREADS)
    add_compile_options(-pthread)
endif()

# ------------------------------------------------------------------------------
# Deferred Target Creation (runs after STAMMVM_CORE_OBJECTS & stammvm_core exist)
# ------------------------------------------------------------------------------
function(_stammvm_configure_wasm_target)
    if(TARGET stammvm_core_wasm)
        return()
    endif()

    set(_STAMMVM_WASM_EXPORTED_FUNCTIONS
        "'_malloc'"
        "'_free'"
        "'_stammvm_init'"
        "'_stammvm_shutdown'"
        "'_stammvm_get_version'"
        "'_stammvm_detect_games'"
        "'_stammvm_list_targets'"
        "'_stammvm_add_game_target'"
        "'_stammvm_remove_game_target'"
        "'_stammvm_config_has_key'"
        "'_stammvm_config_get'"
        "'_stammvm_config_set'"
        "'_stammvm_config_remove_key'"
        "'_stammvm_config_flush'"
        "'_stammvm_list_saves'"
        "'_stammvm_get_extra_gui_options'"
        "'_stammvm_session_create'"
        "'_stammvm_session_apply_settings'"
        "'_stammvm_session_set_frame_callback'"
        "'_stammvm_session_poll_frame'"
        "'_stammvm_session_set_audio_callback'"
        "'_stammvm_session_set_log_callback'"
        "'_stammvm_session_start'"
        "'_stammvm_session_set_paused'"
        "'_stammvm_session_is_paused'"
        "'_stammvm_session_is_running'"
        "'_stammvm_session_send_input'"
        "'_stammvm_session_can_save'"
        "'_stammvm_session_can_load'"
        "'_stammvm_session_save_state'"
        "'_stammvm_session_load_state'"
        "'_stammvm_session_poll_modal_request'"
        "'_stammvm_session_resolve_modal_request'"
        "'_stammvm_session_stop'"
        "'_stammvm_session_destroy'"
    )
    string(JOIN "," _STAMMVM_WASM_EXPORTED_FUNCTIONS_STR ${_STAMMVM_WASM_EXPORTED_FUNCTIONS})

    set(_STAMMVM_WASM_RUNTIME_METHODS
        "'ccall'"
        "'cwrap'"
        "'HEAPU8'"
        "'HEAP32'"
        "'HEAPU32'"
        "'FS'"
        "'IDBFS'"
        "'UTF8ToString'"
        "'stringToUTF8'"
        "'lengthBytesUTF8'"
        "'setValue'"
        "'getValue'"
    )
    string(JOIN "," _STAMMVM_WASM_RUNTIME_METHODS_STR ${_STAMMVM_WASM_RUNTIME_METHODS})

    add_executable(stammvm_core_wasm
        ${STAMMVM_CORE_OBJECTS}
    )

    set_target_properties(stammvm_core_wasm PROPERTIES
        OUTPUT_NAME "stammvm_core"
        SUFFIX ".js"
    )

    if(STAMMVM_ACTIVE_SUBSYSTEMS)
        target_link_libraries(stammvm_core_wasm PRIVATE ${STAMMVM_ACTIVE_SUBSYSTEMS})
    endif()

    target_link_libraries(stammvm_core_wasm PRIVATE
        stammvm_core
        StammVM::Includes
    )

    target_compile_features(stammvm_core_wasm PRIVATE cxx_std_20)

    set(_STAMMVM_WASM_LINK_FLAGS
        -sMODULARIZE=1
        -sEXPORT_NAME=createStammVMModule
        -sUSE_SDL=3
        -sUSE_ZLIB=1
        -lidbfs.js
        -sALLOW_MEMORY_GROWTH=1
        -sINITIAL_MEMORY=67108864
        -sNO_EXIT_RUNTIME=1
        "-sEXPORTED_FUNCTIONS=[${_STAMMVM_WASM_EXPORTED_FUNCTIONS_STR}]"
        "-sEXPORTED_RUNTIME_METHODS=[${_STAMMVM_WASM_RUNTIME_METHODS_STR}]"
    )

    if(STAMMVM_WASM_PTHREADS)
        target_compile_options(stammvm_core_wasm PRIVATE -pthread)
        list(APPEND _STAMMVM_WASM_LINK_FLAGS
            -pthread
            -sPTHREAD_POOL_SIZE=2
        )
    else()
        list(APPEND _STAMMVM_WASM_LINK_FLAGS
            -sASYNCIFY
            -sASYNCIFY_STACK_SIZE=131072
        )
    endif()

    if(STAMMVM_WASM_PRELOAD_GAME_DIR AND EXISTS "${STAMMVM_WASM_PRELOAD_GAME_DIR}")
        message(STATUS "StammVM Wasm: preloading game directory '${STAMMVM_WASM_PRELOAD_GAME_DIR}' -> /game")
        list(APPEND _STAMMVM_WASM_LINK_FLAGS
            "--preload-file"
            "${STAMMVM_WASM_PRELOAD_GAME_DIR}@/game"
        )
    elseif(STAMMVM_WASM_PRELOAD_GAME_DIR)
        message(WARNING "STAMMVM_WASM_PRELOAD_GAME_DIR does not exist: ${STAMMVM_WASM_PRELOAD_GAME_DIR}")
    endif()

    target_link_options(stammvm_core_wasm PRIVATE ${_STAMMVM_WASM_LINK_FLAGS})

    # Stage built WebAssembly artifacts into ${CMAKE_BINARY_DIR}/web/wasm/ and ports/flutter/web/wasm/
    set(_STAMMVM_BUILD_WEB_DIR "${CMAKE_BINARY_DIR}/web")
    set(_STAMMVM_BUILD_WASM_DIR "${_STAMMVM_BUILD_WEB_DIR}/wasm")
    set(_STAMMVM_FLUTTER_WASM_DIR "${CMAKE_SOURCE_DIR}/ports/flutter/web/wasm")

    add_custom_command(TARGET stammvm_core_wasm POST_BUILD
        COMMAND ${CMAKE_COMMAND} -E make_directory "${_STAMMVM_BUILD_WASM_DIR}"
        COMMAND ${CMAKE_COMMAND} -E make_directory "${_STAMMVM_FLUTTER_WASM_DIR}"
        COMMAND ${CMAKE_COMMAND} -E copy_if_different
            "$<TARGET_FILE_DIR:stammvm_core_wasm>/stammvm_core.js"
            "$<TARGET_FILE_DIR:stammvm_core_wasm>/stammvm_core.wasm"
            "${_STAMMVM_BUILD_WASM_DIR}"
        COMMAND ${CMAKE_COMMAND} -E copy_if_different
            "$<TARGET_FILE_DIR:stammvm_core_wasm>/stammvm_core.js"
            "$<TARGET_FILE_DIR:stammvm_core_wasm>/stammvm_core.wasm"
            "${_STAMMVM_FLUTTER_WASM_DIR}"
        COMMENT "Staging stammvm_core.js and stammvm_core.wasm into ${_STAMMVM_BUILD_WASM_DIR}"
    )

    if(STAMMVM_WASM_PRELOAD_GAME_DIR AND EXISTS "${STAMMVM_WASM_PRELOAD_GAME_DIR}")
        add_custom_command(TARGET stammvm_core_wasm POST_BUILD
            COMMAND ${CMAKE_COMMAND} -E copy_if_different
                "$<TARGET_FILE_DIR:stammvm_core_wasm>/stammvm_core.data"
                "${_STAMMVM_BUILD_WASM_DIR}/stammvm_core.data"
            COMMAND ${CMAKE_COMMAND} -E copy_if_different
                "$<TARGET_FILE_DIR:stammvm_core_wasm>/stammvm_core.data"
                "${_STAMMVM_FLUTTER_WASM_DIR}/stammvm_core.data"
            COMMENT "Staging preloaded stammvm_core.data into ${_STAMMVM_BUILD_WASM_DIR}"
        )
    endif()

    find_program(_STAMMVM_FLUTTER_EXE
        NAMES flutter flutter.bat
        HINTS "$ENV{USERPROFILE}/flutter/bin" "C:/src/flutter/bin" "C:/flutter/bin"
    )
    if(_STAMMVM_FLUTTER_EXE)
        set(_STAMMVM_WEB_DEFINES "")
        if(STAMMVM_WASM_CHROMELESS)
            list(APPEND _STAMMVM_WEB_DEFINES "--dart-define=STAMMVM_CHROMELESS=true")
        endif()
        if(STAMMVM_WASM_GAME_ID)
            list(APPEND _STAMMVM_WEB_DEFINES "--dart-define=STAMMVM_GAME_ID=${STAMMVM_WASM_GAME_ID}")
        endif()
        if(STAMMVM_WASM_ENGINE_ID)
            list(APPEND _STAMMVM_WEB_DEFINES "--dart-define=STAMMVM_ENGINE_ID=${STAMMVM_WASM_ENGINE_ID}")
        endif()
        if(STAMMVM_WASM_GAME_TITLE)
            list(APPEND _STAMMVM_WEB_DEFINES "--dart-define=STAMMVM_GAME_TITLE=${STAMMVM_WASM_GAME_TITLE}")
        endif()
        add_custom_target(StammVM_Wasm_App
            COMMAND "${_STAMMVM_FLUTTER_EXE}" build web --release --no-wasm-dry-run --output="${_STAMMVM_BUILD_WEB_DIR}" ${_STAMMVM_WEB_DEFINES}
            WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/ports/flutter"
            DEPENDS stammvm_core_wasm
            COMMENT "Building Flutter Web bundle directly into ${_STAMMVM_BUILD_WEB_DIR}"
            USES_TERMINAL
        )
    endif()
endfunction()

if(TARGET stammvm_core)
    _stammvm_configure_wasm_target()
else()
    cmake_language(DEFER DIRECTORY "${CMAKE_CURRENT_SOURCE_DIR}" CALL _stammvm_configure_wasm_target)
endif()
