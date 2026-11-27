add_library(scummvm_engines OBJECT
    engine.cpp
    game.cpp
    advancedDetector.cpp
    metaengine.cpp
    savestate.cpp
    obsolete.cpp
    achievements.cpp
)

add_library(StammVM::Engines ALIAS scummvm_engines)
target_compile_features(scummvm_engines PUBLIC cxx_std_20)
target_link_libraries(scummvm_engines PRIVATE StammVM::Includes)

# Engine Build Presets: ALL, STABLE, UNSTABLE, NONE
set(ENGINES_PRESET "ALL" CACHE STRING "Engine inclusion preset (ALL, STABLE, UNSTABLE, NONE)")
set_property(CACHE ENGINES_PRESET PROPERTY STRINGS ALL STABLE UNSTABLE NONE)

# Preset transition detection: if ENGINES_PRESET explicitly changes between runs, refresh engine defaults
if(DEFINED STAMMVM_LAST_ENGINES_PRESET AND NOT "${ENGINES_PRESET}" STREQUAL "${STAMMVM_LAST_ENGINES_PRESET}")
    set(RESET_PRESET_DEFAULTS TRUE)
else()
    set(RESET_PRESET_DEFAULTS FALSE)
endif()
set(STAMMVM_LAST_ENGINES_PRESET "${ENGINES_PRESET}" CACHE INTERNAL "Last engine preset used" FORCE)

# Categorization of engines
set(STABLE_ENGINES
    agi agos cine cruise drascula dreamweb gob kyra lure plumbers
    queen saga sci scumm sky sword1 sword2 teenagent tinsel touche tsage
)
set(UNSTABLE_ENGINES
    # Future work-in-progress or unstable engines go here
)

file(GLOB ENGINE_ENTRIES RELATIVE ${CMAKE_CURRENT_SOURCE_DIR} *)

foreach(entry ${ENGINE_ENTRIES})
    if(IS_DIRECTORY ${CMAKE_CURRENT_SOURCE_DIR}/${entry})
        string(TOUPPER ${entry} ENG_UPPER)
        
        # Determine default state based on preset
        if(ENGINES_PRESET STREQUAL "ALL")
            set(DEFAULT_ENG_STATE ON)
        elseif(ENGINES_PRESET STREQUAL "STABLE")
            if(entry IN_LIST STABLE_ENGINES)
                set(DEFAULT_ENG_STATE ON)
            else()
                set(DEFAULT_ENG_STATE OFF)
            endif()
        elseif(ENGINES_PRESET STREQUAL "UNSTABLE")
            if(entry IN_LIST UNSTABLE_ENGINES)
                set(DEFAULT_ENG_STATE ON)
            else()
                set(DEFAULT_ENG_STATE OFF)
            endif()
        elseif(ENGINES_PRESET STREQUAL "NONE")
            set(DEFAULT_ENG_STATE OFF)
        else()
            set(DEFAULT_ENG_STATE ON)
        endif()

        # Define or update CMake option (preserve user CLI options on initial run)
        if(RESET_PRESET_DEFAULTS)
            set(ENABLE_${ENG_UPPER} ${DEFAULT_ENG_STATE} CACHE BOOL "Enable ${entry} engine" FORCE)
        else()
            set(ENABLE_${ENG_UPPER} ${DEFAULT_ENG_STATE} CACHE BOOL "Enable ${entry} engine")
        endif()

        if(NOT ENABLE_${ENG_UPPER})
            message(STATUS "Engine [${entry}] disabled")
        endif()
    endif()
endforeach()

# Find Python interpreter to run generator
find_package(Python3 REQUIRED COMPONENTS Interpreter)

# Execute generator to emit target graph and plugin tables
set(GENERATED_CMAKE "${CMAKE_CURRENT_BINARY_DIR}/generated_engines.cmake")
set(PLUGINS_TABLE "${CMAKE_CURRENT_BINARY_DIR}/plugins_table.h")
set(DETECTION_TABLE "${CMAKE_CURRENT_BINARY_DIR}/detection_table.h")
set(GENERATOR_CACHE "${CMAKE_CURRENT_BINARY_DIR}/.engines_generator.hash")

execute_process(
    COMMAND "${Python3_EXECUTABLE}" "${CMAKE_SOURCE_DIR}/scripts/generate_engines_cmake.py"
        --engines-dir "${CMAKE_CURRENT_SOURCE_DIR}"
        --output-cmake "${GENERATED_CMAKE}"
        --plugins-table "${PLUGINS_TABLE}"
        --detection-table "${DETECTION_TABLE}"
        --cache-file "${GENERATOR_CACHE}"
    RESULT_VARIABLE GEN_RESULT
)

if(NOT GEN_RESULT EQUAL 0)
    message(FATAL_ERROR "Failed to generate engine CMake targets")
endif()

# Re-run CMake if any configure.engine, module.mk, or generator script changes
file(GLOB_RECURSE ENGINE_MANIFEST_DEPENDS
    "${CMAKE_CURRENT_SOURCE_DIR}/*/configure.engine"
    "${CMAKE_CURRENT_SOURCE_DIR}/*/module.mk"
)

set_property(DIRECTORY APPEND PROPERTY CMAKE_CONFIGURE_DEPENDS
    "${CMAKE_SOURCE_DIR}/scripts/generate_engines_cmake.py"
    ${ENGINE_MANIFEST_DEPENDS}
)

# Instantiate engine targets
set(ENGINE_OBJECT_LIST "")
set(STAMMVM_ACTIVE_SUBSYSTEMS "")
include("${GENERATED_CMAKE}")

# Propagate all active engine objects to parent scope
# Propagate all active engine objects and active subsystems to parent scope
set(STAMMVM_ALL_ENGINES_OBJECTS ${ENGINE_OBJECT_LIST} PARENT_SCOPE)
set(STAMMVM_ACTIVE_SUBSYSTEMS ${STAMMVM_ACTIVE_SUBSYSTEMS} PARENT_SCOPE)
set(STAMMVM_ACTIVE_SUBSYSTEM_OBJECTS ${STAMMVM_ACTIVE_SUBSYSTEM_OBJECTS} PARENT_SCOPE)
