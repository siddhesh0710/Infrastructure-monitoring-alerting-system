# Alertmanager local configuration

The repository intentionally does not contain real SMTP credentials.

1. From the repository root, copy `alertmanager.yml.example` to `alertmanager.yml`.
2. Edit the SMTP host, sender, username, recipient and provider app password.
3. Confirm `alertmanager/alertmanager.yml` is ignored by Git before committing.
4. Restart or reload Alertmanager after changes.

For Gmail, use an app password where supported; do not use your normal account password. For production, prefer your organization's SMTP relay or a managed secret-injection mechanism. Keep this configuration private.
