#!/bin/sh
# Build AliceHub.app for macOS (Apple Silicon / arm64 PoC).
#
# Requirements: Xcode command line tools, CMake >= 3.18, Ninja, Homebrew with
#   brew install glew libsndfile sdl2_mixer bison ninja
# Python 3 with Pillow is needed for the catalog artwork (the system
# /usr/bin/python3 works if Pillow is installed; otherwise pass
# ALICEHUB_PYTHON=/path/to/python3).
set -eu

ROOT=$(cd "$(dirname "$0")/../.." && pwd)
BUILD=${1:-"$ROOT/build-macos"}
BREW_PREFIX=${ALICEHUB_BREW_PREFIX:-$(brew --prefix)}
PYTHON=${ALICEHUB_PYTHON:-/usr/bin/python3}
BISON=${ALICEHUB_BISON:-$BREW_PREFIX/opt/bison/bin/bison}
FLEX=${ALICEHUB_FLEX:-/usr/bin/flex}
ARCHS=${ALICEHUB_ARCHS:-arm64}

if [ ! -x "$BISON" ]; then
  echo "error: bison not found at $BISON (brew install bison)" >&2
  exit 1
fi
if ! "$PYTHON" -c 'import PIL' >/dev/null 2>&1; then
  echo "error: Python Pillow is required for artwork ($PYTHON)" >&2
  exit 1
fi

cmake -S "$ROOT/cmake/macos" -B "$BUILD" -G Ninja \
  -DCMAKE_BUILD_TYPE=Release \
  -DCMAKE_OSX_ARCHITECTURES="$ARCHS" \
  -DALICEHUB_BREW_PREFIX="$BREW_PREFIX" \
  -DPython3_EXECUTABLE="$PYTHON" \
  -DBISON_EXECUTABLE="$BISON" \
  -DFLEX_EXECUTABLE="$FLEX"

cmake --build "$BUILD" --target macos_bundle

echo
echo "Built: $BUILD/AliceHub.app"
echo "Run:   open \"$BUILD/AliceHub.app\""
