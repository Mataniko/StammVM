add_library(scummvm_mactoolbox OBJECT
    toolbox.cpp
    toolbox_fileman.cpp
    toolbox_menu.cpp
    toolbox_pict.cpp
    toolbox_quickdraw.cpp
    toolbox_resman.cpp
    toolbox_sound.cpp
    toolbox_text.cpp
    utils.cpp
    siphash/halfsip.cpp
)

add_library(StammVM::MacToolbox ALIAS scummvm_mactoolbox)
target_compile_features(scummvm_mactoolbox PUBLIC cxx_std_20)
target_compile_definitions(scummvm_mactoolbox PUBLIC USE_MACTOOLBOX)
target_link_libraries(scummvm_mactoolbox PRIVATE StammVM::Includes)

