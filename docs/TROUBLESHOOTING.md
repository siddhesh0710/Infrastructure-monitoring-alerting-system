# Troubleshooting runbook

Use this order: exporter endpoint → network/firewall → Prometheus target → PromQL/rule → Alertmanager/email → Grafana panel. This avoids troubleshooting Grafana when the underlying target is not being scraped.

## 1. A Linux target is DOWN

On the Linux target:

```bash
sudo systemctl status node_exporter
sudo journalctl -u node_exporter -n 100 --no-pager
sudo ss -lntp | grep 9100
curl -fsS http://127.0.0.1:9100/metrics | head
```

From the monitoring host:

```bash
curl -v http://LINUX_SERVER_IP:9100/metrics
```

If local curl works but remote curl fails, check host firewall, routing, VLAN/ACL policy and the configured target address. Permit TCP 9100 only from the monitoring host.

## 2. A Windows target is DOWN

On the Windows target, run elevated PowerShell:

```powershell
Get-Service windows_exporter
Get-NetTCPConnection -LocalPort 9182 -State Listen
Invoke-WebRequest http://localhost:9182/metrics
Get-NetFirewallRule -DisplayName "Prometheus Windows Exporter - restricted"
```

From the monitoring host:

```bash
curl -v http://WINDOWS_SERVER_IP:9182/metrics
```

Check service status, firewall remote-address restrictions, routing and the actual listening address.

## 3. Prometheus target is DOWN even though curl succeeds

Open `/targets` and inspect the scrape error. Check:

- The configured job and target address.
- The endpoint path (`/metrics` for exporters).
- Scrape timeout versus target response time.
- Labels and relabeling for the Blackbox job.
- Prometheus logs:

```bash
docker compose logs --tail=200 prometheus
```

Use the Prometheus expression browser:

```promql
up
```

`up == 0` indicates a failed scrape. It does not necessarily prove the operating system is powered off; firewall/network/exporter issues can also cause it.

## 4. Grafana displays No data

1. Check Prometheus `/targets`; target should be UP.
2. Open Prometheus graph and run the same query used by the Grafana panel.
3. Confirm that the correct job label exists (`linux-servers`, `windows-servers` or `website-probes`).
4. Check Grafana's Prometheus data-source test and confirm its URL is `http://prometheus:9090` from within the Compose network.
5. Widen the dashboard time range and confirm the panel query is compatible with the installed exporter version.

## 5. Windows metric is missing

Open:

```text
http://WINDOWS_SERVER_IP:9182/metrics
```

Search for the metric name. Check that the relevant Windows Exporter collector is enabled and that the installed version exposes the metric name used in the rule. For example, CPU, memory, logical disk and service metrics are supplied by different collectors. Check the upstream collector documentation before renaming a metric in PromQL.

## 6. Blackbox probe fails

Run from the monitoring host:

```bash
curl "http://127.0.0.1:9115/probe?target=https://example.com&module=http_2xx&debug=true"
```

Check DNS, outbound TCP 443, proxy requirements, TLS validity, website response, Blackbox module and probe timeout. A website can be reachable from an administrator laptop but blocked from the monitoring host; probes measure reachability from the Blackbox host.

## 7. SSL expiry metric is missing

Run a successful HTTPS probe and check for `probe_ssl_earliest_cert_expiry`. If the TLS handshake fails, the certificate metric may not be available. Verify that the target is HTTPS and that Blackbox can complete TLS negotiation. The alert monitors the earliest certificate in the presented chain.

## 8. Email notification is not received

Check whether the alert is firing at Prometheus `/alerts`. Then inspect Alertmanager `/` and logs:

```bash
docker compose logs --tail=200 alertmanager
```

Check SMTP hostname/port, authentication, app password, sender authorization, recipient address, STARTTLS requirement and outbound firewall rules. Validate the local config with `amtool check-config` and restart Alertmanager after edits.

## 9. Container keeps restarting

```bash
docker compose ps
docker compose logs --tail=200 SERVICE_NAME
docker inspect CONTAINER_NAME
```

Check config file mounts, YAML syntax, file permissions, host port conflicts, disk space and missing local configuration. Run `./scripts/validate.sh` after correcting config.

## 10. Prometheus storage grows too quickly

```bash
docker volume ls
docker system df
df -h
```

Review number of targets, scrape interval, metrics cardinality and retention settings. Avoid labels with unbounded values. Prometheus in this repository has 30-day time retention and an 8 GB size cap; the first limit reached controls data removal.

## 11. Safe stop and restart

```bash
docker compose down
docker compose up -d
```

This retains named volumes. Do not use `docker compose down -v` unless intentionally deleting all stored Prometheus/Grafana/Alertmanager data.
