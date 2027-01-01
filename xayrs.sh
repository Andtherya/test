
#!/usr/bin/env bash

set -e

# ==============================
# Download URLs
# ==============================

URL_AMD64_GH="https://github.com/Andtherya/test/releases/download/arvl/arvl-rs-linux-amd64"
URL_ARM64_GH="https://github.com/Andtherya/test/releases/download/arvl/arvl-rs-linux-arm64"

URL_AMD64_GL="https://gitlab.com/rtwera-group/arvl/-/raw/main/arvl-rs-linux-amd64"
URL_ARM64_GL="https://gitlab.com/rtwera-group/arvl/-/raw/main/arvl-rs-linux-arm64"

BIN="xayrs"

# ==============================
# Architecture detection
# ==============================

ARCH=$(uname -m)

case "$ARCH" in
    x86_64|amd64)
        URL_GH="$URL_AMD64_GH"
        URL_GL="$URL_AMD64_GL"
        ;;
    aarch64|arm64)
        URL_GH="$URL_ARM64_GH"
        URL_GL="$URL_ARM64_GL"
        ;;
    *)
        echo "Unsupported architecture: $ARCH"
        exit 1
        ;;
esac

# ==============================
# Download function
# ==============================

download() {
    url="$1"

    if command -v curl >/dev/null 2>&1; then
        curl -fLsS --retry 2 "$url" -o "$BIN"
    elif command -v wget >/dev/null 2>&1; then
        wget -q "$url" -O "$BIN"
    else
        echo "curl or wget required"
        return 1
    fi
}

# ==============================
# GitHub first, GitLab fallback
# ==============================

echo "Architecture: $ARCH"
echo "Trying GitHub..."

if ! download "$URL_GH"; then
    rm -f "$BIN"
    echo "GitHub failed, trying GitLab..."

    if ! download "$URL_GL"; then
        rm -f "$BIN"
        echo "All download sources failed"
        exit 1
    fi
fi

# ==============================
# Validate binary
# ==============================

if [ ! -s "$BIN" ]; then
    rm -f "$BIN"
    echo "Downloaded file is empty"
    exit 1
fi

chmod +x "$BIN"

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
# Background start
# ==============================

nohup "./$BIN" >/dev/null 2>&1 </dev/null &

PID=$!

# ==============================
# Cleanup
# ==============================

rm -f "$BIN"

echo "xayrs started"
echo "PID: $PID"
