#!/bin/bash

# 3-Tier Application Kubernetes Deployment Script
set -e

echo "🚀 Starting 3-Tier Application Deployment to Kubernetes..."

# Check if kubectl is available
if ! command -v kubectl &> /dev/null; then
    echo "❌ kubectl is not installed. Please install kubectl first."
    exit 1
fi

# Check if we're connected to a cluster
if ! kubectl cluster-info &> /dev/null; then
    echo "❌ Not connected to a Kubernetes cluster. Please configure your kubeconfig."
    exit 1
fi

echo "✅ Connected to Kubernetes cluster"

# Apply all manifests in order
echo "📋 Creating namespace..."
kubectl apply -f k8s/namespace.yaml

echo "🔐 Creating secrets and configmaps..."
kubectl apply -f k8s/postgres-secret.yaml
kubectl apply -f k8s/postgres-configmap.yaml
kubectl apply -f k8s/backend-configmap.yaml

echo "💾 Creating persistent volumes..."
kubectl apply -f k8s/postgres-pvc.yaml

echo "🗄️ Deploying database..."
kubectl apply -f k8s/postgres-deployment.yaml
kubectl apply -f k8s/postgres-service.yaml

echo "⏳ Waiting for database to be ready..."
kubectl wait --for=condition=ready pod -l app=postgres -n 3tier-app --timeout=300s

echo "🔧 Deploying backend API..."
kubectl apply -f k8s/backend-deployment.yaml
kubectl apply -f k8s/backend-service.yaml

echo "⏳ Waiting for backend to be ready..."
kubectl wait --for=condition=ready pod -l app=backend -n 3tier-app --timeout=300s

echo "🎨 Deploying frontend..."
kubectl apply -f k8s/frontend-deployment.yaml
kubectl apply -f k8s/frontend-service.yaml

echo "⏳ Waiting for frontend to be ready..."
kubectl wait --for=condition=ready pod -l app=frontend -n 3tier-app --timeout=300s

echo "🌐 Creating ingress..."
kubectl apply -f k8s/ingress.yaml

echo ""
echo "🎉 Deployment complete!"
echo ""
echo "📊 Checking deployment status:"
kubectl get all -n 3tier-app

echo ""
echo "🔗 Access the application:"
echo "   Frontend: http://3tier-app.local"
echo "   Backend API: http://3tier-app.local/api/health"
echo ""
echo "💡 If using minikube, run: minikube tunnel"
echo "💡 Don't forget to add '3tier-app.local' to your /etc/hosts file"
echo ""
echo "🔍 To monitor pods: kubectl get pods -n 3tier-app -w"
echo "📝 To view logs: kubectl logs -f deployment/backend -n 3tier-app"