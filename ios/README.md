# SymconVisuDuo für iPhone

**Demnächst im App Store** · Ab iOS 17

SymconVisuDuo bringt deine vorhandenen Smart-Home-Ansichten aufs iPhone. Wähle eine View über ihren Namen oder ihre ID und wechsle im Hoch- oder Querformat zwischen IPSView, Symcon Kacheln und WebFront. Die App merkt sich die zuletzt geöffnete Ansicht und speichert deine Visu-Passwörter im iOS-Schlüsselbund.

Du brauchst einen erreichbaren Symcon-Server. Für den IPSView-Tab muss dort der WebClient über IPSViewConnect eingerichtet sein. Die Kacheln und das klassische WebFront lassen sich unabhängig davon nutzen.

[Zurück zur Projektübersicht](../README.md)

## WebFront im Querformat

![Eingangsbereich der öffentlichen Symcon-Demo im Querformat](Bilder/Querformat.png)

## Einrichtung

1. Falls du bereits eine Einladung zum Betatest hast, öffne sie in TestFlight und installiere SymconVisuDuo. Die öffentliche App-Store-Version folgt.
2. Beim ersten Start die gemeinsame Serveradresse eintragen. Eine IP ohne Protokoll wie `192.168.1.10` verwendet HTTP auf Port 3777. Eine vollständige HTTPS-Adresse enthält bei Bedarf auch den Port. Für den Fernzugriff HTTPS mit vertrauenswürdigem Zertifikat verwenden.
3. Den Zugriff auf das lokale Netzwerk erlauben. Falls er abgelehnt wurde, in den iPhone-Einstellungen unter Datenschutz & Sicherheit → Lokales Netzwerk wieder aktivieren.
4. IPSView, Kacheln oder WebFront wählen. Über die Lupe nach Name oder ID suchen und einen Eintrag auswählen. Alternativ die numerische ID eintragen. Ein abweichender Server oder Pfad kann bei jedem Tab hinterlegt werden.
5. Das Visu-Passwort optional eingeben und speichern. Die App legt es im iOS-Schlüsselbund ab. Beim Wechsel der Adresse oder ID muss es neu eingegeben werden. Ein separates HTTP-Passwort fragt die Webansicht bei Bedarf ab. Ein vorgelagerter HTTP-Schutz kann den Listenabruf verhindern. Dann die ID manuell eintragen.
6. Zum Wechseln der Ansicht knapp unter der oberen Bildschirmkante nach unten wischen. Die Leiste enthält die drei Ansichten, „Neu laden“ und das Zahnrad. Nach fünf Sekunden blendet sie sich aus. Mit VoiceOver bleibt sie bis zur Auswahl stehen.

Für Kacheln und WebFront empfiehlt sich auf dem iPhone zunächst „Automatisch“. Im Querformat lässt sich bei Bedarf eine virtuelle Breite von 1280 bis 3840 wählen. Die Webseite entscheidet mit, wie sie skaliert. IPSView verwendet den WebClient. Für externe Portale in eingebetteten Frames gelten die Cookie- und Einbettungsregeln von WebKit.

## Screenshots

Die Aufnahmen zeigen die öffentliche Symcon-Demo im iPhone-17-Pro-Simulator. Tippe auf ein Bild, um es zu vergrößern.

| Einstellungen | View-Suche | Wischmenü |
|---|---|---|
| ![Einstellungen](Bilder/Einstellungen.png) | ![Suche](Bilder/Views.png) | ![Menü](Bilder/Menue.png) |

| IPSView | Kacheln | WebFront |
|---|---|---|
| ![IPSView](Bilder/IPSView.png) | ![Kacheln](Bilder/Kacheln.png) | ![WebFront](Bilder/WebFront.png) |
