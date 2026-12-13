!!! note "Version note"
    This feature has been available since version 1.2.0 and is still experimental.


FOSS Warn can store old alerts in a local archive. To enable this feature, go to `settings` -> `Enable alert archive`. 

As soon as this is enabled, every new alert will be stored on your device. To view the archive, click `settings` -> `Open alert archive`.

To keep the archive from growing without limit, FOSS Warn deletes alerts that are older than the chosen retention period automatically. You can change this in `settings` -> `Archive retention`:

| Setting | Meaning |
|---|---|
| `Keep everything` | Alerts stay in the archive forever |
| `3 months` | Alerts older than 3 months are removed |
| `6 months` (default) | Alerts older than 6 months are removed |
| `12 months` | Alerts older than 12 months are removed |

The oldest alerts are removed the next time the archive is written to or read from, so a change of the setting is applied without restarting the app.

!!! Warning
    Alerts older than the retention period are deleted automatically, so make sure you keep important alerts elsewhere or choose `Keep everything`. To delete all alerts from the archive manually, press the `Delete` button in the archive view.
