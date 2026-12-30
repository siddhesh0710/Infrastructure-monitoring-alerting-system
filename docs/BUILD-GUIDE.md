# Build guide: from an empty monitoring host to a working stack

This guide follows the intended build order. Commands for the central monitoring host are Linux shell commands unless marked PowerShell. The Windows Exporter installer runs on each Windows target.

## Phase 0 — Plan the lab network

Choose a central monitoring host and a private management network. Example addresses below are documentation-only:

| Machine | Example address | Exporter port |
|---|---|---:|
| Monitoring host | 192.168.1.100 | 9090, 3000, 9093, 9115 (UI ports can remain loopback-only) |
| Linux server 1 | 192.168.1.10 | 9100 |
| Linux server 2 | 192.168.1.11 | 9100 |
| Windows server 1 | 192.168.1.20 | 9182 |
| Windows server 2 | 192.168.1.21 | 9182 |

The monitoring host must route to exporter IPs. Exporters must not be reachable from untrusted networks. The Blackbox container needs outbound DNS and HTTPS access to the websites it checks.

## Phase 1 — Prepare the central monitoring host

Install Docker Engine and the Docker Compose v2 plugin using the official Docker instructions for your Linux distribution. Verify:

```bash
docker --version
docker compose version
git --version
curl --version
```

Clone the project:

```bash
git clone https://github.com/siddhesh0710/infrastructure-monitoring-alerting-system.git
cd infrastructure-monitoring-alerting-system
```

If you are creating the repository locally before publishing it, use `cd` to enter the extracted project directory instead.

## Phase 2 — Create private local configuration

Run:

```bash
./scripts/init.sh
```

This creates two files that must remain local:

- `.env`: Grafana administrator and monitoring bind settings.
- `alertmanager/alertmanager.yml`: SMTP configuration and email recipient.

Edit `.env`:

```dotenv
MONITORING_BIND_ADDRESS=127.0.0.1
GRAFANA_ADMIN_USER=admin
GRAFANA_ADMIN_PASSWORD=replace-with-a-long-random-password
```

Loopback-only binding is the safe default. If remote LAN access is needed, set `MONITORING_BIND_ADDRESS` to the monitoring server's private IP, not a public IP, and restrict the host firewall to a trusted administrator subnet. Keep the stack behind a VPN or authenticated TLS reverse proxy for production use.

Edit `alertmanager/alertmanager.yml`:

```yaml
global:
  smtp_smarthost: "smtp.gmail.com:587"
  smtp_from: "your-monitoring-address@example.com"
  smtp_auth_username: "your-monitoring-address@example.com"
  smtp_auth_password: "YOUR_PROVIDER_APP_PASSWORD"
  smtp_require_tls: true

route:
  receiver: email-notifications
  group_by: [alertname, instance]
  group_wait: 30s
  group_interval: 5m
  repeat_interval: 4h

receivers:
  - name: email-notifications
    email_configs:
      - to: "your-alert-recipient@example.com"
        send_resolved: true
```

Use a provider app password where required, or use an organizational SMTP relay. Do not use an everyday mailbox password. Do not commit the real file.

## Phase 3 — Install Node Exporter on each Linux target

Copy the project directory or the installer to each Linux server. From the directory containing the script, run:

```bash
sudo bash exporters/linux/install-node-exporter.sh
```

The script:

1. Detects amd64 or arm64.
2. Downloads the pinned Node Exporter release archive.
3. Creates a non-login `node_exporter` user if required.
4. Installs the binary at `/usr/local/bin/node_exporter`.
5. Creates a systemd unit.
6. Enables and starts the service.

Check the service and endpoint:

```bash
systemctl status node_exporter
ss -lntp | grep 9100
curl -fsS http://127.0.0.1:9100/metrics | head
```

Configure the target host firewall to allow TCP 9100 only from the monitoring host. Example with UFW (replace the example monitoring IP):

```bash
sudo ufw allow from 192.168.1.100 to any port 9100 proto tcp
```

From the monitoring host, confirm network reachability:

```bash
curl -fsS http://192.168.1.10:9100/metrics | head
```

Repeat on each Linux server and use its real IP in Prometheus configuration.

## Phase 4 — Install Windows Exporter on each Windows target

Copy `exporters/windows/install-windows-exporter.ps1` to the Windows Server. Open an elevated PowerShell window and run:

```powershell
Set-ExecutionPolicy -Scope Process Bypass
.\install-windows-exporter.ps1 -MonitoringServerIP "192.168.1.100"
```

The script downloads the pinned Windows Exporter MSI, installs it quietly, creates a firewall rule limited to the monitoring host's IP and starts the `windows_exporter` Windows service.

Verify:

```powershell
Get-Service windows_exporter
Get-NetTCPConnection -LocalPort 9182 -State Listen
Invoke-WebRequest http://localhost:9182/metrics
```

Check that the endpoint includes the metrics needed by the Prometheus rules, especially:

- `windows_cpu_time_seconds_total`
- `windows_memory_available_bytes`
- `windows_memory_physical_total_bytes`
- `windows_logical_disk_free_bytes`
- `windows_logical_disk_size_bytes`
- `windows_service_state`

If a metric is missing, review the installed exporter version and its enabled collectors. Windows Exporter's default collectors include the key CPU, memory, logical disk and service collectors in the pinned version, but always confirm from the endpoint. The service rule uses Windows service names, not friendly display names.

From the monitoring host:

```bash
curl -fsS http://192.168.1.20:9182/metrics | head
```

## Phase 5 — Configure Prometheus targets and website checks

On the monitoring host, edit `prometheus/prometheus.yml`.

Replace the sample Linux targets:

```yaml
  - job_name: linux-servers
    static_configs:
      - targets:
          - 192.168.1.10:9100
          - 192.168.1.11:9100
```

Replace the sample Windows targets:

```yaml
  - job_name: windows-servers
    static_configs:
      - targets:
          - 192.168.1.20:9182
          - 192.168.1.21:9182
```

Replace the example website URLs in the `website-probes` target list. Use HTTPS endpoints that you own or are authorized to monitor. The included Blackbox `http_2xx` module requires HTTPS so certificate expiry can be measured.

The website job uses relabeling:

1. Original target URL becomes the `__param_target` parameter.
2. The URL is copied to the `instance` label so dashboards identify the website.
3. The actual scrape destination is rewritten to `blackbox-exporter:9115`.

Prometheus therefore scrapes Blackbox Exporter, and Blackbox Exporter probes the website.

## Phase 6 — Validate before starting containers

From the repository root:

```bash
./scripts/validate.sh
```

This performs:

- `docker compose config --quiet` to validate the Compose model.
- `promtool check config` to validate Prometheus configuration and referenced rule files.
- `amtool check-config` against the tracked Alertmanager example.

If you change a configuration file, re-run validation before restarting services.

## Phase 7 — Start the monitoring platform

```bash
docker compose pull
docker compose up -d
docker compose ps
```

Why these commands?

- `pull` downloads the pinned container image versions.
- `up -d` creates/recreates services and leaves them running in the background.
- `ps` shows container state and published ports.

Inspect startup logs:

```bash
docker compose logs --tail=100 prometheus
docker compose logs --tail=100 blackbox-exporter
docker compose logs --tail=100 alertmanager
docker compose logs --tail=100 grafana
```

## Phase 8 — Confirm Prometheus can scrape the targets

Open `http://127.0.0.1:9090/targets` on the monitoring host (or use the configured private bind IP). Linux, Windows and Blackbox targets should become `UP` after the next scrape.

Run basic PromQL queries:

```promql
up
```

```promql
node_cpu_seconds_total
```

```promql
windows_service_state
```

```promql
probe_success
```

If a target is `DOWN`, test the exporter endpoint from the monitoring host first. A running exporter service does not prove that a firewall permits the monitoring host to reach it.

## Phase 9 — Configure and test email alerts

The example Alertmanager file contains placeholder SMTP values. Edit the local file with a valid sender, SMTP relay, username, provider app password and recipient.

Validate the local configuration:

```bash
docker run --rm \
  -v "$PWD/alertmanager/alertmanager.yml:/etc/alertmanager/alertmanager.yml:ro" \
  --entrypoint /bin/amtool \
  prom/alertmanager:v0.35.1 \
  check-config /etc/alertmanager/alertmanager.yml
```

Restart Alertmanager after edits:

```bash
docker compose restart alertmanager
```

For a controlled test, create a temporary alert rule with `expr: vector(1)` and `for: 0s`, reload Prometheus, and verify the email. Remove the temporary rule immediately after testing. Never leave an always-firing test rule in the active configuration.

## Phase 10 — Open Grafana dashboards

Open `http://127.0.0.1:3000` and sign in with the values in `.env`.

The data source is provisioned at startup with URL `http://prometheus:9090`. This is a Docker service DNS name, so it works between containers on the Compose network. It is not the address a browser on another machine should use.

Open the **Infrastructure Monitoring** folder. The dashboards are:

- Infrastructure Overview.
- Website and SSL Monitoring.

The dashboards are provisioned from JSON files. Change the JSON in Git if you want the dashboard definition to be repeatable across installations.

## Phase 11 — Test service health and retention

Run:

```bash
./scripts/test-stack.sh
docker compose ps
docker volume ls
df -h
```

Prometheus is configured for 30-day retention with an 8 GB maximum TSDB size. If the size limit is reached before 30 days, the size limit can remove older data first. The monitoring host must have sufficient free disk for Prometheus, Grafana, Docker images and operating-system logs.

## Routine administration

```bash
# Follow a component's logs
docker compose logs -f prometheus

# Restart a component
docker compose restart grafana

# Reload Prometheus config and rules (the lifecycle endpoint is enabled)
curl -X POST http://127.0.0.1:9090/-/reload

# Stop containers and keep the volumes
docker compose down

# Start again
docker compose up -d
```

Do not use `docker compose down -v` unless you intentionally want to remove persistent data.

## Rollback / restore considerations

This starter project does not include an automated backup system. For a real environment, schedule backups of Docker named volumes or use a tested Prometheus snapshot/backup procedure. Back up Grafana data and Alertmanager state as well. Test restore procedures before depending on them.
