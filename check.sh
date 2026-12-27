#!/bin/sh
set -eu
cd "$(dirname "$0")"
mkdir -p build
"${OMEGA:-omega}" build --offline --build-dir build/tests tests/build.omg
build/tests/omega-program
echo "Illumination path, transform, stroke, coverage and pixel tests passed"
