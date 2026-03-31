#!/bin/bash
set -e

# Create config directories
mkdir -p /opt/prometheus
mkdir -p /opt/grafana/provisioning/datasources
mkdir -p /opt/grafana/provisioning/dashboards
mkdir -p /opt/grafana/dashboards

# Discover this instance's own private IP from the EC2 metadata service
MY_IP=$(curl -s http://169.254.169.254/latest/meta-data/local-ipv4)

# Write the Prometheus config (6 private instance IPs are rendered by Terraform)
cat > /opt/prometheus/prometheus.yml << 'PROMEOF'
${prometheus_config}
PROMEOF

# Append the monitoring instance's own node_exporter as a separate job
# (self-reference cannot be done at Terraform templatefile time)
cat >> /opt/prometheus/prometheus.yml << SELFEOF

  - job_name: 'monitoring-self'
    static_configs:
      - targets:
          - '$MY_IP:9100'
SELFEOF

# Grafana datasource: point to Prometheus container by Docker network name
cat > /opt/grafana/provisioning/datasources/prometheus.yaml << 'DSEOF'
apiVersion: 1
datasources:
  - name: Prometheus
    type: prometheus
    uid: prometheus-ds
    access: proxy
    url: http://prometheus:9090
    isDefault: true
    editable: false
DSEOF

# Grafana dashboard provider: load dashboards from /var/lib/grafana/dashboards
cat > /opt/grafana/provisioning/dashboards/provider.yaml << 'PROVEOF'
apiVersion: 1
providers:
  - name: default
    type: file
    disableDeletion: false
    updateIntervalSeconds: 30
    options:
      path: /var/lib/grafana/dashboards
PROVEOF

# Write the pre-built Grafana dashboard JSON (rendered by Terraform)
cat > /opt/grafana/dashboards/ec2-monitoring.json << 'DASHEOF'
${dashboard_json}
DASHEOF

# Create a Docker bridge network so Prometheus and Grafana can reach each other by container name
docker network create monitoring || true

# Start Prometheus
docker run -d \
  --name prometheus \
  --network monitoring \
  --restart always \
  -p 9090:9090 \
  -v /opt/prometheus/prometheus.yml:/etc/prometheus/prometheus.yml:ro \
  prom/prometheus:latest \
  --config.file=/etc/prometheus/prometheus.yml \
  --storage.tsdb.retention.time=7d

# Start Grafana
docker run -d \
  --name grafana \
  --network monitoring \
  --restart always \
  -p 3000:3000 \
  -e GF_SECURITY_ADMIN_PASSWORD=admin \
  -e GF_USERS_ALLOW_SIGN_UP=false \
  -v /opt/grafana/provisioning:/etc/grafana/provisioning:ro \
  -v /opt/grafana/dashboards:/var/lib/grafana/dashboards:ro \
  grafana/grafana:latest
