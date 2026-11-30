#!/usr/bin/env bash
source "$(dirname "$0")/env.sh"
cd "$PROJECT_ROOT/client"
exec flutter --no-version-check run -d web-server --web-hostname 127.0.0.1 --web-port 3001 \
  --dart-define="API_BASE_URL=http://127.0.0.1:$FUNDBUERO_BACKEND_PORT" "$@"
