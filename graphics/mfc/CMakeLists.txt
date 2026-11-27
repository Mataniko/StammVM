add_library(scummvm_mfc OBJECT
    afx.cpp
    bitmap.cpp
    bitmap_button.cpp
    brush.cpp
    button.cpp
    cmd_target.cpp
    dc.cpp
    dialog.cpp
    document.cpp
    doc_manager.cpp
    doc_template.cpp
    edit.cpp
    file.cpp
    font.cpp
    frame_wnd.cpp
    gdi_object.cpp
    global_functions.cpp
    ifstream.cpp
    joystickapi.cpp
    listbox.cpp
    menu.cpp
    object.cpp
    paint_dc.cpp
    palette.cpp
    pen.cpp
    rgn.cpp
    scrollbar.cpp
    scroll_view.cpp
    single_doc_template.cpp
    static.cpp
    string.cpp
    view.cpp
    wingdi.cpp
    win_app.cpp
    win_thread.cpp
    wnd.cpp
    gfx/blitter.cpp
    gfx/cursor.cpp
    gfx/dialog_template.cpp
    gfx/fonts.cpp
    gfx/palette_map.cpp
    gfx/surface.cpp
    gfx/text_render.cpp
    libs/events.cpp
    libs/event_loop.cpp
    libs/resources.cpp
    libs/settings.cpp
)

add_library(StammVM::MFC ALIAS scummvm_mfc)
target_compile_features(scummvm_mfc PUBLIC cxx_std_20)
target_compile_definitions(scummvm_mfc PUBLIC USE_MFC)
target_link_libraries(scummvm_mfc PRIVATE StammVM::Includes)

