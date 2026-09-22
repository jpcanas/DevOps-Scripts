#!/bin/bash

set -e

# ============================================================ 
# PostgreSQL Provisioner User Setup 
# ============================================================ 
# 
# Creates the PostgreSQL user: 
# 
# dbprovisioner 
# 
# This user is intended to be used by App Server automation 
# for creating application databases and application users. 
# 
# Required environment variables: 
# 
# DB_PROVISIONER_PASSWORD 
# 
# Optional: 
# 
# DB_PROVISIONER_USER 
# 
# ============================================================ 
DB_PROVISIONER_USER="${DB_PROVISIONER_USER:-dbprovisioner}" 
DB_PROVISIONER_PASSWORD="${DB_PROVISIONER_PASSWORD:-}"

info() {
     echo "[INFO] $1" 
} 

success() { 
    echo "[OK] $1" 
} 

error() { 
    echo "[ERROR] $1" >&2 
} 

fail() { 
    error "$1" exit 1 
}

[[ -n "$DB_PROVISIONER_PASSWORD" ]] \ 
    || fail "DB_PROVISIONER_PASSWORD is not set." 

command -v psql >/dev/null 2>&1 \ 
    || fail "'psql' is not installed." 
    
info "Checking PostgreSQL administrator access..."

if sudo -u postgres psql \ 
    --dbname="postgres" \ 
    --command="SELECT 1;" \ 
    >/dev/null 2>&1; then 
    
    success "PostgreSQL administrator access is available." 

else fail "Cannot connect to PostgreSQL as the postgres administrator." 
fi

info "Checking PostgreSQL role '$DB_PROVISIONER_USER'..." 

ROLE_EXISTS=$( 
    sudo -u postgres psql \ 
        --dbname="postgres" \ 
        --tuples-only \ 
        --no-align \ 
        --command="SELECT 1 FROM pg_roles WHERE rolname = '$DB_PROVISIONER_USER';" 
    )


if [[ "$ROLE_EXISTS" == "1" ]]; then 

    success "PostgreSQL role '$DB_PROVISIONER_USER' already exists."

else 
    
    info "Creating PostgreSQL role '$DB_PROVISIONER_USER'..." 
    
    sudo -u postgres psql \ 
        --dbname="postgres" \ 
        --command="CREATE ROLE \"$DB_PROVISIONER_USER\" WITH LOGIN CREATEDB CREATEROLE PASSWORD '$DB_PROVISIONER_PASSWORD';" 
    
    success "PostgreSQL role '$DB_PROVISIONER_USER' created." 
    
fi

success "PostgreSQL provisioner setup completed." 
success "Role: $DB_PROVISIONER_USER" 
success "Privileges: LOGIN, CREATEDB, CREATEROLE"