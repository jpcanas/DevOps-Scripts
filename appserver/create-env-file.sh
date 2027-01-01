#!/usr/bin/env bash

set -euo pipefail

# ============================================================
# Create the settings file of MaesTrack
# ============================================================
#
# Creates /etc/maestrack/maestrack.env, which only root can read.
# systemd gives its values to the application when it starts.
# Running this again replaces the file.
#
# Required environment variables:
#
#   SITE_URL    address of the site, without "/" at the end
#   DB_HOST     private IP of the database server
#   DB_NAME
#   DB_USER
#
# Optional:
#
#   DB_PORT
#   STORAGE_FOLDER    folder of this environment in the S3 bucket
#
# It asks for these, so they are not kept in the command history
# (unless setup-app-server.sh already asked for them):
#
#   DB_PASSWORD    password of DB_USER
#   RESEND_KEY     API key of Resend
#
# Example:
#
#   SITE_URL=http://203.0.113.10 \
#   DB_HOST=10.0.2.10 \
#   DB_NAME=maestrack_qa \
#   DB_USER=maestrack_app \
#   bash create-env-file.sh
#
# ============================================================

SITE_URL="${SITE_URL:-}"
DB_HOST="${DB_HOST:-}"
DB_PORT="${DB_PORT:-5432}"
DB_NAME="${DB_NAME:-}"
DB_USER="${DB_USER:-}"
STORAGE_FOLDER="${STORAGE_FOLDER:-maestrack-qa}"

ENV_FOLDER="/etc/maestrack"
ENV_FILE="$ENV_FOLDER/maestrack.env"
SCRIPTS_FOLDER="$(cd "$(dirname "$0")" && pwd)"

# ------------------------------------------------------------
# Functions
# ------------------------------------------------------------

info() {
    echo "[INFO] $1"
}

success() {
    echo "[OK]   $1"
}

error() {
    echo "[ERROR] $1" >&2
}

fail() {
    error "$1"
    exit 1
}

# ------------------------------------------------------------
# Validate the values
# ------------------------------------------------------------

[[ "$SITE_URL" =~ ^https?://[^/[:space:]]+$ ]] \
    || fail "SITE_URL must look like http://203.0.113.10, without '/' at the end."

[[ -n "$DB_HOST" ]] \
    || fail "DB_HOST is not set."

[[ -n "$DB_NAME" ]] \
    || fail "DB_NAME is not set."

[[ -n "$DB_USER" ]] \
    || fail "DB_USER is not set."

# ------------------------------------------------------------
# Ask for the secrets (hidden while typed or pasted)
# ------------------------------------------------------------

if [[ -z "${DB_PASSWORD:-}" ]]; then
    read -rsp "Password of $DB_USER: " DB_PASSWORD
    echo ""
fi

# Other characters could break the connection string
[[ "$DB_PASSWORD" =~ ^[a-zA-Z0-9]+$ ]] \
    || fail "The password must have letters and numbers only."

if [[ -z "${RESEND_KEY:-}" ]]; then
    read -rsp "Resend API key: " RESEND_KEY
    echo ""
fi

[[ "$RESEND_KEY" =~ ^re_[a-zA-Z0-9_]+$ ]] \
    || fail "The Resend API key must start with 're_'."

# ------------------------------------------------------------
# Test the database login before saving it
# ------------------------------------------------------------

DB_HOST="$DB_HOST" DB_PORT="$DB_PORT" DB_NAME="$DB_NAME" DB_USER="$DB_USER" PGPASSWORD="$DB_PASSWORD" \
    bash "$SCRIPTS_FOLDER/check-db-connection.sh"

# ------------------------------------------------------------
# Write the file
# ------------------------------------------------------------

info "Writing $ENV_FILE..."

sudo mkdir -p "$ENV_FOLDER"

# Only root can read it, set before the secrets are written
sudo touch "$ENV_FILE"
sudo chown root:root "$ENV_FILE"
sudo chmod 600 "$ENV_FILE"

sudo tee "$ENV_FILE" > /dev/null <<EOF
ASPNETCORE_ENVIRONMENT=Production
ASPNETCORE_URLS=http://127.0.0.1:5000

# The links in emails start with this
Authentication__BaseUrl=$SITE_URL

RESEND_APITOKEN=$RESEND_KEY
ConnectionStrings__MaestrackDb="Host=$DB_HOST;Port=$DB_PORT;Database=$DB_NAME;Username=$DB_USER;Password=$DB_PASSWORD;Maximum Pool Size=25"

Storage__Provider=S3
Storage__S3__Folder=$STORAGE_FOLDER
EOF

success "$ENV_FILE created. Only root can read it."
success "Site:     $SITE_URL"
success "Database: $DB_NAME on $DB_HOST"
success "Files:    S3 folder $STORAGE_FOLDER"
