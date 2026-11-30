#!/usr/bin/env bash
set -euo pipefail
PROJECT_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
FUNDBUERO_BACKEND_PORT="${FUNDBUERO_BACKEND_PORT:-8082}"
LOCAL_FLUTTER="$PROJECT_ROOT/../../work/flutter"
if [[ -n "${FUNDBUERO_FLUTTER_SDK:-}" ]]; then
  if [[ ! -x "$FUNDBUERO_FLUTTER_SDK/bin/flutter" ]]; then
    echo "FUNDBUERO_FLUTTER_SDK muss auf ein Flutter SDK zeigen." >&2
    exit 1
  fi
  export PATH="$FUNDBUERO_FLUTTER_SDK/bin:$PATH"
elif [[ -x "$LOCAL_FLUTTER/bin/flutter" ]]; then
  export PATH="$LOCAL_FLUTTER/bin:$PATH"
elif ! command -v flutter >/dev/null 2>&1; then
  echo "Flutter fehlt. Bitte das Flutter SDK in PATH aufnehmen." >&2
  exit 1
fi
