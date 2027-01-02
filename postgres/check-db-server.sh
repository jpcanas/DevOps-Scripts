#!/usr/bin/env bash

set -uo pipefail # no "-e": a failed check must not stop the next ones

# ============================================================
# Check the database server when MaesTrack cannot connect
# ============================================================
#
# Run this on the database server. It only looks, and changes
# nothing. The FIRST failed check is the place to start.
#
# Usage:
#
#   bash check-db-server.sh <app-server-private-ip>
#
# ============================================================

APP_SERVER_IP="${1:-}"
START_HERE=""

if [[ -z "$APP_SERVER_IP" ]]; then
    echo "Usage: $0 <app-server-private-ip>"
    exit 1
fi

# check "what is checked" "what to do when it fails" command...
check() {
    local name="$1"
    local hint="$2"
    shift 2

    if "$@" >/dev/null 2>&1; then
        echo "[OK]   $name"
        return
    fi

    echo "[FAIL] $name"
    if [[ -z "$START_HERE" ]]; then
        START_HERE="$name"$'\n'"$hint"
    fi
}

disk_has_space() {
    local used
    used=$(df --output=pcent / | tail -1 | tr -dc '0-9')
    [[ "$used" -lt 90 ]]
}

postgres_answers() {
    sudo -u postgres psql -tAc "SELECT 1;"
}

postgres_listens_on_network() {
    [[ "$(sudo -u postgres psql -tAc 'SHOW listen_addresses;')" == "*" ]]
}

app_server_is_in_hba() {
    local hba_file
    hba_file=$(sudo -u postgres psql -tAc "SHOW hba_file;")
    sudo grep -F "$APP_SERVER_IP/32" "$hba_file" | grep -qv '^#'
}

firewall_allows_app_server() {
    sudo ufw status | grep -E '^5432(/tcp)? ' | grep -qwF "$APP_SERVER_IP"
}

check "Disk is less than 90% full" \
    "PostgreSQL stops when the disk is full. See what uses the space: sudo du -xh / | sort -h | tail -20" \
    disk_has_space

check "PostgreSQL is running and answers" \
    "See its state: sudo pg_lsclusters, and its log in /var/log/postgresql/" \
    postgres_answers

check "PostgreSQL accepts network connections" \
    "Run setup.sh again." \
    postgres_listens_on_network

check "App server $APP_SERVER_IP is in pg_hba.conf" \
    "Run: bash postgres/add-app-server.sh $APP_SERVER_IP" \
    app_server_is_in_hba

check "Firewall allows $APP_SERVER_IP on port 5432" \
    "Run: bash postgres/add-app-server.sh $APP_SERVER_IP" \
    firewall_allows_app_server

echo ""
echo "========================================"

if [[ -n "$START_HERE" ]]; then
    echo "START HERE: $START_HERE"
    echo "========================================"
    exit 1
fi

echo "Everything on this server works."
echo "If the app server still cannot connect, check in the AWS console that"
echo "maestrack-db-sg allows port 5432 from maestrack-app-sg."
echo "========================================"
