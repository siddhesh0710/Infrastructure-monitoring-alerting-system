# Alerting and PromQL guide

## How an alert moves through the system

```mermaid
sequenceDiagram
    participant E as Exporter / Blackbox
    participant P as Prometheus
    participant R as PromQL rule
    participant A as Alertmanager
    participant S as SMTP relay
    participant U as Administrator
    E-->>P: Metrics scraped every 15 seconds
    P->>R: Evaluate rules every 15 seconds
    R-->>P: Condition is pending, firing or inactive
    P->>A: Send firing alert
    A->>A: Group and route notifications
    A->>S: Send email
    S-->>U: Alert notification
```

Prometheus performs rule evaluation. Alertmanager does not calculate CPU or disk utilization; it receives alert events from Prometheus and handles notification policy.

## Included rules

### Linux CPU

```promql
100 * (1 - avg by (instance) (
  rate(node_cpu_seconds_total{job="linux-servers", mode="idle"}[5m])
)) > 85
```

`node_cpu_seconds_total` is a counter. `rate()` calculates the average per-second increase over the selected five-minute range. Averaging idle time across cores and subtracting from 1 produces CPU busy percentage.

### Linux memory

```promql
100 * (1 - node_memory_MemAvailable_bytes{job="linux-servers"}
  / node_memory_MemTotal_bytes{job="linux-servers"}) > 90
```

The expression uses `MemAvailable`, rather than only `MemFree`, because Linux can reclaim cache/buffers when applications need memory.

### Linux filesystem

```promql
100 * (1 - node_filesystem_avail_bytes{job="linux-servers", fstype!~"tmpfs|overlay|squashfs|nsfs"}
  / node_filesystem_size_bytes{job="linux-servers", fstype!~"tmpfs|overlay|squashfs|nsfs"}) > 85
```

This evaluates each matching filesystem series. The rule excludes common pseudo-filesystems; adjust filters for your environment.

### Windows CPU

```promql
100 * (1 - avg by (instance) (
  rate(windows_cpu_time_seconds_total{job="windows-servers", mode="idle"}[5m])
)) > 85
```

The expression uses the Windows Exporter CPU time counter. Confirm that the installed exporter exposes `windows_cpu_time_seconds_total` and the `mode="idle"` label.

### Windows memory

```promql
100 * (1 - windows_memory_available_bytes{job="windows-servers"}
  / windows_memory_physical_total_bytes{job="windows-servers"}) > 90
```

Both metrics come from the Windows Exporter memory collector. Confirm them on `/metrics` before relying on the alert.

### Windows logical disk

```promql
100 * (1 - windows_logical_disk_free_bytes{job="windows-servers"}
  / windows_logical_disk_size_bytes{job="windows-servers"}) > 85
```

The Windows logical disk collector exposes free and total bytes with a `volume` label. The alert identifies the affected volume.

### Windows service health

```promql
windows_service_state{
  job="windows-servers",
  service=~"EventLog|LanmanServer",
  state="running"
} == 0
```

`windows_service_state` is a gauge with `service` and `state` labels. Each service state is represented as a series that is 1 when it is the current state and 0 otherwise. The rule selects the `running` series; a value of 0 means that service is not running. The regex uses service names, not display names. Change it to services meaningful to the systems being monitored. Avoid alerting on services that are intentionally stopped.

### Website availability and latency

```promql
probe_success{job="website-probes"} == 0
```

```promql
probe_duration_seconds{job="website-probes"} > 3
```

A successful probe has `probe_success` equal to 1. The response-time rule is a starter threshold; tune it to the site and network path.

### Certificate expiry

```promql
(probe_ssl_earliest_cert_expiry{job="website-probes"} - time()) / 86400 < 30
```

`probe_ssl_earliest_cert_expiry` is a Unix timestamp. `time()` returns the current Prometheus evaluation timestamp in seconds. Subtracting and dividing by 86,400 converts the remaining lifetime into days. The Blackbox module is configured for HTTPS probes, so the TLS metric is available when the TLS handshake succeeds.

## Pending, firing and resolved

- **Inactive:** The expression is false or has no matching series.
- **Pending:** The expression is true, but the configured `for` duration has not elapsed.
- **Firing:** The expression has remained true for the full `for` duration; Prometheus sends the alert to Alertmanager.
- **Resolved:** The expression becomes false or the series disappears; Prometheus marks the alert resolved and Alertmanager can send a recovery email because `send_resolved` is enabled.

For example, a CPU alert with `for: 10m` does not fire on a brief CPU spike.

## Alertmanager grouping

The sample route groups alerts by `alertname` and `instance`. `group_wait` delays the first notification briefly to collect alerts that occur together. `group_interval` controls how often updates to an existing group are sent. `repeat_interval` controls how long Alertmanager waits before repeating an unchanged firing notification.

## Testing alerts safely

For a lab-only notification test, temporarily add:

```yaml
- alert: ManualEmailTest
  expr: vector(1)
  for: 0s
  labels:
    severity: warning
  annotations:
    summary: Manual email delivery test
    description: Remove this temporary test rule after checking delivery.
```

Validate and reload Prometheus, wait for the email, then remove the rule and reload again. Never leave the test rule enabled.

## Threshold tuning

The included 85% CPU/disk and 90% memory thresholds are examples, not universal operational standards. Use baselines, workload characteristics and service-level objectives to tune them. Alerts should be actionable and should not fire continuously for normal workload patterns.
