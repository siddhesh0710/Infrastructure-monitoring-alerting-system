# Architecture and end-to-end data flow

## Goal

Provide one monitoring view for a small on-premises estate containing Linux servers, Windows servers and HTTPS websites. Keep the design easy to install and explain: a single Compose stack, exporters installed on the target hosts, static Prometheus targets, basic PromQL alerts and email routing.

## Logical architecture

```mermaid
flowchart LR
    subgraph HOSTS[Target hosts]
        L[Linux OS] --> N[Node Exporter :9100]
        W[Windows OS] --> X[Windows Exporter :9182]
    end
    subgraph CENTRAL[Monitoring host]
        P[Prometheus :9090]
        B[Blackbox Exporter :9115]
        A[Alertmanager :9093]
        G[Grafana :3000]
        PD[(Prometheus TSDB volume)]
        GD[(Grafana data volume)]
        AD[(Alertmanager data volume)]
        P --> PD
        G --> GD
        A --> AD
    end
    N -->|GET /metrics| P
    X -->|GET /metrics| P
    P -->|GET /probe?target=...| B
    B -->|HTTPS GET and TLS inspection| S[Websites]
    P -->|PromQL| G
    P -->|Alerts API| A
    A -->|SMTP| M[Email]
```

## Component responsibilities

### Exporters

Exporters run on or near the systems being monitored. They translate operating-system information into Prometheus metrics. They do not need to know where Grafana or Alertmanager is running. They expose HTTP endpoints, and Prometheus scrapes those endpoints.

- Node Exporter: Linux CPU time, memory, filesystem, network and system metrics.
- Windows Exporter: Windows CPU, memory, logical disk and service metrics.

### Prometheus

Prometheus is the collector and time-series database. Its configuration defines:

- `global.scrape_interval`: how often to scrape (15 seconds here).
- `rule_files`: alert rule files to load.
- `alerting.alertmanagers`: where to send firing alerts.
- `scrape_configs`: the Prometheus self-target, Linux/Windows exporter targets, Blackbox Exporter and website probes.

Prometheus stores series in its TSDB volume. It evaluates alert rules every 15 seconds.

### Blackbox Exporter

Blackbox uses the multi-target exporter pattern. Prometheus scrapes the Blackbox `/probe` endpoint and passes a URL as the `target` query parameter. Blackbox initiates the network request to that website and returns probe metrics. `probe_success` indicates success/failure, `probe_duration_seconds` records probe time, and `probe_ssl_earliest_cert_expiry` exposes the earliest TLS certificate expiry timestamp for an HTTPS probe.

### Grafana

Grafana does not scrape hosts in this design. It queries Prometheus over the Docker network at `http://prometheus:9090`. The Prometheus data source and dashboards are provisioned from files so a fresh Grafana container can load them consistently.

### Alertmanager

Prometheus evaluates alert expressions. When an alert is firing, Prometheus sends the alert to Alertmanager. Alertmanager groups alerts by `alertname` and `instance`, routes them to the email receiver, and handles repeat/resolved notification behavior.

## Network and trust boundaries

| Source | Destination | Port | Why |
|---|---|---:|---|
| Monitoring host | Linux target | TCP 9100 | Scrape Node Exporter |
| Monitoring host | Windows target | TCP 9182 | Scrape Windows Exporter |
| Blackbox container | Website | TCP 443 | HTTPS probe and certificate check |
| Monitoring host | SMTP relay | Provider port, commonly 587 | Send email |
| Administrator workstation | Monitoring host | 3000/9090/9093 | UI access, only on a trusted path |

The host firewall should permit 9100 and 9182 only from the monitoring host. The monitoring UIs bind to loopback by default; use a private management network, VPN or secured reverse proxy for remote access. Do not publish exporter or monitoring endpoints directly to the public internet.

## Example scrape cycle

1. At each 15-second scrape interval Prometheus requests `http://linux-server:9100/metrics`.
2. Node Exporter reads system counters/gauges and responds with Prometheus exposition text.
3. Prometheus stores samples with labels such as `job`, `instance`, `cpu`, `mode` or `mountpoint`.
4. PromQL uses `rate()` for counters and arithmetic for utilization percentages.
5. Rule evaluation checks whether a threshold has been exceeded for its `for` duration.
6. When firing, the alert is sent to Alertmanager.
7. Alertmanager sends an email; Grafana dashboards show the same underlying Prometheus metrics.

## Why pull-based monitoring?

The targets expose metrics, and the monitoring server initiates scraping. This centralizes the list of monitored targets and makes failed scrapes visible through the built-in `up` metric. It also means the monitoring host must be able to route to every exporter endpoint.

## Scope boundaries

This project does not include logs, distributed tracing, automatic service discovery, high availability, remote-write storage, a reverse proxy or multi-tenant authentication. Prometheus metrics are not a replacement for log management. These omissions are deliberate to keep the portfolio project medium-level.
