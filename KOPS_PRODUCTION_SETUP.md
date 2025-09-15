# kOps AWS Production Cluster Setup

## Prerequisites

- AWS CLI configured with appropriate permissions
- kOps binary installed
- kubectl installed
- A Route53 hosted zone for cluster DNS

## Step 1: Environment Setup

```bash
# Set environment variables
export NAME=3tier-prod.k8s.local
export KOPS_STATE_STORE=s3://your-kops-state-store
export AWS_REGION=us-west-2

# Create S3 bucket for kOps state
aws s3 mb $KOPS_STATE_STORE --region $AWS_REGION
aws s3api put-bucket-versioning --bucket your-kops-state-store --versioning-configuration Status=Enabled
```

## Step 2: Create Cluster Configuration

```bash
# Create cluster configuration
kops create cluster \
    --zones=${AWS_REGION}a,${AWS_REGION}b,${AWS_REGION}c \
    --master-zones=${AWS_REGION}a,${AWS_REGION}b,${AWS_REGION}c \
    --master-size=m5.large \
    --node-size=m5.xlarge \
    --node-count=3 \
    --networking=calico \
    --topology=private \
    --bastion \
    --ssh-public-key=~/.ssh/id_rsa.pub \
    --name=$NAME \
    --state=$KOPS_STATE_STORE

# Edit cluster for production settings
kops edit cluster --name=$NAME --state=$KOPS_STATE_STORE
```

## Step 3: Production Cluster Configuration

Add these configurations to your cluster spec:

```yaml
spec:
  # Enable audit logging
  kubernetesApiAccess:
  - 0.0.0.0/0
  auditLogPolicy: |
    apiVersion: audit.k8s.io/v1
    kind: Policy
    rules:
    - level: Metadata
  
  # Network configuration
  networking:
    calico: {}
    networkCIDR: 10.0.0.0/16
    serviceClusterIPRange: 10.100.0.0/16
  
  # Add-ons
  addons:
  - manifest: cluster-autoscaler
  - manifest: aws-load-balancer-controller
  - manifest: external-dns
  
  # Security settings
  kubelet:
    authenticationTokenWebhook: true
    authorizationMode: Webhook
    readOnlyPort: 0
    
  # Cluster autoscaler
  cloudProvider: aws
  configBase: s3://your-kops-state-store/3tier-prod.k8s.local
```

## Step 4: Deploy Cluster

```bash
# Review cluster configuration
kops update cluster --name=$NAME --state=$KOPS_STATE_STORE

# Deploy the cluster
kops update cluster --name=$NAME --state=$KOPS_STATE_STORE --yes

# Wait for cluster to be ready
kops validate cluster --name=$NAME --state=$KOPS_STATE_STORE --wait 10m
```

## Step 5: Install Essential Add-ons

### AWS Load Balancer Controller
```bash
# Install AWS Load Balancer Controller
kubectl apply -k "github.com/aws/eks-charts/stable/aws-load-balancer-controller//crds?ref=master"

helm repo add eks https://aws.github.io/eks-charts
helm install aws-load-balancer-controller eks/aws-load-balancer-controller \
  -n kube-system \
  --set clusterName=$NAME \
  --set serviceAccount.create=false \
  --set serviceAccount.name=aws-load-balancer-controller
```

### External DNS
```bash
# Install External DNS
kubectl apply -f - <<EOF
apiVersion: apps/v1
kind: Deployment
metadata:
  name: external-dns
  namespace: kube-system
spec:
  selector:
    matchLabels:
      app: external-dns
  template:
    metadata:
      labels:
        app: external-dns
    spec:
      serviceAccountName: external-dns
      containers:
      - name: external-dns
        image: k8s.gcr.io/external-dns/external-dns:v0.13.1
        args:
        - --source=service
        - --source=ingress
        - --domain-filter=k8s.local
        - --provider=aws
        - --aws-zone-type=public
        - --registry=txt
        - --txt-owner-id=$NAME
EOF
```

### Cluster Autoscaler
```bash
# Install Cluster Autoscaler
kubectl apply -f - <<EOF
apiVersion: apps/v1
kind: Deployment
metadata:
  name: cluster-autoscaler
  namespace: kube-system
spec:
  selector:
    matchLabels:
      app: cluster-autoscaler
  template:
    metadata:
      labels:
        app: cluster-autoscaler
    spec:
      serviceAccountName: cluster-autoscaler
      containers:
      - image: k8s.gcr.io/autoscaling/cluster-autoscaler:v1.25.0
        name: cluster-autoscaler
        command:
        - ./cluster-autoscaler
        - --v=4
        - --stderrthreshold=info
        - --cloud-provider=aws
        - --skip-nodes-with-local-storage=false
        - --expander=least-waste
        - --node-group-auto-discovery=asg:tag=k8s.io/cluster-autoscaler/enabled,k8s.io/cluster-autoscaler/$NAME
        env:
        - name: AWS_REGION
          value: $AWS_REGION
EOF
```

## Step 6: Security Hardening

### Network Policies
```yaml
apiVersion: networking.k8s.io/v1
kind: NetworkPolicy
metadata:
  name: deny-all-ingress
  namespace: 3tier-app
spec:
  podSelector: {}
  policyTypes:
  - Ingress

---
apiVersion: networking.k8s.io/v1
kind: NetworkPolicy
metadata:
  name: allow-frontend-to-backend
  namespace: 3tier-app
spec:
  podSelector:
    matchLabels:
      app: backend
  policyTypes:
  - Ingress
  ingress:
  - from:
    - podSelector:
        matchLabels:
          app: frontend
    ports:
    - protocol: TCP
      port: 5000
```

### Pod Security Standards
```yaml
apiVersion: v1
kind: Namespace
metadata:
  name: 3tier-app
  labels:
    pod-security.kubernetes.io/enforce: restricted
    pod-security.kubernetes.io/audit: restricted
    pod-security.kubernetes.io/warn: restricted
```

## Step 7: Monitoring Setup

### Prometheus Operator
```bash
# Install Prometheus Operator
helm repo add prometheus-community https://prometheus-community.github.io/helm-charts
helm install kube-prometheus-stack prometheus-community/kube-prometheus-stack \
  --namespace monitoring \
  --create-namespace \
  --values monitoring/prometheus-values.yaml
```

### Grafana Dashboard
```bash
# Port forward to access Grafana
kubectl port-forward svc/kube-prometheus-stack-grafana 3000:80 -n monitoring

# Default credentials: admin / prom-operator
```

## Step 8: Backup Strategy

### Velero Installation
```bash
# Install Velero for backup
velero install \
    --provider aws \
    --plugins velero/velero-plugin-for-aws:v1.6.0 \
    --bucket your-backup-bucket \
    --backup-location-config region=$AWS_REGION \
    --snapshot-location-config region=$AWS_REGION

# Create backup schedule
velero schedule create daily-backup --schedule="0 2 * * *"
```

## Step 9: Cost Optimization

### Resource Quotas
```yaml
apiVersion: v1
kind: ResourceQuota
metadata:
  name: compute-quota
  namespace: 3tier-app
spec:
  hard:
    requests.cpu: "2"
    requests.memory: 4Gi
    limits.cpu: "4"
    limits.memory: 8Gi
    persistentvolumeclaims: "3"
```

### Spot Instances Configuration
```bash
# Edit instance groups to use spot instances
kops edit instancegroup nodes --name=$NAME --state=$KOPS_STATE_STORE

# Add spot configuration:
spec:
  machineType: m5.large
  maxPrice: "0.05"
  mixedInstancesPolicy:
    instances:
    - m5.large
    - m5a.large
    - m4.large
    onDemandBase: 0
    onDemandPercentageAboveBase: 10
    spotAllocationStrategy: diversified
```

## Step 10: Production Checklist

- [ ] Cluster autoscaling configured
- [ ] Resource quotas set
- [ ] Network policies implemented
- [ ] RBAC configured
- [ ] Monitoring and alerting setup
- [ ] Backup strategy implemented
- [ ] Cost optimization measures
- [ ] Security scanning enabled
- [ ] Disaster recovery plan
- [ ] Documentation updated

## Cleanup

```bash
# Delete cluster
kops delete cluster --name=$NAME --state=$KOPS_STATE_STORE --yes

# Remove S3 bucket
aws s3 rb $KOPS_STATE_STORE --force
```

## Cost Considerations

- **Master nodes**: 3 x m5.large (~$210/month)
- **Worker nodes**: 3 x m5.xlarge (~$420/month) 
- **Storage**: EBS volumes (~$50/month)
- **Load Balancers**: ALB (~$20/month)
- **Data transfer**: Variable based on usage

**Total estimated cost**: ~$700/month for production cluster

## Production Best Practices

1. **Multi-AZ deployment** for high availability
2. **Spot instances** for cost optimization
3. **Resource quotas** to prevent resource exhaustion
4. **Network policies** for micro-segmentation
5. **Regular backups** with Velero
6. **Monitoring** with Prometheus/Grafana
7. **Log aggregation** with ELK stack
8. **Security scanning** with Falco/Trivy