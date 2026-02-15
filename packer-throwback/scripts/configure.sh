#!/usr/bin/env bash
# Packer provisioner: install deps, clone trodemaster/netatalk@aurp, build and install (same process as rebuild.sh + COMPILATION.md).
set -euo pipefail

export DEBIAN_FRONTEND=noninteractive
NETATALK_DIR="${HOME}/code/netatalk"
NETATALK_BRANCH="aurp"
# Use deploy token in URL if set (avoids leaving token in git config)
if [[ -n "${GITHUB_DEPLOY_TOKEN:-}" ]]; then
  NETATALK_REPO="https://${GITHUB_DEPLOY_TOKEN}@github.com/trodemaster/netatalk.git"
else
  NETATALK_REPO="https://github.com/trodemaster/netatalk.git"
fi

# Static IP for throwback VM; used for aurp-listen. Netplan file written at end of script only.
THROWBACK_STATIC_IP="192.168.0.122"

echo "==> Installing build dependencies..."
sudo apt-get update -qq
sudo apt-get install -y --no-install-recommends \
  bison \
  ca-certificates \
  cmark-gfm \
  cracklib-runtime \
  file \
  flex \
  gcc \
  git \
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
  python3 \
  python-is-python3 \
  quota \
  systemtap-sdt-dev \
  tcpd \
  tracker \
  tracker-miner-fs

echo "==> Cloning netatalk (branch ${NETATALK_BRANCH}) to ${NETATALK_DIR}..."
mkdir -p "$(dirname "${NETATALK_DIR}")"
if [[ -d "${NETATALK_DIR}/.git" ]]; then
  cd "${NETATALK_DIR}"
  git fetch origin "${NETATALK_BRANCH}"
  git checkout "${NETATALK_BRANCH}"
  git pull --ff-only || true
else
  git clone --depth 1 --branch "${NETATALK_BRANCH}" "${NETATALK_REPO}" "${NETATALK_DIR}"
  cd "${NETATALK_DIR}"
fi
# Remove token from remote URL if it was used (avoid persisting in .git/config)
if [[ -n "${GITHUB_DEPLOY_TOKEN:-}" ]]; then
  git remote set-url origin "https://github.com/trodemaster/netatalk.git"
fi
unset GITHUB_DEPLOY_TOKEN

echo "==> Stopping netatalk services if present..."
sudo systemctl stop atalkd netatalk 2>/dev/null || true

echo "==> Configuring with meson..."
meson setup build \
  -Dbuildtype=release \
  -Dwith-appletalk=true \
  -Dwith-cups-pap-backend=true \
  -Dwith-dbus-sysconf-path=/usr/share/dbus-1/system.d \
  -Dwith-init-hooks=false \
  -Dwith-init-style=debian-sysv,systemd \
  -Dwith-pkgconfdir-path=/etc/netatalk \
  -Dwith-tests=true \
  -Dwith-testsuite=true \
  -Dwith-cnid-default-backend=sqlite

echo "==> Compiling..."
meson compile -C build

echo "==> Installing..."
sudo meson install -C build

# Install netatalk config and start services (files uploaded by file provisioner to $HOME)
if [[ -f "${HOME}/afp.conf" ]]; then
  echo "==> Installing netatalk config and starting services..."

  # Use this VM's primary network interface and its IP (config may use placeholders; replace for build)
  PRIMARY_IF=$(ip -o -4 route show to default 2>/dev/null | awk '{print $5}' | head -1)
  if [[ -z "${PRIMARY_IF}" ]]; then
    PRIMARY_IF=$(ip -o link show | awk -F': ' '{print $2}' | grep -E '^en' | head -1)
  fi
  # Use throwback static IP for aurp-listen (matches netplan); interface name from primary NIC
  AURP_IP="${THROWBACK_STATIC_IP:-}"
  if [[ -z "${AURP_IP}" ]] && [[ -n "${PRIMARY_IF}" ]]; then
    AURP_IP=$(ip -4 -o addr show "${PRIMARY_IF}" 2>/dev/null | awk '{print $4}' | cut -d/ -f1 | head -1)
  fi
  if [[ -n "${PRIMARY_IF}" ]]; then
    echo "==> Using network interface: ${PRIMARY_IF} (aurp-listen: ${AURP_IP:-none})"
    for f in afp.conf atalkd.conf; do
      if [[ -f "${HOME}/${f}" ]]; then
        sed -i "s/lima0/${PRIMARY_IF}/g" "${HOME}/${f}"
        sed -i "s/enp12s0/${PRIMARY_IF}/g" "${HOME}/${f}"
        if [[ -n "${AURP_IP}" ]] && [[ "${f}" == "atalkd.conf" ]]; then
          sed -i "s/192.168.0.214/${AURP_IP}/g" "${HOME}/${f}"
        fi
      fi
    done
  fi

  # Appletalk kernel module: load on boot and load now so services can start
  echo "appletalk" | sudo tee /etc/modules-load.d/appletalk.conf >/dev/null
  sudo modprobe appletalk || true

  sudo mkdir -p /etc/netatalk
  # Move config files into place (backup existing first); no copies left in home
  for f in afp.conf atalkd.conf; do
    if [[ -f "${HOME}/${f}" ]]; then
      [[ -f "/etc/netatalk/${f}" ]] && sudo mv "/etc/netatalk/${f}" "/etc/netatalk/${f}.bak"
      sudo mv "${HOME}/${f}" "/etc/netatalk/${f}"
    fi
  done
  for f in netatalk.service atalkd.service; do
    if [[ -f "${HOME}/${f}" ]]; then
      [[ -f "/etc/systemd/system/${f}" ]] && sudo mv "/etc/systemd/system/${f}" "/etc/systemd/system/${f}.bak"
      sudo mv "${HOME}/${f}" "/etc/systemd/system/${f}"
    fi
  done

  # Fetch initial AURP peer list (atalkd.conf references aurp-peerlist-file /usr/local/etc/aurp_peers.txt)
  sudo mkdir -p /usr/local/etc
  if sudo curl -sf -o /usr/local/etc/aurp_peers.txt "http://kalleboo.com/GT2024.txt"; then
    echo "==> Fetched AURP peer list to /usr/local/etc/aurp_peers.txt"
  else
    echo "==> WARNING: could not fetch AURP peer list (curl failed); atalkd may start with no peers. Create /usr/local/etc/aurp_peers.txt manually if needed."
  fi

  sudo systemctl daemon-reload
  sudo systemctl enable atalkd
  sudo systemctl enable netatalk
  echo "==> atalkd and netatalk enabled (will start on next boot with static IP)."
fi

echo "==> Cleanup..."
sudo apt-get autoremove -y --purge || true
> "${HOME}/.bash_history" 2>/dev/null || true

# Netplan: static IP for throwback VM. Write only at end so nothing can apply it during build (would drop SSH).
echo "==> Writing netplan for static IP ${THROWBACK_STATIC_IP} (applies on next boot)..."
sudo rm -f /etc/netplan/00-installer-config.yaml
sudo tee /etc/netplan/00-installer-config.yaml >/dev/null <<EOF
network:
  ethernets:
    ethernet:
      match:
        name: en*
      addresses:
        - ${THROWBACK_STATIC_IP}/24
      routes:
        - to: default
          via: 192.168.0.1
      nameservers:
        addresses:
          - 8.8.8.8
          - 8.8.4.4
  version: 2
EOF
sudo chmod 600 /etc/netplan/00-installer-config.yaml
sudo netplan generate

echo "==> configure.sh done. Netatalk (aurp) installed from ${NETATALK_DIR}."
