# Testprotokoll (27.12.2026, macOS 27.3.1)

## Geprüft

**Unit-Tests** (`./build.sh --test`): 19 Tests zu Adressen, Pfaden, Anmeldeskript, Layout, Listen und Fehlertexten.

**Öffentliche Symcon-Demo (Version 9.1), ohne Schaltvorgänge:**
- IPSView, Kacheln und WebFront laden, einzeln und zu dritt nebeneinander
- Wert in IPSView aktualisiert sich live (Luftfeuchte 44 → 45 %)
- Mausklick wechselt die Seite innerhalb einer IPSView-View
- Tabwechsel ohne Neuladen, Trennlinie ziehen, nebeneinander und übereinander
- Fenster von 700 × 480 bis Vollbild auf 3840 × 2130
- Listen der Views und Visualisierungen abrufen

**Lokaler Testserver** (mit dem echten IPSView WebClient 6.5.21 und den echten Symcon-Seiten):
- Gespeichertes Passwort kommt bei allen drei Clients richtig an, auch mit Sonderzeichen
- Kein Passwort in Anfrageadressen oder Referer, auch nicht nach Neuladen durch die Seite
- Passwörter, Ansicht, Teilung und Vollbild überstehen einen Neustart
- Server fällt aus: Hinweis erscheint. Server kehrt zurück: Seite lädt von selbst neu
- WebView-Elemente in IPSView: Anzeige trotz Einbettungsverbot, Anmelde-Cookie, Klick, Größenänderung, Seitenwechsel und zurück, neu verbinden
- WebView-Adresse ändert sich im Betrieb, Link für neues Fenster geht in den Browser, nicht erreichbare Webseite zeigt einen Hinweis
- Nicht erreichbarer Server, selbst erstelltes Zertifikat samt Freigabe, HTTP-Anmeldung

## Nicht eigens getestet

Neu in 1.0 und bisher nur gebaut: Schutz bei wiederholten Abstürzen, Vertrauen für Zertifikate widerrufen, Downloads und Datei-Auswahl in WebView-Elementen, Umleitung ohne Zugangsdaten.

## Nur mit deinem Symcon-System möglich

- [ ] Deine IPSView-View: Aussehen im Vergleich zur Mac-App, Diagramme, HTML-Boxen, Kamerabilder, Pop-ups
- [ ] WebView-Elemente: einmal anmelden (z. B. an einem Energieportal), App neu starten, Anmeldung noch vorhanden?
- [ ] Anmeldung mit deinen echten Passwörtern an allen drei Visualisierungen
- [ ] Schalten: Licht, Rollladen oder Ähnliches in jedem Bereich betätigen und die Rückmeldung in den anderen beobachten
- [ ] Symcon-Dienst neu starten: Hinweis und automatisches Neuverbinden
- [ ] Mac länger als eine Minute schlafen lassen: Werte sind danach aktuell
- [ ] Falls genutzt: Symcon Connect, eigenes https-Zertifikat, Reverse Proxy, Anmeldung mit Benutzerkonto
- [ ] Dauerbetrieb über mehrere Tage
