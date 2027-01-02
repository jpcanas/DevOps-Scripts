#!/usr/bin/env bash

set -uo pipefail # no "-e": a failed check must not stop the next ones

# ============================================================
# Check MaesTrack when something is wrong
# ============================================================
#
# Run this on the app server. It only looks, and changes nothing.
#
# The stages are in the order they depend on each other, so the
# FIRST failed check is the place to start.
#
# Usage:
#
#   bash check-app-server.sh
#
# ============================================================

ENV_FILE="/etc/maestrack/maestrack.env"
LOGS_FOLDER="/var/www/maestrack/logs"
START_HERE=""

# ------------------------------------------------------------
# Functions
# ------------------------------------------------------------

stage() {
    echo ""
    echo "--- $1"
}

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

# get_setting RESEND_APITOKEN  ->  its value in maestrack.env
get_setting() {
    sudo grep "^$1=" "$ENV_FILE" | cut -d '=' -f 2- | tr -d '"'
}

# get_database_value Host  ->  10.0.2.10
get_database_value() {
    echo "$CONNECTION" | tr ';' '\n' | grep "^$1=" | cut -d '=' -f 2
}

disk_has_space() {
    local used
    used=$(df --output=pcent / | tail -1 | tr -dc '0-9')
    [[ "$used" -lt 90 ]]
}

memory_is_available() {
    local available
    available=$(free -m | awk '/^Mem:/ {print $7}')
    [[ "$available" -gt 100 ]]
}

# The application tests S3 each time it starts, and writes the result in its log
s3_worked_at_last_start() {
    sudo sh -c "cat $LOGS_FOLDER/log-*.txt" | grep "File storage:" | tail -1 | grep -q "files are saved in the S3 bucket"
}

get_public_ip() {
    local token
    token=$(curl -s -m 3 -X PUT http://169.254.169.254/latest/api/token -H "X-aws-ec2-metadata-token-ttl-seconds: 60")
    curl -s -f -m 3 -H "X-aws-ec2-metadata-token: $token" http://169.254.169.254/latest/meta-data/public-ipv4
}

# ------------------------------------------------------------
stage "1. This server"
# ------------------------------------------------------------

check "Disk is less than 90% full" \
    "See what uses the space: sudo du -xh / | sort -h | tail -20" \
    disk_has_space

check "Memory is available" \
    "See what uses the memory: ps aux --sort=-rss | head" \
    memory_is_available

check "Settings file exists" \
    "Run create-env-file.sh." \
    sudo test -f "$ENV_FILE"

# ------------------------------------------------------------
stage "2. Database"
# ------------------------------------------------------------

CONNECTION=$(get_setting ConnectionStrings__MaestrackDb)
DB_HOST=$(get_database_value Host)
DB_PORT=$(get_database_value Port)
export PGPASSWORD=$(get_database_value Password)

check "Port $DB_PORT of $DB_HOST is reachable" \
    "Is the database server running in AWS? If yes, run postgres/check-db-server.sh there. If all is OK there, check port 5432 in maestrack-db-sg." \
    nc -z -w 5 "$DB_HOST" "$DB_PORT"

check "Login to the database works" \
    "The password in $ENV_FILE may be wrong. Run create-env-file.sh again." \
    psql --host="$DB_HOST" --port="$DB_PORT" --username="$(get_database_value Username)" \
        --dbname="$(get_database_value Database)" --command='SELECT 1;'

# ------------------------------------------------------------
stage "3. MaesTrack"
# ------------------------------------------------------------

check "MaesTrack service is running" \
    "See why it stopped: sudo journalctl -u maestrack -n 50 --no-pager" \
    systemctl is-active --quiet maestrack

check "Login page opens directly (port 5000)" \
    "See the errors: sudo journalctl -u maestrack -n 50 --no-pager" \
    curl -s -f -m 10 http://127.0.0.1:5000/Auth/Login

check "S3 worked when MaesTrack last started" \
    "Uploads fail. Check that the IAM role maestrack-app-role is attached to this server, then: sudo systemctl restart maestrack" \
    s3_worked_at_last_start

# ------------------------------------------------------------
stage "4. NGINX"
# ------------------------------------------------------------

check "NGINX configuration is valid" \
    "See the error: sudo nginx -t" \
    sudo nginx -t

check "NGINX service is running" \
    "See why it stopped: sudo journalctl -u nginx -n 50 --no-pager" \
    systemctl is-active --quiet nginx

check "Login page opens through NGINX (port 80)" \
    "See the errors: sudo tail -20 /var/log/nginx/error.log" \
    curl -s -f -m 10 http://127.0.0.1/Auth/Login

# ------------------------------------------------------------
# Result
# ------------------------------------------------------------

SITE_URL=$(get_setting Authentication__BaseUrl)
PUBLIC_IP=$(get_public_ip)

echo ""
echo "========================================"

# Only while the site is opened by IP address, not by a domain
if [[ -n "$PUBLIC_IP" && "$SITE_URL" =~ ^http://[0-9.]+$ && "$SITE_URL" != "http://$PUBLIC_IP" ]]; then
    echo "NOTE: the public IP is now $PUBLIC_IP, but links in emails use $SITE_URL."
    echo "Run create-env-file.sh with the new SITE_URL, then: sudo systemctl restart maestrack"
    echo ""
fi

if [[ -n "$START_HERE" ]]; then
    echo "START HERE: $START_HERE"
    echo "========================================"
    exit 1
fi

echo "Everything on this server works."
echo "If the site still does not open in a browser, check:"
echo "- the address: http://${PUBLIC_IP:-PUBLIC_IP} (not https)"
echo "- port 80 in maestrack-app-sg in the AWS console"
echo "========================================"
