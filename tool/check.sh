#!/bin/sh

TOOL_DIR="$(dirname "$0")"
CHECK_FAILURE_EXIT_CODE="1"
ANSI_RED="$(printf '\033[31m')"
ANSI_BOLD="$(printf '\033[1m')"
ANSI_BLINK="$(printf '\033[5m')"
ANSI_RESET="$(printf '\033[0m')"

show_fcheck_score_error() {
	printf '\n%s%s%s' "$ANSI_RED" "$ANSI_BOLD" "$ANSI_BLINK"
	cat <<'EOF'
################################################################
############### Expected fCheck SCORE of 100%   ################
############### Fix the remaining fCheck issues ################
################################################################
EOF
	printf '%s\n\n' "$ANSI_RESET"
}

echo --- Pub Get
flutter pub get > /dev/null || { echo "Pub get failed"; exit 1; }
echo --- Pub Outdated
flutter pub upgrade
flutter pub outdated

echo --- Analyze
flutter analyze lib test --no-pub | sed 's/^/    /'

echo --- Layers
# Always run, always passed: fCheck's layers analyzer stays on, no file
# skips it and no import goes against the layers, which the score alone
# can't tell (test/fide_layers_test.dart)
layers_output="$(flutter test test/fide_layers_test.dart --reporter=failures-only --no-pub 2>&1)" || {
	echo "$layers_output"
	exit "$CHECK_FAILURE_EXIT_CODE"
}
echo "    Layers pass"

echo --- Test
echo "    Running tests..."
test_output="$(flutter test --reporter=failures-only --no-pub 2>&1)" || {
	echo "$test_output"
	exit "$CHECK_FAILURE_EXIT_CODE"
}

echo --- fCheck
# No --svg: the README's pictures are refreshed by release.sh, so a check
# never rewrites them
"$TOOL_DIR/fcheck.sh" --strict --fix --list full
fcheck_exit_code="$?"

case "$fcheck_exit_code" in
	0)
		;;
	[1-9]|[1-9][0-9])
		show_fcheck_score_error
		;;
	*)
		echo "fCheck failed"
		exit "$CHECK_FAILURE_EXIT_CODE"
		;;
esac

# fcheck --fix can touch dependency declarations; refresh package resolution
# before formatter/analyzer reads analysis_options includes.
echo --- Pub Get post-fcheck
flutter pub get > /dev/null || { echo "Pub get failed"; exit 1; }

echo --- Format sources
dart format lib test tool
dart fix --apply

if [ "$fcheck_exit_code" -ne 0 ]; then
	exit "$CHECK_FAILURE_EXIT_CODE"
fi

