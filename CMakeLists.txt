cmake_minimum_required(VERSION 3.20)
project(resrt VERSION 0.1.0 LANGUAGES CXX C)

set(CMAKE_CXX_STANDARD 20)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_C_STANDARD 11)
set(CMAKE_C_STANDARD_REQUIRED ON)

# Options
option(RESRT_BUILD_TESTS "Build tests" ON)
option(RESRT_BUILD_EXAMPLES "Build examples" ON)
option(RESRT_ENABLE_ASAN "Enable AddressSanitizer" OFF)

# Find JavaScriptCore
if(APPLE)
    # macOS/iOS: Use system framework
    find_library(JAVASCRIPTCORE_FRAMEWORK JavaScriptCore REQUIRED)
    set(JAVASCRIPTCORE_LIBRARIES ${JAVASCRIPTCORE_FRAMEWORK})
    set(JAVASCRIPTCORE_INCLUDE_DIRS "")
    message(STATUS "Found JavaScriptCore: ${JAVASCRIPTCORE_FRAMEWORK}")
else()
    # Linux/Other: Use pkg-config
    find_package(PkgConfig REQUIRED)
    pkg_check_modules(JAVASCRIPTCORE REQUIRED javascriptcoregtk-4.0)
    message(STATUS "Found JavaScriptCore: ${JAVASCRIPTCORE_LIBRARIES}")
endif()

# Sanitizer options
if(RESRT_ENABLE_ASAN)
    add_compile_options(-fsanitize=address -fno-omit-frame-pointer)
    add_link_options(-fsanitize=address)
endif()

# Source files
set(RESRT_SOURCES
    src/runtime/runtime.cpp
    src/runtime/context.cpp
    src/runtime/value.cpp
    src/primitives/primitive_registry.cpp
    src/primitives/caml_obj.cpp
    src/primitives/caml_array.cpp
    src/primitives/caml_curry.cpp
    src/primitives/caml_exceptions.cpp
    src/primitives/caml_string.cpp
    src/primitives/caml_int64.cpp
    src/primitives/caml_float.cpp
    src/primitives/caml_io.cpp
    src/primitives/belt_array.cpp
    src/modules/module_loader.cpp
    src/modules/resolver.cpp
)

# Public headers
set(RESRT_PUBLIC_HEADERS
    include/resrt/runtime.h
    include/resrt/module_loader.h
    include/resrt/primitives.h
)

# Create static library
add_library(resrt STATIC ${RESRT_SOURCES})

target_include_directories(resrt
    PUBLIC
        $<BUILD_INTERFACE:${CMAKE_CURRENT_SOURCE_DIR}/include>
        $<INSTALL_INTERFACE:include>
    PRIVATE
        ${JAVASCRIPTCORE_INCLUDE_DIRS}
)

target_link_libraries(resrt
    PUBLIC
        ${JAVASCRIPTCORE_LIBRARIES}
)

if(APPLE)
    target_compile_options(resrt PRIVATE -framework JavaScriptCore)
endif()

# Compiler warnings
if(MSVC)
    target_compile_options(resrt PRIVATE /W4)
else()
    target_compile_options(resrt PRIVATE 
        -Wall 
        -Wextra 
        -Wpedantic
        -Wno-unused-parameter
    )
endif()

# Tests
if(RESRT_BUILD_TESTS)
    enable_testing()
    add_subdirectory(tests)
endif()

# Examples
if(RESRT_BUILD_EXAMPLES)
    add_subdirectory(examples)
endif()

# Install targets
install(TARGETS resrt
    ARCHIVE DESTINATION lib
    LIBRARY DESTINATION lib
    RUNTIME DESTINATION bin
)

install(FILES ${RESRT_PUBLIC_HEADERS}
    DESTINATION include/resrt
)

# Package config
include(CMakePackageConfigHelpers)
write_basic_package_version_file(
    "${CMAKE_CURRENT_BINARY_DIR}/resrtConfigVersion.cmake"
    VERSION ${PROJECT_VERSION}
    COMPATIBILITY SameMajorVersion
)

# Print configuration
message(STATUS "")
message(STATUS "ReScript Runtime for JSC Configuration:")
message(STATUS "  Version: ${PROJECT_VERSION}")
message(STATUS "  Build tests: ${RESRT_BUILD_TESTS}")
message(STATUS "  Build examples: ${RESRT_BUILD_EXAMPLES}")
message(STATUS "  Enable ASan: ${RESRT_ENABLE_ASAN}")
message(STATUS "  JavaScriptCore: ${JAVASCRIPTCORE_LIBRARIES}")
message(STATUS "")
