global:
  scrape_interval: 15s
  evaluation_interval: 15s

scrape_configs:
  - job_name: 'node'
    static_configs:
      - targets:
%{ for ip in private_ips ~}
        - '${ip}:9100'
%{ endfor ~}
