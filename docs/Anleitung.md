# Anleitung zu SymconVisuDuo

Alle Bilder zeigen die öffentliche Demo von Symcon (`demo.symcon.de`).

## 1. Installieren

1. `SymconVisuDuo-1.0.dmg` [herunterladen](https://github.com/MCVnet/SymconVisuDuo/releases/latest) (Macs mit Apple-Chip), öffnen und die App auf den Ordner **Programme** ziehen.
2. App öffnen. Sie ist nicht von Apple geprüft (notarisiert). Blockiert macOS den ersten Start: **Systemeinstellungen › Datenschutz & Sicherheit**, dort bei SymconVisuDuo auf **Dennoch öffnen** klicken.
3. Fragt macOS nach dem Zugriff auf das **lokale Netzwerk**, erlauben. Sonst findet die App den Server nicht.

Beim ersten Start fehlt noch die Serveradresse. **Server einrichten** öffnet die Einstellungen.

![Erster Start ohne Serveradresse](bilder/start.png)

## 2. Server eintragen

Einstellungen mit **⌘,** öffnen und die Adresse des Symcon-Servers eintragen, zum Beispiel `192.168.1.10`. Ohne weitere Angabe gelten `http` und Port 3777. **Prüfen** zeigt für jede Visualisierung, ob sie erreichbar ist.

![Einstellungen, Tab Server](bilder/einstellungen-server.png)

## 3. Visualisierungen auswählen

In jedem der drei weiteren Tabs:

1. **Liste laden** drücken und die View oder Visualisierung wählen. Alternativ die ID direkt eintragen.
2. Falls eines gesetzt ist, das Passwort eintragen. Es wird im macOS-Schlüsselbund gespeichert.

![Einstellungen, Tab IPSView](bilder/einstellungen-ipsview.png)

„Abweichende Verbindung“ brauchst du nur, wenn eine Visualisierung auf einem anderen Server liegt oder ein Reverse Proxy eine eigene Anmeldung verlangt.

## 4. Umschalten

Die Tabs oben oder **⌘1**, **⌘2** und **⌘3** wechseln die Visualisierung. Ausgeblendete Bereiche laufen weiter und müssen nicht neu laden.

**IPSView**

![IPSView](bilder/ipsview.png)

**Symcon Kacheln**

![Symcon Kacheln](bilder/kacheln.png)

**Klassisches WebFront**

![WebFront](bilder/webfront.png)

## 5. Mehrere Bereiche gleichzeitig

**⌘D** schaltet die geteilte Ansicht ein und aus. Der Pfeil neben dem Teilungssymbol bietet fertige Kombinationen, auch alle drei zusammen, und die Anordnung übereinander.

![Geteilte Ansicht](bilder/geteilt.png)

- Die Trennlinie lässt sich ziehen, ein Doppelklick teilt gleichmäßig.
- Über den Namen im Kopf eines Bereichs zeigst du dort eine andere Visualisierung.
- Wird eine View in der schmalen Fläche zu eng, verkleinert **⌘-** den aktiven Bereich.

## 6. Webseiten in einer IPSView-View

WebView-Elemente zeigt die App als eigene Web-Ansicht an der richtigen Stelle.

- Verlangt die Seite eine Anmeldung, melde dich einmal direkt in der Fläche an.
- Links für ein neues Fenster öffnen im Browser.
- Zurück geht es per Rechtsklick › **Zurück** oder mit einer Wischgeste auf dem Trackpad.
- Pop-ups und Knöpfe, die in der View über der Webseite liegen, werden von ihr verdeckt.

## 7. Verbindung

Fällt der Server aus, erscheint ein Hinweis, und die App verbindet sich von selbst neu. **⌘R** lädt den aktiven Bereich sofort neu.

Bei einem selbst erstellten Zertifikat fragt die App einmal nach. Widerrufen lässt sich das unter **Einstellungen › Server › Sicherheit**.

Weitere Meldungen und Lösungen stehen in der [README](../README.md#wenn-etwas-nicht-klappt).
