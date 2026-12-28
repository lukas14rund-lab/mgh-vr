# Wackelhausen

Ein Roblox-Spiel mit wackeligen Knollis: jobben, Autos kaufen, Häuser beziehen, Quatsch machen. Eigene Stadt, eigene Figuren, eigener Code.

## Spielen

1. [Roblox Studio](https://create.roblox.com/) auf PC oder Mac installieren.
2. `Wackelhausen.rbxl` herunterladen und doppelklicken.
3. In Studio auf **Play** (F5) drücken.

### Mit Freunden spielen

1. In Studio **File → Publish to Roblox** wählen und dem Spiel einen Namen geben.
2. Im [Creator Dashboard](https://create.roblox.com/dashboard/creations) das Spiel öffnen und dort die Zielgruppe bzw. den Zugriff auf Freunde oder öffentlich stellen.
3. Dort lässt sich auch einstellen, wie viele Spieler auf einen Server passen.
4. Den Link des Spiels an Freunde schicken. Wer auf demselben Server ist, spielt zusammen.

Ohne Veröffentlichen testen: in Studio im Reiter **Test** einen lokalen Server mit 2 Spielern starten.

Spielstände werden erst im veröffentlichten Spiel gespeichert. Zum Testen in Studio:
**Game Settings → Security → Enable Studio Access to API Services**.

## Steuerung

| | PC | Controller | Handy |
|---|---|---|---|
| Greifen / ablegen | Linksklick oder F | R1 | ✋ |
| Werfen | Q | L1 | 💨 |
| Umfallen / aufstehen | R | B | 🤸 |
| Reden, kaufen, einsteigen | E | X | Knopf antippen |
| Aussteigen | Leertaste | A | Springen |

Fahrzeuge, Kleidung, Zuhause und Hilfe liegen auf den Tasten 1 bis 4. **M** öffnet die große Karte (Mausrad zoomt, Ziehen verschiebt, auf dem Handy mit den Fingern), die kleine ist unten links. Alle Tasten stehen im Spiel unten in einer Leiste und lassen sich auch anklicken.

## Was es gibt

- **14 Jobs auf der ganzen Insel:** Pizza, Kakao und Pakete liefern, Müll, Äpfel, Holz und Koffer sammeln, Feuer löschen, Blumen gießen, Angeln, Taxi, Bus, Stadtrennen und Inselrallye
- **Eine runde Insel** mit Buchten, geschwungenen Straßen, die über Hügel führen, und einem Serpentinenweg: Innenstadt, Bergland, Wald, Flughafen, Bauernland, Seedorf, Kirmes, Südstrand und eine Leuchtturminsel mit Brücke
- **Winter:** Schnee, zugefrorene Seen, Schneefall, Schneemänner und Lichterketten
- **Winterinsel** im Osten: 100 Studs hoher Berg mit Straße bis zum Gipfel, Rodelbahn, Weihnachtsmarkt und Eissee
- **Klappbrücke** zur Winterinsel: geht regelmäßig oder am Schaltkasten (E) auf, lässt ein Schiff durch und wieder zu
- **Zipline** vom Gipfel über das Meer auf ein Hochhaus in der Stadt und weiter zur Pizzeria
- **5 Fahrzeuge** vom Roller (gratis) bis zum Monstertruck
- **Fliegender Weihnachtsschlitten** für 199 Robux (Game-Pass): Leertaste steigt, Shift sinkt, X steigt aus
- **Verkehr:** 30 Bot-Autos fahren auf den Straßen. Davorstellen, dann halten sie an; mit E den Fahrer rausziehen und selbst fahren
- **45 Garagen** mit Autos zum Klauen
- Liegt dein Auto auf dem Dach, dreht es sich nach 5 Sekunden von selbst um
- Spieler, Bewohner und Passanten sind fest, man läuft nicht durch sie hindurch
- Straßen, Kurven und Kreuzungen gehen ohne Lücken ineinander über und haben keine Kanten
- Gehwege ohne Bordstein an den Landstraßen, mit sanftem Übergang zur Wiese: Man kann überall runter- und rauffahren
- Eine unsichtbare Grenze rund um beide Inseln; dazwischen kann der Schlitten frei fliegen
- **6 Häuser**, die Miete bringen und Startpunkt werden
- **6 Hüte**, dazu 16 Farben für die Figur
- 25 versteckte goldene Enten, Fußball mit Toren, Trampoline, Rutsche, Tag und Nacht

## Owner-Menü

Wer das Spiel veröffentlicht hat, bekommt „👑 OWNER“ über dem Namen und oben neben dem Chat den Knopf **👑 Mod**: Geld geben, fliegen, Fahrzeuge rufen, hinbeamen, Mitspieler verwalten, Uhrzeit. Der Server prüft das über die Konto-Nummer des Besitzers (`src/server/Besitzer.luau`), andere Spieler kommen nicht heran. In einer noch nicht veröffentlichten Datei hat man das Menü in Studio immer.

## Schlitten für Robux verkaufen

1. Das Spiel veröffentlichen (siehe oben).
2. Im [Creator Dashboard](https://create.roblox.com/dashboard/creations) das Spiel öffnen, unter **Monetization → Passes** einen Pass anlegen, zum Verkauf freigeben und den Preis auf 199 stellen.
3. Die Nummer des Passes in `src/shared/Config.luau` beim Schlitten als `passId` eintragen, neu bauen und wieder veröffentlichen.

Solange `passId` 0 ist, kann niemand den Schlitten kaufen. In Studio lässt er sich dann kostenlos probefliegen.

## Ändern

Preise, Löhne, Tempo und Farben stehen in `src/shared/Config.luau`, die Stadt in `src/shared/Welt.luau`.

- `./bauen.sh` baut `Wackelhausen.rbxl` neu (braucht [Rojo](https://rojo.space) und [Lune](https://lune-org.github.io/docs)). Achtung: Das überschreibt Änderungen, die nur in der `.rbxl` stecken.
- `lune run werkzeuge/test.luau` (Zusätze: `-- handy` für die Touch-Ansicht, `-- jobs` oder `-- rest` für einen Teil) spielt Jobs, Käufe und Fahrzeuge gegen eine nachgebaute Engine durch. Physik prüft das nicht.
