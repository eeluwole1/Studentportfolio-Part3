#!/usr/bin/env bash
set -euo pipefail

echo "==============================================================="
echo "  Pixel River Financial - Minikube Docker Env Deployment Script"
echo "==============================================================="

echo
echo "--- [1/7] Ensuring Minikube is running ---"
if ! minikube status >/dev/null 2>&1; then
  echo "Minikube not running. Starting..."
  minikube start --driver=docker
else
  echo "Minikube is already running."
fi

echo
echo "--- [2/7] Pointing Docker CLI to Minikube's Docker daemon ---"
eval "$(minikube docker-env)"
echo "Docker is now connected to Minikube's internal registry."

echo
echo "--- [3/7] Building images INSIDE Minikube ---"

echo "→ Building backend..."
docker build -t backend:latest ./backend

echo "→ Building studentportfolio..."
docker build -t studentportfolio:latest ./studentportfolio

echo "→ Building transactions..."
docker build -t transactions:latest ./transactions

echo "Images built successfully inside Minikube."

echo
echo "--- [4/7] Verifying images inside Minikube ---"
docker images | grep -E "backend|studentportfolio|transactions" || {
  echo " ERROR: One or more images missing."; exit 1;
}

echo
echo "--- [5/7] Applying Kubernetes manifests ---"
kubectl apply -f k8s/

echo
echo "--- [6/7] Restarting deployments to refresh pods ---"
kubectl rollout restart deployment backend || true
kubectl rollout restart deployment studentportfolio || true
kubectl rollout restart deployment transactions || true
kubectl rollout restart deployment nginx || true
kubectl rollout restart deployment mongo || true

echo
echo "--- [7/7] Waiting for all pods to become Ready (max 3 min) ---"
kubectl wait --for=condition=Ready pod --all --timeout=180s

echo
echo "=== Pods Status ==="
kubectl get pods -o wide

echo
echo "=== Services ==="
kubectl get svc

echo
echo "Launching app with: minikube service nginx"
minikube service nginx

echo
echo "==================== Deployment Complete ======================="
