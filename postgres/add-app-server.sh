```bash
#!/bin/bash

set -e

APP_SERVER_IP="$1"

if [ -z "$APP_SERVER_IP" ]; then
    echo "Error: Application server IP is required."
    echo "Usage: $0 <app-server-private-ip>"
    exit 1
fi

if [[ ! "$APP_SERVER_IP" =~ ^([0-9]{1,3}\.){3}[0-9]{1,3}$ ]]; then
    echo "Error: '$APP_SERVER_IP' is not a valid IPv4 address format."
    exit 1
fi

# ========== pg_hba configuration ======================
echo "Locating PostgreSQL client authentication configuration..."
PG_HBA=$(sudo -u postgres psql -tAc "SHOW hba_file;")

echo "PostgreSQL authentication configuration: $PG_HBA"

echo "Configuring PostgreSQL client authentication..."

PG_HBA_RULE="host    all    all    $APP_SERVER_IP/32    scram-sha-256"

if sudo grep -Fxq "$PG_HBA_RULE" "$PG_HBA"; then
    echo "PostgreSQL authentication rule already exists."
else
    echo "Adding PostgreSQL authentication rule..."
    echo "$PG_HBA_RULE" | sudo tee -a "$PG_HBA" > /dev/null
fi

echo "Validating PostgreSQL client authentication configuration..."

HBA_ERRORS=$(sudo -u postgres psql -tAc \
    "SELECT COALESCE(string_agg(error, E'\n'), '') FROM pg_hba_file_rules WHERE error IS NOT NULL;")

if [ -n "$HBA_ERRORS" ]; then
    echo "Error: PostgreSQL authentication configuration is invalid."
    echo "$HBA_ERRORS"
    exit 1
fi

echo "PostgreSQL authentication configuration is valid."

echo "Reloading PostgreSQL configuration..."
sudo systemctl reload postgresql

# =========== UFW firewall configuration ============== #
echo "Configuring UFW firewall..."

echo "Allowing PostgreSQL from application server..."
sudo ufw allow from "$APP_SERVER_IP" to any port 5432 proto tcp

# =========== Final verification ====================== #
echo ""
echo "========================================"
echo "Final verification"
echo "========================================"

echo "Checking PostgreSQL service..."
sudo systemctl is-active --quiet postgresql
echo "PostgreSQL service: OK"

echo "Checking PostgreSQL authentication rule..."
if sudo grep -Fxq "$PG_HBA_RULE" "$PG_HBA"; then
    echo "App Server authentication rule: OK"
else
    echo "Error: App Server authentication rule was not found."
    exit 1
fi

echo "Checking UFW..."
sudo ufw status verbose

echo ""
echo "========================================"
echo "Application server added successfully."
echo "========================================"
```
