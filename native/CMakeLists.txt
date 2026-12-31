cmake_minimum_required(VERSION 3.18)
project(frem_engine LANGUAGES C CXX)

set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_CXX_EXTENSIONS OFF)

if(NOT CMAKE_BUILD_TYPE)
  set(CMAKE_BUILD_TYPE Release)
endif()

set(FREM_SOURCES
  src/engine/frem_engine.cpp
  src/export/color_export.cpp
  src/histogram/histogram_simd.cpp
  src/raw/dng_parser.cpp
  src/optics/lens_optics.cpp
)

add_library(frem_engine SHARED ${FREM_SOURCES})

target_include_directories(frem_engine
  PUBLIC
    ${CMAKE_CURRENT_SOURCE_DIR}/include
  PRIVATE
    ${CMAKE_CURRENT_SOURCE_DIR}/src
)

if(ANDROID)
  find_library(LOG_LIB log)
  target_link_libraries(frem_engine PRIVATE ${LOG_LIB})
  target_compile_definitions(frem_engine PRIVATE FREM_PLATFORM_ANDROID=1)
  # Ensure 16 KB ELF page alignment required by Android 15/16/17+ devices
  target_link_options(frem_engine PRIVATE "-Wl,-z,max-page-size=16384")
elseif(APPLE)
  target_compile_definitions(frem_engine PRIVATE FREM_PLATFORM_IOS=1)
endif()

if(MSVC)
  target_compile_options(frem_engine PRIVATE /W4)
else()
  set_source_files_properties(src/export/color_export.cpp PROPERTIES COMPILE_OPTIONS "-ffp-contract=off")
  target_compile_options(frem_engine PRIVATE
    -Wall -Wextra
    $<$<CONFIG:Release>:-O2 -fvisibility=hidden -ffunction-sections -fdata-sections>
  )
endif()
