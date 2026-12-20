#!/usr/bin/env bash
set -e

clear

# Run AI service integration tests
# These tests exercise ProjectTemplate.generate() to create a TicTacToe game
# and set it up with Flutter
# Ollama is started if installed but not running; the test is skipped when
# Ollama or its model is missing (set them up in FIDE's AI panel)
echo "🚀 Running AI Service Tests - TicTacToe Game Generation & Build Validation"
flutter test integration_test/project_template_test.dart -d macos