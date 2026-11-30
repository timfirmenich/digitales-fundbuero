#!/usr/bin/env bash
source "$(dirname "$0")/env.sh"
cd "$PROJECT_ROOT/shared"
dart pub get
cd "$PROJECT_ROOT/server"
dart pub get
cd "$PROJECT_ROOT/client"
flutter --no-version-check pub get
