#!/bin/bash
set -euo pipefail

SERVICE_NAME="pmxcfs-ram.service"
SCRIPT_NAME="pmxcfs-ram.sh"
SERVICE_TARGET="/etc/systemd/system/${SERVICE_NAME}"
SCRIPT_TARGET="/usr/bin/${SCRIPT_NAME}"
REQUIRED_PACKAGES=(util-linux kmod e2fsprogs)

if [[ $EUID -ne 0 ]]; then
  echo "This installer must be run as root."
  exit 1
fi

if ! command -v apt-get >/dev/null 2>&1; then
  echo "apt-get not found. Please install required packages manually: ${REQUIRED_PACKAGES[*]}"
  exit 1
fi

missing_packages=()
for package in "${REQUIRED_PACKAGES[@]}"; do
  if ! dpkg -s "$package" >/dev/null 2>&1; then
    missing_packages+=("$package")
  fi
done

if (( ${#missing_packages[@]} > 0 )); then
  echo "Installing required packages: ${missing_packages[*]}"
  apt-get update
  apt-get install -y "${missing_packages[@]}"
fi

echo "Stopping pve-cluster.service before installing..."
systemctl stop pve-cluster.service
if systemctl is-active --quiet pve-cluster.service; then
  echo "Failed to stop pve-cluster.service. Aborting."
  exit 1
fi

echo "Copying ${SERVICE_NAME} to ${SERVICE_TARGET}..."
cp "${SERVICE_NAME}" "${SERVICE_TARGET}"

echo "Copying ${SCRIPT_NAME} to ${SCRIPT_TARGET} and setting executable permissions..."
cp "${SCRIPT_NAME}" "${SCRIPT_TARGET}"
chmod +x "${SCRIPT_TARGET}"

echo "Reloading systemd daemon..."
systemctl daemon-reload

echo "Enabling ${SERVICE_NAME}..."
systemctl enable "${SERVICE_NAME}"
if ! systemctl is-enabled --quiet "${SERVICE_NAME}"; then
  echo "Failed to enable ${SERVICE_NAME}."
  exit 1
fi

if [[ ! -x "${SCRIPT_TARGET}" ]]; then
  echo "Script was not installed correctly at ${SCRIPT_TARGET}."
  exit 1
fi

if [[ ! -f "${SERVICE_TARGET}" ]]; then
  echo "Service file was not installed correctly at ${SERVICE_TARGET}."
  exit 1
fi

echo "Installation complete. Reboot to activate the service, then verify:"
echo "  systemctl status ${SERVICE_NAME}"
echo "  systemctl status pve-cluster.service"
