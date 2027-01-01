#!/usr/bin/env bash

set -euo pipefail

# ============================================================
# Publish MaesTrack and copy it to the app server
# ============================================================
#
# Run this on your own computer (Git Bash on Windows).
#
# It makes one package with:
#
#   app/          the published application, with .NET included,
#                 so the server needs no .NET installed
#   update-db     program that creates or updates the tables
#                 (the migrations of EF Core)
#
# Usage:
#
#   bash publish-maestrack.sh <maestrack-folder> <key-file> <app-server-public-ip>
#
# ============================================================

MAESTRACK_FOLDER="${1:-}"
KEY_FILE="${2:-}"
SERVER_IP="${3:-}"

OUTPUT="bin/deploy" # inside the maestrack folder, ignored by git

# ------------------------------------------------------------
# Functions
# ------------------------------------------------------------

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

# ------------------------------------------------------------
# Checks
# ------------------------------------------------------------

[[ -n "$MAESTRACK_FOLDER" && -n "$KEY_FILE" && -n "$SERVER_IP" ]] \
    || fail "Usage: $0 <maestrack-folder> <key-file> <app-server-public-ip>"

[[ -f "$MAESTRACK_FOLDER/maestrack.csproj" ]] \
    || fail "maestrack.csproj was not found in '$MAESTRACK_FOLDER'."

[[ -f "$KEY_FILE" ]] \
    || fail "The key file '$KEY_FILE' was not found."

KEY_FILE="$(cd "$(dirname "$KEY_FILE")" && pwd)/$(basename "$KEY_FILE")"

dotnet ef --version >/dev/null 2>&1 \
    || fail "'dotnet ef' is not installed. Run: dotnet tool install --global dotnet-ef --version 9.0.8"

cd "$MAESTRACK_FOLDER"

[[ -d node_modules ]] \
    || fail "Run 'npm install' in the maestrack folder first."

# ------------------------------------------------------------
# Build the package
# ------------------------------------------------------------

rm -rf bin/deploy

info "Publishing MaesTrack..."
dotnet publish maestrack.csproj -c Release -r linux-x64 --self-contained true -o "$OUTPUT/app"

info "Making the program that updates the tables..."
dotnet ef migrations bundle --configuration Release --target-runtime linux-x64 --self-contained --output "$OUTPUT/update-db"

info "Making the package..."
tar -czf "$OUTPUT/maestrack.tar.gz" -C "$OUTPUT" app update-db

# ------------------------------------------------------------
# Copy it to the server
# ------------------------------------------------------------

info "Copying the package to $SERVER_IP..."
scp -i "$KEY_FILE" "$OUTPUT/maestrack.tar.gz" "ubuntu@$SERVER_IP:maestrack.tar.gz"

success "The package is on the server: /home/ubuntu/maestrack.tar.gz"
