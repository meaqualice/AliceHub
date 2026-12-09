cmake_minimum_required(VERSION 3.18)

if(POLICY CMP0135)
  cmake_policy(SET CMP0135 NEW)
endif()

project(AliceHubMacOS LANGUAGES C CXX)

set(CMAKE_C_STANDARD 11)
set(CMAKE_C_STANDARD_REQUIRED ON)
set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)

if(NOT CMAKE_BUILD_TYPE AND NOT CMAKE_CONFIGURATION_TYPES)
  set(CMAKE_BUILD_TYPE Release CACHE STRING "Build type" FORCE)
endif()

# Homebrew prefix; override with -DALICEHUB_BREW_PREFIX=...
if(NOT DEFINED ALICEHUB_BREW_PREFIX)
  set(ALICEHUB_BREW_PREFIX "/opt/homebrew" CACHE PATH "Homebrew prefix")
endif()
list(PREPEND CMAKE_PREFIX_PATH "${ALICEHUB_BREW_PREFIX}")
set(ENV{PKG_CONFIG_PATH} "${ALICEHUB_BREW_PREFIX}/lib/pkgconfig:${ALICEHUB_BREW_PREFIX}/opt/libarchive/lib/pkgconfig:$ENV{PKG_CONFIG_PATH}")

include(FetchContent)
find_package(Python3 REQUIRED COMPONENTS Interpreter)

get_filename_component(REPO_ROOT "${CMAKE_CURRENT_LIST_DIR}/../.." ABSOLUTE)

add_compile_options(-ffunction-sections -fdata-sections)
add_link_options(-Wl,-dead_strip)

# Reuse the existing POSIX/desktop code paths ("ALICEHUB_LINUX" is really
# "POSIX desktop" in this tree); ALICEHUB_MACOS is the Apple-specific switch.
set(ALICEHUB_MACOS ON CACHE BOOL "Build AliceHub and bundled engines for macOS" FORCE)
set(ALICEHUB_LINUX ON CACHE BOOL "Reuse POSIX desktop code paths" FORCE)
set(XSYSTEM35_SDL_VERSION "2" CACHE STRING "SDL major version (2 or 3)" FORCE)
set(ENABLE_DEBUGGER OFF CACHE BOOL "Disable xsystem35 built-in debugger" FORCE)
set(CGLM_SHARED OFF CACHE BOOL "" FORCE)
set(CGLM_STATIC ON CACHE BOOL "" FORCE)
set(BUILD_SHARED_LIBS OFF CACHE BOOL "" FORCE)

set(ALICEHUB_APP_VERSION "" CACHE STRING "AliceHub application version string")
if(NOT ALICEHUB_APP_VERSION)
  execute_process(
    COMMAND git describe --tags --always
    WORKING_DIRECTORY "${REPO_ROOT}"
    RESULT_VARIABLE _alicehub_git_rc
    OUTPUT_VARIABLE _alicehub_git_ver
    OUTPUT_STRIP_TRAILING_WHITESPACE
    ERROR_QUIET)
  if(_alicehub_git_rc EQUAL 0 AND _alicehub_git_ver)
    set(ALICEHUB_APP_VERSION "${_alicehub_git_ver}" CACHE STRING "AliceHub application version string" FORCE)
  else()
    set(ALICEHUB_APP_VERSION "dev" CACHE STRING "AliceHub application version string" FORCE)
  endif()
endif()
message(STATUS "AliceHub macOS version: ${ALICEHUB_APP_VERSION}")

set(ALICEHUB_LINUX_ASSETS_DIR "${CMAKE_BINARY_DIR}/share/alicehub" CACHE PATH "Shared AliceHub assets" FORCE)

# ---------------------------------------------------------------------------
# SDL2 (upstream 2.32.10, not Homebrew's sdl2-compat shim) + minimal SDL2_mixer
# ---------------------------------------------------------------------------
# Static SDL2 keeps the .app self-contained and avoids mixing Homebrew's
# sdl2-compat shim with the bundled SDL2.
set(SDL_SHARED OFF CACHE BOOL "" FORCE)
set(SDL_STATIC ON CACHE BOOL "" FORCE)
set(SDL_TEST OFF CACHE BOOL "" FORCE)
FetchContent_Declare(
  alicehub_sdl2
  URL https://github.com/libsdl-org/SDL/releases/download/release-2.32.10/SDL2-2.32.10.tar.gz
  URL_HASH SHA256=5f5993c530f084535c65a6879e9b26ad441169b3e25d789d83287040a9ca5165
)
FetchContent_MakeAvailable(alicehub_sdl2)
set(ALICEHUB_SDL2_LICENSE_FILE "${alicehub_sdl2_SOURCE_DIR}/LICENSE.txt" CACHE FILEPATH "" FORCE)

set(SDL2MIXER_VENDORED OFF CACHE BOOL "" FORCE)
set(SDL2MIXER_DEPS_SHARED OFF CACHE BOOL "" FORCE)
set(SDL2MIXER_INSTALL OFF CACHE BOOL "" FORCE)
set(SDL2MIXER_SAMPLES OFF CACHE BOOL "" FORCE)
set(SDL2MIXER_FLAC ON CACHE BOOL "" FORCE)
set(SDL2MIXER_FLAC_DRFLAC ON CACHE BOOL "" FORCE)
set(SDL2MIXER_FLAC_LIBFLAC OFF CACHE BOOL "" FORCE)
set(SDL2MIXER_GME OFF CACHE BOOL "" FORCE)
set(SDL2MIXER_MOD OFF CACHE BOOL "" FORCE)
set(SDL2MIXER_MIDI OFF CACHE BOOL "" FORCE)
set(SDL2MIXER_OPUS OFF CACHE BOOL "" FORCE)
set(SDL2MIXER_WAVPACK OFF CACHE BOOL "" FORCE)
set(SDL2MIXER_MP3 ON CACHE BOOL "" FORCE)
set(SDL2MIXER_MP3_MINIMP3 ON CACHE BOOL "" FORCE)
set(SDL2MIXER_MP3_MPG123 OFF CACHE BOOL "" FORCE)
set(SDL2MIXER_VORBIS "STB" CACHE STRING "" FORCE)
FetchContent_Declare(
  alicehub_sdl2_mixer
  URL https://github.com/libsdl-org/SDL_mixer/releases/download/release-2.8.1/SDL2_mixer-2.8.1.tar.gz
  URL_HASH SHA1=b38a337de10b04c51053ca0d17b57c31f5dcdd96
)
FetchContent_MakeAvailable(alicehub_sdl2_mixer)
set(ALICEHUB_SDL2_MIXER_LICENSE_FILE "${alicehub_sdl2_mixer_SOURCE_DIR}/LICENSE.txt" CACHE FILEPATH "" FORCE)
set(ALICEHUB_MINIMP3_LICENSE_FILE "${alicehub_sdl2_mixer_SOURCE_DIR}/src/codecs/minimp3/LICENSE" CACHE FILEPATH "" FORCE)
set(ALICEHUB_DR_FLAC_LICENSE_FILE "${alicehub_sdl2_mixer_SOURCE_DIR}/src/codecs/dr_libs/LICENSE" CACHE FILEPATH "" FORCE)

add_library(sdl_mixer INTERFACE)
target_link_libraries(sdl_mixer INTERFACE SDL2_mixer::SDL2_mixer-static)
target_include_directories(sdl_mixer INTERFACE "${alicehub_sdl2_mixer_SOURCE_DIR}/include")
file(MAKE_DIRECTORY "${CMAKE_BINARY_DIR}/pkgconfig")
file(WRITE "${CMAKE_BINARY_DIR}/pkgconfig/SDL2_mixer.pc"
  "Name: SDL2_mixer\n"
  "Description: Minimal static SDL2_mixer for AliceHub macOS\n"
  "Version: 2.8.1\n"
  "Cflags: -I${alicehub_sdl2_mixer_SOURCE_DIR}/include\n")
set(ENV{PKG_CONFIG_PATH} "${CMAKE_BINARY_DIR}/pkgconfig:$ENV{PKG_CONFIG_PATH}")

# ---------------------------------------------------------------------------
# System dependencies (Homebrew / macOS SDK)
# ---------------------------------------------------------------------------
set(LibArchive_INCLUDE_DIR "${ALICEHUB_BREW_PREFIX}/opt/libarchive/include" CACHE PATH "" FORCE)
set(LibArchive_LIBRARY "${ALICEHUB_BREW_PREFIX}/opt/libarchive/lib/libarchive.dylib" CACHE FILEPATH "" FORCE)
find_package(LibArchive REQUIRED)
set(ALICEHUB_LIBARCHIVE_LICENSE_FILE "${REPO_ROOT}/licenses/third_party/libarchive.txt" CACHE FILEPATH "" FORCE)
find_package(CURL REQUIRED)
set(ALICEHUB_CURL_LICENSE_FILE "${REPO_ROOT}/licenses/third_party/curl.txt" CACHE FILEPATH "" FORCE)

add_subdirectory("${CMAKE_CURRENT_LIST_DIR}/../switch/hub" hub)
add_subdirectory("${CMAKE_CURRENT_LIST_DIR}/../../xsystem4" xsystem4)
add_subdirectory("${CMAKE_CURRENT_LIST_DIR}/../../xsystem35" xsystem35)
add_subdirectory("${CMAKE_CURRENT_LIST_DIR}/../system3" system3)

# Locate system3-sdl2 fetched source directory for bundled mda/.
FetchContent_GetProperties(system3_source SOURCE_DIR SYSTEM3_SOURCE_DIR)
if(NOT SYSTEM3_SOURCE_DIR)
  get_directory_property(SYSTEM3_SOURCE_DIR
    DIRECTORY "${CMAKE_CURRENT_LIST_DIR}/../system3"
    DEFINITION system3_source_SOURCE_DIR)
endif()

# Generate catalog artwork using the shared Switch/Hub artwork packager.
set(ANDROID_MAIN_DIR "${REPO_ROOT}/project/app/src/main")
set(ARTWORK_SCRIPT "${CMAKE_CURRENT_LIST_DIR}/../switch/generate_artwork.py")
set(ARTWORK_OUT_DIR "${CMAKE_BINARY_DIR}/generated-artwork")
set(ARTWORK_STAMP "${ARTWORK_OUT_DIR}/artwork_index.inc")

file(GLOB _artwork_icons CONFIGURE_DEPENDS
  "${ANDROID_MAIN_DIR}/res/drawable-nodpi/ic_game_*.webp"
  "${ANDROID_MAIN_DIR}/res/drawable-nodpi/ic_game_*.png")
file(GLOB _artwork_strings CONFIGURE_DEPENDS "${ANDROID_MAIN_DIR}/res/values*/strings.xml")

add_custom_command(
  OUTPUT "${ARTWORK_STAMP}"
  COMMAND ${CMAKE_COMMAND} -E make_directory "${ARTWORK_OUT_DIR}"
  COMMAND ${CMAKE_COMMAND} -E remove_directory "${ARTWORK_OUT_DIR}/artwork"
  COMMAND "${Python3_EXECUTABLE}" "${ARTWORK_SCRIPT}"
    "${ANDROID_MAIN_DIR}"
    "${ARTWORK_OUT_DIR}"
    "${ARTWORK_OUT_DIR}"
  DEPENDS
    "${ARTWORK_SCRIPT}"
    "${ANDROID_MAIN_DIR}/java/io/github/kichikuou/xsystem4/GameCatalog.kt"
    "${ANDROID_MAIN_DIR}/java/io/github/kichikuou/xsystem4/OnlineInstaller.kt"
    ${_artwork_icons}
    ${_artwork_strings}
  COMMENT "Generating AliceHub catalog artwork for the macOS app"
  VERBATIM)

add_custom_target(alicehub_macos_artwork DEPENDS "${ARTWORK_STAMP}")

# Stage the complete .app bundle.
set(APP_DIR "${CMAKE_BINARY_DIR}/AliceHub.app")
set(APPCONTENTS "${APP_DIR}/Contents")
set(APPMACOS "${APPCONTENTS}/MacOS")
set(APPSHARE "${APPCONTENTS}/share/alicehub")
set(APP_RESOURCES "${APPCONTENTS}/Resources")

configure_file("${CMAKE_CURRENT_LIST_DIR}/Info.plist.in" "${CMAKE_BINARY_DIR}/Info.plist" @ONLY)

add_custom_target(macos_bundle ALL
  COMMAND ${CMAKE_COMMAND} -E make_directory
    "${APPMACOS}" "${APP_RESOURCES}" "${APPSHARE}"
  COMMAND ${CMAKE_COMMAND} -E copy_if_different "$<TARGET_FILE:AliceHub>" "${APPMACOS}/AliceHub"
  COMMAND ${CMAKE_COMMAND} -E copy_if_different "$<TARGET_FILE:xsystem4>" "${APPMACOS}/xsystem4"
  COMMAND ${CMAKE_COMMAND} -E copy_if_different "$<TARGET_FILE:xsystem35>" "${APPMACOS}/xsystem35"
  COMMAND ${CMAKE_COMMAND} -E copy_if_different "$<TARGET_FILE:system3>" "${APPMACOS}/system3"
  # Hub assets staged at configure time (fonts, artwork, support, save-unlock).
  COMMAND ${CMAKE_COMMAND} -E copy_directory "${CMAKE_BINARY_DIR}/share/alicehub" "${APPSHARE}"
  # Engine assets.
  COMMAND ${CMAKE_COMMAND} -E make_directory
    "${APPSHARE}/fonts" "${APPSHARE}/soundfonts" "${APPSHARE}/xsystem4/shaders" "${APPSHARE}/system3/mda" "${APPSHARE}/system3/fonts"
  COMMAND ${CMAKE_COMMAND} -E copy_if_different "${REPO_ROOT}/xsystem4/fonts/VL-Gothic-Regular.ttf" "${APPSHARE}/fonts/VL-Gothic-Regular.ttf"
  COMMAND ${CMAKE_COMMAND} -E copy_if_different "${REPO_ROOT}/xsystem4/fonts/HanaMinA.ttf" "${APPSHARE}/fonts/HanaMinA.ttf"
  COMMAND ${CMAKE_COMMAND} -E copy_if_different "${REPO_ROOT}/xsystem35/fonts/MTLc3m.ttf" "${APPSHARE}/fonts/MTLc3m.ttf"
  COMMAND ${CMAKE_COMMAND} -E copy_if_different "${REPO_ROOT}/xsystem35/fonts/mincho.ttf" "${APPSHARE}/fonts/mincho.ttf"
  COMMAND ${CMAKE_COMMAND} -E copy_if_different "${REPO_ROOT}/xsystem35/soundfonts/TimGM6mb.sf2" "${APPSHARE}/soundfonts/TimGM6mb.sf2"
  COMMAND ${CMAKE_COMMAND} -E copy_directory "${REPO_ROOT}/xsystem4/shaders" "${APPSHARE}/xsystem4/shaders"
  COMMAND ${CMAKE_COMMAND} -E copy_directory "${SYSTEM3_SOURCE_DIR}/resources/mda" "${APPSHARE}/system3/mda"
  COMMAND ${CMAKE_COMMAND} -E copy_if_different "${CMAKE_BINARY_DIR}/Info.plist" "${APPCONTENTS}/Info.plist"
  COMMAND /bin/sh "${CMAKE_CURRENT_LIST_DIR}/make-icns.sh"
    "${REPO_ROOT}/project/app/src/main/res/mipmap-xxxhdpi/ic_launcher.png" "${APP_RESOURCES}/icon.icns"
  DEPENDS AliceHub xsystem4 xsystem35 system3 alicehub_macos_artwork
  COMMENT "Staging AliceHub.app at ${APP_DIR}"
  VERBATIM)
