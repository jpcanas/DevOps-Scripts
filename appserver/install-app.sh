#!/usr/bin/env bash

set -euo pipefail

# ============================================================
# Install or update MaesTrack on the app server
# ============================================================
#
# Needs the package made by local/publish-maestrack.sh and the
# file made by create-env-file.sh.
#
# Usage:
#
#   bash install-app.sh <maestrack.tar.gz>
#
# ============================================================

PACKAGE="${1:-}"

APP_USER="maestrack"
APP_FOLDER="/var/www/maestrack"
ENV_FILE="/etc/maestrack/maestrack.env"
LOGIN_PAGE="http://127.0.0.1:5000/Auth/Login"
SCRIPTS_FOLDER="$(cd "$(dirname "$0")" && pwd)"

info() {
    echo "[INFO] $1"
}

success() {
    echo "[OK]   $1"
}

fail() {
    echo "[ERROR] $1" >&2
    exit 1
}

[[ -f "$PACKAGE" ]] \
    || fail "Usage: $0 <maestrack.tar.gz>"

sudo test -f "$ENV_FILE" \
    || fail "$ENV_FILE was not found. Run create-env-file.sh first."

# ------------------------------------------------------------
# What the application needs
# ------------------------------------------------------------

info "Installing the language library that .NET needs..."
sudo apt-get update -qq
sudo apt-get install -y -qq libicu-dev >/dev/null

# The home folder keeps the keys that protect logins
if id "$APP_USER" >/dev/null 2>&1; then
    success "Linux user '$APP_USER' already exists."
else
    sudo useradd --system --create-home --shell /usr/sbin/nologin "$APP_USER"
    success "Linux user '$APP_USER' created."
fi

# ------------------------------------------------------------
# Unpack, then update the tables while the application is off
# ------------------------------------------------------------

PACKAGE_FOLDER=$(mktemp -d)
tar -xzf "$PACKAGE" -C "$PACKAGE_FOLDER"

if systemctl is-active --quiet maestrack; then
    info "Stopping MaesTrack..."
    sudo systemctl stop maestrack
fi

bash "$SCRIPTS_FOLDER/create-tables.sh" "$PACKAGE_FOLDER"

info "Copying the application to $APP_FOLDER..."
sudo mkdir -p "$APP_FOLDER"
sudo cp -r "$PACKAGE_FOLDER/app/." "$APP_FOLDER/"
sudo chmod +x "$APP_FOLDER/maestrack"
sudo chown -R "$APP_USER:$APP_USER" "$APP_FOLDER"

rm -rf "$PACKAGE_FOLDER"

# ------------------------------------------------------------
# Run it as a service
# ------------------------------------------------------------

info "Starting MaesTrack..."
sudo cp "$SCRIPTS_FOLDER/maestrack.service" /etc/systemd/system/maestrack.service
sudo systemctl daemon-reload
sudo systemctl enable --quiet maestrack
sudo systemctl restart maestrack

for attempt in {1..30}; do
    if curl --silent --fail --output /dev/null "$LOGIN_PAGE"; then
        success "MaesTrack is running."
        exit 0
    fi
    sleep 2
done

fail "MaesTrack did not start. See: sudo journalctl -u maestrack -n 50"
