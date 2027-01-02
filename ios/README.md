# SymconVisuDuo für iPhone und iPad

**Demnächst im App Store** · Ab iOS und iPadOS 17

SymconVisuDuo bringt deine vorhandenen Smart-Home-Ansichten aufs iPhone und iPad. Wähle eine View über ihren Namen oder ihre ID und wechsle im Hoch- oder Querformat zwischen IPSView, Symcon Kacheln und WebFront. Die App merkt sich die zuletzt geöffnete Ansicht und speichert deine Visu-Passwörter im iOS-Schlüsselbund.

Du brauchst einen erreichbaren Symcon-Server. Für den IPSView-Tab muss dort der WebClient über IPSViewConnect eingerichtet sein. Die Kacheln und das klassische WebFront lassen sich unabhängig davon nutzen.

[Zurück zur Projektübersicht](../README.md)

Ab Version 1.1 Build 8 erscheint beim Start für eine Sekunde der [Startbildschirm der Bluebird Group](../android/docs/Start.png). Währenddessen lädt die gewählte Visualisierung.

## WebFront im Querformat

![Eingangsbereich der öffentlichen Symcon-Demo im Querformat](Bilder/Querformat.png)

## Einrichtung

1. Falls du bereits eine Einladung zum Betatest hast, öffne sie in TestFlight und installiere SymconVisuDuo. Die öffentliche App-Store-Version folgt.
2. Beim ersten Start die gemeinsame Serveradresse eintragen. Eine IP ohne Protokoll wie `192.168.1.10` verwendet HTTP auf Port 3777. Eine vollständige HTTPS-Adresse enthält bei Bedarf auch den Port. Für den Fernzugriff HTTPS mit vertrauenswürdigem Zertifikat verwenden.
3. Den Zugriff auf das lokale Netzwerk erlauben. Falls er abgelehnt wurde, in den iPhone-Einstellungen unter Datenschutz & Sicherheit → Lokales Netzwerk wieder aktivieren.
4. IPSView, Kacheln oder WebFront wählen. Über die Lupe nach Name oder ID suchen und einen Eintrag auswählen. Alternativ die numerische ID eintragen. Ein abweichender Server oder Pfad kann bei jedem Tab hinterlegt werden.
5. Das Visu-Passwort optional eingeben und speichern. Die App legt es im iOS-Schlüsselbund ab. Beim Wechsel der Adresse oder ID muss es neu eingegeben werden. Ein separates HTTP-Passwort fragt die Webansicht bei Bedarf ab. Ein vorgelagerter HTTP-Schutz kann den Listenabruf verhindern. Dann die ID manuell eintragen.
6. Zum Wechseln der Ansicht knapp unter der oberen Bildschirmkante nach unten wischen. Die Leiste enthält die drei Ansichten, „Neu laden“ und das Zahnrad. Nach fünf Sekunden blendet sie sich aus. Mit VoiceOver bleibt sie bis zur Auswahl stehen.

Ab Version 1.1 lässt sich unter **Anzeigebreite** für jede der drei Ansichten separat „Automatisch“ oder eine Breite von 768 bis 3840 Pixeln auswählen. IPSView verwendet im Automatikmodus mindestens 1280 Punkte für die virtuelle Ansicht und passt sie an die verfügbare Breite an. Ist ein breiter Grundriss rechts abgeschnitten, wähle die Breite, für die deine View entworfen wurde, etwa 1920. Für größere Schaltflächen wähle eine kleinere Breite. Die App berücksichtigt die geschützten Bildschirmbereiche auch nach dem Drehen. IPSView verwendet den WebClient. Für externe Portale in eingebetteten Frames gelten die Cookie- und Einbettungsregeln von WebKit.

## Screenshots

Die Aufnahmen zeigen die öffentliche Symcon-Demo im iPhone-17-Pro-Simulator. Tippe auf ein Bild, um es zu vergrößern.

| Einstellungen | View-Suche | Wischmenü |
|---|---|---|
| ![Einstellungen](Bilder/Einstellungen.png) | ![Suche](Bilder/Views.png) | ![Menü](Bilder/Menue.png) |

| IPSView | Kacheln | WebFront |
|---|---|---|
| ![IPSView](Bilder/IPSView.png) | ![Kacheln](Bilder/Kacheln.png) | ![WebFront](Bilder/WebFront.png) |


## IPSView-Verbindung beim Start

Ab Android 1.6 und iOS/iPadOS 1.1 Build 4 für automatische Anmeldung **Verbindung in IPSView verwalten** ausschalten. View auswählen, dann die passende Authentifizierung wählen und die Zugangsdaten speichern. Bei einem Wechsel von Benutzer, Anmeldeart, View oder Server das Passwort neu eingeben. Die App verlangt keine eigene Lizenz-E-Mail.

Mit aktiviertem Schalter übernimmt der WebClient die Anmeldung. Sein Passwort gilt nur für die laufende Sitzung.

## IPSView vergrößern

Beim Laden von IPSView erscheint derselbe dunkelblaue Hintergrund wie beim App-Start.

Zwei Finger auseinanderziehen, um die Ansicht bis auf das Fünffache zu vergrößern. Mit zwei Fingern den Ausschnitt verschieben und durch Zusammenziehen zur Gesamtansicht zurückkehren. Ein Finger bleibt für die Bedienung der Visualisierung frei. Beim Drehen des Geräts wird der Ausschnitt an die neue Größe angepasst.

Ab Version 1.1 Build 7 bleibt die Größe der IPSView-Webansicht beim Zoomen konstant. Die App vergrößert den umgebenden Rahmen und kann beim erneuten Laden zwischengespeicherte Inhalte gemäß den Cache-Regeln des Servers verwenden.
