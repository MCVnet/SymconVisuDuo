# Technische Prüfung (Stand 27.12.2026)

## IPSView

| Weg | Ergebnis |
| --- | --- |
| **WebClient** (`/hook/ipsviewconnect/index.html`) | Offizieller Client für Webbrowser aus dem Modul IPSViewConnect, enthalten in IPSView Professional. **Verwendet.** |
| Fenster der Mac-App einbetten | macOS erlaubt keine Fenster fremder Apps in der eigenen Oberfläche. |
| Bibliotheken der Mac-App laden | Kein angebotenes SDK, keine Schnittstelle, Weitergabe nicht lizenziert. |
| Mac-App ansteuern | IPSView 6.5.20 meldet auf dem Mac weder ein URL-Schema noch AppleScript-Unterstützung an. Die App lässt sich nur **öffnen**, nicht mit einer bestimmten View. |

**Nähe zur Mac-App:** Mac-App und WebClient sind beide Flutter-Anwendungen desselben Herstellers mit gemeinsamer Versionierung (App 6.5.20, WebClient 6.5.21). Der WebClient kommt immer vom eigenen Symcon-Server, SymconVisuDuo enthält keine IPSView-Dateien. Laut Hersteller gilt eine IPSView-Lizenz je Symcon-Lizenz und für beliebig viele Endgeräte.

**WebView-Elemente:** Der WebClient bettet fremde Webseiten als `iframe` ein. Der Browser hält dort Anmelde-Cookies zurück, und manche Seiten verbieten die Einbettung. SymconVisuDuo legt deshalb eine eigene Web-Ansicht genau über das Element (`EmbeddedPages.swift`). Sie folgt Größe und Seitenwechsel, und Anmeldungen bleiben gespeichert, soweit die Webseite das zulässt. Einschränkung: Pop-ups oder Bedienelemente, die in der View über einer WebView liegen, werden von ihr verdeckt.

**Mögliche Abweichungen:**
- Ton: laut Hersteller (Dezember 2026) nur auf iOS und Android, also auch in der Mac-App nicht.
- RTSP-Kamerabilder: 2023 nannte der Hersteller Streams im WebClient „noch nicht“ möglich, der aktuelle Stand ist nicht eindeutig dokumentiert. Mit der eigenen View prüfen.
- Sehr große Views laden im WebClient beim ersten Mal langsamer.

**Alternative**, falls eine View im WebClient etwas nicht kann: ⇧⌘I öffnet die installierte IPSView-App. macOS kann beide Fenster nebeneinander anordnen (Menü Fenster › Bewegen und Größe ändern).

## Kachel-Visualisierung

Von Symcon dokumentiert für den Browser: `/tile/`, Direktaufruf mit `#<ID>`. Ein Passwort in der Adresse ist nicht vorgesehen. Die App setzt es deshalb in das Passwortfeld der Seite ein. Eine geänderte Anmeldeseite in künftigen Symcon-Versionen kann das außer Kraft setzen, die Eingabe von Hand bleibt möglich.

Die kostenpflichtige Anmeldung mit Benutzerkonto läuft in der Seite selbst, ohne automatisches Ausfüllen.

## Klassisches WebFront

Läuft weiter, wird laut Symcon aber nicht mehr um Funktionen erweitert. Pfad `/legacy/`, geprüft an der Symcon-Demo (Version 9.1). Den Parameter `password` dokumentiert Symcon. Weil er sonst im Klartext in der Adresse stünde, ergänzt ihn die App erst innerhalb der Web-Ansicht.

## Sicherheit

- Passwörter liegen im macOS-Schlüsselbund, nie in Einstellungsdateien oder in Anfrageadressen.
- Sie werden nur an den eingerichteten Server übergeben (Schema, Host und Port müssen stimmen).
- Bei `http` überträgt Symcon Passwörter unverschlüsselt im Netzwerk. Für Zugriffe von außen `https` oder Symcon Connect verwenden.
- Selbst erstellten Zertifikaten vertraut die App nur nach Bestätigung und nur mit genau diesem Fingerabdruck.

## Verbindung

- Jeder geladene Bereich prüft alle 15 Sekunden, ob der Server antwortet. Nach zwei Fehlversuchen erscheint ein Hinweis, danach wird alle 3 bis 30 Sekunden neu versucht und automatisch neu geladen.
- Netzwerkwechsel und Aufwachen lösen sofort eine Prüfung aus. Nach mehr als einer Minute Ruhezustand wird neu geladen (abschaltbar).
- Ausgeblendete Bereiche laufen weiter, damit Werte beim Umschalten aktuell sind.
- Jeder Bereich hat einen eigenen Web-Speicher. Das klassische WebFront leert beim ersten Start den Speicher seiner Adresse und würde sonst Einstellungen der anderen löschen.

## Quellen

- [IPSView: Editionen und Lizenz](https://ipsview.brownson.at/?page_id=93)
- [Modul IPSViewConnect](https://github.com/brownson/IPSViewConnect/tree/v6.5)
- [Symcon: Kachel-Visualisierung im Browser](https://www.symcon.de/en/service/documentation/components/tile-visualization/browser)
- [Symcon: Zugriff auf die Kachel-Visualisierung](https://www.symcon.de/en/service/documentation/components/tile-visualization/instance-configuration/security/)
- [Symcon: Sicherheit im WebFront](https://www.symcon.de/en/service/documentation/components/webfront-visualization/web/security/)
- Forum: [Ton auf Clients](https://community.symcon.de/t/129582), [Streams im WebClient](https://community.symcon.de/t/53425)
