# Mac GUI Subsystem (Windows, Menus, Dialogs, Controls, Text)
add_library(scummvm_macgui OBJECT
    datafiles.cpp
    macbutton.cpp
    macdialog.cpp
    macfontmanager.cpp
    macmenu.cpp
    macpopupmenu.cpp
    mactext-canvas.cpp
    mactext-md.cpp
    mactext.cpp
    mactextwindow.cpp
    macwidget.cpp
    macwindow.cpp
    macwindowborder.cpp
    macwindowmanager.cpp
    ${CMAKE_SOURCE_DIR}/graphics/nine_patch.cpp
)

add_library(StammVM::MacGUI ALIAS scummvm_macgui)
target_compile_features(scummvm_macgui PUBLIC cxx_std_20)
target_compile_definitions(scummvm_macgui PUBLIC USE_MACGUI)
target_link_libraries(scummvm_macgui PRIVATE StammVM::Includes)
