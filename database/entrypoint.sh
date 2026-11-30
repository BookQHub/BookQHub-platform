#!/bin/bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DB_CONTAINER="BookQHub-catalog-db"
DB_ADMIN_USER="catalog_user"
DB_NAME="BookQHub_catalog"

echo "Starting docker compose..."
docker compose -f "../docker/docker-compose.yml" up -d --build

echo "Waiting for ${DB_CONTAINER} to become ready..."
until docker exec "${DB_CONTAINER}" pg_isready -U "${DB_ADMIN_USER}" -d "${DB_NAME}" >/dev/null 2>&1; do
  sleep 1
done

echo "Creating database ${DB_NAME} if it does not exist..."
docker exec -i "${DB_CONTAINER}" \
  psql -U "${DB_ADMIN_USER}" -d "${DB_NAME}" -v ON_ERROR_STOP=1 <<EOF
SELECT format('CREATE DATABASE %I OWNER %I', '${DB_NAME}', '${DB_ADMIN_USER}')
WHERE NOT EXISTS (
  SELECT 1 FROM pg_database WHERE datname = '${DB_NAME}'
)\gexec
EOF

echo "Copying database folder to ${DB_CONTAINER}..."
docker cp "${SCRIPT_DIR}/." "${DB_CONTAINER}:/database/"

echo "Performing migrations..."
docker exec -i "${DB_CONTAINER}" \
  psql -U "${DB_ADMIN_USER}" -d "${DB_NAME}" -v ON_ERROR_STOP=1 \
  < "${SCRIPT_DIR}/migrations/001_initial_catalog_schema.sql"
echo "Catalog schema applied."

echo "Seeding database..."
docker exec -i "${DB_CONTAINER}" \
  psql -U "${DB_ADMIN_USER}" -d "${DB_NAME}" -v ON_ERROR_STOP=1 \
  < "${SCRIPT_DIR}/seeds/001_catalog_seed.sql"
echo "Data seeded."

echo "Operation startup finished."
