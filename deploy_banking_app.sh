#!/usr/bin/env bash
set -euo pipefail

echo "Starting Automated Deployment for Pixel River Financial Banking Application..."

# 1. PRE-DEPLOYMENT CHECKS

echo -e "\n--- Validating required commands (docker, compose, curl, jq) ---"

command -v docker >/dev/null 2>&1 || { echo "Docker not installed. Exiting."; exit 1; }

# Detect compose command
if docker compose version >/dev/null 2>&1; then
    COMPOSE_CMD="docker compose"
elif command -v docker-compose >/dev/null 2>&1; then
    COMPOSE_CMD="docker-compose"
else
    echo "Neither docker compose nor docker-compose found. Exiting."
    exit 1
fi
echo "Using Compose command: $COMPOSE_CMD"

command -v curl >/dev/null 2>&1 || { echo "curl not installed. Exiting."; exit 1; }


# 2. PORT CHECKS

echo -e "\n--- Checking if required ports are free (3000, 5000, 80) ---"

check_port() {
    local port="$1"
    if ss -ltn | grep -q ":$port"; then
        echo "Port $port is already in use. Stop the process and retry."
        exit 1
    fi
}

check_port 3000
check_port 5000
check_port 80

echo "All required ports are available."


# 3. NAVIGATE TO COMPOSE DIRECTORY

echo -e "\n--- Locating deployment artifacts ---"

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$SCRIPT_DIR"

echo "Current directory: $(pwd)"

if [[ ! -f "docker-compose.yml" ]]; then
    echo "docker-compose.yml is missing. Run this script inside the Module_5_Part3_U folder."
    exit 1
fi

echo "Found docker-compose.yml"


# 4. DEPLOY APPLICATION WITH DOCKER COMPOSE

echo -e "\n--- Building and starting containers with Docker Compose ---"

$COMPOSE_CMD down >/dev/null 2>&1 || true

$COMPOSE_CMD build || { echo "Compose build failed. Exiting."; exit 1; }
$COMPOSE_CMD up -d || { echo "Compose up failed. Exiting."; exit 1; }

echo "Docker Compose build & deployment completed."


# 5. SHOW BUILT IMAGES

echo -e "\n--- Docker images after build ---"
docker images


# 6. HEALTH CHECKS (Nginx 80, Backend 5000)

echo -e "\n--- Running health checks ---"

wait_for() {
    local url="$1"
    local name="$2"

    echo "Checking $name at $url ..."
    for i in {1..10}; do
        if curl -fsS "$url" >/dev/null 2>&1; then
            echo "$name is responding (attempt $i)."
            return 0
        fi
        echo "  - Attempt $i failed. Retrying in 3s..."
        sleep 3
    done

    echo "$name did not become healthy. Exiting."
    exit 1
}

wait_for "http://localhost" "Nginx Reverse Proxy (Port 80)"
wait_for "http://localhost:5000" "Backend API (Port 5000)"
wait_for "http://localhost" "Frontend UI via Nginx"


# Save homepage snapshot via Nginx
curl -fsS "http://localhost" -o homepage_snapshot.html \
    || { echo "Failed to save homepage snapshot."; exit 1; }

echo "Saved homepage_snapshot.html for documentation."


# 7. DOCKER PS + CAPTURE NGINX CONTAINER ID

echo -e "\n--- Showing running containers ---"
docker ps

NGINX_CONTAINER_ID="$(
  docker ps --format '{{.ID}} {{.Image}}' | grep -i 'nginx' | awk '{print $1}' | head -n 1
)"

if [[ -z "$NGINX_CONTAINER_ID" ]]; then
    echo "WARNING: Unable to detect nginx container."
else
    echo "Nginx container ID: $NGINX_CONTAINER_ID"
fi


# 8. ENSURE JQ IS INSTALLED

echo -e "\n--- Checking jq installation ---"

if ! command -v jq >/dev/null 2>&1; then
    echo "jq not found. Installing..."
    sudo apt-get update -y && sudo apt-get install -y jq \
        || { echo "Failed to install jq. Exiting."; exit 1; }
else
    echo "jq is already installed."
fi


# 9. DOCKER INSPECT → nginx-logs.txt

echo -e "\n--- Inspecting nginx:alpine metadata ---"

docker pull nginx:alpine >/dev/null 2>&1 || true

INSPECT_FILE="nginx-logs.txt"
docker inspect nginx:alpine > "$INSPECT_FILE" \
    || { echo "docker inspect failed. Exiting."; exit 1; }

echo "Saved nginx image metadata into $INSPECT_FILE"


# 10. EXTRACT REQUIRED FIELDS WITH JQ

echo -e "\n--- Extracting required metadata fields ---"

echo -e "\nRepoTags:"
jq -r '.[0].RepoTags[]' "$INSPECT_FILE"

echo -e "\nCreated:"
jq -r '.[0].Created' "$INSPECT_FILE"

echo -e "\nOS:"
jq -r '.[0].Os' "$INSPECT_FILE"

echo -e "\nConfig:"
jq '.[0].Config' "$INSPECT_FILE"

echo -e "\nExposedPorts:"
jq '.[0].Config.ExposedPorts' "$INSPECT_FILE"


# 11. DONE

echo -e "\n--- Deployment Completed Successfully ---"
echo "You can now open the UI and perform functional validation:"
echo " - Register"
echo " - Login"
echo " - Deposit"
echo " - Withdraw"
echo " - Verify dashboard balance updates"
