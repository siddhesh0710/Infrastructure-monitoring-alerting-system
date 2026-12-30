# Infrastructure Monitoring and Alerting System

A medium-level on-premises monitoring project for Linux and Windows servers, built with Docker Compose, Prometheus, Grafana, Alertmanager and Blackbox Exporter.

## Features

- Monitor Linux servers with Node Exporter and Windows servers with Windows Exporter.
- Collect CPU, memory, disk, network and selected Windows service metrics.
- Use PromQL rules to detect high resource usage and unavailable targets.
- Monitor website availability, response time and TLS certificate expiry.
- View infrastructure and website health in Grafana dashboards.
- Send alert and recovery notifications through Alertmanager email integration.
- Retain Prometheus metrics for up to 30 days using persistent Docker volumes.

## Architecture

```mermaid
flowchart TB
    L[Linux Servers] --> NE[Node Exporter :9100]
    W[Windows Servers] --> WE[Windows Exporter :9182]
    NE --> P[Prometheus :9090]
    WE --> P
    P --> B[Blackbox Exporter :9115]
    B --> S[Websites / HTTPS endpoints]
    P --> G[Grafana :3000]
    P --> A[Alertmanager :9093]
    A --> E[Email]
```

Prometheus scrapes the exporters and Blackbox Exporter, stores the metrics and evaluates alert rules. Grafana queries Prometheus for dashboards. Firing alerts are sent to Alertmanager, which routes email notifications.

## Components

| Component | Purpose | Port |
|---|---|---:|
| Prometheus | Metrics collection, storage and alert evaluation | 9090 |
| Grafana | Monitoring dashboards | 3000 |
| Alertmanager | Alert routing and email notifications | 9093 |
| Blackbox Exporter | Website and TLS checks | 9115 |
| Node Exporter | Linux host metrics | 9100 |
| Windows Exporter | Windows host and service metrics | 9182 |

## Repository structure

```text
.
├── .github/workflows/       # Configuration validation workflow
├── alertmanager/            # Alertmanager email configuration example
├── blackbox/                # Website probe configuration
├── docs/                    # Build, architecture, alerting and troubleshooting guides
├── exporters/               # Linux and Windows exporter installers
├── grafana/                 # Provisioning and dashboard JSON files
├── prometheus/              # Scrape configuration and alert rules
├── scripts/                 # Setup, validation and test scripts
├── docker-compose.yml
├── .env.example
└── README.md
```

## Requirements

- A Linux monitoring host (Ubuntu Server recommended) or Windows 11 with Docker Desktop and WSL 2.
- Docker Engine and Docker Compose v2.
- Linux and Windows target servers reachable over a private network.
- TCP access from the monitoring host to Linux exporters on `9100` and Windows exporters on `9182`.
- Outbound HTTPS access for website probes and SMTP access for email alerts.

## Quick start

1. Clone the repository:

   ```bash
   git clone https://github.com/siddhesh0710/infrastructure-monitoring-alerting-system.git
   cd infrastructure-monitoring-alerting-system
   ```

2. Create local configuration files:

   ```bash
   ./scripts/init.sh
   ```

3. Edit `.env` and set a strong Grafana password. Configure SMTP details in `alertmanager/alertmanager.yml`.

4. Update the Linux and Windows target IP addresses and website URLs in `prometheus/prometheus.yml`.

5. Install Node Exporter on Linux targets and Windows Exporter on Windows targets. See the commands and firewall requirements in [docs/BUILD-GUIDE.md](docs/BUILD-GUIDE.md).

6. Validate and start the stack:

   ```bash
   ./scripts/validate.sh
   docker compose up -d
   docker compose ps
   ```

7. Check the targets and open the dashboards:

   - Prometheus: `http://localhost:9090/targets`
   - Grafana: `http://localhost:3000`
   - Alertmanager: `http://localhost:9093`

The Grafana Prometheus data source and dashboards are provisioned automatically.

## Included alerts

- Linux and Windows target unavailable.
- High CPU, memory and disk utilization.
- Selected important Windows services stopped.
- Website probe failure or slow response.
- TLS certificate expiring within 30 days.

Thresholds are starter values for a lab and should be adjusted for the monitored environment.

## Documentation

- [Architecture and communication flow](docs/ARCHITECTURE.md)
- [Step-by-step build guide](docs/BUILD-GUIDE.md)
- [PromQL and alert rules](docs/ALERTING.md)
- [Troubleshooting guide](docs/TROUBLESHOOTING.md)

## Security notes

- Do not commit `.env` or `alertmanager/alertmanager.yml`; they contain local configuration and credentials.
- Restrict exporter ports `9100` and `9182` to the monitoring host.
- Keep Prometheus, Grafana, Alertmanager and Blackbox Exporter interfaces on a trusted management network.
- Do not expose monitoring endpoints directly to the public internet.

## Scope

This is a portfolio/lab implementation with one Prometheus server and static target lists. It is designed to demonstrate the monitoring flow clearly; it does not provide high availability or automatic service discovery.
