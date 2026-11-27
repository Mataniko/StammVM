add_library(scummvm_formats OBJECT
    cue.cpp
    disk_image.cpp
    formatinfo.cpp
    iff_container.cpp
    ini-file.cpp
    json.cpp
    markdown.cpp
    po_parser.cpp
    prodos.cpp
    quicktime.cpp
    spectrum_tape.cpp
    winexe.cpp
    winexe_ne.cpp
    winexe_pe.cpp
    xmlparser.cpp
)

add_library(StammVM::Formats ALIAS scummvm_formats)
target_compile_features(scummvm_formats PUBLIC cxx_std_20)
target_link_libraries(scummvm_formats PRIVATE StammVM::Includes)