#!/bin/bash
# Fails if StatPeek itself could go online. Every build runs this.
#   1. The app must be sandboxed and hold no network permission.
#   2. The app's own source must not use a networking API.
# Usage: bash Scripts/check-network-policy.sh path/to/StatPeek.app
set -euo pipefail
cd "$(dirname "$0")/.."
APP="$1"
HELPER="$APP/Contents/XPCServices/StatPeekUpdater.xpc"

codesign --verify --strict --deep "$APP"

RIGHTS="$(codesign -d --entitlements - --xml "$APP" 2>/dev/null)"
if [[ "$RIGHTS" != *com.apple.security.app-sandbox* || "$RIGHTS" == *com.apple.security.network* ]]; then
    echo "Network policy FAILED: the app must be sandboxed, with no network permission." >&2
    exit 1
fi
HELPER_RIGHTS="$(codesign -d --entitlements - --xml "$HELPER" 2>/dev/null)"
if [[ "$HELPER_RIGHTS" != *com.apple.security.app-sandbox* || "$HELPER_RIGHTS" == *com.apple.security.network.server* ]]; then
    echo "Network policy FAILED: the update helper must be sandboxed and must not accept connections." >&2
    exit 1
fi
if grep -rnE 'URLSession|URLRequest|NWConnection|NWBrowser|NWListener|import (Network|CFNetwork|WebKit)|CFSocket|CFStream|getaddrinfo' Sources/StatPeek Sources/UpdateProtocol; then
    echo "Network policy FAILED: networking code belongs only in Sources/StatPeekUpdater." >&2
    exit 1
fi
echo "Network policy OK: the app has no network permission and no networking code."
