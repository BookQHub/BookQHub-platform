s#!/bin/bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DB_CONTAINER="BookQHub-catalog-db"
DB_ADMIN_USER="catalog_user"
MAINTENANCE_DB="postgres"
DB_NAME_TEST="BookQHub_catalog_test"

echo "Starting creation test db..."

docker exec -i "${DB_CONTAINER}" \
  psql -U "${DB_ADMIN_USER}" -d "${MAINTENANCE_DB}" -v ON_ERROR_STOP=1 \
  -v target_db="${DB_NAME_TEST}" -v target_owner="${DB_ADMIN_USER}" <<'SQL'
SELECT format(
  'CREATE DATABASE %I OWNER %I',
  :'target_db',
  :'target_owner'
)
WHERE NOT EXISTS (
  SELECT 1
  FROM pg_database
  WHERE datname = :'target_db'
)
\gexec
SQL
echo "Copying database folder to ${DB_CONTAINER}..."
docker cp "${SCRIPT_DIR}/." "${DB_CONTAINER}:/database/"

echo "Performing migrations..."
docker exec -i "${DB_CONTAINER}" \
  psql -U "${DB_ADMIN_USER}" -d "${DB_NAME_TEST}" -v ON_ERROR_STOP=1 \
  < "${SCRIPT_DIR}/migrations/001_initial_catalog_schema.sql"
echo "Catalog schema applied."

echo "Seeding database..."
docker exec -i "${DB_CONTAINER}" \
  psql -U "${DB_ADMIN_USER}" -d "${DB_NAME_TEST}" -v ON_ERROR_STOP=1 \
  < "${SCRIPT_DIR}/seeds/001_catalog_seed.sql"
echo "Data seeded."

echo "Operation startup finished."
