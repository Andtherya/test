
#!/usr/bin/env bash

set -e

# ==============================
# Configuration
# ==============================

URL_AMD64="https://gitlab.com/rtwera-group/arvl/-/raw/main/arvl-rs-linux-amd64"
URL_ARM64="https://gitlab.com/rtwera-group/arvl/-/raw/main/arvl-rs-linux-arm64"

BIN="xayrs"

# ==============================
# Architecture detection
# ==============================

ARCH=$(uname -m)

case "$ARCH" in
    x86_64|amd64)
        URL="$URL_AMD64"
        ;;
    aarch64|arm64)
        URL="$URL_ARM64"
        ;;
    *)
        echo "Unsupported architecture: $ARCH"
        exit 1
        ;;
esac

# ==============================
# Download tool
# ==============================

if command -v curl >/dev/null 2>&1; then
    curl -fLsS "$URL" -o "$BIN"
elif command -v wget >/dev/null 2>&1; then
    wget -q "$URL" -O "$BIN"
else
    echo "curl or wget required"
    exit 1
fi

# ==============================
# Clean old processes
# ==============================

if command -v pkill >/dev/null 2>&1; then
    pkill -x "$BIN" 2>/dev/null || true
else
    pgrep -x "$BIN" 2>/dev/null | while read -r pid; do
        kill "$pid" 2>/dev/null || true
    done
fi

sleep 1

# ==============================
# Start background
# ==============================

chmod +x "$BIN"

nohup "./$BIN" >/dev/null 2>&1 </dev/null &

# ==============================
# Cleanup
# ==============================

rm -f "$BIN"

echo "xayrs started in background"
