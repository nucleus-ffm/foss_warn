!!! Warning
    Die Linux-Version ist noch experimentell und bietet nur begrenzten Support. 

FOSS Warn bietet eine experimentelle Linux-Version an, die für ARM- und x86-Geräte verfügbar ist. 
Sie wird noch nicht über einen Paketmanager verteilt und muss daher manuell installiert werden. 
Lade dazu die neueste FOSS Warn-Version für deine Linux-Plattform aus dem GitHub-Release herunter,
entpacke die Datei und führe die ausführbare Datei aus. Zu einem späteren Zeitpunkt werden wir 
auch eine Flatpak-Version bereitstellen. 


[Lade die neuste Version herunter](https://github.com/nucleus-ffm/foss_warn/releases/latest)

Um die Linux Version zu nutzen, braucht es einen UnifiedPush provider. Dafür kannst du z.B.
KDE's [KUnifiedPush](https://github.com/KDE/kunifiedpush) nutzen. Installiere ihn mit
```
# Fedora
dnf install kunifiedpush
# Debian / Ubuntu based 
apt install kunifiedpush
```