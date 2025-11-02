# PR #872 Deployment Guide

## Problem Summary

Your `real-paladin-ui-backend.js` file is **already compatible** with PR #872, but your running Paladin nodes in Kubernetes were built before the PR was merged. The nodes don't have the member validation code yet.

## Evidence

### ✅ Code is in your repository:

- `/core/go/internal/groupmgr/manager.go` lines 517-536 - member validation logic
- `/core/go/internal/msgs/en_errors.go` line 504 - error code PD012524

### ❌ But not in running nodes:

- EOA2, EOA4 on GROUP1 are **succeeding** (should be blocked)
- EOA2, EOA3 on GROUP2 are **succeeding** (should be blocked)
- **No PD012524 errors** being returned (only PD012502 for missing privacy groups)

## Solution Steps

### 1. Rebuild Paladin Docker Image (IN PROGRESS)

```bash
cd /Users/parth/Projects/Paladin/paladin-new/paladin
docker build -t paladin:latest -f Dockerfile .
```

**Status**: Currently running in background (takes ~5-10 minutes)

### 2. Load Image into KIND Cluster

```bash
kind load docker-image paladin:latest --name paladin
```

### 3. Restart Paladin Pods

```bash
kubectl rollout restart statefulset/paladin-node1 -n paladin
kubectl rollout restart statefulset/paladin-node2 -n paladin
kubectl rollout restart statefulset/paladin-node3 -n paladin
```

### 4. Wait for Pods to be Ready

```bash
kubectl wait --for=condition=ready pod -l app=paladin -n paladin --timeout=300s
```

### 5. Verify Deployment

```bash
# Check pod status
kubectl get pods -n paladin

# Check pod logs for PD012524 messages
kubectl logs -n paladin paladin-node1-0 -c paladin | grep PD012524
```

### 6. Run Your Test

```bash
node /Users/parth/Projects/Paladin/paladin-new/paladin/examples/production-lending-platform/real-paladin-ui-backend.js
```

## Expected Results After Fix

### GROUP1 (Members: EOA1, EOA3)

- ✅ EOA1 → **SUCCESS** (member on node1)
- ✅ EOA2 → **BLOCKED with PD012524** (non-member on node1)
- ✅ EOA3 → **SUCCESS** (member on node2)
- ✅ EOA4 → **BLOCKED with PD012524** (non-member on node2)
- ✅ EOA5 → **BLOCKED with PD012502** (privacy group not found on node3)
- ✅ EOA6 → **BLOCKED with PD012502** (privacy group not found on node3)

### GROUP2 (Members: EOA1, EOA4)

- ✅ EOA1 → **SUCCESS** (member on node1)
- ✅ EOA2 → **BLOCKED with PD012524** (non-member on node1)
- ✅ EOA3 → **BLOCKED with PD012524** (non-member on node2)
- ✅ EOA4 → **SUCCESS** (member on node2)
- ✅ EOA5 → **BLOCKED with PD012502** (privacy group not found on node3)
- ✅ EOA6 → **BLOCKED with PD012502** (privacy group not found on node3)

## Why This Fixes It

### Before PR #872:

1. Privacy group created with members: `[EOA1, EOA3]`
2. Privacy group deployed to `node1` and `node2`
3. **EOA2 on node1** could access because:
   - Node1 has the privacy group ✅
   - No member validation ❌

### After PR #872:

1. Privacy group created with members: `[EOA1, EOA3]`
2. Privacy group deployed to `node1` and `node2`
3. **EOA2 on node1** is blocked because:
   - Node1 has the privacy group ✅
   - **Member validation checks if `individual_eoa2_unique@node1` is in `pg.Members`** ✅
   - `pg.Members = ["individual_eoa1_unique@node1", "individual_eoa3_unique@node2"]`
   - EOA2 not in list → **PD012524 error returned** ✅

## Error Codes Reference

| Code         | Message                                                    | Meaning                                    |
| ------------ | ---------------------------------------------------------- | ------------------------------------------ |
| PD012502     | Privacy group not found                                    | Privacy group doesn't exist on this node   |
| **PD012524** | **From identity 'X' is not a member of privacy group 'Y'** | **PR #872: Identity is not in pg.Members** |

## Troubleshooting

### If EOA2, EOA4 still succeed after deployment:

1. **Verify pods are using new image:**

   ```bash
   kubectl describe pod paladin-node1-0 -n paladin | grep Image:
   ```

   Should show: `paladin:latest`

2. **Check pod restart time:**

   ```bash
   kubectl get pods -n paladin -o wide
   ```

   Should show recent start time (< 5 minutes ago)

3. **Verify code is in running pods:**

   ```bash
   kubectl exec -n paladin paladin-node1-0 -c paladin -- grep -r "PD012524" /app/
   ```

4. **Check logs for member validation:**
   ```bash
   kubectl logs -n paladin paladin-node1-0 -c paladin --tail=100
   ```

### If build fails with "Unsupported class file major version 66":

This means Gradle requires Java 17 or 21, but the Docker build uses the correct base image, so this shouldn't happen. If it does:

```bash
# Check Docker buildkit version
docker buildx version

# Try with legacy builder
DOCKER_BUILDKIT=0 docker build -t paladin:latest -f Dockerfile .
```

## Quick Reference Commands

```bash
# Check build status
docker images | grep paladin

# Load image into KIND
kind load docker-image paladin:latest --name paladin

# Restart all Paladin nodes
kubectl rollout restart statefulset -l app=paladin -n paladin

# Watch pod restart status
kubectl get pods -n paladin -w

# Test the fix
node real-paladin-ui-backend.js
```

## Notes

- **No changes needed to `real-paladin-ui-backend.js`** - it's already compatible!
- The file uses verifier objects correctly: `members: group1Verifiers`
- The SDK internally extracts identity strings and stores them in `pg.Members`
- The PR validates `from` identity against this `pg.Members` array
- This is a **deployment issue**, not a code issue
