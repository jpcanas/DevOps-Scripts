#!/usr/bin/env bash

set -euo pipefail

# ============================================================
# Install NGINX and open MaesTrack on port 80
# ============================================================
#
# Run this after install-app.sh, and after the password of the
# System Admin is changed, because it makes the site public.
#
# Safe to run again, e.g. after maestrack.nginx.conf is changed.
#
# Usage:
#
#   bash setup-nginx.sh
#
# ============================================================

SITES_AVAILABLE="/etc/nginx/sites-available"
SITES_ENABLED="/etc/nginx/sites-enabled"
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

info "Installing NGINX..."
sudo apt-get update -qq
sudo apt-get install -y -qq nginx >/dev/null

info "Adding the MaesTrack site..."
sudo cp "$SCRIPTS_FOLDER/maestrack.nginx.conf" "$SITES_AVAILABLE/maestrack"
sudo ln -sf "$SITES_AVAILABLE/maestrack" "$SITES_ENABLED/maestrack"

# Only the link is removed. The file stays in sites-available.
sudo rm -f "$SITES_ENABLED/default"

# ------------------------------------------------------------
# Reload only when the configuration is valid
# ------------------------------------------------------------

info "Testing the NGINX configuration..."
sudo nginx -t \
    || fail "The NGINX configuration is not valid. NGINX was not reloaded."

sudo systemctl enable --quiet nginx
sudo systemctl reload-or-restart nginx

# ------------------------------------------------------------
# Open the login page through NGINX
# ------------------------------------------------------------

for attempt in {1..10}; do
    if curl --silent --fail --output /dev/null http://127.0.0.1/Auth/Login; then
        success "MaesTrack opens through NGINX on port 80."
        exit 0
    fi
    sleep 1
done

fail "The login page did not open. Check: sudo systemctl status maestrack nginx"
