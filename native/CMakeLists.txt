cmake_minimum_required(VERSION 3.18)
project(frem_engine LANGUAGES C CXX)

set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_CXX_EXTENSIONS OFF)

# Keep binary size small for entry-level mobile devices
if(NOT CMAKE_BUILD_TYPE)
  set(CMAKE_BUILD_TYPE Release)
endif()

set(FREM_SOURCES
  src/engine/frem_engine.cpp
)

add_library(frem_engine SHARED ${FREM_SOURCES})

target_include_directories(frem_engine
  PUBLIC
    ${CMAKE_CURRENT_SOURCE_DIR}/include
  PRIVATE
    ${CMAKE_CURRENT_SOURCE_DIR}/src
)

if(ANDROID)
  find_library(GLES3_LIB GLESv3)
  find_library(EGL_LIB EGL)
  find_library(LOG_LIB log)
  find_library(ANDROID_LIB android)

  target_link_libraries(frem_engine
    PRIVATE
      ${GLES3_LIB}
      ${EGL_LIB}
      ${LOG_LIB}
      ${ANDROID_LIB}
  )
  target_compile_definitions(frem_engine PRIVATE FREM_PLATFORM_ANDROID=1)
elseif(APPLE)
  target_compile_definitions(frem_engine PRIVATE FREM_PLATFORM_IOS=1)
endif()

# Strip symbols and optimize for size/speed balance on Release builds
if(MSVC)
  target_compile_options(frem_engine PRIVATE /W4)
else()
  target_compile_options(frem_engine PRIVATE
    -Wall -Wextra
    $<$<CONFIG:Release>:-O2 -fvisibility=hidden -ffunction-sections -fdata-sections>
  )
endif()
