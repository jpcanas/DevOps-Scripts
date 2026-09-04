#!/bin/bash

set -e 

echo "Updating package information..."
sudo apt update

echo "Installing PostgreSQL..."
sudo apt install -y postgresql postgresql-contrib

echo "Enabling PostgreSQL..."
sudo systemctl enable postgresql

echo "Starting PostgreSQL..."
sudo systemctl start postgresql

echo "PostgreSQL setup completed."