param(
    [Parameter(Mandatory = $true)]
    [ValidateNotNullOrEmpty()]
    [string]$MonitoringServerIP
)

# Run from an elevated PowerShell session on each Windows Server target.
# Version is pinned for repeatable installation; review upstream releases before upgrading.
$Version = "0.32.2"
$MsiName = "windows_exporter-$Version-amd64.msi"
$DownloadUrl = "https://github.com/prometheus-community/windows_exporter/releases/download/v$Version/$MsiName"
$DownloadPath = Join-Path $env:TEMP $MsiName

$principal = New-Object Security.Principal.WindowsPrincipal([Security.Principal.WindowsIdentity]::GetCurrent())
if (-not $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    throw "Run PowerShell as Administrator."
}

Write-Host "Downloading Windows Exporter $Version..."
Invoke-WebRequest -Uri $DownloadUrl -OutFile $DownloadPath

Write-Host "Installing Windows Exporter..."
$arguments = "/i `"$DownloadPath`" /qn /norestart"
$process = Start-Process -FilePath "msiexec.exe" -ArgumentList $arguments -Wait -PassThru
if ($process.ExitCode -notin @(0, 3010)) {
    throw "Windows Exporter MSI installation failed with exit code $($process.ExitCode)."
}

# Allow only the central Prometheus server to scrape the exporter.
$ruleName = "Prometheus Windows Exporter - restricted"
Get-NetFirewallRule -DisplayName $ruleName -ErrorAction SilentlyContinue | Remove-NetFirewallRule
New-NetFirewallRule `
    -DisplayName $ruleName `
    -Direction Inbound `
    -Protocol TCP `
    -LocalPort 9182 `
    -RemoteAddress $MonitoringServerIP `
    -Profile Domain,Private `
    -Action Allow | Out-Null

$service = Get-Service -Name windows_exporter -ErrorAction Stop
if ($service.Status -ne "Running") {
    Start-Service -Name windows_exporter
}

Write-Host "Windows Exporter service status:"
Get-Service -Name windows_exporter | Format-Table -AutoSize
Write-Host "Test locally: Invoke-WebRequest http://localhost:9182/metrics"
Write-Host "From the monitoring server, test: http://THIS-SERVER-IP:9182/metrics"
Write-Host "If the MSI created a broad firewall rule, review it and ensure only the restricted rule permits TCP/9182."
