#!/bin/bash
set -e

# ── INSTALL ──────────────────────────────────────────────
echo "=== Installing Docker ==="
sudo apt-get update -y
sudo apt-get install -y ca-certificates curl gnupg git
sudo install -m 0755 -d /etc/apt/keyrings
curl -fsSL https://download.docker.com/linux/ubuntu/gpg | sudo gpg --dearmor -o /etc/apt/keyrings/docker.gpg
sudo chmod a+r /etc/apt/keyrings/docker.gpg
echo "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.gpg] https://download.docker.com/linux/ubuntu $(lsb_release -cs) stable" | sudo tee /etc/apt/sources.list.d/docker.list > /dev/null
sudo apt-get update -y
sudo apt-get install -y docker-ce docker-ce-cli containerd.io docker-compose-plugin
sudo usermod -aG docker $USER
sudo chmod 666 /var/run/docker.sock

echo "=== Installing kubectl ==="
curl -LO "https://dl.k8s.io/release/v1.30.0/bin/linux/amd64/kubectl"
sudo install -o root -g root -m 0755 kubectl /usr/local/bin/kubectl
rm kubectl

echo "=== Installing Minikube ==="
curl -LO https://storage.googleapis.com/minikube/releases/latest/minikube-linux-amd64
sudo install minikube-linux-amd64 /usr/local/bin/minikube
rm minikube-linux-amd64

echo "=== Verifying installs ==="
docker --version
kubectl version --client
minikube version

echo "=== Starting Minikube ==="
minikube start --driver=docker --memory=3000 --cpus=2
minikube status
kubectl get nodes

# ── PART B: DOCKER COMPOSE ────────────────────────────────
echo ""
echo "###################################################"
echo "  PART B: DOCKER COMPOSE"
echo "###################################################"
cd ~/assignment3/app
docker compose up -d
echo "--- Waiting 45s for services ---"
sleep 45

echo "=== B1: Containers Running ==="
docker ps

echo "=== B2: Network ==="
docker network ls
docker network inspect app-network 2>/dev/null || docker network inspect app_app-network 2>/dev/null || true

echo "=== B3: Volume ==="
docker volume ls

echo "=== B4: Health Check ==="
curl -s http://localhost/health

echo ""
echo "=== B4: Create Item ==="
curl -s -X POST http://localhost/api/items -H "Content-Type: application/json" -d '{"name":"Test Item","description":"Docker Compose test"}'

echo ""
echo "=== B4: List Items ==="
curl -s http://localhost/api/items

echo ""
echo "=== B4: Persistence Test ==="
docker compose down
docker compose up -d
sleep 45
echo "Items after restart:"
curl -s http://localhost/api/items

docker compose down

# ── PART D: KUBERNETES ────────────────────────────────────
echo ""
echo "###################################################"
echo "  PART D: KUBERNETES"
echo "###################################################"
cd ~/assignment3

echo "=== D1: Namespace ==="
kubectl apply -f k8s/namespace.yml
kubectl get namespaces

echo "=== D4: Secrets & ConfigMaps ==="
kubectl apply -f k8s/mysql-secret.yml
kubectl apply -f k8s/flask-configmap.yml
kubectl apply -f k8s/nginx-configmap.yml
kubectl get secrets -n assignment3
kubectl get configmaps -n assignment3
kubectl describe secret mysql-secret -n assignment3

echo "=== D3: PV & PVC ==="
kubectl apply -f k8s/mysql-pv.yml
kubectl apply -f k8s/mysql-pvc.yml
sleep 5
kubectl get pv
kubectl get pvc -n assignment3

echo "=== D1: MySQL Deployment ==="
kubectl apply -f k8s/mysql-deployment.yml
kubectl apply -f k8s/mysql-service.yml
echo "Waiting for MySQL..."
kubectl wait --for=condition=Ready pod -l app=mysql -n assignment3 --timeout=180s

echo "=== D1: Flask Deployment ==="
kubectl apply -f k8s/flask-deployment.yml
kubectl apply -f k8s/flask-service.yml
echo "Waiting for Flask..."
kubectl wait --for=condition=Ready pod -l app=flask-api -n assignment3 --timeout=180s

echo "=== D1: Nginx Deployment ==="
kubectl apply -f k8s/nginx-deployment.yml
kubectl apply -f k8s/nginx-service.yml
echo "Waiting for Nginx..."
kubectl wait --for=condition=Ready pod -l app=nginx -n assignment3 --timeout=120s

echo "=== D1+D2: Full Overview ==="
kubectl get all -n assignment3

echo "=== D2: Services ==="
kubectl get services -n assignment3

echo "=== D3: PV/PVC Status ==="
kubectl get pv
kubectl get pvc -n assignment3

# ── D6: END-TO-END ────────────────────────────────────────
echo ""
echo "###################################################"
echo "  PART D6: END-TO-END"
echo "###################################################"
MINIKUBE_IP=$(minikube ip)
echo "Minikube IP: $MINIKUBE_IP"

curl -s http://$MINIKUBE_IP:30080/health
echo ""
curl -s -X POST http://$MINIKUBE_IP:30080/api/items -H "Content-Type: application/json" -d '{"name":"Kubernetes Item","description":"Created on K8s"}'
echo ""
curl -s http://$MINIKUBE_IP:30080/api/items

# ── D6: SELF-HEALING ─────────────────────────────────────
echo ""
echo "###################################################"
echo "  PART D6: SELF-HEALING"
echo "###################################################"
FLASK_POD=$(kubectl get pods -n assignment3 -l app=flask-api -o jsonpath='{.items[0].metadata.name}')
echo "Deleting Flask pod: $FLASK_POD"
kubectl delete pod $FLASK_POD -n assignment3
sleep 5
kubectl get pods -n assignment3 -l app=flask-api

# ── D3: DATA PERSISTENCE ─────────────────────────────────
echo ""
echo "###################################################"
echo "  PART D3: DATA PERSISTENCE"
echo "###################################################"
curl -s -X POST http://$MINIKUBE_IP:30080/api/items -H "Content-Type: application/json" -d '{"name":"Persistence Test","description":"Should survive MySQL restart"}'
echo ""
MYSQL_POD=$(kubectl get pods -n assignment3 -l app=mysql -o jsonpath='{.items[0].metadata.name}')
echo "Deleting MySQL pod: $MYSQL_POD"
kubectl delete pod $MYSQL_POD -n assignment3
kubectl wait --for=condition=Ready pod -l app=mysql -n assignment3 --timeout=180s
sleep 20
echo "Items after MySQL pod restart:"
curl -s http://$MINIKUBE_IP:30080/api/items

# ── D5: SCALING ───────────────────────────────────────────
echo ""
echo "###################################################"
echo "  PART D5: SCALING"
echo "###################################################"
kubectl scale deployment flask-api --replicas=3 -n assignment3
kubectl wait --for=condition=Ready pod -l app=flask-api -n assignment3 --timeout=90s
kubectl get pods -n assignment3 -l app=flask-api

# ── D5: ROLLING UPDATE ────────────────────────────────────
echo ""
echo "###################################################"
echo "  PART D5: ROLLING UPDATE"
echo "###################################################"
kubectl rollout history deployment/flask-api -n assignment3
kubectl set image deployment/flask-api flask-api=python:3.11-slim -n assignment3
kubectl rollout status deployment/flask-api -n assignment3
kubectl rollout history deployment/flask-api -n assignment3

# ── D5: ROLLBACK ──────────────────────────────────────────
echo ""
echo "###################################################"
echo "  PART D5: ROLLBACK"
echo "###################################################"
kubectl rollout undo deployment/flask-api -n assignment3
kubectl rollout status deployment/flask-api -n assignment3
kubectl describe deployment flask-api -n assignment3 | grep Image
kubectl get pods -n assignment3 -l app=flask-api

# ── FINAL ─────────────────────────────────────────────────
echo ""
echo "###################################################"
echo "  FINAL OVERVIEW"
echo "###################################################"
kubectl get all -n assignment3
sleep 20
curl -s http://$MINIKUBE_IP:30080/health
echo ""
curl -s http://$MINIKUBE_IP:30080/api/items

echo ""
echo "===================================================="
echo "ALL DONE - take your final screenshots now"
echo "===================================================="
