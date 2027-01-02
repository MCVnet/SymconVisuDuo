# SymconVisuDuo

Mit SymconVisuDuo wechselst du zwischen **IPSView**, **Symcon Kacheln** und dem klassischen **WebFront**. Deine bestehenden Visualisierungen bleiben auf deinem Symcon-Server. Du kannst sie direkt weiterverwenden.

[iPhone und iPad](#iphone-und-ipad) · [Android-Tablet](#android-tablet-ab-android-8) · [macOS](#macos)

## iPhone und iPad

**Demnächst im App Store** · Für iPhone und iPad ab iOS bzw. iPadOS 17

Vom Grundriss in IPSView zur Energieübersicht in den Kacheln wechselst du mit einem Wisch und einem Tipp. Wische knapp unter dem oberen Bildschirmrand nach unten und wähle den gewünschten Tab. Nach fünf Sekunden blendet sich die Leiste automatisch aus.

| IPSView mit Menü | Symcon Kacheln | WebFront |
|:---:|:---:|:---:|
| [![Grundriss mit eingeblendeter Tab-Leiste](ios/Bilder/Menue.png)](ios/Bilder/Menue.png) | [![Symcon Kacheln auf dem iPhone](ios/Bilder/Kacheln.png)](ios/Bilder/Kacheln.png) | [![Klassisches WebFront auf dem iPhone](ios/Bilder/WebFront.png)](ios/Bilder/WebFront.png) |

[**Mehr Screenshots und Anleitung für iPhone und iPad**](ios/README.md)

## Android-Tablet ab Android 8

[**APK 1.8 herunterladen**](https://github.com/MCVnet/SymconVisuDuo/releases/download/android-v1.8/SymconVisuDuo-Tablet-1.8.apk) · [Anleitung mit Screenshots](android/README.md)

Die App startet im Vollbild. Ab Android-App 1.3 öffnet ein Wisch nach unten knapp unter dem oberen Bildschirmrand die Tabs und Einstellungen.

## macOS

![SymconVisuDuo mit IPSView und Symcon Kacheln nebeneinander](docs/bilder/geteilt.png)

Version 1.2, für macOS 15 oder neuer. Ein privates Projekt ohne Verbindung zu Symcon oder IPSView. Die App enthält keine Dateien dieser Hersteller, sie zeigt nur die Oberflächen deines eigenen Servers.

- **[Download](https://github.com/MCVnet/SymconVisuDuo/releases/tag/v1.2)** (Macs mit Apple-Chip)
- **[Anleitung mit Bildern](docs/Anleitung.md)**
- Technische Prüfung und Einschränkungen: [docs/Technik.md](docs/Technik.md)
- Testprotokoll: [docs/Tests.md](docs/Tests.md)

## Einrichtung

1. `SymconVisuDuo-1.2.dmg` [herunterladen](https://github.com/MCVnet/SymconVisuDuo/releases/tag/v1.2), öffnen und die App auf „Programme“ ziehen. Blockiert macOS den ersten Start: Systemeinstellungen › Datenschutz & Sicherheit › „Dennoch öffnen“. Für Macs mit Intel-Chip die App [selbst bauen](#selbst-bauen) (nicht getestet).
2. Fragt macOS nach dem Zugriff auf das **lokale Netzwerk**, erlauben. Sonst findet die App den Server nicht.
3. **Einstellungen** öffnen (⌘,) und unter **Server** die Adresse eintragen, zum Beispiel `192.168.1.10`. Ohne weitere Angabe gelten `http` und Port 3777.
4. Bei „Erreichbarkeit“ alle drei Zeilen prüfen.
5. In den Tabs **IPSView**, **Symcon Kacheln** und **WebFront** jeweils:
   - „Liste laden“ drücken und die View oder Visualisierung auswählen,
   - falls nötig das Passwort eintragen.

Ist eine Visualisierung gewählt, meldet sich die App selbst an. Änderungen gelten sofort.

### Voraussetzungen auf dem Symcon-Server

| Bereich | Voraussetzung |
| --- | --- |
| IPSView | IPSView **Professional** und eine Instanz des Moduls **IPSViewConnect** (Module Store). Das Passwort der View wird in dieser Instanz festgelegt. |
| Symcon Kacheln | Symcon ab 7.0 |
| WebFront | Klassisches WebFront unter `/legacy/`. Auf älteren Symcon-Versionen in den Einstellungen als Pfad `/` eintragen. |

## Bedienung

| Aktion | Kurzbefehl |
| --- | --- |
| IPSView, Kacheln, WebFront anzeigen | ⌘1, ⌘2, ⌘3 |
| Geteilte Ansicht ein/aus | ⌘D |
| Bereich in der Teilung ein-/ausblenden | ⌥⌘1, ⌥⌘2, ⌥⌘3 |
| Größer, kleiner, Originalgröße | ⌘+, ⌘-, ⌘0 |
| Neu verbinden (aktiver Bereich, alle sichtbaren) | ⌘R, ⇧⌘R |
| Vollbild | ⌃⌘F |
| IPSView-App öffnen | ⇧⌘I |

- **Teilung:** Der Pfeil neben dem Teilungssymbol bietet fertige Kombinationen und die Anordnung übereinander. Die Trennlinie lässt sich ziehen, ein Doppelklick teilt gleichmäßig.
- **Tausch:** Der Name im Kopf eines Bereichs ist ein Menü, mit dem du dort eine andere Visualisierung zeigst.

## Wenn etwas nicht klappt

| Meldung | Lösung |
| --- | --- |
| Keine Netzwerkverbindung | Systemeinstellungen › Datenschutz & Sicherheit › Lokales Netzwerk: SymconVisuDuo erlauben |
| IPSView WebClient nicht gefunden | Modul IPSViewConnect auf dem Symcon-Server installieren |
| „Password Validation Error!“ in IPSView | Passwort der View in der Instanz IPSViewConnect und in den Einstellungen vergleichen |
| Kacheln bleiben beim Symcon-Logo stehen | Die gewählte ID gehört nicht zu einer Kachel-Visualisierung. „Liste laden“ und neu wählen |
| Webseite innerhalb einer IPSView-View (WebView) zeigt eine Anmeldung | Einmal direkt in der Fläche anmelden |
| Zertifikat nicht vertrauenswürdig | Beim eigenen Server „Zertifikat vertrauen“ drücken. Widerrufen unter Einstellungen › Server |
| Die Seite stürzt wiederholt ab | Prüfen, ob sie im Browser funktioniert, dann „Erneut verbinden“ |
| Falsche Anmeldung bleibt gespeichert | Einstellungen › jeweiliger Tab › „Anmeldung und Seitendaten“ zurücksetzen |

## Selbst bauen

Die Command Line Tools genügen (`xcode-select --install`), Xcode ist nicht nötig.

```bash
./build.sh             # baut dist/SymconVisuDuo.app
./build.sh --dmg       # zusätzlich dist/SymconVisuDuo-1.2.dmg erstellen
./build.sh --install   # zusätzlich nach /Applications kopieren
./build.sh --test      # Unit-Tests
swift tools/make_icon.swift   # Icon neu zeichnen
```

Das Skript signiert mit einem vorhandenen Apple-Zertifikat, sonst ad hoc. Auf anderen Macs startet eine nicht notarisierte App erst nach der Freigabe unter Systemeinstellungen › Datenschutz & Sicherheit.

## Aufbau

- `Sources/VisuKit`: Adressen, Layout, Anmeldung, Symcon-Listen, Fehlertexte (ohne Oberfläche, mit Tests)
- `Sources/SymconVisuDuo`: Oberfläche, Web-Ansichten, Schlüsselbund, Überwachung
- `TestDriver.swift`: Testhilfe, nur in Debug-Builds enthalten

## Lizenz

[MIT](LICENSE). Die Screenshots zeigen die öffentliche Demo von Symcon, Rechte an deren Inhalten liegen bei den jeweiligen Inhabern.


## IPSView-Verbindung beim Start

Ab Android 1.6 und iOS/iPadOS 1.1 Build 4 für automatische Anmeldung **Verbindung in IPSView verwalten** ausschalten. View auswählen, dann die passende Authentifizierung wählen und die Zugangsdaten speichern. Bei einem Wechsel von Benutzer, Anmeldeart, View oder Server das Passwort neu eingeben. Die App verlangt keine eigene Lizenz-E-Mail.

Mit aktiviertem Schalter übernimmt der WebClient die Anmeldung. Sein Passwort gilt nur für die laufende Sitzung.

## Farbprofil der Mitteilungszentrale

Ab macOS 1.2, Android 1.8 und iOS/iPadOS 1.1 Build 6 verwendet die Mitteilungszentrale im IPSView-Tab bei automatischer Auswahl das IPSView-Profil. Ein ausdrücklich eingestelltes Profil bleibt erhalten.
