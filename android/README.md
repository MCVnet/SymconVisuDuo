# SymconVisuDuo für Android-Tablets

[**Android-App 1.0 herunterladen (APK)**](https://github.com/MCVnet/SymconVisuDuo/releases/download/android-v1.0/SymconVisuDuo-Tablet-1.0.apk) · [Zur Mac-Version](../README.md)

## Installation

1. Die Datei `SymconVisuDuo-Tablet-1.0.apk` auf das Tablet mit Android 8 oder neuer kopieren und in der Dateien-App öffnen.
2. Falls Android nachfragt, der Dateien-App die Installation aus dieser Quelle erlauben. Nach der Installation kann die Freigabe wieder ausgeschaltet werden.
3. SymconVisuDuo starten. Beim Kaltstart erscheint für etwa 1,4 Sekunden das App-Symbol mit dem Copyright.

![Startbildschirm](docs/Start.png)

## Server und Bedienung

Die gemeinsame Adresse eingeben, etwa `192.168.1.10` für HTTP auf Port 3777 oder eine vollständige HTTPS-Adresse. Für externe Zugriffe HTTPS mit vertrauenswürdigem Zertifikat verwenden. Abweichende Adressen einschließlich Pfad können je Tab eingetragen werden. Die ID ist optional. Bei IPSView die View-ID angeben, bei Kacheln und WebFront die jeweilige Instanz-ID. Ohne ID öffnet sich die Startseite des jeweiligen Dienstes.

![Einstellungen](docs/Server.png)

Für IPSView muss IPSViewConnect am Server eingerichtet sein. Die Anmeldung erfolgt in der jeweiligen Webseite. Die Webansichten teilen sich den Android-Webspeicher. Die App speichert selbst keine Passwörter. Für IPSView sind Drittanbieter-Cookies zugelassen. Manche eingebetteten Portale können die Darstellung dennoch blockieren.

Über ☰ rechts öffnet sich die Leiste. Die Taste lässt sich am rechten Rand nach oben und unten ziehen. Bei wenig Platz die Leiste horizontal wischen. Mit „Vollbild beenden“ werden die Android-Leisten wieder eingeblendet. Die letzte Wahl bleibt gespeichert.

![Kacheln mit Menü](docs/Kacheln.png)

„Teilen“ öffnet zwei Ansichten nebeneinander. Die Trennlinie mit dem Finger verschieben. Ein Tipp auf einen Tab zeigt wieder eine einzelne Ansicht.

![Kacheln und WebFront](docs/Teilen.png)

## Build und Test

Mit JDK 17, Android SDK Platform 35 und Build Tools 35.0.0 die Variablen JAVA_HOME und ANDROID_HOME setzen und im Projektordner `./android/build.sh` ausführen. Die APK liegt danach in dist. Den privaten Signaturschlüssel samt Passwort in `~/.symconvisuduo` für künftige Updates sicher aufbewahren. Bei einem neuen Schlüssel ist keine Aktualisierung über die vorhandene Installation möglich.

Auf einem virtuellen Tablet mit Android 15 getestet. Die Bilder zeigen die öffentliche Symcon-Demo. Kacheln und WebFront wurden geöffnet, IPSView bis zur Einrichtung des WebClients geprüft. Eigene Views, Anmeldungen, Gerätesteuerung und eingebettete Portale müssen am eigenen System getestet werden.
