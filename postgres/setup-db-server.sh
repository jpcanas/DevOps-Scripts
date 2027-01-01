#!/bin/bash

set -e

# ============================================================
# Set up the whole database server
# ============================================================
#
# Run this once on a new database server. It runs, in order:
#
#   1. common/add-swap.sh
#   2. postgres/setup.sh
#   3. postgres/add-app-server.sh
#   4. postgres/add-db-provisioner.sh
#
# Usage:
#
#   bash setup-db-server.sh <app-server-private-ip>
#
# It asks for the password of the dbprovisioner user.
#
# ============================================================

APP_SERVER_IP="$1"
SWAP_SIZE="2G"

if [ -z "$APP_SERVER_IP" ]; then
    echo "Error: Application server IP is required."
    echo "Usage: $0 <app-server-private-ip>"
    exit 1
fi

# The password is hidden while it is typed or pasted
read -rsp "Password for the dbprovisioner user: " DB_PROVISIONER_PASSWORD
echo ""

if [ -z "$DB_PROVISIONER_PASSWORD" ]; then
    echo "Error: The password is required."
    exit 1
fi

export DB_PROVISIONER_PASSWORD

SCRIPTS_FOLDER="$(cd "$(dirname "$0")/.." && pwd)"

bash "$SCRIPTS_FOLDER/common/add-swap.sh" "$SWAP_SIZE"
bash "$SCRIPTS_FOLDER/postgres/setup.sh"
bash "$SCRIPTS_FOLDER/postgres/add-app-server.sh" "$APP_SERVER_IP"
bash "$SCRIPTS_FOLDER/postgres/add-db-provisioner.sh"

echo ""
echo "========================================"
echo "Database server is ready."
echo "========================================"
