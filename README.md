# Infrastructure Monitoring and Alerting System (On-Premises)

A medium-complexity, centralized monitoring platform for on-premises Linux and Windows servers. It uses Docker Compose to run Prometheus, Grafana, Alertmanager and Blackbox Exporter. Node Exporter and Windows Exporter run directly on the machines being monitored.

The project demonstrates infrastructure metrics collection, PromQL alert rules, email notifications, dashboards, website availability checks and TLS certificate-expiry monitoring.

> **Scope:** This is a practical portfolio/lab implementation, not a highly available enterprise monitoring service. It uses one Prometheus server and static target lists so the complete data flow is straightforward to understand and explain in an interview.

## Project outcomes

- Centralize Linux and Windows CPU, memory, disk, network and service metrics.
- Detect exporter/host scrape failures and sustained resource pressure.
- Check HTTPS website availability and response time with Blackbox Exporter.
- Track the earliest TLS certificate expiry reported for each HTTPS probe.
- Visualize infrastructure and website health in Grafana dashboards.
- Route Prometheus alerts through Alertmanager to an email inbox.
- Retain Prometheus metrics for up to 30 days, with an additional 8 GB TSDB size limit.
- Persist Prometheus, Grafana and Alertmanager data using Docker named volumes.

## Architecture

```mermaid
flowchart TB
    subgraph TARGETS[On-premises monitored systems]
        L1[Linux Server 1]
        L2[Linux Server 2]
        W1[Windows Server 1]
        W2[Windows Server 2]
        NE[Node Exporter :9100]
        WE[Windows Exporter :9182]
        L1 --> NE
        L2 --> NE
        W1 --> WE
        W2 --> WE
    end

    subgraph MON[Central monitoring host - Docker Compose]
        P[Prometheus :9090]
        B[Blackbox Exporter :9115]
        A[Alertmanager :9093]
        G[Grafana :3000]
        PV[(Prometheus volume)]
        GV[(Grafana volume)]
        AV[(Alertmanager volume)]
        P --> PV
        G --> GV
        A --> AV
    end

    NE -->|HTTP scrape /metrics| P
    WE -->|HTTP scrape /metrics| P
    P -->|/probe?target=https://...| B
    B -->|HTTPS request and TLS check| WEB[Public / reachable websites]
    P -->|PromQL queries| G
    P -->|Firing alerts| A
    A -->|SMTP email| EMAIL[Administrator inbox]
```

### Communication flow

1. **Linux metrics:** Prometheus connects to each Linux server on TCP 9100 and retrieves Node Exporter's `/metrics` endpoint.
2. **Windows metrics:** Prometheus connects to each Windows server on TCP 9182 and retrieves Windows Exporter's `/metrics` endpoint.
3. **Website checks:** Prometheus calls Blackbox Exporter's `/probe` endpoint and passes a website URL as the `target` parameter. Blackbox Exporter performs the HTTPS request and exposes probe results as metrics.
4. **Storage:** Prometheus writes time-series samples to its persistent TSDB volume. The retention flags keep data for 30 days, subject to the 8 GB size cap.
5. **Dashboards:** Grafana queries Prometheus through the Docker network using `http://prometheus:9090`. Dashboards are provisioned from JSON files in this repository.
6. **Alerts:** Prometheus evaluates PromQL rules. Firing alerts are sent to Alertmanager at `alertmanager:9093`; Alertmanager groups/routes them and sends email through the configured SMTP relay.

### Components and ports

| Component | Runs where | Port | Purpose |
|---|---|---:|---|
| Prometheus | Monitoring host, Docker | 9090 | Scraping, TSDB, PromQL and alert evaluation |
| Grafana | Monitoring host, Docker | 3000 | Dashboards |
| Alertmanager | Monitoring host, Docker | 9093 | Alert grouping/routing/email |
| Blackbox Exporter | Monitoring host, Docker | 9115 | HTTP/HTTPS probes |
| Node Exporter | Each Linux target | 9100 | Linux host metrics |
| Windows Exporter | Each Windows target | 9182 | Windows performance and service metrics |

## Repository structure

```text
infrastructure-monitoring-alerting-system/
├── .github/
│   └── workflows/
│       └── validate.yml
├── alertmanager/
│   ├── alertmanager.yml.example
│   └── README.md
├── blackbox/
│   └── blackbox.yml
├── docs/
│   ├── ARCHITECTURE.md
│   ├── BUILD-GUIDE.md
│   ├── ALERTING.md
│   └── TROUBLESHOOTING.md
├── exporters/
│   ├── linux/
│   │   └── install-node-exporter.sh
│   └── windows/
│       └── install-windows-exporter.ps1
├── grafana/
│   ├── dashboards/
│   │   ├── infrastructure-overview.json
│   │   └── website-ssl-monitoring.json
│   └── provisioning/
│       ├── datasources/
│       │   └── prometheus.yml
│       └── dashboards/
│           └── dashboards.yml
├── prometheus/
│   ├── prometheus.yml
│   └── rules/
│       ├── linux-alerts.yml
│       ├── windows-alerts.yml
│       └── website-alerts.yml
├── scripts/
│   ├── init.sh
│   ├── validate.sh
│   └── test-stack.sh
├── .editorconfig
├── .env.example
├── .gitignore
├── docker-compose.yml
└── LICENSE
```

## Technology choices

| Technology | Why it is used |
|---|---|
| Docker Compose | Starts and manages the four central monitoring services together. |
| Prometheus | Pulls exporter metrics, stores time-series data and evaluates alert rules. |
| Node Exporter | Exposes Linux CPU, memory, filesystem, network and system metrics. |
| Windows Exporter | Exposes Windows CPU, memory, logical disk and Windows service metrics. |
| Blackbox Exporter | Checks endpoints from the monitoring host's network point of view. |
| Grafana | Displays Prometheus data in dashboards. |
| Alertmanager | Groups, routes and sends firing/resolved notifications. |
| PromQL | Calculates utilization and defines alert conditions. |
| Docker named volumes | Preserve TSDB and Grafana/Alertmanager state when containers are recreated. |

### Pinned component versions

Versions are pinned in the Compose file and exporter installers so a fresh lab does not silently pull a different release. The versions below were checked against upstream release pages on December 30, 2026. Review release notes and validate upgrades before changing them.

| Component | Pinned version |
|---|---:|
| Prometheus | `v3.17.0` |
| Grafana | `13.4.1` |
| Alertmanager | `v0.35.1` |
| Blackbox Exporter | `v0.30.0` |
| Node Exporter | `1.13.1` |
| Windows Exporter | `0.32.2` |

## Prerequisites

### Central monitoring host

Recommended for a small lab: Ubuntu Server 22.04/24.04 or another supported Linux distribution with:

- Docker Engine and Docker Compose plugin (Compose v2).
- Git and curl.
- At least 2 vCPU and 4 GB RAM for a small number of targets; allocate more as target count and scrape volume grow.
- Disk space sized for 30-day metrics retention. The Compose configuration also applies an 8 GB TSDB size cap.
- Network access to the Linux targets on TCP 9100 and Windows targets on TCP 9182.
- Outbound DNS and HTTPS access to the websites being probed and outbound SMTP access to the mail relay.

For a Windows 11 learning workstation, Docker Desktop with the WSL 2 backend can run the central Compose stack. In a real on-premises environment, a dedicated Linux monitoring host is the more representative deployment.

### Monitored machines

- Linux: a systemd-based Linux distribution and a supported CPU architecture (amd64 or arm64) for the included installation script.
- Windows: Windows Server 2016 or later for the current Windows Exporter line; run the installer from an elevated PowerShell session.
- The monitoring host must be able to reach the exporters over the private network.

## Quick start

The detailed step-by-step procedure is in [`docs/BUILD-GUIDE.md`](docs/BUILD-GUIDE.md). The short sequence is:

1. Clone the repository on the monitoring host.
2. Run `./scripts/init.sh` to create private local configuration files.
3. Edit `.env` and `alertmanager/alertmanager.yml`.
4. Replace sample Linux/Windows IPs and website URLs in `prometheus/prometheus.yml`.
5. Install Node Exporter on Linux targets and Windows Exporter on Windows targets.
6. Run `./scripts/validate.sh`.
7. Run `docker compose up -d`.
8. Check `http://MONITORING_HOST:9090/targets`, then open Grafana.

### 1. Clone the repository

```bash
git clone https://github.com/siddhesh0710/infrastructure-monitoring-alerting-system.git
cd infrastructure-monitoring-alerting-system
```

If you are preparing the files locally before publishing, enter the extracted repository directory instead.

### 2. Create local configuration

```bash
./scripts/init.sh
```

This copies `.env.example` to `.env` and `alertmanager/alertmanager.yml.example` to `alertmanager/alertmanager.yml` only when the local files do not already exist.

Edit `.env` and set a strong `GRAFANA_ADMIN_PASSWORD`. By default, the web UIs are bound to `127.0.0.1` and are not exposed to the LAN. For access from another machine, set `MONITORING_BIND_ADDRESS` to the monitoring host's **private management IP**, then restrict the host firewall to trusted administrator networks. Do not use `0.0.0.0` on an untrusted network.

Edit `alertmanager/alertmanager.yml` with your SMTP relay, sender, recipient and an email-provider app password. This file is excluded from Git. Never commit SMTP passwords.

### 3. Add target machines and websites

Edit `prometheus/prometheus.yml`:

- `linux-servers`: replace `192.168.1.10:9100` and `192.168.1.11:9100` with Linux target addresses.
- `windows-servers`: replace `192.168.1.20:9182` and `192.168.1.21:9182` with Windows target addresses.
- `website-probes`: replace the example HTTPS URLs with websites you are authorized to monitor.

The sample IPs and domains are placeholders. Do not leave them unchanged in a real deployment.

### 4. Install Linux exporters

Copy the repository or just the installer to each Linux target. Run on each target:

```bash
sudo bash exporters/linux/install-node-exporter.sh
```

The script downloads the pinned Node Exporter version, creates a non-login service account, installs a systemd unit, enables the service and starts it. Restrict inbound TCP 9100 to the monitoring host's IP using the machine's firewall.

Validate locally on the Linux target:

```bash
systemctl status node_exporter
curl -fsS http://127.0.0.1:9100/metrics | head
```

Validate remotely from the monitoring host:

```bash
curl -fsS http://LINUX_SERVER_IP:9100/metrics | head
```

### 5. Install Windows exporters

Copy `exporters/windows/install-windows-exporter.ps1` to each Windows Server, open PowerShell as Administrator, and run:

```powershell
.\install-windows-exporter.ps1 -MonitoringServerIP "192.168.1.100"
```

Replace `192.168.1.100` with the monitoring host's private IP. The script downloads the pinned Windows Exporter MSI, installs it, creates an inbound firewall allow rule restricted to the monitoring host, and starts the service.

Validate locally:

```powershell
Get-Service windows_exporter
Invoke-WebRequest http://localhost:9182/metrics
```

Validate remotely from the monitoring host:

```bash
curl -fsS http://WINDOWS_SERVER_IP:9182/metrics | head
```

The project uses the default Windows Exporter collectors. Confirm that the metrics used by the rules (CPU, memory, logical disk and service) exist at the target's `/metrics` endpoint after installation.

### 6. Validate configuration

From the central monitoring host, in the repository root:

```bash
./scripts/validate.sh
```

The script checks Docker Compose syntax, Prometheus configuration/rules using `promtool`, and the Alertmanager example using `amtool`. It requires Docker and downloads the pinned validation images on first run.

### 7. Start the monitoring stack

```bash
docker compose pull
docker compose up -d
docker compose ps
```

Check logs if any service is not running:

```bash
docker compose logs --tail=100 prometheus
docker compose logs --tail=100 alertmanager
docker compose logs --tail=100 blackbox-exporter
docker compose logs --tail=100 grafana
```

### 8. Verify targets and dashboards

- Prometheus targets: `http://MONITORING_HOST:9090/targets`
- Prometheus rules: `http://MONITORING_HOST:9090/rules`
- Prometheus alerts: `http://MONITORING_HOST:9090/alerts`
- Grafana: `http://MONITORING_HOST:3000`
- Alertmanager: `http://MONITORING_HOST:9093`
- Blackbox probe endpoint (example): `http://MONITORING_HOST:9115/probe?target=https://example.com&module=http_2xx`

Log in to Grafana with the credentials from `.env`. The Prometheus data source and two dashboards are provisioned automatically:

- **Infrastructure Overview**
- **Website and SSL Monitoring**

### 9. Check the stack from the command line

```bash
./scripts/test-stack.sh
```

This checks the readiness/health endpoints of the central services. Then verify that the targets themselves are `UP` in Prometheus; a healthy Prometheus container does not guarantee that all exporters are reachable.

## PromQL examples

### Linux CPU utilization

```promql
100 * (1 - avg by (instance) (
  rate(node_cpu_seconds_total{job="linux-servers", mode="idle"}[5m])
))
```

`node_cpu_seconds_total` is a counter. `rate(...[5m])` calculates the per-second increase over five minutes. The expression averages idle CPU across cores, subtracts it from 1 and converts the result to a percentage.

### Linux memory utilization

```promql
100 * (1 - node_memory_MemAvailable_bytes{job="linux-servers"}
  / node_memory_MemTotal_bytes{job="linux-servers"})
```

### Linux filesystem utilization

```promql
100 * (1 - node_filesystem_avail_bytes{job="linux-servers", fstype!~"tmpfs|overlay|squashfs|nsfs"}
  / node_filesystem_size_bytes{job="linux-servers", fstype!~"tmpfs|overlay|squashfs|nsfs"})
```

### Windows CPU utilization

```promql
100 * (1 - avg by (instance) (
  rate(windows_cpu_time_seconds_total{job="windows-servers", mode="idle"}[5m])
))
```

### Windows memory utilization

```promql
100 * (1 - windows_memory_available_bytes{job="windows-servers"}
  / windows_memory_physical_total_bytes{job="windows-servers"})
```

### Windows disk utilization

```promql
100 * (1 - windows_logical_disk_free_bytes{job="windows-servers"}
  / windows_logical_disk_size_bytes{job="windows-servers"})
```

### Website success and SSL days remaining

```promql
probe_success{job="website-probes"}
```

```promql
(probe_ssl_earliest_cert_expiry{job="website-probes"} - time()) / 86400
```

### Windows service check

```promql
windows_service_state{job="windows-servers", service="EventLog", state="running"}
```

A value of `1` means the selected service is running; `0` means it is not in the running state. The service collector must be enabled and the service name must match the Windows service's actual name.

## Alert rules included

| Alert | Condition | `for` duration |
|---|---|---:|
| LinuxTargetDown | Linux scrape target unavailable | 2m |
| LinuxHighCPU | CPU > 85% | 10m |
| LinuxHighMemory | Memory > 90% | 10m |
| LinuxHighDiskUsage | Filesystem usage > 85% | 10m |
| WindowsTargetDown | Windows scrape target unavailable | 2m |
| WindowsHighCPU | CPU > 85% | 10m |
| WindowsHighMemory | Memory > 90% | 10m |
| WindowsHighDiskUsage | Logical volume usage > 85% | 10m |
| WindowsImportantServiceStopped | EventLog or LanmanServer not running | 3m |
| WebsiteProbeFailed | HTTPS probe unsuccessful | 2m |
| WebsiteResponseSlow | Probe duration > 3 seconds | 5m |
| SSLCertificateExpiringSoon | Earliest chain certificate expires in < 30 days | 10m |

Thresholds are starter values for a lab. Adjust them to the workload and service-level expectations. The Windows service alert is intentionally limited to `EventLog` and `LanmanServer`; change the regex in `prometheus/rules/windows-alerts.yml` to the Windows service names important to your environment.

## Persistence and retention

Docker named volumes are used for:

- `prometheus_data`: Prometheus time-series database.
- `grafana_data`: Grafana users/settings/database.
- `alertmanager_data`: Alertmanager notification state.

Prometheus uses:

- `--storage.tsdb.retention.time=30d`
- `--storage.tsdb.retention.size=8GB`

The first limit is a time limit; the second is a disk-size limit. Whichever limit is reached first can cause older blocks to be removed. Monitor the host's free disk space and tune the size cap for your number of targets and metrics.

## Common operations

```bash
# Show service state
docker compose ps

# Follow all logs
docker compose logs -f

# Restart one service
docker compose restart prometheus

# Reload Prometheus config and alert rules (lifecycle endpoint is enabled)
curl -X POST http://127.0.0.1:9090/-/reload

# Stop containers but retain named volumes
docker compose down

# Start again
docker compose up -d
```

> `docker compose down -v` deletes the named volumes. Do not use it unless you intentionally want to delete Prometheus history and Grafana/Alertmanager persistent data.

## Security notes

- Do not expose exporter ports 9100/9182 to the public internet. Allow only the monitoring host's private IP.
- Keep Prometheus, Grafana, Alertmanager and Blackbox UI/API ports private. The defaults bind to loopback. For remote administration, use a VPN/management network, SSH tunnel, or a TLS-protected reverse proxy with authentication.
- Do not commit `.env` or `alertmanager/alertmanager.yml`. Both are ignored by `.gitignore`.
- Use a provider app password or an organization's SMTP relay, not an everyday mailbox password.
- Pin container/exporter versions; update deliberately after checking release notes and validating configuration.
- Prometheus lifecycle reload is enabled for this lab. Keep port 9090 restricted because the lifecycle endpoint permits configuration reloads.
- The included SMTP sample uses Gmail as an example; adapt it to your provider. Network egress and provider security policies must permit SMTP.

## GitHub Actions

`.github/workflows/validate.yml` validates the Compose model, Prometheus configuration and rule files, and the Alertmanager example. It does not deploy the stack or connect to any on-premises hosts.

## Limitations and reasonable next improvements

This intentionally stays medium-level:

- One Prometheus and one central host: no monitoring HA.
- Static target lists: no automatic host discovery.
- Single email receiver: no complex escalation or on-call schedules.
- No log collection: Prometheus collects numeric metrics; use a log platform for log analysis.
- No authentication/TLS reverse proxy is included: keep the UIs on a trusted management network or add a secured reverse proxy before broader access.

Potential next improvements are a secure reverse proxy, Ansible for exporter rollout, service-specific alert rules, automated volume backups, and a second Prometheus/Alertmanager pair for higher availability.

## 40-second interview explanation

> I built an on-premises centralized monitoring platform using Prometheus, Grafana, Alertmanager and Docker Compose. I installed Node Exporter on Linux servers and Windows Exporter on Windows servers so Prometheus could collect CPU, memory, disk and service metrics. I integrated Blackbox Exporter to check website availability, response time and SSL certificate expiry. I then configured PromQL alert rules and Alertmanager email notifications, while Grafana dashboards provide centralized visibility into current and historical infrastructure health. Prometheus retains metrics for 30 days to support troubleshooting and capacity planning.

## Official references

- [Prometheus configuration](https://prometheus.io/docs/prometheus/latest/configuration/configuration/)
- [Node Exporter guide](https://prometheus.io/docs/guides/node-exporter/)
- [Windows Exporter](https://github.com/prometheus-community/windows_exporter)
- [Blackbox Exporter](https://github.com/prometheus/blackbox_exporter)
- [Alertmanager configuration](https://prometheus.io/docs/alerting/latest/configuration/)
- [Grafana provisioning](https://grafana.com/docs/grafana/latest/administration/provisioning/)
- [Docker Compose secrets](https://docs.docker.com/compose/how-tos/use-secrets/)
