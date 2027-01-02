# SymconVisuDuo für Android-Tablets

[**Version 1.9 herunterladen (APK)**](https://github.com/MCVnet/SymconVisuDuo/releases/download/android-v1.9/SymconVisuDuo-Tablet-1.9.apk) · [Zur Mac-Version](../README.md)

## Installation

1. Die Datei `SymconVisuDuo-Tablet-1.9.apk` auf das Tablet mit Android 8 oder neuer kopieren und in der Dateien-App öffnen.
2. Falls Android nachfragt, der Dateien-App die Installation aus dieser Quelle erlauben. Nach der Installation kann die Freigabe wieder ausgeschaltet werden.
3. SymconVisuDuo starten. Beim Kaltstart erscheint für eine Sekunde der Startbildschirm der Bluebird Group und blendet dann kurz aus.

![Startbildschirm](docs/Start.png)

## Server und Bedienung

Die gemeinsame Adresse eingeben, etwa `192.168.1.10` für HTTP auf Port 3777 oder eine vollständige HTTPS-Adresse. Für externe Zugriffe HTTPS mit vertrauenswürdigem Zertifikat verwenden. Abweichende Adressen einschließlich Pfad können je Tab eingetragen werden. Die ID ist optional. Bei IPSView die View-ID angeben, bei Kacheln und WebFront die jeweilige Instanz-ID. Bei Kacheln und WebFront öffnet sich ohne ID die Startseite des jeweiligen Dienstes.

![Einstellungen](docs/Server.png)

Für IPSView muss IPSViewConnect am Server eingerichtet sein. Knapp unter dem oberen Bildschirmrand nach unten wischen. Unter **Einstellungen** jeden Tab einzeln auswählen. Bei IPSView **Views suchen** antippen, bei Kacheln und WebFront **Liste laden**. Ohne hinterlegte View-ID öffnet sich die Suche bei eingerichtetem Server auch direkt beim Öffnen von IPSView. Mit **View wählen** kannst du die Suche jederzeit erneut öffnen. Nach Name oder ID suchen und den Eintrag antippen. Alternativ die ID direkt eingeben.

![Suche nach einer Visualisierung](docs/Suche.png)

Nach der Auswahl das **Visu-Passwort** eingeben und **Speichern** antippen. Die App verschlüsselt das Passwort mit einem Schlüssel aus dem Android Keystore. Ein leeres Feld behält das gespeicherte Passwort für dasselbe Ziel. Beim Wechsel von Server, Pfad oder ID wird es entfernt. Zum Löschen den Haken setzen und speichern. Bereits bestehende Web-Sitzungen bleiben davon unberührt. Für die automatische Anmeldung Android System WebView aktuell halten. Eine vorgeschaltete HTTP-Anmeldung erfolgt weiterhin separat.

Für **Symcon Kacheln** und **WebFront** lässt sich die virtuelle Auflösung unabhängig einstellen. Automatisch nutzt den verfügbaren Platz. HD, Full HD, QHD und UHD (3840 × 2160) geben die Breite vor. Die Höhe folgt dem Bildschirmformat, sodass die App die verfügbare Fläche ohne blaue Balken nutzt. Je höher die Auflösung, desto kleiner erscheinen die Bedienelemente. Die physische Bildschirmauflösung bleibt gleich. Ab 1.4 skaliert der Browser die Inhalte direkt, damit bei hoher Pixeldichte keine Bereiche abgeschnitten werden. Für feste Breiten ist ein aktuelles Android System WebView erforderlich.

![Auflösung auswählen](docs/Aufloesung.png)

Die Webansichten teilen sich den Android-Webspeicher. Für IPSView sind Drittanbieter-Cookies zugelassen. Manche eingebetteten Portale können die Darstellung dennoch blockieren.

Ab Version 1.3 ist das Menü ausgeblendet. Zum Öffnen knapp unter dem oberen Bildschirmrand nach unten wischen. Die Leiste liegt über der Visualisierung und verschwindet nach fünf Sekunden Inaktivität. Ein Tipp außerhalb schließt sie sofort, ohne das darunterliegende Gerät zu bedienen. Bei wenig Platz die Leiste horizontal wischen. Mit „Vollbild beenden“ werden die Android-Leisten wieder eingeblendet. Die letzte Wahl bleibt gespeichert.

![Kacheln mit Menü](docs/Kacheln.png)

Ab Version 1.2 belegt jede Visualisierung die gesamte verfügbare Fläche. Beim Update wird eine frühere Teilung aufgehoben.

## Build und Test

Mit JDK 17, Android SDK Platform 35 und Build Tools 35.0.0 die Variablen JAVA_HOME und ANDROID_HOME setzen und im Projektordner `./android/build.sh` ausführen. Die APK liegt danach in dist. Den privaten Signaturschlüssel samt Passwort in `~/.symconvisuduo` für künftige Updates sicher aufbewahren. Bei einem neuen Schlüssel ist keine Aktualisierung über die vorhandene Installation möglich.

Android 15 im Tablet-Emulator. Listen aller drei Bereiche, Direktstart der Kacheln und WebFront sowie die IPSView-Passwortabfrage wurden mit der öffentlichen Demo geprüft. Das Update von 1.1 auf 1.2 wurde mit zuvor aktiver Teilung getestet. Unter 1.3 wurden die Wischgeste, das automatische Ausblenden und das Öffnen der Einstellungen geprüft. Unter 1.4 wurden die Kacheln in UHD bei 280 und 320 dpi sowie Touchbedienung und WebFront geprüft. Die Anmeldung am eigenen Server, Gerätesteuerung und eingebettete Portale bleiben vor Ort zu testen.


## IPSView-Verbindung beim Start

Für den automatischen Start mit MacroDroid ab Android-App 1.6 unter **Einstellungen → IPSView** den Haken bei **Verbindung in IPSView verwalten** entfernen. Die passende Anmeldung wählen, zum Beispiel **RemoteAccess** oder **Benutzername und Kennwort**. View auswählen, dann Benutzername und Passwort eintragen und speichern. Die App verschlüsselt das Passwort mit einem Schlüssel aus dem Android Keystore. Nach einem Wechsel der Adresse, View, Anmeldung oder des Benutzernamens das Passwort erneut eingeben.

Mit gesetztem Haken bleibt die Anmeldung dem WebClient überlassen. Dieser speichert das Passwort nur für die laufende Sitzung. Für einen unbeaufsichtigten Start mit Passwort ist dieser Modus ungeeignet.

SymconVisuDuo verlangt keine eigene Lizenz-E-Mail. Hinweise des IPSView-WebClients bleiben sichtbar.

## IPSView vergrößern

Beim Laden von IPSView erscheint derselbe dunkelblaue Hintergrund wie beim App-Start.

Zwei Finger auseinanderziehen, um die Ansicht bis auf das Fünffache zu vergrößern. Mit zwei Fingern den Ausschnitt verschieben und durch Zusammenziehen zur Gesamtansicht zurückkehren. Ein Finger bleibt für die Bedienung der Visualisierung frei. Beim Drehen des Geräts wird der Ausschnitt an die neue Größe angepasst.
