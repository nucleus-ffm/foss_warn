FOSSWarn kann alte Warnmeldungen in einem lokalen Archiv speichern. Um diese Funktion zu aktivieren, gehe zu `settings` -> `enable alert archive`. 

Sobald dies aktiviert ist, wird jede neue Warnmeldung auf deinem Gerät gespeichert. Um das Archiv anzuzeigen, klicke auf `settings` -> `open archive`.

Damit das Archiv nicht unbegrenzt wächst, löscht FOSSWarn Warnmeldungen automatisch, die älter als der gewählte Aufbewahrungszeitraum sind. Du kannst diesen in `settings` -> `archive retention` ändern:

| Einstellung | Bedeutung |
|---|---|
| `Keep everything` | Warnmeldungen bleiben für immer im Archiv |
| `3 months` | Warnmeldungen älter als 3 Monate werden entfernt |
| `6 months` (Standard) | Warnmeldungen älter als 6 Monate werden entfernt |
| `12 months` | Warnmeldungen älter als 12 Monate werden entfernt |

Die ältesten Warnmeldungen werden beim nächsten Schreiben in oder Lesen aus dem Archiv entfernt. Eine Änderung der Einstellung wirkt also ohne Neustart der App.

!!! Warning
    Warnmeldungen, die älter als der Aufbewahrungszeitraum sind, werden automatisch gelöscht. Bewahre wichtige Meldungen daher an anderer Stelle auf oder wähle `Keep everything`. Um alle Warnmeldungen manuell aus dem Archiv zu löschen, drücke die Schaltfläche `Delete` in der Archiv-Ansicht.
