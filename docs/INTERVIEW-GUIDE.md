# Interview guide: Infrastructure Monitoring and Alerting System

## 40-second explanation

> I built an on-premises centralized monitoring platform using Prometheus, Grafana, Alertmanager and Docker Compose. I installed Node Exporter on Linux servers and Windows Exporter on Windows servers so Prometheus could collect CPU, memory, disk and service metrics. I integrated Blackbox Exporter to check website availability, response time and SSL certificate expiry. I configured PromQL alert rules and routed notifications through Alertmanager to email. Grafana dashboards provide centralized visibility into current and historical infrastructure health, while Prometheus retains metrics for up to 30 days.

Only claim a live deployment, number of servers monitored or measured incident improvement if you have actually tested and measured it.

## Explain the architecture in one minute

1. The central monitoring host runs Prometheus, Grafana, Alertmanager and Blackbox Exporter in Docker Compose.
2. Node Exporter runs as a systemd service on each Linux target and listens on TCP 9100.
3. Windows Exporter runs as a Windows service on each Windows target and listens on TCP 9182.
4. Prometheus scrapes `/metrics` on both exporters every 15 seconds and stores time-series samples in its persistent TSDB volume.
5. For websites, Prometheus calls Blackbox Exporter's `/probe` endpoint with the target URL. Blackbox makes the HTTPS request and returns availability, duration and certificate-expiry metrics.
6. PromQL alert rules detect sustained CPU, memory, disk, service and website issues. Prometheus sends firing alerts to Alertmanager.
7. Alertmanager groups and routes notifications to the SMTP/email receiver. Grafana queries Prometheus and displays the dashboards.

## Why each tool was selected

| Tool | Interview answer |
|---|---|
| Docker Compose | It lets me define and manage the central monitoring services together in one file. |
| Prometheus | It provides pull-based scraping, time-series storage, PromQL and alert-rule evaluation. |
| Node Exporter | It exposes Linux host metrics in Prometheus format. |
| Windows Exporter | It exposes Windows performance and service metrics in Prometheus format. |
| Blackbox Exporter | It verifies endpoint reachability from the monitoring server's point of view, rather than only checking the host OS. |
| Grafana | It converts Prometheus queries into operational dashboards. |
| Alertmanager | It handles alert grouping, routing, deduplication and notification delivery. |
| Docker volumes | They keep TSDB and application state outside the container lifecycle. |

## Frequently asked questions

### 1. Does Prometheus push or pull metrics?

Prometheus primarily pulls metrics. It periodically makes an HTTP request to each configured exporter endpoint. Exporters expose metrics; Prometheus initiates the scrape.

### 2. What is an exporter?

An exporter reads metrics from a system or service and exposes them in Prometheus exposition format over HTTP.

### 3. Why are there different exporters for Linux and Windows?

The operating systems expose metrics through different interfaces. Node Exporter is designed for Unix-like systems; Windows Exporter collects Windows performance counters and service state.

### 4. What is the difference between Prometheus and Grafana?

Prometheus scrapes and stores metrics and evaluates alert rules. Grafana queries Prometheus and visualizes the data. Grafana is not the metrics collector in this architecture.

### 5. What is PromQL?

PromQL is Prometheus Query Language. For CPU, it uses the rate of change of the cumulative CPU time counter, selects idle time, subtracts it from 1 and multiplies by 100 to calculate utilization.

### 6. Why use `rate()` for CPU?

CPU time metrics are counters that continuously increase. `rate()` calculates the average per-second increase over a range and handles counter resets, making it suitable for utilization calculations.

### 7. What is a scrape interval?

It is the frequency at which Prometheus collects metrics from a target. This project uses 15 seconds as a simple default. A shorter interval gives fresher data but increases collection and storage volume.

### 8. What does `up` mean?

`up` is an automatically generated Prometheus metric for each scrape target. It is 1 when the last scrape succeeded and 0 when it failed. It is a scrape-health signal, not proof that the complete application is healthy.

### 9. What is Blackbox Exporter?

It probes endpoints using protocols such as HTTP, HTTPS, DNS, TCP and ICMP. This project uses HTTPS probes to monitor website reachability, response duration and TLS certificate expiry.

### 10. How is SSL expiry calculated?

Blackbox Exporter exposes the certificate expiry as a Unix timestamp in `probe_ssl_earliest_cert_expiry`. PromQL subtracts the current Unix timestamp from that value and divides by 86,400 to calculate days remaining.

### 11. What is the difference between a pending and firing alert?

Pending means the expression is true but the `for` duration has not elapsed. Firing means the condition remained true for the configured duration and the alert is sent to Alertmanager.

### 12. What does Alertmanager do?

It receives alerts from Prometheus, groups related alerts, routes them to receivers, deduplicates notifications and can send resolved notifications.

### 13. Why Docker volumes?

A container can be recreated. A named volume stores Prometheus TSDB, Grafana data and Alertmanager state outside the container's writable layer, so ordinary container recreation does not remove that data.

### 14. Why 30-day retention?

It provides a month of history for troubleshooting and trend analysis. Actual retention also depends on the configured 8 GB size cap and the volume of metrics collected.

### 15. How do you troubleshoot a DOWN target?

I first test the exporter endpoint locally on the target, then from the monitoring host. If it works locally but not remotely, I check firewall rules and routing. If remote curl works, I inspect Prometheus `/targets`, scrape errors and Prometheus logs.

### 16. What if Grafana says No data?

I run the same PromQL query in Prometheus first. I check whether the target is UP and whether the metric exists. Then I check the Grafana data source URL, time range, job/instance labels and panel query.

### 17. What happens if the exporter service stops?

Prometheus cannot scrape its endpoint, so the `up` metric becomes 0. After the alert's `for` duration, the target-down alert fires and Alertmanager sends the notification.

### 18. Can Prometheus monitor logs?

Prometheus is for numeric metrics, not full-text log collection. A log platform such as Graylog or Loki is used for log ingestion and searching. This monitoring project is intentionally metrics-focused.

### 19. Is this platform highly available?

No. It is a single-node portfolio/lab design. If the central monitoring host or its storage fails, monitoring and notifications can stop. A production HA design would need redundancy and tested backup/recovery.

### 20. How do you protect exporters?

I restrict inbound TCP 9100 and 9182 to the monitoring server's private IP, keep monitoring UIs on loopback or a trusted management network, and do not commit credentials.

## Honest implementation boundaries

- The provided repository contains deployment configuration and scripts; it does not prove a specific number of servers were monitored.
- The Prometheus alert thresholds are starter values and should be tuned.
- The Windows service alert is configured for `EventLog` and `LanmanServer`; adjust those service names to the target estate.
- This project does not ship an HA setup, centralized log collection, automated backup/restore or authentication reverse proxy.
- Run the project and test email delivery before describing it as a live production deployment.
