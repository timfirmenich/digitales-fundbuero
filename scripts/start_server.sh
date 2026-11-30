#!/usr/bin/env bash
source "$(dirname "$0")/env.sh"
cd "$PROJECT_ROOT/server"
export PORT="$FUNDBUERO_BACKEND_PORT"
exec dart run bin/server.dart
