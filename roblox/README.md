# Wackelhausen

Ein Roblox-Spiel mit wackeligen Knollis: jobben, Autos kaufen, Häuser beziehen, Quatsch machen. Eigene Stadt, eigene Figuren, eigener Code.

## Spielen

1. [Roblox Studio](https://create.roblox.com/) auf PC oder Mac installieren.
2. `Wackelhausen.rbxl` herunterladen und doppelklicken.
3. In Studio auf **Play** (F5) drücken.

Mit Freunden: **File → Publish to Roblox**, danach im Creator Dashboard den Zugriff freigeben.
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

- **14 Jobs auf der ganzen Insel:** Pizza, Eis und Pakete liefern, Müll, Äpfel, Holz und Koffer sammeln, Feuer löschen, Blumen gießen, Angeln, Taxi, Bus, Stadtrennen und Inselrallye
- **Eine runde Insel** mit Buchten, geschwungenen Straßen, die über Hügel führen, und einem Serpentinenweg: Innenstadt, Bergland, Wald, Flughafen, Bauernland, Seedorf, Kirmes, Südstrand und eine Leuchtturminsel mit Brücke
- **5 Fahrzeuge** vom Roller (gratis) bis zum Monstertruck
- **6 Häuser**, die Miete bringen und Startpunkt werden
- **6 Hüte**, dazu Haut- und Anzugfarben
- 25 versteckte goldene Enten, Fußball mit Toren, Trampoline, Rutsche, Tag und Nacht

## Ändern

Preise, Löhne, Tempo und Farben stehen in `src/shared/Config.luau`, die Stadt in `src/shared/Welt.luau`.

- `./bauen.sh` baut `Wackelhausen.rbxl` neu (braucht [Rojo](https://rojo.space) und [Lune](https://lune-org.github.io/docs)). Achtung: Das überschreibt Änderungen, die nur in der `.rbxl` stecken.
- `lune run werkzeuge/test.luau` (Zusätze: `-- handy` für die Touch-Ansicht, `-- jobs` oder `-- rest` für einen Teil) spielt Jobs, Käufe und Fahrzeuge gegen eine nachgebaute Engine durch. Physik prüft das nicht.
