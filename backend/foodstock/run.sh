#!/usr/bin/with-contenv bashio

set -e

echo "Starting FoodStock Backend..."

# Encode user and password for the database URL, "@" and other characters would break it.
# The URL has always been decoded once. Decoding here first keeps every password working that
# works today, also an already encoded one. A "%" before two hex digits must be written as "%25".
url_part() {
    printf '%s' "$1" | python3 -c 'import sys; from urllib.parse import quote, unquote; print(quote(unquote(sys.stdin.read()), safe=""))'
}

DATABASE_HOST="$(bashio::config 'database_host')"
DATABASE_PORT="$(bashio::config 'database_port')"
DATABASE_NAME="$(bashio::config 'database_name')"
DATABASE_USER="$(bashio::config 'database_user')"
DATABASE_USER="$(url_part "${DATABASE_USER}")"
DATABASE_PASSWORD="$(bashio::config 'database_password')"
DATABASE_PASSWORD="$(url_part "${DATABASE_PASSWORD}")"

export DATABASE_URL="postgresql+psycopg://${DATABASE_USER}:${DATABASE_PASSWORD}@${DATABASE_HOST}:${DATABASE_PORT}/${DATABASE_NAME}"
export JWT_SECRET="$(bashio::config 'jwt_secret')"
export INITIAL_ADMIN_USERNAME="$(bashio::config 'initial_admin_username')"
export INITIAL_ADMIN_PASSWORD="$(bashio::config 'initial_admin_password')"
export RESET_ADMIN_PASSWORD="$(bashio::config 'reset_admin_password')"
export JWT_EXPIRES_HOURS="$(bashio::config 'jwt_expires_hours')"
export EXPIRING_DAYS="$(bashio::config 'expiring_days')"
export NOTIFICATION_ENABLED="$(bashio::config 'notification_enabled')"
export NOTIFICATION_TIME="$(bashio::config 'notification_time')"
export NOTIFICATION_SERVICE="$(bashio::config 'notification_service')"
export FOODSTOCK_LANGUAGE="$(bashio::config 'language')"  # LANGUAGE alone already has a meaning for other programs.
export FOODSTOCK_DATA_DIR="/data/foodstock"

echo "Database host: ${DATABASE_HOST}"
echo "Database port: ${DATABASE_PORT}"
echo "Database name: ${DATABASE_NAME}"

exec python3 -m uvicorn app.main:app --host 0.0.0.0 --port 8000
