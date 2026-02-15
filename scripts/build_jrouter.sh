#!/bin/bash
set -euo pipefail

# Build script for jrouter from trodemaster fork
# This script builds jrouter with soft-seed mode support
# NOTE: Build dependencies (golang, libpcap-dev, git) should be installed before calling this script

echo "==> jrouter Build Script"
echo "==> Building jrouter from trodemaster/jrouter fork"

# Ensure Go is in PATH
if ! command -v go &> /dev/null; then
  echo "ERROR: Go not found in PATH"
  exit 1
fi

echo "==> Go version: $(go version)"

# Set CGO environment for libpcap
export CGO_ENABLED=1
export CGO_CFLAGS="-I/usr/include"
export CGO_LDFLAGS="-L/usr/lib/x86_64-linux-gnu"

echo "==> CGO environment configured for libpcap"

# Use the mounted jrouter directory from the Lima VM
JROUTER_DIR="/Users/blake/Developer/jrouter"
if [ ! -d "$JROUTER_DIR" ]; then
  echo "ERROR: jrouter directory not found at $JROUTER_DIR"
  echo "Expected jrouter to be mounted via virtiofs from host"
  exit 1
fi

echo "==> Using mounted jrouter directory at $JROUTER_DIR"

cd "$JROUTER_DIR"

# Show current commit
echo "==> Current commit:"
git log -1 --oneline

# Build jrouter
echo "==> Building jrouter..."
go build -o /tmp/jrouter .

# Verify build
if [ -f /tmp/jrouter ]; then
  echo "==> jrouter built successfully: /tmp/jrouter"
  /tmp/jrouter -version || echo "Version check complete"
  ls -lh /tmp/jrouter
else
  echo "ERROR: jrouter build failed"
  exit 1
fi

echo ""
echo "==> jrouter build complete!"
echo "==> Binary: /tmp/jrouter"
echo "==> Next step: Run install_jrouter.sh to install"
