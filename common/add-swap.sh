#!/bin/bash

set -e

# ============================================================
# Add a swap file
# ============================================================
#
# Swap is disk space used when the RAM is full, so a short
# spike does not stop the application or PostgreSQL.
#
# Usage:
#
#   bash add-swap.sh 2G
#
# ============================================================

SWAP_SIZE="$1"
SWAP_FILE="/swapfile"

if [[ ! "$SWAP_SIZE" =~ ^[1-9][0-9]*G$ ]]; then
    echo "Error: Swap size is required, in GB."
    echo "Usage: $0 2G"
    exit 1
fi

if sudo test -e "$SWAP_FILE"; then
    echo "$SWAP_FILE already exists. Nothing was changed."
    sudo swapon --show
    exit 0
fi

echo "Creating $SWAP_FILE ($SWAP_SIZE)..."
sudo fallocate -l "$SWAP_SIZE" "$SWAP_FILE"
sudo chmod 600 "$SWAP_FILE"
sudo mkswap "$SWAP_FILE"
sudo swapon "$SWAP_FILE"

echo "Keeping the swap after a reboot..."
echo "$SWAP_FILE none swap sw 0 0" | sudo tee -a /etc/fstab > /dev/null

echo "Swap added:"
sudo swapon --show
free -h
