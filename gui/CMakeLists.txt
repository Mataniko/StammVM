add_library(stammvm_gui_stubs OBJECT
    debugger.cpp
    EventRecorder.cpp
    stammvm/dialog_stubs.cpp
    stammvm/widget_stubs.cpp
    stammvm/theme_and_wm_stubs.cpp
)

add_library(StammVM::GUIStubs ALIAS stammvm_gui_stubs)
target_compile_features(stammvm_gui_stubs PUBLIC cxx_std_20)
if(MSVC)
    target_compile_options(stammvm_gui_stubs PRIVATE "/FI${CMAKE_CURRENT_SOURCE_DIR}/stammvm/debugger_nonblock.h")
else()
    target_compile_options(stammvm_gui_stubs PRIVATE "-include" "${CMAKE_CURRENT_SOURCE_DIR}/stammvm/debugger_nonblock.h")
endif()
target_link_libraries(stammvm_gui_stubs PRIVATE
    StammVM::Includes
    SDL3::SDL3
)
