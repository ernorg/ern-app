#!/bin/bash
set -e

cd /app

# Run pending Payload migrations before starting the server
echo "Running database migrations..."
cd apps/cms
bun ./node_modules/.bin/payload migrate --disable-transpile
cd /app

echo "Starting server..."

if [ -f "apps/cms/.next/standalone/apps/cms/server.js" ]; then
	echo "Starting Next standalone from apps/cms/.next/standalone/apps/cms/server.js"
	exec node "apps/cms/.next/standalone/apps/cms/server.js"
fi

if [ -f "apps/cms/.next/standalone/server.js" ]; then
	echo "Starting Next standalone from apps/cms/.next/standalone/server.js"
	exec node "apps/cms/.next/standalone/server.js"
fi

if [ -f "apps/cms/server.js" ] && [ -e "apps/cms/node_modules/next" ]; then
	echo "Starting Next standalone from apps/cms/server.js"
	exec node "apps/cms/server.js"
fi

if [ -f "server.js" ] && [ -e "node_modules/next" ]; then
	echo "Starting Next standalone from server.js"
	exec node "server.js"
fi

echo "Error: Next standalone entrypoint not found"
exit 1
