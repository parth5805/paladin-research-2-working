#!/bin/bash

# PR #872 Deployment Verification Script
# This script verifies that the Paladin nodes have been updated with PR #872

echo "🔍 PR #872 Deployment Verification"
echo "===================================="
echo ""

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# Check if kubectl is available
if ! command -v kubectl &> /dev/null; then
    echo -e "${RED}❌ kubectl not found. Please install kubectl first.${NC}"
    exit 1
fi

# Check if pods are running
echo "1️⃣ Checking Paladin pod status..."
POD_STATUS=$(kubectl get pods -n paladin -l app=paladin --no-headers 2>/dev/null)
if [ -z "$POD_STATUS" ]; then
    echo -e "${RED}❌ No Paladin pods found in 'paladin' namespace${NC}"
    exit 1
fi

echo "$POD_STATUS"
echo ""

# Check if all pods are ready
NOT_READY=$(echo "$POD_STATUS" | grep -v "2/2.*Running" | wc -l)
if [ "$NOT_READY" -gt 0 ]; then
    echo -e "${YELLOW}⚠️  Some pods are not ready yet. Waiting...${NC}"
    kubectl wait --for=condition=ready pod -l app=paladin -n paladin --timeout=300s
fi

echo -e "${GREEN}✅ All Paladin pods are running${NC}"
echo ""

# Check image version
echo "2️⃣ Checking Docker image version..."
for pod in $(kubectl get pods -n paladin -l app=paladin -o jsonpath='{.items[*].metadata.name}'); do
    IMAGE=$(kubectl get pod $pod -n paladin -o jsonpath='{.spec.containers[?(@.name=="paladin")].image}')
    echo "  $pod: $IMAGE"
done
echo ""

# Check for PD012524 error code in binaries
echo "3️⃣ Verifying PR #872 code is in running pods..."
CHECK_COUNT=0
for pod in $(kubectl get pods -n paladin -l app=paladin -o jsonpath='{.items[*].metadata.name}'); do
    # Check if the error message exists in the pod
    FOUND=$(kubectl exec -n paladin $pod -c paladin -- sh -c 'strings /app/paladin 2>/dev/null | grep -c "PD012524" || echo 0' 2>/dev/null)
    if [ "$FOUND" -gt 0 ]; then
        echo -e "  ${GREEN}✅ $pod: PR #872 code detected (PD012524 found)${NC}"
        CHECK_COUNT=$((CHECK_COUNT + 1))
    else
        echo -e "  ${RED}❌ $pod: PR #872 code NOT found${NC}"
    fi
done
echo ""

if [ "$CHECK_COUNT" -eq 3 ]; then
    echo -e "${GREEN}✅ All 3 nodes have PR #872 code${NC}"
else
    echo -e "${RED}❌ Only $CHECK_COUNT/3 nodes have PR #872 code${NC}"
    echo -e "${YELLOW}⚠️  You may need to rebuild the Docker image and reload it into KIND${NC}"
fi
echo ""

# Check recent pod restarts
echo "4️⃣ Checking pod restart times..."
for pod in $(kubectl get pods -n paladin -l app=paladin -o jsonpath='{.items[*].metadata.name}'); do
    AGE=$(kubectl get pod $pod -n paladin -o jsonpath='{.status.startTime}')
    echo "  $pod started at: $AGE"
done
echo ""

# Provide next steps
echo "📋 Next Steps:"
echo "=============="
echo ""
if [ "$CHECK_COUNT" -eq 3 ]; then
    echo -e "${GREEN}✅ Your Paladin nodes are ready with PR #872!${NC}"
    echo ""
    echo "Run your test:"
    echo "  cd /Users/parth/Projects/Paladin/paladin-new/paladin/examples/production-lending-platform"
    echo "  node real-paladin-ui-backend.js"
    echo ""
    echo "Expected behavior:"
    echo "  - EOA1, EOA3 on GROUP1: SUCCESS (members)"
    echo "  - EOA2, EOA4 on GROUP1: BLOCKED with PD012524 (non-members)"
    echo "  - EOA1, EOA4 on GROUP2: SUCCESS (members)"
    echo "  - EOA2, EOA3 on GROUP2: BLOCKED with PD012524 (non-members)"
else
    echo -e "${YELLOW}⚠️  Your nodes don't have PR #872 yet${NC}"
    echo ""
    echo "Complete these steps:"
    echo "  1. Wait for Docker build to finish:"
    echo "     docker images | grep paladin"
    echo ""
    echo "  2. Load image into KIND:"
    echo "     kind load docker-image paladin:latest --name paladin"
    echo ""
    echo "  3. Restart Paladin pods:"
    echo "     kubectl rollout restart statefulset/paladin-node1 -n paladin"
    echo "     kubectl rollout restart statefulset/paladin-node2 -n paladin"
    echo "     kubectl rollout restart statefulset/paladin-node3 -n paladin"
    echo ""
    echo "  4. Run this script again to verify"
fi
echo ""
