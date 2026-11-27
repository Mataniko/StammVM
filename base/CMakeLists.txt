add_library(stammvm_base OBJECT
    main.cpp
    commandLine.cpp
    plugins.cpp
    version.cpp
)

add_library(StammVM::Base ALIAS stammvm_base)
target_compile_features(stammvm_base PUBLIC cxx_std_20)
target_link_libraries(stammvm_base PRIVATE StammVM::Includes)
