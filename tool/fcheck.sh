#!/bin/sh
# Runs fCheck at the version tool/fcheck.env pins, with the options given,
# and exits with fCheck's code: check.sh, release.sh and CI all run it.
#
# Usage: tool/fcheck.sh [fcheck options]   e.g. tool/fcheck.sh --strict

. "$(dirname "$0")/fcheck.env"
# Install the pinned version into the isolated cache, then run it.
# Note: `dart pub cache exec` doesn't exist on all Dart SDK versions; `pub global run` does.
dart pub global activate fcheck "$FCHECK_VERSION" > /dev/null
exec dart pub global run fcheck "$@"
