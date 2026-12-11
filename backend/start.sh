#!/bin/bash
echo "Running Migrations..."
php artisan config:clear
php artisan route:clear
php artisan cache:clear
php artisan migrate --force
echo "Starting Server..."
php artisan serve --host=0.0.0.0 --port=$PORT
