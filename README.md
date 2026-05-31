# Assignment 3: Kubernetes Orchestration & Full DevOps Pipeline

A 3-tier microservice application (Nginx → Flask API → MySQL) deployed with Docker and Kubernetes.

## Architecture

```
Nginx (port 80/NodePort 30080) → Flask API (port 5000) → MySQL (port 3306)
```

## Quick Start (Kubernetes)

```bash
chmod +x start.sh
./start.sh
```

## Quick Start (Docker Compose)

```bash
cd app/
docker compose up -d
curl http://localhost/health
```

## API Endpoints

| Method | Endpoint | Description |
|--------|----------|-------------|
| GET | /health | Health check |
| GET | /api/items | List all items |
| POST | /api/items | Create item |
| DELETE | /api/items/:id | Delete item |

## Project Structure

```
assignment3/
├── app/
│   ├── flask-api/      # Python Flask REST API
│   ├── nginx/          # Nginx reverse proxy
│   └── docker-compose.yml
├── k8s/                # Kubernetes manifests
├── .github/workflows/  # CI/CD pipeline
└── start.sh            # Deployment script
```
