# Blog 1 — Building a Production-Ready 3-Tier Cloud-Native App

This repository demonstrates a complete DevOps portfolio project: a **production-ready 3-tier application** with **React frontend**, **Node.js backend**, and **PostgreSQL database**, deployed on **Kubernetes** with **GitOps** workflows.

> **Perfect for DevOps/SRE job interviews** - showcases modern cloud-native practices, CI/CD pipelines, and Kubernetes expertise.

---

## 🏗️ Architecture Overview

```
┌─────────────┐     ┌──────────────┐     ┌──────────────┐
│   React     │────▶│  Express API │────▶│  PostgreSQL  │
│  (Frontend) │     │  (Backend)   │     │  (Database)  │
└─────────────┘     └──────────────┘     └──────────────┘
       │                     │                     │
       │                     │                     │
    ┌──▼─────────────────────▼─────────────────────▼──┐
    │            Kubernetes Cluster                   │
    │  ┌─────────┐ ┌─────────┐ ┌─────────────────┐   │
    │  │ Ingress │ │ Service │ │ PersistentVolume│   │
    │  └─────────┘ └─────────┘ └─────────────────┘   │
    └─────────────────────────────────────────────────┘
                           │
                    ┌──────▼──────┐
                    │   ArgoCD    │
                    │  (GitOps)   │
                    └─────────────┘
```

## 🚀 Quick Start

### Option 1: Docker Compose (Development)
```bash
git clone https://github.com/your-username/cloud-native-3tier-app.git
cd cloud-native-3tier-app
docker-compose up --build
```

### Option 2: Kubernetes (Production-like)
```bash
# Ensure you have minikube or a K8s cluster running
minikube start
minikube addons enable ingress

# Deploy the application
./deploy.sh

# Access the app
echo "127.0.0.1 3tier-app.local" | sudo tee -a /etc/hosts
open http://3tier-app.local
```

---lding a 3-Tier Cloud-Native App (React + Node.js + Postgres)

This repository accompanies a step‑by‑step tutorial for creating a simple 3‑tier application: **React (frontend)** + **Node.js/Express (API)** + **Postgres (database)**. Everything runs locally using **Docker Compose**, setting the foundation for future posts where we'll containerize, add CI/CD, and deploy to Kubernetes with GitOps.

---

## 🛠️ Tech Stack & Features

### Application Stack
- **Frontend:** React 18 + TypeScript (production build with Nginx)
- **Backend:** Node.js + Express (with health checks & graceful shutdown)
- **Database:** PostgreSQL 15 (with persistent storage)

### DevOps & Cloud-Native Features
- **Containerization:** Multi-stage Docker builds
- **Orchestration:** Kubernetes manifests (Deployments, Services, Ingress)
- **Configuration:** ConfigMaps and Secrets management
- **Health Monitoring:** Readiness/Liveness probes
- **Security:** Non-root containers, resource limits, vulnerability scanning
- **CI/CD:** GitHub Actions with automated testing and deployment
- **GitOps:** ArgoCD for declarative deployments

---

## 📁 Project Structure

```
cloud-native-3tier-app/
├── 📱 frontend/              # React TypeScript app
│   ├── src/App.js           # Main React component
│   ├── Dockerfile           # Production build with Nginx
│   ├── nginx.conf           # Custom Nginx configuration
│   └── package.json         # Dependencies
├── 🔧 backend/              # Node.js Express API
│   ├── index.js             # API server with health endpoints
│   ├── Dockerfile           # Multi-stage production build
│   └── package.json         # Dependencies
├── 🗄️ db/                   # Database setup
│   └── init.sql             # Schema and seed data
├── ☸️ k8s/                  # Kubernetes manifests
│   ├── namespace.yaml       # Namespace definition
│   ├── postgres-*.yaml      # Database resources
│   ├── backend-*.yaml       # API resources
│   ├── frontend-*.yaml      # Frontend resources
│   └── ingress.yaml         # Ingress controller
├── 🚀 .github/workflows/    # CI/CD pipelines
│   └── ci-cd.yml           # Complete GitHub Actions workflow
├── deploy.sh               # One-click K8s deployment
├── docker-compose.yml      # Local development setup
└── PROJECT_ROADMAP.md      # Complete project plan
```

---

## Prerequisites

Install / have available:

* Node.js v16+ (for local development if you want to run outside Docker)
* Docker + Docker Compose plugin
* curl (for quick API tests)
* A code editor (VS Code recommended)

---

## 1) Backend (Express + pg)

`backend/package.json`

```json
{
	"name": "backend",
	"version": "1.0.0",
	"main": "index.js",
	"type": "commonjs",
	"scripts": { "start": "node index.js", "dev": "nodemon index.js" },
	"dependencies": { "cors": "^2.8.5", "express": "^4.18.2", "pg": "^8.10.0" },
	"devDependencies": { "nodemon": "^2.0.22" }
}
```

`backend/index.js`

```js
const express = require('express');
const cors = require('cors');
const { Pool } = require('pg');

const app = express();
app.use(express.json());
app.use(cors());

const pool = new Pool({
	host: process.env.PGHOST || 'db',
	user: process.env.PGUSER || 'postgres',
	password: process.env.PGPASSWORD || 'example',
	database: process.env.PGDATABASE || 'appdb',
	port: process.env.PGPORT ? Number(process.env.PGPORT) : 5432,
});

app.get('/api/health', (_req, res) => res.json({ status: 'ok' }));

app.get('/api/users', async (_req, res) => {
	try {
		const { rows } = await pool.query('SELECT id, name FROM users ORDER BY id');
		res.json(rows);
	} catch (err) {
		res.status(500).json({ error: 'db error' });
	}
});

app.post('/api/users', async (req, res) => {
	const { name } = req.body;
	if (!name) return res.status(400).json({ error: 'name required' });
	try {
		const result = await pool.query('INSERT INTO users (name) VALUES ($1) RETURNING id, name', [name]);
		res.status(201).json(result.rows[0]);
	} catch (err) {
		res.status(500).json({ error: 'db error' });
	}
});

const port = process.env.PORT || 5000;
app.listen(port, () => console.log(`Backend listening on ${port}`));
```

`backend/Dockerfile`

```dockerfile
FROM node:18-alpine
WORKDIR /app
COPY package*.json ./
RUN npm install --production
COPY . .
EXPOSE 5000
CMD ["node", "index.js"]
```

---

## 2) Database Init Script

`db/init.sql`

```sql
CREATE TABLE IF NOT EXISTS users (
	id SERIAL PRIMARY KEY,
	name TEXT NOT NULL
);

INSERT INTO users (name) VALUES ('Alice'), ('Bob') ON CONFLICT DO NOTHING;
```

When the Postgres container starts, this script seeds initial data.

---

## 3) Frontend (React)

`frontend/package.json`

```json
{
	"name": "frontend",
	"version": "1.0.0",
	"private": true,
	"dependencies": {
		"axios": "^1.4.0",
		"react": "^18.2.0",
		"react-dom": "^18.2.0",
		"react-scripts": "5.0.1"
	},
	"scripts": { "start": "react-scripts start", "build": "react-scripts build" },
	"proxy": "http://backend:5000"
}
```

`frontend/src/App.js`

```jsx
import React, { useEffect, useState } from 'react';
import axios from 'axios';

function App() {
	const [users, setUsers] = useState([]);
	const [name, setName] = useState('');
	const [error, setError] = useState(null);

	useEffect(() => { fetchUsers(); }, []);

	async function fetchUsers() {
		try {
			const res = await axios.get('/api/users');
			setUsers(res.data);
		} catch (e) { setError('Failed to load users'); }
	}

	async function addUser(e) {
		e.preventDefault();
		if (!name) return;
		try {
			await axios.post('/api/users', { name });
			setName('');
			fetchUsers();
		} catch (e) { setError('Failed to add user'); }
	}

	return (
		<div style={{padding: '2rem', fontFamily: 'Arial'}}>
			<h1>3-Tier App Demo</h1>
			<form onSubmit={addUser} style={{marginBottom: '1rem'}}>
				<input value={name} onChange={e=>setName(e.target.value)} placeholder="Name" />
				<button type="submit" style={{marginLeft: '0.5rem'}}>Add</button>
			</form>
			{error && <div style={{color: 'red'}}>{error}</div>}
			<h2>Users</h2>
			<ul>
				{users.map(u => <li key={u.id}>{u.name} (#{u.id})</li>)}
			</ul>
		</div>
	);
}

export default App;
```

`frontend/Dockerfile`

```dockerfile
FROM node:18-alpine
WORKDIR /app
COPY package*.json ./
RUN npm install
COPY . .
ENV CHOKIDAR_USEPOLLING=true
ENV HOST=0.0.0.0
EXPOSE 3000
CMD ["npm", "start"]
```

---

## 4) Docker Compose Orchestration

`docker-compose.yml`

```yaml
version: '3.8'
services:
	db:
		image: postgres:15
		restart: always
		environment:
			POSTGRES_USER: postgres
			POSTGRES_PASSWORD: example
			POSTGRES_DB: appdb
		volumes:
			- db-data:/var/lib/postgresql/data
			- ./db/init.sql:/docker-entrypoint-initdb.d/init.sql
		ports:
			- "5432:5432"

	backend:
		build: ./backend
		depends_on:
			- db
		environment:
			PGHOST: db
			PGUSER: postgres
			PGPASSWORD: example
			PGDATABASE: appdb
			PGPORT: 5432
			PORT: 5000
		ports:
			- "5000:5000"

	frontend:
		build: ./frontend
		depends_on:
			- backend
		environment:
			CHOKIDAR_USEPOLLING: true
			HOST: 0.0.0.0
		ports:
			- "3000:3000"

volumes:
	db-data:
```

---

## 5) Kubernetes Deployment 🚀

### Prerequisites
- Kubernetes cluster (minikube, kind, or cloud provider)
- kubectl configured
- Ingress controller enabled

### Deploy to Kubernetes
```bash
# For minikube users
minikube start
minikube addons enable ingress

# Deploy the complete stack
./deploy.sh

# Add to hosts file for local access
echo "127.0.0.1 3tier-app.local" | sudo tee -a /etc/hosts

# Open the application
open http://3tier-app.local
```

### Manual Deployment Steps
```bash
# Apply manifests in order
kubectl apply -f k8s/namespace.yaml
kubectl apply -f k8s/postgres-secret.yaml
kubectl apply -f k8s/postgres-configmap.yaml
kubectl apply -f k8s/postgres-pvc.yaml
kubectl apply -f k8s/postgres-deployment.yaml
kubectl apply -f k8s/postgres-service.yaml

# Wait for database
kubectl wait --for=condition=ready pod -l app=postgres -n 3tier-app --timeout=300s

# Deploy backend
kubectl apply -f k8s/backend-configmap.yaml
kubectl apply -f k8s/backend-deployment.yaml
kubectl apply -f k8s/backend-service.yaml

# Deploy frontend
kubectl apply -f k8s/frontend-deployment.yaml
kubectl apply -f k8s/frontend-service.yaml

# Create ingress
kubectl apply -f k8s/ingress.yaml
```

### Monitoring Deployment
```bash
# Check all resources
kubectl get all -n 3tier-app

# Watch pods
kubectl get pods -n 3tier-app -w

# View logs
kubectl logs -f deployment/backend -n 3tier-app
kubectl logs -f deployment/frontend -n 3tier-app

# Test API directly
kubectl port-forward svc/backend-service 5000:5000 -n 3tier-app
curl http://localhost:5000/api/health
```

---

## 6) CI/CD Pipeline 🔄

The project includes a complete GitHub Actions workflow (`/.github/workflows/ci-cd.yml`) that:

1. **🧪 Tests** - Runs backend and frontend tests
2. **🔒 Security Scanning** - Trivy vulnerability scanning
3. **🐳 Build & Push** - Multi-arch Docker images to GitHub Container Registry
4. **🔍 Image Scanning** - Container vulnerability assessment
5. **🚀 Deploy** - Automatic deployment via GitOps

### Setup CI/CD
1. Fork this repository
2. Enable GitHub Actions
3. Create a GitOps config repository (see next section)
4. Add `GITOPS_TOKEN` secret with repository access

---

## 7) GitOps with ArgoCD 🔄

For production deployments, we use GitOps with ArgoCD:

### Setup ArgoCD
```bash
# Install ArgoCD
kubectl create namespace argocd
kubectl apply -n argocd -f https://raw.githubusercontent.com/argoproj/argo-cd/stable/manifests/install.yaml

# Access ArgoCD UI
kubectl port-forward svc/argocd-server -n argocd 8080:443

# Get admin password
kubectl -n argocd get secret argocd-initial-admin-secret -o jsonpath="{.data.password}" | base64 -d
```

### GitOps Repository Structure
Create a separate repository (`3tier-gitops-config`) with:
```
3tier-gitops-config/
├── environments/
│   ├── dev/
│   ├── staging/
│   └── prod/
├── base/              # Base Kubernetes manifests
└── overlays/          # Kustomize overlays
```

---

## 6) Recommended Screenshots for Your Blog

1. VS Code project tree
2. Terminal: `docker-compose up --build` logs
3. Browser: React UI listing users
4. Browser DevTools Network tab: `/api/users` request
5. Terminal: `curl http://localhost:5000/api/health`
6. Terminal: `docker-compose ps`

---

## 7) Troubleshooting

| Symptom | Possible Cause | Fix |
|---------|----------------|-----|
| Backend cannot connect to database | DB not ready yet | Docker will retry; or add simple retry logic / wait-for-it script |
| `ECONNREFUSED` when calling `/api/users` from frontend | Backend container crashed | Check `docker-compose logs backend` |
| React can't reach API on host machine | CORS or wrong URL | Use relative `/api/...` with the proxy OR configure `REACT_APP_API` env |
| Duplicate users or unexpected IDs | Container restarted without volume removal | Use `docker-compose down -v` to reset |
| Port already in use | Local services occupying 3000/5000/5432 | Stop local process (`lsof -i :5000`) or change mapped port |

If things look stale: clear images & rebuild

```bash
docker-compose build --no-cache
docker image prune -f
```

---

## 8) Where to Go Next

Planned follow-ups:

* Deploying to Kubernetes (Minikube first, then a cloud cluster)
* Adding a migration tool (Prisma or Knex) instead of raw SQL
* Introducing a reverse proxy / API gateway (Traefik or NGINX)
* Adding linting, tests (Jest + Supertest) and CI pipeline
* Securing secrets with vault / sealed-secrets
* Observability: Structured logging + Prometheus + Grafana

---

## 9) Teaser for Blog 2

In the next post: "Deploying this App to Kubernetes with Minikube & kOps" — we'll write Kubernetes manifests, use `kubectl port-forward`, and explore GitOps automation.

Stay tuned 👋

---

## License

MIT
