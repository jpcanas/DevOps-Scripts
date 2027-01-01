#!/usr/bin/env bash

set -euo pipefail

# ============================================================
# PostgreSQL Database/User Provisioning
# ============================================================
#
# Creates:
#   - PostgreSQL database
#   - PostgreSQL application user
#   - Database ownership
#
# The application user becomes the owner of the application
# database. This allows the user to perform normal application
# operations as well as EF Core database migrations.
#
# Required environment variables:
#
#   DB_HOST
#   DB_ADMIN_USER
#   DB_ADMIN_PASSWORD
#   DB_NAME
#   DB_USER
#   DB_PASSWORD
#
# Optional:
#
#   DB_PORT
#
# Example:
#
#   DB_HOST=10.0.2.10 \
#   DB_PORT=5432 \
#   DB_ADMIN_USER=dbprovisioner \
#   DB_ADMIN_PASSWORD='admin-password' \
#   DB_NAME=myappdb \
#   DB_USER=myappuser \
#   DB_PASSWORD='application-password' \
#   ./add-db-user.sh
#
# ============================================================

DB_HOST="${DB_HOST:-}"
DB_PORT="${DB_PORT:-5432}"

DB_ADMIN_USER="${DB_ADMIN_USER:-}"
DB_ADMIN_PASSWORD="${DB_ADMIN_PASSWORD:-}"

DB_NAME="${DB_NAME:-}"
DB_USER="${DB_USER:-}"
DB_PASSWORD="${DB_PASSWORD:-}"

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
# Validate required variables
# ------------------------------------------------------------

[[ -n "$DB_HOST" ]] \
    || fail "DB_HOST is not set."

[[ -n "$DB_ADMIN_USER" ]] \
    || fail "DB_ADMIN_USER is not set."

[[ -n "$DB_ADMIN_PASSWORD" ]] \
    || fail "DB_ADMIN_PASSWORD is not set."

[[ -n "$DB_NAME" ]] \
    || fail "DB_NAME is not set."

[[ -n "$DB_USER" ]] \
    || fail "DB_USER is not set."

[[ -n "$DB_PASSWORD" ]] \
    || fail "DB_PASSWORD is not set."

# ------------------------------------------------------------
# Validate database and user names
# ------------------------------------------------------------

[[ "$DB_NAME" =~ ^[a-zA-Z_][a-zA-Z0-9_]*$ ]] \
    || fail "DB_NAME contains invalid characters."

[[ "$DB_USER" =~ ^[a-zA-Z_][a-zA-Z0-9_]*$ ]] \
    || fail "DB_USER contains invalid characters."

# ------------------------------------------------------------
# Check PostgreSQL client
# ------------------------------------------------------------

command -v psql >/dev/null 2>&1 \
    || fail "'psql' is not installed."

# ------------------------------------------------------------
# Test administrator login
# ------------------------------------------------------------

info "Testing PostgreSQL administrator login..."

if PGPASSWORD="$DB_ADMIN_PASSWORD" psql \
    --host="$DB_HOST" \
    --port="$DB_PORT" \
    --username="$DB_ADMIN_USER" \
    --dbname="postgres" \
    --command="SELECT 1;" \
    >/dev/null 2>&1; then

    success "PostgreSQL administrator login successful."
else
    fail "PostgreSQL administrator login failed."
fi

# ------------------------------------------------------------
# Check/create database
# ------------------------------------------------------------

info "Checking database '$DB_NAME'..."

DATABASE_EXISTS=$(
    PGPASSWORD="$DB_ADMIN_PASSWORD" psql \
        --host="$DB_HOST" \
        --port="$DB_PORT" \
        --username="$DB_ADMIN_USER" \
        --dbname="postgres" \
        --tuples-only \
        --no-align \
        --command="SELECT 1 FROM pg_database WHERE datname = '$DB_NAME';"
)

if [[ "$DATABASE_EXISTS" == "1" ]]; then
    success "Database '$DB_NAME' already exists."
else
    info "Creating database '$DB_NAME'..."

    PGPASSWORD="$DB_ADMIN_PASSWORD" psql \
        --host="$DB_HOST" \
        --port="$DB_PORT" \
        --username="$DB_ADMIN_USER" \
        --dbname="postgres" \
        --command="CREATE DATABASE \"$DB_NAME\";"

    success "Database '$DB_NAME' created."
fi

# ------------------------------------------------------------
# Check/create PostgreSQL user
# ------------------------------------------------------------

info "Checking PostgreSQL user '$DB_USER'..."

USER_EXISTS=$(
    PGPASSWORD="$DB_ADMIN_PASSWORD" psql \
        --host="$DB_HOST" \
        --port="$DB_PORT" \
        --username="$DB_ADMIN_USER" \
        --dbname="postgres" \
        --tuples-only \
        --no-align \
        --command="SELECT 1 FROM pg_roles WHERE rolname = '$DB_USER';"
)

if [[ "$USER_EXISTS" == "1" ]]; then
    success "PostgreSQL user '$DB_USER' already exists."
else
    info "Creating PostgreSQL user '$DB_USER'..."

    PGPASSWORD="$DB_ADMIN_PASSWORD" psql \
        --host="$DB_HOST" \
        --port="$DB_PORT" \
        --username="$DB_ADMIN_USER" \
        --dbname="postgres" \
        --command="CREATE USER \"$DB_USER\" WITH PASSWORD '$DB_PASSWORD';"

    success "PostgreSQL user '$DB_USER' created."
fi

# ------------------------------------------------------------
# Let the administrator act as the application user
# ------------------------------------------------------------
#
# Since PostgreSQL 16, a user that is not a superuser (such as
# dbprovisioner) needs this before it can give the database to
# the application user.
# ------------------------------------------------------------

info "Allowing '$DB_ADMIN_USER' to act as '$DB_USER'..."

PGPASSWORD="$DB_ADMIN_PASSWORD" psql \
    --host="$DB_HOST" \
    --port="$DB_PORT" \
    --username="$DB_ADMIN_USER" \
    --dbname="postgres" \
    --command="GRANT \"$DB_USER\" TO \"$DB_ADMIN_USER\";"

# ------------------------------------------------------------
# Make application user the database owner
# ------------------------------------------------------------

info "Setting '$DB_USER' as owner of database '$DB_NAME'..."

PGPASSWORD="$DB_ADMIN_PASSWORD" psql \
    --host="$DB_HOST" \
    --port="$DB_PORT" \
    --username="$DB_ADMIN_USER" \
    --dbname="postgres" \
    --command="ALTER DATABASE \"$DB_NAME\" OWNER TO \"$DB_USER\";"

success "Database ownership assigned to '$DB_USER'."

# ------------------------------------------------------------
# Ensure application user can use the public schema
# ------------------------------------------------------------

info "Granting schema permissions..."

PGPASSWORD="$DB_ADMIN_PASSWORD" psql \
    --host="$DB_HOST" \
    --port="$DB_PORT" \
    --username="$DB_ADMIN_USER" \
    --dbname="$DB_NAME" \
    --command="GRANT USAGE, CREATE ON SCHEMA public TO \"$DB_USER\";"

success "Schema permissions configured."

# ------------------------------------------------------------
# Completed
# ------------------------------------------------------------

success "Database and PostgreSQL user setup completed."
success "Database: $DB_NAME"
success "Owner:    $DB_USER"
