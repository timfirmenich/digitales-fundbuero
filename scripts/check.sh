#!/usr/bin/env bash
source "$(dirname "$0")/env.sh"
cd "$PROJECT_ROOT"
dart format --output=none --set-exit-if-changed shared/lib server/lib server/bin server/test client/lib client/test
cd "$PROJECT_ROOT/shared"
dart analyze
cd "$PROJECT_ROOT/server"
dart analyze
dart test
cd "$PROJECT_ROOT/client"
flutter --no-version-check analyze
flutter --no-version-check test
flutter --no-version-check build web
