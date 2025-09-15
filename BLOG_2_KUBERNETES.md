# Blog 2: Deploying 3-Tier App to Kubernetes - From Development to Production

## 🎯 What You'll Learn

By the end of this tutorial, you'll have:
- ✅ Converted Docker Compose to production-ready Kubernetes manifests
- ✅ Implemented health checks, resource limits, and security best practices
- ✅ Deployed a complete 3-tier application to Kubernetes
- ✅ Set up monitoring and observability
- ✅ Created a CI/CD pipeline with GitHub Actions
- ✅ Implemented GitOps workflow with ArgoCD

## 📋 Prerequisites

- Completed [Blog 1: Building the 3-Tier App](../README.md)
- Docker Desktop or minikube installed
- kubectl configured
- Basic understanding of Kubernetes concepts

## 🚀 Step 1: Production-Ready Dockerfiles

### Backend Dockerfile Enhancements

Our enhanced backend Dockerfile includes:

```dockerfile
# Multi-stage build for production
FROM node:18-alpine AS builder
WORKDIR /app
COPY package*.json ./
RUN npm ci --only=production && npm cache clean --force

# Production stage
FROM node:18-alpine AS production
RUN addgroup -g 1001 -S nodejs && adduser -S nodejs -u 1001

WORKDIR /app
COPY --from=builder --chown=nodejs:nodejs /app/node_modules ./node_modules
COPY --chown=nodejs:nodejs . .

USER nodejs
EXPOSE 5000

HEALTHCHECK --interval=30s --timeout=3s --start-period=5s --retries=3 \
  CMD node -e "require('http').get('http://localhost:5000/api/health/live', (res) => { \
    process.exit(res.statusCode === 200 ? 0 : 1) \
  })"

CMD ["node", "index.js"]
```

**Key improvements:**
- 🔒 Non-root user for security
- 🏗️ Multi-stage build for smaller image size
- ❤️ Built-in health check
- 🧹 Clean npm cache to reduce image size

### Frontend Production Build

```dockerfile
# Multi-stage build for production
FROM node:18-alpine AS builder
WORKDIR /app
COPY package*.json ./
RUN npm ci
COPY . .
RUN npm run build

# Production stage with nginx
FROM nginx:alpine AS production
RUN addgroup -g 1001 -S nginx && adduser -S nginx -u 1001

# Copy built app to nginx
COPY --from=builder /app/build /usr/share/nginx/html

# Custom nginx config for React Router
COPY nginx.conf /etc/nginx/nginx.conf

EXPOSE 3000

HEALTHCHECK --interval=30s --timeout=3s --start-period=5s --retries=3 \
  CMD wget --no-verbose --tries=1 --spider http://localhost:3000/ || exit 1

CMD ["nginx", "-g", "daemon off;"]
```

**Benefits:**
- 📦 Static build served by Nginx (much smaller than dev server)
- 🔀 Supports React Router with proper fallback
- 🗜️ Gzip compression enabled
- 🛡️ Security headers included

## 🏗️ Step 2: Kubernetes Manifests

### Database Layer

**Persistent Volume Claim** for data persistence:
```yaml
apiVersion: v1
kind: PersistentVolumeClaim
metadata:
  name: postgres-pvc
  namespace: 3tier-app
spec:
  accessModes:
    - ReadWriteOnce
  resources:
    requests:
      storage: 5Gi
  storageClassName: standard
```

**Deployment** with resource limits and health checks:
```yaml
apiVersion: apps/v1
kind: Deployment
metadata:
  name: postgres
  namespace: 3tier-app
spec:
  replicas: 1
  selector:
    matchLabels:
      app: postgres
  template:
    metadata:
      labels:
        app: postgres
        tier: database
    spec:
      containers:
      - name: postgres
        image: postgres:15-alpine
        resources:
          requests:
            memory: "256Mi"
            cpu: "250m"
          limits:
            memory: "512Mi"
            cpu: "500m"
        readinessProbe:
          exec:
            command:
            - pg_isready
            - -U
            - postgres
          initialDelaySeconds: 5
          periodSeconds: 5
        livenessProbe:
          exec:
            command:
            - pg_isready
            - -U
            - postgres
          initialDelaySeconds: 30
          periodSeconds: 10
```

### Backend API Layer

**ConfigMap** for environment configuration:
```yaml
apiVersion: v1
kind: ConfigMap
metadata:
  name: backend-config
  namespace: 3tier-app
data:
  PGHOST: "postgres-service"
  PGPORT: "5432"
  PGDATABASE: "appdb"
  PORT: "5000"
```

**Secret** for sensitive data:
```yaml
apiVersion: v1
kind: Secret
metadata:
  name: postgres-secret
  namespace: 3tier-app
type: Opaque
data:
  POSTGRES_USER: cG9zdGdyZXM=    # postgres (base64)
  POSTGRES_PASSWORD: ZXhhbXBsZQ== # example (base64)
  POSTGRES_DB: YXBwZGI=          # appdb (base64)
```

**Deployment** with enhanced security:
```yaml
apiVersion: apps/v1
kind: Deployment
metadata:
  name: backend
  namespace: 3tier-app
spec:
  replicas: 2
  template:
    spec:
      containers:
      - name: backend
        image: your-registry/3tier-backend:latest
        securityContext:
          runAsNonRoot: true
          runAsUser: 1001
          readOnlyRootFilesystem: true
        readinessProbe:
          httpGet:
            path: /api/health/ready
            port: 5000
          initialDelaySeconds: 10
          periodSeconds: 5
        livenessProbe:
          httpGet:
            path: /api/health/live
            port: 5000
          initialDelaySeconds: 30
          periodSeconds: 10
```

## 🌐 Step 3: Ingress and Networking

```yaml
apiVersion: networking.k8s.io/v1
kind: Ingress
metadata:
  name: 3tier-ingress
  namespace: 3tier-app
  annotations:
    nginx.ingress.kubernetes.io/rewrite-target: /
spec:
  rules:
  - host: 3tier-app.local
    http:
      paths:
      - path: /api
        pathType: Prefix
        backend:
          service:
            name: backend-service
            port:
              number: 5000
      - path: /
        pathType: Prefix
        backend:
          service:
            name: frontend-service
            port:
              number: 3000
```

## 🚀 Step 4: Deployment

### Automated Deployment Script

```bash
#!/bin/bash
set -e

echo "🚀 Starting 3-Tier Application Deployment..."

# Apply manifests in dependency order
kubectl apply -f k8s/namespace.yaml
kubectl apply -f k8s/postgres-secret.yaml
kubectl apply -f k8s/postgres-configmap.yaml
kubectl apply -f k8s/postgres-pvc.yaml
kubectl apply -f k8s/postgres-deployment.yaml
kubectl apply -f k8s/postgres-service.yaml

# Wait for database to be ready
kubectl wait --for=condition=ready pod -l app=postgres -n 3tier-app --timeout=300s

# Deploy backend
kubectl apply -f k8s/backend-configmap.yaml
kubectl apply -f k8s/backend-deployment.yaml
kubectl apply -f k8s/backend-service.yaml

# Wait for backend
kubectl wait --for=condition=ready pod -l app=backend -n 3tier-app --timeout=300s

# Deploy frontend
kubectl apply -f k8s/frontend-deployment.yaml
kubectl apply -f k8s/frontend-service.yaml

# Create ingress
kubectl apply -f k8s/ingress.yaml

echo "🎉 Deployment complete!"
```

### Testing the Deployment

```bash
# Check all resources
kubectl get all -n 3tier-app

# Test API health
kubectl port-forward svc/backend-service 5000:5000 -n 3tier-app &
curl http://localhost:5000/api/health/ready

# Access the application
echo "127.0.0.1 3tier-app.local" | sudo tee -a /etc/hosts
open http://3tier-app.local
```

## 📊 Step 5: Monitoring and Observability

### Health Check Endpoints

Our backend includes comprehensive health checks:

```javascript
// Liveness probe - is the application running?
app.get('/api/health/live', (_req, res) => {
  res.json({ status: 'alive', uptime: process.uptime() });
});

// Readiness probe - is the application ready to serve traffic?
app.get('/api/health/ready', async (_req, res) => {
  try {
    await pool.query('SELECT 1');
    res.json({ status: 'ready', database: 'connected' });
  } catch (err) {
    res.status(503).json({ 
      status: 'not ready', 
      database: 'disconnected', 
      error: err.message 
    });
  }
});
```

### Resource Monitoring

```bash
# Monitor resource usage
kubectl top pods -n 3tier-app
kubectl top nodes

# Watch pod status
kubectl get pods -n 3tier-app -w

# View detailed pod information
kubectl describe pod <pod-name> -n 3tier-app
```

## 🔧 Step 6: CI/CD Pipeline

Our GitHub Actions workflow includes:

```yaml
name: CI/CD Pipeline

on:
  push:
    branches: [ main, develop ]
  pull_request:
    branches: [ main ]

jobs:
  test:
    runs-on: ubuntu-latest
    steps:
    - uses: actions/checkout@v4
    - name: Setup Node.js
      uses: actions/setup-node@v4
      with:
        node-version: '18'
    # ... test steps

  security-scan:
    runs-on: ubuntu-latest
    steps:
    - name: Run Trivy vulnerability scanner
      uses: aquasecurity/trivy-action@master
      # ... scan steps

  build-and-push:
    needs: [test, security-scan]
    # ... build and push container images

  deploy-to-staging:
    needs: build-and-push
    if: github.ref == 'refs/heads/develop'
    # ... GitOps deployment
```

## 🔄 Step 7: GitOps with ArgoCD

### ArgoCD Installation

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

Create a separate repository for configuration:

```
3tier-gitops-config/
├── applications/
│   └── 3tier-app.yaml
├── environments/
│   ├── dev/
│   ├── staging/
│   └── prod/
└── base/
    ├── backend/
    ├── frontend/
    └── database/
```

## 🎯 Production Considerations

### Security Best Practices
- ✅ Non-root containers
- ✅ Read-only root filesystem
- ✅ Resource limits
- ✅ Network policies
- ✅ Secret management
- ✅ Vulnerability scanning

### Scalability Features
- ✅ Horizontal Pod Autoscaler
- ✅ Multiple replicas
- ✅ Load balancing
- ✅ Resource-based scaling

### Reliability Measures
- ✅ Health checks (liveness/readiness)
- ✅ Graceful shutdown
- ✅ Persistent storage
- ✅ Backup strategies

## 🔍 Troubleshooting Guide

### Common Issues

| Problem | Symptoms | Solution |
|---------|----------|----------|
| Pod CrashLoopBackOff | Pod restarts continuously | Check logs: `kubectl logs pod-name -n 3tier-app` |
| Service unreachable | API calls fail | Verify service and endpoint: `kubectl get svc,ep -n 3tier-app` |
| Database connection issues | Backend ready probe fails | Check database pod status and logs |
| Ingress not working | Can't access via hostname | Verify ingress controller and DNS resolution |

### Debug Commands

```bash
# Pod debugging
kubectl get pods -n 3tier-app
kubectl describe pod <pod-name> -n 3tier-app
kubectl logs <pod-name> -n 3tier-app

# Service debugging
kubectl get svc -n 3tier-app
kubectl get endpoints -n 3tier-app

# Ingress debugging
kubectl get ingress -n 3tier-app
kubectl describe ingress 3tier-ingress -n 3tier-app
```

## 🎉 Success Metrics

After completing this tutorial, you should be able to:

- ✅ Deploy a production-ready 3-tier application to Kubernetes
- ✅ Implement proper health checks and monitoring
- ✅ Set up CI/CD pipelines with security scanning
- ✅ Use GitOps for declarative deployments
- ✅ Troubleshoot common Kubernetes issues
- ✅ Scale applications horizontally

## 🔗 Next Steps

In **Blog 3**, we'll cover:
- Implementing monitoring with Prometheus and Grafana
- Setting up centralized logging with ELK stack
- Adding distributed tracing
- Deploying to production with kOps on AWS

## 📷 Screenshots to Capture

For your blog post, make sure to capture:

1. **minikube dashboard** showing all deployed resources
2. **kubectl get all** output showing healthy pods
3. **Application UI** working in browser
4. **ArgoCD dashboard** showing synchronized applications
5. **GitHub Actions** successful pipeline execution
6. **Grafana dashboards** (for the next blog)

---

**Target Audience:** DevOps Engineers, SREs, Platform Engineers  
**Difficulty:** Intermediate  
**Time to Complete:** 2-3 hours  
**Skills Demonstrated:** Kubernetes, CI/CD, GitOps, Production Deployment