#!/bin/bash
set -euo pipefail

# Build script for Netatalk 4.4.0
# This script builds Netatalk from source with AppleTalk and SQLite support

echo "==> Netatalk Build Script"
echo "==> Building Netatalk 4.4.0 with AppleTalk and SQLite CNID backend"

# Install build dependencies
echo "==> Installing build dependencies..."
sudo apt-get update
sudo apt-get install --assume-yes --no-install-recommends \
  bison \
  cmark-gfm \
  cracklib-runtime \
  flex \
  libacl1-dev \
  libavahi-client-dev \
  libcrack2-dev \
  libcups2-dev \
  libdb-dev \
  libdbus-1-dev \
  libevent-dev \
  libgcrypt20-dev \
  libglib2.0-dev \
  libiniparser-dev \
  libkrb5-dev \
  libldap2-dev \
  libmariadb-dev \
  libpam0g-dev \
  libsqlite3-dev \
  libtalloc-dev \
  libtirpc-dev \
  libtracker-sparql-3.0-dev \
  libwrap0-dev \
  meson \
  ninja-build \
  quota \
  systemtap-sdt-dev \
  tcpd \
  tracker \
  tracker-miner-fs \
  git

echo "==> Build dependencies installed"

# Use the mounted netatalk directory from the Lima VM
NETATALK_DIR="/Users/blake/code/netatalk"
if [ ! -d "$NETATALK_DIR" ]; then
  echo "ERROR: Netatalk directory not found at $NETATALK_DIR"
  echo "Expected netatalk to be mounted via virtiofs from host"
  exit 1
fi

echo "==> Using mounted netatalk directory at $NETATALK_DIR"
cd "$NETATALK_DIR"

# Configure build with meson
echo "==> Configuring build with meson..."
meson setup build \
  -Dbuildtype=release \
  -Dwith-appletalk=true \
  -Dwith-cups-pap-backend=true \
  -Dwith-dbus-sysconf-path=/usr/share/dbus-1/system.d \
  -Dwith-init-hooks=false \
  -Dwith-tests=true \
  -Dwith-testsuite=true \
  -Dwith-cnid-default-backend=sqlite

echo "==> Build configured"

# Compile
echo "==> Compiling Netatalk (this may take a while)..."
meson compile -C build

echo "==> Netatalk 4.4.0 build complete!"
echo "==> Build directory: $NETATALK_DIR/build"
echo "==> Next step: Run install_netatalk.sh to install"
