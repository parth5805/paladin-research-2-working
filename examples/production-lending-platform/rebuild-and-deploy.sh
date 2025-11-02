#!/bin/bash

# Rebuild and Deploy Paladin with PR #872 to Kubernetes
# This script rebuilds the Docker image and redeploys to your KIND cluster

set -e

echo "🏗️  REBUILDING PALADIN WITH PR #872"
echo "===================================="
echo ""

# Step 1: Build the Docker image
echo "📦 Step 1: Building Docker image..."
cd /Users/parth/Projects/Paladin/paladin-new/paladin
docker build -t paladin:latest -f Dockerfile .
echo "✅ Docker image built successfully"
echo ""

# Step 2: Load image into KIND cluster
echo "🚀 Step 2: Loading image into KIND cluster..."
kind load docker-image paladin:latest --name paladin
echo "✅ Image loaded into KIND cluster"
echo ""

# Step 3: Restart Paladin pods to use new image
echo "🔄 Step 3: Restarting Paladin pods..."
kubectl rollout restart statefulset -n paladin -l app=paladin
echo "✅ Rollout restart initiated"
echo ""

# Step 4: Wait for pods to be ready
echo "⏳ Step 4: Waiting for pods to be ready..."
kubectl wait --for=condition=ready pod -l app=paladin -n paladin --timeout=300s
echo "✅ All pods are ready"
echo ""

# Step 5: Verify deployment
echo "🔍 Step 5: Verifying pod status..."
kubectl get pods -n paladin
echo ""

echo "🎉 DEPLOYMENT COMPLETE!"
echo "======================="
echo ""
echo "Next steps:"
echo "1. Run: node /Users/parth/Projects/Paladin/paladin-new/paladin/examples/production-lending-platform/real-paladin-ui-backend.js"
echo "2. Verify that EOA2 and EOA4 are now BLOCKED with PD012524 error"
echo ""
