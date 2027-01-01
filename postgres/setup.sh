#!/bin/bash

set -e

echo "Updating package information..."
sudo apt update

# ======= Install, enable and start postgres service ======
echo "Installing PostgreSQL..."
sudo apt install -y postgresql postgresql-contrib

echo "Enabling PostgreSQL..."
sudo systemctl enable postgresql

echo "Starting PostgreSQL..."
sudo systemctl start postgresql

# === locate Posgres configuration and edit the file ========
echo "Locating PostgreSQL configuration..."
PG_CONFIG=$(sudo -u postgres psql -tAc "SHOW config_file;") # how postgres behaves

echo "PostgreSQL configuration: $PG_CONFIG"

echo "Configuring PostgreSQL network settings..."

# "#\?" also matches the line while it is commented out, which is the default
sudo sed -i "s/^#\?listen_addresses.*/listen_addresses = '*'/" "$PG_CONFIG"

sudo sed -i "s/^#\?port = .*/port = 5432/" "$PG_CONFIG"

echo "PostgreSQL network settings configured. Restarting PostgreSQL..."
sudo systemctl restart postgresql

echo "Verifying PostgreSQL service..."
sudo systemctl is-active --quiet postgresql
echo "PostgreSQL service is running."

echo "Verifying PostgreSQL network settings..."
sudo -u postgres psql -tAc "SHOW listen_addresses;"
sudo -u postgres psql -tAc "SHOW port;"

echo "Checking PostgreSQL version..."
psql --version

echo "Checking PostgreSQL cluster..."
sudo pg_lsclusters

# ========== pg_hba configuration ======================
echo "Locating PostgreSQL client authentication configuration..."
PG_HBA=$(sudo -u postgres psql -tAc "SHOW hba_file;") #who can connect to postgres (is connection allowed?)
echo "PostgreSQL authentication configuration: $PG_HBA"


echo "Validating PostgreSQL client authentication configuration..."

HBA_ERRORS=$(sudo -u postgres psql -tAc \
    "SELECT COALESCE(string_agg(error, E'\n'), '') FROM pg_hba_file_rules WHERE error IS NOT NULL;")

if [ -n "$HBA_ERRORS" ]; then
    echo "Error: PostgreSQL authentication configuration is invalid."
    echo "$HBA_ERRORS"
    exit 1
fi

echo "PostgreSQL authentication configuration is valid."


# =========== UFW firewall configuration ============== #
echo "Configuring UFW firewall..."

echo "Allowing SSH..."
sudo ufw allow 22

echo "Enabling UFW..."
sudo ufw --force enable

echo "Checking UFW status..."
sudo ufw status verbose

echo ""
echo "========================================"
echo "Final verification"
echo "========================================"

echo "Checking PostgreSQL service..."
sudo systemctl is-active --quiet postgresql
echo "PostgreSQL service: OK"

echo "Checking PostgreSQL cluster..."
sudo pg_lsclusters

echo "Checking PostgreSQL network configuration..."
PG_LISTEN=$(sudo -u postgres psql -tAc "SHOW listen_addresses;")
PG_PORT=$(sudo -u postgres psql -tAc "SHOW port;")

echo "Listen addresses: $PG_LISTEN"
echo "Port: $PG_PORT"


echo "Checking UFW..."
sudo ufw status verbose

echo ""
echo "========================================"
echo "PostgreSQL server setup completed."
echo "========================================"

