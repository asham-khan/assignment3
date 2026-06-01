#!/bin/bash
# Captures all assignment outputs to text files for the report

OUT=~/assignment3_outputs
mkdir -p $OUT

sudo chmod 666 /var/run/docker.sock

echo "=== Capturing Part A: Git ==="
cd ~/assignment3
git log --oneline > $OUT/partA_git_log.txt
git branch -a > $OUT/partA_branches.txt
git log --oneline --graph --all >> $OUT/partA_git_log.txt

echo "=== Capturing Part B: Docker ==="
cd ~/assignment3/app
docker compose up -d
sleep 40
docker ps > $OUT/partB_containers.txt
docker network ls > $OUT/partB_network.txt
docker network inspect app_app-network >> $OUT/partB_network.txt 2>/dev/null || docker network inspect app-network >> $OUT/partB_network.txt 2>/dev/null || true
docker volume ls > $OUT/partB_volumes.txt
curl -s http://localhost/health > $OUT/partB_health.txt
curl -s -X POST http://localhost/api/items -H "Content-Type: application/json" -d '{"name":"Test Item","description":"Docker Compose test"}' > $OUT/partB_create_item.txt
curl -s http://localhost/api/items > $OUT/partB_list_items.txt
docker compose down
docker compose up -d
sleep 40
curl -s http://localhost/api/items > $OUT/partB_persistence.txt
docker compose down

echo "=== Capturing Part D: Kubernetes ==="
cd ~/assignment3
kubectl get namespaces > $OUT/partD_namespace.txt
kubectl get all -n assignment3 > $OUT/partD_all.txt
kubectl get services -n assignment3 > $OUT/partD_services.txt
kubectl get pv > $OUT/partD_pv.txt
kubectl get pvc -n assignment3 > $OUT/partD_pvc.txt
kubectl get secrets -n assignment3 > $OUT/partD_secrets.txt
kubectl describe secret mysql-secret -n assignment3 >> $OUT/partD_secrets.txt
kubectl get configmaps -n assignment3 > $OUT/partD_configmaps.txt
kubectl describe configmap flask-config -n assignment3 >> $OUT/partD_configmaps.txt
kubectl describe configmap nginx-config -n assignment3 >> $OUT/partD_configmaps.txt

MINIKUBE_IP=$(minikube ip)
echo "Minikube IP: $MINIKUBE_IP" > $OUT/partD_e2e.txt
curl -s http://$MINIKUBE_IP:30080/health >> $OUT/partD_e2e.txt
echo "" >> $OUT/partD_e2e.txt
curl -s -X POST http://$MINIKUBE_IP:30080/api/items -H "Content-Type: application/json" -d '{"name":"K8s Item","description":"Created on Kubernetes"}' >> $OUT/partD_e2e.txt
echo "" >> $OUT/partD_e2e.txt
curl -s http://$MINIKUBE_IP:30080/api/items >> $OUT/partD_e2e.txt

# Self healing
FLASK_POD=$(kubectl get pods -n assignment3 -l app=flask-api -o jsonpath='{.items[0].metadata.name}')
echo "Deleted pod: $FLASK_POD" > $OUT/partD_selfheal.txt
kubectl delete pod $FLASK_POD -n assignment3 >> $OUT/partD_selfheal.txt
sleep 15
kubectl get pods -n assignment3 -l app=flask-api >> $OUT/partD_selfheal.txt

# Persistence
MYSQL_POD=$(kubectl get pods -n assignment3 -l app=mysql -o jsonpath='{.items[0].metadata.name}')
echo "Deleted MySQL pod: $MYSQL_POD" > $OUT/partD_persistence.txt
kubectl delete pod $MYSQL_POD -n assignment3 >> $OUT/partD_persistence.txt
kubectl wait --for=condition=Ready pod -l app=mysql -n assignment3 --timeout=180s >> $OUT/partD_persistence.txt
sleep 20
curl -s http://$MINIKUBE_IP:30080/api/items >> $OUT/partD_persistence.txt

# Scaling
kubectl scale deployment flask-api --replicas=3 -n assignment3
kubectl wait --for=condition=Ready pod -l app=flask-api -n assignment3 --timeout=90s
kubectl get pods -n assignment3 -l app=flask-api > $OUT/partD_scaling.txt

# Rolling update
kubectl rollout history deployment/flask-api -n assignment3 > $OUT/partD_rollout.txt
kubectl set image deployment/flask-api flask-api=python:3.11-slim -n assignment3 >> $OUT/partD_rollout.txt
sleep 10
kubectl rollout history deployment/flask-api -n assignment3 >> $OUT/partD_rollout.txt

# Rollback
kubectl rollout undo deployment/flask-api -n assignment3 > $OUT/partD_rollback.txt
sleep 5
kubectl set image deployment/flask-api flask-api=ashamkhan/flask-api:latest -n assignment3 >> $OUT/partD_rollback.txt
sleep 20
kubectl rollout status deployment/flask-api -n assignment3 >> $OUT/partD_rollback.txt
kubectl describe deployment flask-api -n assignment3 | grep Image >> $OUT/partD_rollback.txt
kubectl get pods -n assignment3 -l app=flask-api >> $OUT/partD_rollback.txt

# Final overview
kubectl get all -n assignment3 > $OUT/partD_final.txt

echo ""
echo "===================================="
echo "All outputs saved to $OUT"
ls $OUT
echo "===================================="
