#!/bin/bash
# backend/services/project-service/run.sh

echo "Setting up Project Service..."

# Load environment variables
set -a
source ../../.env
set +a

# Install dependencies if needed
if [ ! -d "node_modules" ]; then
    echo "Installing Node.js dependencies..."
    npm install
fi

# Check if database schema is installed
echo "Checking if project management schema exists..."
PGPASSWORD=dev_password psql -h localhost -U neodesk -d neodesk_dev -c "\dt projects" > /dev/null 2>&1

if [ $? -ne 0 ]; then
    echo "Installing project management schema..."
    PGPASSWORD=dev_password psql -h localhost -U neodesk -d neodesk_dev -f ../../shared/database/schema/06_project_management.sql
    echo "Schema installed successfully!"
else
    echo "Project management schema already exists."
fi

echo "Starting Project Service on port $PROJECT_SERVICE_PORT"
echo "Database: $DATABASE_URL"
echo "Redis: $REDIS_URL"
echo ""

# Start the service with hot reload
npm run dev