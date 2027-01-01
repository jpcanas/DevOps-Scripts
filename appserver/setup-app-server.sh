#!/usr/bin/env bash

set -euo pipefail

# ============================================================
# Set up the app server, up to a running MaesTrack
# ============================================================
#
# Run this on a new app server, after the database server is
# ready and local/publish-maestrack.sh has copied the package.
# It runs, in order:
#
#   1. common/add-swap.sh
#   2. appserver/add-db-user.sh
#   3. appserver/create-env-file.sh
#   4. appserver/install-app.sh
#
# NGINX is not included on purpose: change the password of the
# System Admin first, then run setup-nginx.sh.
#
# Usage:
#
#   bash setup-app-server.sh <db-server-private-ip> <site-url>
#
# Example:
#
#   bash setup-app-server.sh 10.0.2.10 http://203.0.113.10
#
# ============================================================

export DB_HOST="${1:-}"
export SITE_URL="${2:-}"

export DB_ADMIN_USER="dbprovisioner"
export DB_NAME="maestrack_qa"
export DB_USER="maestrack_app"

SWAP_SIZE="2G"
PACKAGE="$HOME/maestrack.tar.gz"
SCRIPTS_FOLDER="$(cd "$(dirname "$0")/.." && pwd)"

fail() {
    echo "[ERROR] $1" >&2
    exit 1
}

# ------------------------------------------------------------
# Checks
# ------------------------------------------------------------

[[ -n "$DB_HOST" && -n "$SITE_URL" ]] \
    || fail "Usage: $0 <db-server-private-ip> <site-url>"

[[ -f "$PACKAGE" ]] \
    || fail "$PACKAGE was not found. Run local/publish-maestrack.sh on your computer first."

# ------------------------------------------------------------
# Ask for the secrets (hidden while typed or pasted)
# ------------------------------------------------------------

read -rsp "Password of dbprovisioner (set on the database server): " DB_ADMIN_PASSWORD
echo ""
read -rsp "Password for $DB_USER (new, letters and numbers only): " DB_PASSWORD
echo ""
read -rsp "Resend API key: " RESEND_KEY
echo ""

[[ -n "$DB_ADMIN_PASSWORD" && -n "$DB_PASSWORD" && -n "$RESEND_KEY" ]] \
    || fail "All three are required."

export DB_ADMIN_PASSWORD DB_PASSWORD RESEND_KEY

# ------------------------------------------------------------
# Run the scripts
# ------------------------------------------------------------

bash "$SCRIPTS_FOLDER/common/add-swap.sh" "$SWAP_SIZE"

echo "[INFO] Installing the PostgreSQL client..."
sudo apt-get update -qq
sudo apt-get install -y -qq postgresql-client >/dev/null

bash "$SCRIPTS_FOLDER/appserver/add-db-user.sh"
bash "$SCRIPTS_FOLDER/appserver/create-env-file.sh"
bash "$SCRIPTS_FOLDER/appserver/install-app.sh" "$PACKAGE"

echo ""
echo "========================================"
echo "MaesTrack is running, but not public yet."
echo "1. Change the password of the System Admin through an SSH tunnel."
echo "2. Then run: bash appserver/setup-nginx.sh"
echo "========================================"
