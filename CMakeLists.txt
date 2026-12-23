cmake_minimum_required(VERSION 3.22)
project(AppearanceTools LANGUAGES CXX)

set(CMAKE_CXX_STANDARD 20)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_CXX_EXTENSIONS OFF)
set(CMAKE_MSVC_RUNTIME_LIBRARY "MultiThreaded$<$<CONFIG:Debug>:Debug>DLL")

find_package(CabbirdSDK 1 CONFIG REQUIRED)

find_package(nlohmann_json CONFIG QUIET)
if(NOT nlohmann_json_FOUND)
    include(FetchContent)
    FetchContent_Declare(
        nlohmann_json
        URL https://github.com/nlohmann/json/releases/download/v3.11.3/json.tar.xz
        DOWNLOAD_EXTRACT_TIMESTAMP TRUE
    )
    FetchContent_MakeAvailable(nlohmann_json)
endif()

add_library(AppearanceTools SHARED
    plugin.cpp
    runtime.cpp
    world.cpp
    world_dorm.cpp
    world_wardrobe.cpp
)

target_link_libraries(AppearanceTools PRIVATE
    Cabbird::sdk
    nlohmann_json::nlohmann_json
)

if(DEFINED CABBIRD_EXTRA_INCLUDE_DIR AND EXISTS "${CABBIRD_EXTRA_INCLUDE_DIR}")
    target_include_directories(AppearanceTools PRIVATE "${CABBIRD_EXTRA_INCLUDE_DIR}")
endif()

target_include_directories(AppearanceTools PRIVATE "${CMAKE_CURRENT_SOURCE_DIR}")

if(MSVC)
    target_compile_options(AppearanceTools PRIVATE
        /utf-8
        /EHsc
        $<$<COMPILE_LANGUAGE:CXX>:/Zc:threadSafeInit->
        $<$<COMPILE_LANGUAGE:CXX>:/permissive->)
    target_link_options(AppearanceTools PRIVATE /INCREMENTAL:NO)
endif()

set_target_properties(AppearanceTools PROPERTIES
    OUTPUT_NAME "plugin"
    PREFIX ""
    RUNTIME_OUTPUT_DIRECTORY "${CMAKE_BINARY_DIR}/bin"
    RUNTIME_OUTPUT_DIRECTORY_RELEASE "${CMAKE_BINARY_DIR}/bin"
    RUNTIME_OUTPUT_DIRECTORY_RELWITHDEBINFO "${CMAKE_BINARY_DIR}/bin"
)
