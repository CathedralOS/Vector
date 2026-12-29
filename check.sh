#!/bin/sh
set -eu
cd "$(dirname "$0")"
mkdir -p build
"${OMEGA:-omega}" build --offline --build-dir build/tests tests/build.omg
program=build/tests/illumination_tests
if [ ! -f "$program" ] && [ ! -f "$program.exe" ]; then
    program=build/tests/omega-program
fi
"$program"
echo "Illumination path, transform, stroke, coverage and pixel tests passed"
