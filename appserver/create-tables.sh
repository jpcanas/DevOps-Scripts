#!/usr/bin/env bash

set -euo pipefail

# ============================================================
# Create or update the tables of MaesTrack
# ============================================================
#
# Runs the migrations of MaesTrack on the database set in
# maestrack.env. Migrations already in the database are skipped,
# so it is safe to run again. install-app.sh runs this script.
#
# Usage:
#
#   bash create-tables.sh <folder-of-the-unpacked-package>
#
# ============================================================

PACKAGE_FOLDER="${1:-}"
ENV_FILE="/etc/maestrack/maestrack.env"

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

[[ -f "$PACKAGE_FOLDER/update-db" ]] \
    || fail "Usage: $0 <folder-of-the-unpacked-package>"

sudo test -f "$ENV_FILE" \
    || fail "$ENV_FILE was not found. Run create-env-file.sh first."

# The program reads the connection string from this variable, as the application does
ConnectionStrings__MaestrackDb=$(sudo grep '^ConnectionStrings__MaestrackDb=' "$ENV_FILE" | cut -d '"' -f 2)
export ConnectionStrings__MaestrackDb

info "Updating the tables..."

# It needs the settings files of the application, so it runs in that folder
cd "$PACKAGE_FOLDER/app"
chmod +x ../update-db
../update-db

success "Tables are up to date."
