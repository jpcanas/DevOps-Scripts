```bash
#!/usr/bin/env bash

set -euo pipefail

# ============================================================
# PostgreSQL Connection Check
# ============================================================
#
# Mode 1 - Connectivity check only:
#
#   DB_HOST=10.0.2.10 ./check-db-connection.sh
#
# Mode 2 - Connectivity + PostgreSQL login:
#
#   DB_HOST=10.0.2.10 \
#   DB_NAME=myappdb \
#   DB_USER=myappuser \
#   PGPASSWORD='password' \
#   ./check-db-connection.sh
#
# Optional:
#   DB_PORT=5432
#
# ============================================================

DB_HOST="${DB_HOST:-}"
DB_PORT="${DB_PORT:-5432}"
DB_NAME="${DB_NAME:-}"
DB_USER="${DB_USER:-}"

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
# Validate DB host
# ------------------------------------------------------------

[[ -n "$DB_HOST" ]] || fail "DB_HOST is not set."

# ------------------------------------------------------------
# Check required commands
# ------------------------------------------------------------

command -v nc >/dev/null 2>&1 \
    || fail "'nc' (netcat) is not installed."

# ------------------------------------------------------------
# 1. Test TCP connectivity
# ------------------------------------------------------------

info "Checking PostgreSQL connectivity..."
info "Host: $DB_HOST"
info "Port: $DB_PORT"

if nc -z -w 5 "$DB_HOST" "$DB_PORT" >/dev/null 2>&1; then
    success "PostgreSQL port $DB_PORT is reachable."
else
    fail "Cannot connect to $DB_HOST:$DB_PORT."
fi

# ------------------------------------------------------------
# 2. PostgreSQL login check (optional)
# ------------------------------------------------------------
#
# Only performed when DB_NAME and DB_USER are supplied.
# This allows the script to be used before the application
# database and user have been created.
# ------------------------------------------------------------

if [[ -n "$DB_NAME" || -n "$DB_USER" || -n "${PGPASSWORD:-}" ]]; then

    [[ -n "$DB_NAME" ]] \
        || fail "DB_NAME must be set when testing PostgreSQL login."

    [[ -n "$DB_USER" ]] \
        || fail "DB_USER must be set when testing PostgreSQL login."

    [[ -n "${PGPASSWORD:-}" ]] \
        || fail "PGPASSWORD must be set when testing PostgreSQL login."

    command -v psql >/dev/null 2>&1 \
        || fail "'psql' is not installed."

    info "Checking PostgreSQL login..."
    info "Database: $DB_NAME"
    info "User: $DB_USER"

    if psql \
        --host="$DB_HOST" \
        --port="$DB_PORT" \
        --username="$DB_USER" \
        --dbname="$DB_NAME" \
        --command="SELECT 1;" \
        >/dev/null 2>&1; then

        success "PostgreSQL login successful."
    else
        fail "PostgreSQL login failed."
    fi

else
    info "Database and user were not provided."
    info "Skipping PostgreSQL login test."
fi

# ------------------------------------------------------------
# Completed
# ------------------------------------------------------------

success "PostgreSQL connection test completed successfully."
```
