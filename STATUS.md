# STATUS – Arena Shooter (M-Shooter)

Stand 2026-12-15. Seit der Übergabe wurden Ego-Animationen und Trefferanzeige überarbeitet. Neon Foundry hat eigene Stahlplatten, Sektoren und räumliche Maschinengeräusche mit synchronen Effekten. Robo-Gore ist im Haupt- und Pausenmenü dreistufig einstellbar. Auf Voll entstehen elf Teile mit Funken und Ölspuren.
Ausführliche Doku: `README.md` (Features, Steuerung, Bauanleitungen), `ROADMAP.md` (Plan mit ✅-Status), `CHANGES.md` (Änderungsrunden 1–27, ältere Runden).
Projektsprache in Code-Kommentaren, Commits und Doku: **Deutsch** (Commit-Nachrichten ohne Umlaute, z. B. „Oel“, „fuer“).

---

## 1. Zweck

Schneller 3D-Arena-Shooter im Stil von Quake 3 und Unreal Tournament, Singleplayer gegen Bots plus LAN-Multiplayer.
Kern: Bewegung mit hoher Skill-Decke (Strafe-Jump/CPMA, Bunnyhop, Doppelsprung, UT-Dodge, Rocket-Jump), sieben Waffen mit klaren Rollen, Item-Kontrolle (Quad, Mega Health, Rüstung), Bots, die sich wie Spieler verhalten, „Neon-Brutalism“-Look.
Modi: Deathmatch, Team Deathmatch, Capture the Flag, Duell, Instagib. Bis 16 Spieler je nach Map. Online-Multiplayer ist **kein** Ziel.

## 2. Stack und Abhängigkeiten

| Teil | Was |
|---|---|
| Engine | **Godot 4.7.2 stable** (Windows-EXE liegt im Projektordner, per `.gitignore` nicht im Git) |
| Sprache | **GDScript** (Spiel, Tests, Level-Build); **Python 3** + numpy für Generatoren in `tools/` |
| Physik | **Jolt Physics**, 120 Physik-Ticks/s mit Physik-Interpolation |
| Netz | Godots High-Level-Multiplayer (ENet), host-autoritativ, LAN-Suche per UDP-Broadcast |
| Addon | `addons/func_godot` (2025.12, MIT): Quake-`.map` → Godot-Geometrie mit Kollision |
| Autoloads | `GameManager` (`scripts/game_manager.gd`), `Net` (`scripts/net/net.gd`) |
| Startszene | `scenes/menu/main_menu.tscn` |
| Assets | Quaternius Universal Animation Library + Sci-Fi Guns (CC0), Kenney-Sounds (CC0), Ego-Arme von DJMaesen (**CC BY 4.0**, Credit nötig, siehe `assets/characters/Arm/LICENSE_arms.txt`), eigene Sounds/Ansager in `assets/sounds/custom` bzw. `assets/sounds/new` |
| Optional | TrenchBroom (Spiel „Generic“) zum Handbearbeiten der `.map`-Dateien |

Kein Test-Framework (GUT/gdUnit4): Tests sind eigene `SceneTree`-Skripte mit `check()`-Funktion und Exit-Code.

## 3. Starten, bauen, testen

Alle Befehle aus dem Projektordner. `GODOT` = `Godot_v4.7.2-stable_win64_console.exe` (Konsolen-Variante, damit Ausgabe und Exit-Code ankommen).

**Spielen / Editor:**
```
Godot_v4.7.2-stable_win64.exe --path .            # Spiel starten
Godot_v4.7.2-stable_win64.exe --path . -e         # Editor
```
Nach frischem Klon oder neuen Assets einmal importieren: `GODOT --headless --path . --import`

**Tests** (Exit-Code 0 = alles bestanden, jede Prüfung druckt `PASS`/`FAIL`):
```
GODOT --headless --path . -s res://tests/smoke_test.gd         # Kampf, Pickups, Tod, Respawn, Pause, Einstellungen, HUD, Bots
GODOT --headless --path . -s res://tests/match_test.gd         # Countdown, Limits, Siegerbildschirm, Instagib, Kopftreffer
GODOT --headless --path . -s res://tests/movement_test.gd      # Dodge, Kamera-Feedback, Waffenwechsel, Zoom
GODOT --headless --path . -s res://tests/neon_foundry_test.gd  # Begehbarkeit Neon Foundry
GODOT --headless --path . -s res://tests/orbital_void_test.gd  # Orbital Void
GODOT --headless --path . -s res://tests/maps_test.gd          # alle Baukasten-Maps: Spawns, Bot-Wege, CTF, Musik
GODOT --headless --path . -s res://tests/net_test.gd           # LAN: startet selbst einen zweiten Prozess als Client
```
Achtung `smoke_test.gd`: Klassen wie `Bot`/`Player` dort nicht direkt per Klassennamen nennen, sonst kompilieren sie vor dem Autoload `GameManager` und der Test bricht ab.

**Windows-Export** (braucht Export-Vorlagen 4.7.2 unter `%APPDATA%\Godot\export_templates\4.7.2.stable`):
```
GODOT --headless --path . --export-release "Windows" build/windows/ArenaShooter.exe
```
Version steht in `project.godot` (`application/config/version`, aktuell 0.9.0) **und** in `export_presets.cfg` (`file_version`/`product_version`) – beide anpassen.

**Maps erzeugen:**
- Außer Neon Foundry erhalten die sieben Arenen beim Laden ihre Optik und Umgebungsgeräusche über `scripts/levels/scenery.gd` nach dem Navmesh-Bau. Die Kennzahlen in `THEMES` gehören zu `space_sky.gdshader` und `arena_grid.gdshader`. Klangschleifen mit `python tools/make_sounds.py --only ambient_sky_yard` usw. erzeugen. Vorschau im laufenden Spiel.
- Baukasten-Maps: `python tools/maps/<map>.py` → schreibt `maps/<map>.map` + `levels/<map>_template.tscn` und baut über Godot `levels/<map>.tscn` (ruft `tools/build_level.gd` selbst auf). Bibliothek: `tools/mapkit.py`.
- Neon Foundry (älterer Weg): `python tools/generate_neon_foundry.py`, `python tools/make_neon_foundry_scene.py`, dann `GODOT --headless --path . -s res://tools/build_level.gd -- res://levels/neon_foundry_template.tscn res://levels/neon_foundry.tscn`.
- Orbital Void: `tools/make_orbital_void_scene.gd` (GDScript statt `.map`).
- Generierte `levels/*.tscn` nie von Hand ändern, sondern Generator anpassen und neu bauen.

**Weitere Generatoren:** `tools/make_sounds.py` (Sounds/Musik/Ansager), `tools/import_custom_sounds.py` (eigene WAVs aus `assets/sounds/new` übernehmen), `tools/import_kenney.py`, `tools/make_weapon_models.py`, `tools/make_map_materials.py`, `tools/strip_arms.py` (Arm-Modell verkleinern), `tools/map_preview.gd`.

## 4. Ordnerstruktur

| Ordner | Inhalt |
|---|---|
| `scripts/` | Spiellogik. Groß: `game_manager.gd` (Match, Modi, Punkte, Spawns, Ansagen, ~850 Z.), `bot.gd` (Utility-KI, ~1200 Z.), `player.gd`, `weapon_manager.gd`, `weapon_base.gd`, `sound_generator.gd` (prozeduraler Fallback-Sound) |
| `scripts/components/` | `movement_controller.gd` (gesamte Bewegungsphysik aus Eingabewerten), `health_component.gd`, `powerup_component.gd`, `bot_arsenal.gd` (Bot-Waffen), `camera_feedback.gd`, `view_hands.gd` (Ego-Arme, IK), `viewmodel_tuner.gd` (F4-Editor) |
| `scripts/net/net.gd` | LAN: Host/Client, Lobby, Synchronisierung, Paketprüfung |
| `scripts/modes/` | CTF (Flagge, Manager) |
| `scripts/weapons/`, `items/`, `effects/`, `props/`, `levels/`, `ui/`, `menu/` | Waffen und Projektile; Pickups, Jump-Pads, Teleporter; Effekte (Öl, Decals, Tracer, Voxel); zerstörbare Objekte; Arena-Setup, Schadens-/Void-/Hall-Zonen, Werkstatt; HUD, Fadenkreuz, Pause, Matchende; Hauptmenü |
| `scenes/` | `.tscn` zu den Skripten (Spieler, Bot, Waffen, Items, UI, Effekte, Props) |
| `levels/` | Spielbare Maps (`*.tscn`) + `*_template.tscn` (Eingabe für den Build) + `workshop.tscn` (Waffen-Werkstatt) |
| `maps/` | Quake-`.map`-Quellen (generiert, in TrenchBroom öffnenbar) |
| `resources/` | `weapons/*.tres` (WeaponData: Schaden, Feuerrate, Munition), `map/`, `viewmodel.cfg` (Waffen-/Armlage pro Waffe, F6 im Viewmodel-Editor speichert hierhin) |
| `assets/` | Modelle, Charaktere, Shader (`neon_edges`, `crt_overlay`, `rim_hologram`, …), Map-Materialien/-Texturen, Partikel, Sounds, Musik |
| `tests/` | Headless-Tests (siehe oben) |
| `tools/` | Python-/GDScript-Generatoren und Level-Build, `tools/maps/` = Map-Skripte |
| `addons/func_godot/` | Fremd-Addon, nicht ändern |

Kollisions-Layer sind benannt (`project.godot` → `layer_names`) und als Konstanten in `scripts/layers.gd` – keine Zahlen-Masken im Code.

## 5. Was gemacht wurde (Kurzchronik mit Gründen)

1. **Prototyp → Fundament (Phase 0):** Git, 120 Hz + Physik-Interpolation (Strafe-Jumping braucht hohen Takt), Jolt (stabiler an Kanten/Rampen), `WeaponData`-Resources statt Index-Arrays (neue Waffen brachen sonst Pickups), `DamageInfo`-Klasse (Killfeed, Ansager, Statistik, Netz brauchen alle dieselben Trefferdaten), `player.gd` aufgeteilt in MovementController/HealthComponent/HUD-Szene. **Warum MovementController nur mit Eingabewerten arbeitet:** Vorbereitung für LAN und Bot-Bewegung.
2. **Movement (Phase 1):** CPMA-Luftsteuerung, UT-Dodge/Wall-Dodge, Jump-Pads/Teleporter mit `NavigationLink3D` für Bots, Step-Up/Rampen-Slide, Fallschaden, Kamera-Feedback, F3-Debug.
3. **Waffen (Phase 2):** 7 Waffen (MG, Shotgun, Plasma, Raketen, Lightning, Railgun, Shock Rifle mit Combo). Start nur mit MG + Shotgun, alles andere liegt auf der Map, Railgun immer am höchsten Punkt, MG/Shotgun liegen **nirgends** (bewusst wie Q3/UT). Pools für Funken/Tracer/Decals.
4. **Look (Phase 3):** Neon-Brutalism per Post-Process-Kantenshader (neue Geometrie bekommt den Look automatisch), AgX/Bloom/SSAO/Nebel, SDFGI nur auf Ultra. Maps per func_godot; danach **Map-Baukasten** (`tools/mapkit.py`), damit eine Map Stunden statt Tage dauert. Maps: Neon Foundry, Orbital Void, Sky Yard, Duck 17, Twin Spires, Camp Ground, Nova Complex (16 Spieler), Testarena.
5. **Audio (Phase 4):** Reihenfolge der Quellen: eigene Sounds (`custom/`) > Kenney > Python-Synthese > `SoundGenerator`-Fallback zur Laufzeit. Busse Master/SFX/Music/Announcer ohne Zusatzhall oder Musik-Tiefpass. Musik pro Map (`assets/sounds/music/<map>.wav`, Menü `menu.wav`, sonst `arena_loop.wav`), Loops mit 3-s-Überblendung.
6. **Bots (Phase 5):** Utility-AI (`Bot.utility_scores`) statt fester Zustandsmaschine, alle Waffen mit Vorhalt, Item-Timing, Persönlichkeiten und Chat. Später: Bots jagen statt zu warten, Festhäng-Erkennung, Hüpfen über Kanten, Navmesh-Stufenhöhe 0,3 m (sonst seitlich auf Rampen geschickt).
7. **Modi/UI (Phase 6/7):** DM mit Limits, TDM, CTF (automatische Basen, Bot-Rollen), Duell, Instagib; modernes HUD, Trefferrichtung, Fadenkreuz-Editor, Grafik-Presets, Fenstermodus/Auflösung, Tastenbelegung (`user://settings.cfg`). UI skaliert per `canvas_items`/`expand`.
8. **LAN (Phase 8):** **Entscheidung:** Jeder Rechner simuliert seinen eigenen Spieler (keine Eingabe-Kommandos, kein Umbau nötig), **Schaden, Tod, Items, Punkte, Zerstörung entscheidet nur der Host**. Gegner werden interpoliert. Bots laufen nur auf dem Host. Host prüft Gast-Pakete (Länge, Typen, NaN, Waffenbesitz, kein negativer Fallschaden).
9. **Ego-Ansicht:** Animierte Arme (DJMaesen, nur Modell übernommen, Texturen verkleinert: 4 MB statt 256 MB), linke Hand per `TwoBoneIK3D`, Lage pro Waffe im Viewmodel-Editor (F4) bzw. der Waffen-Werkstatt, `z_clip_scale`, damit die Waffe nicht in Wände taucht.
10. **Robo-Gore, zerstörbare Objekte, Einschusslöcher, Nebel-Volumen** (zuletzt), danach zwei Audit-Runden mit Fixes (Host-Absturz bei Neustart, LAN-Munition, Quad-Drop im LAN u. a.).

## 6. Verworfen / hat nicht funktioniert

- **LightmapGI/VoxelGI backen headless:** geht nicht (VoxelGI-Daten bleiben ohne Fenster leer, Lightmaps nur im Editor). Stattdessen SDFGI auf Ultra.
- **SSR:** bewusst weggelassen (Kosten/Nutzen beim Neon-Look).
- **Prozedurale 8-Bit-Sounds als Hauptquelle:** ersetzt durch Samples; `SoundGenerator` bleibt nur als Fallback.
- **Eigene Neon-Waffenmodelle per Generator** (`make_weapon_models.py`): ersetzt durch Quaternius Sci-Fi Guns; **Einzel-Hand mit einzeln einstellbaren Fingergliedern** (`hand.glb`): ersetzt durch animierte Arme.
- **Feste 4-Zustands-Maschine der Bots:** ersetzt durch Utility-AI (README beschreibt teils noch die alte Zustandsmaschine).
- **Bot-Tod als Würfel-Zerfall:** ersetzt durch Zerlegen in Kopf/Rumpf/Arme/Beine (Robo-Gore).
- **Bots ohne Ragdoll-Knochen-Kosten:** 77 Physik-Knochen folgten ständig dem Skelett → Ragdoll entsteht jetzt erst beim Tod.
- **Lag-Compensation, dedizierter Server, Online-Play:** im LAN unnötig, nicht geplant.
- **Echte Treppen mit Kollision:** Spieler/Bots stiegen keine Stufen → in Neon Foundry sichtbare Stufen ohne Kollision + unsichtbare Rampe (`clip`). Step-Up existiert inzwischen trotzdem.
- **Arm-Rohmodell `arm_export.fbx`** (167 MB) liegt nicht im Git (GitHub-Limit 100 MB).
- Branch `backup/local-orbital-void`: alter lokaler Stand, inhaltlich längst in `main` (Commit `3683c25`). Kann gelöscht werden, wenn der Nutzer zustimmt.

## 7. Offene Probleme und nächste Schritte

Alle sieben Ego-Modelle werden mit `tools/make_flux.gd` erzeugt. In `scripts/weapon_manager.gd` stellt `USE_FLUX = false` die bisherigen Modelle samt Graphit-Optik wieder her. Handpositionen bleiben in `resources/viewmodel.cfg`.

**Sofort beachten:**
- Der Windows-Export enthält die versionierten Handpositionen aus `resources/viewmodel.cfg`.
- 318 Prüfungen in sieben Tests bestanden. Tests beenden über GameManager.quit_game(exit_code), damit laufende Sounds freigegeben werden. Im letzten ausführlichen Lauf keine offenen Ressourcen beim Beenden. Headless-Materialmeldungen und Navmesh-Rundungswarnung getrennt prüfen.
- Neon Foundry hat zwei zerstörbare Lichttafeln und zwei Kisten. Explosionen zeigen Rauch und Funken, ab Grafikstufe Hoch bei aktiven Kameraeffekten auch Hitzeflimmern. GPU-Median bei 1280 × 720 ohne Bots auf RTX 4070 Laptop im Testausschnitt 2,36 ms ohne und 3,30 ms mit überlappenden Explosionen. Messung im vollen Match offen.
- `README.md` ist teilweise veraltet (Projektstruktur nennt Ordner `Booter/`, nur 3 Waffen/alte Szenen, Bot-Zustandsmaschine statt Utility-AI, Würfel-Gib, „Nächste Schritte“ längst erledigt, Quad-Drop „nicht im Netzspiel“ gilt seit `1deaecc` nicht mehr). `CHANGES.md` endet bei Runde 27; neuere Änderungen stehen nur in den Commit-Nachrichten.

**Offen laut Roadmap:**
- 5.4 Bots: Seitliches Ausweichen mit Wand- und Bodenprüfung umgesetzt. Weitere Sprungtechniken offen.
- 6.1 Warmup-Phase vor dem Match.
- 6.3 weitere Power-ups (Red Armor, Shield Belt, Invisibility).
- 7.4 Gamepad-Unterstützung, FPS-Limit.
- 7.5 Hauptmenü mit 3D-Hintergrund (Kamerafahrt).
- 8.3 Lag-Ausgleich bei Treffern (im LAN kaum spürbar).
- 9.1 GPU-Profiling, Occlusion Culling (muss im Editor gebacken werden), LODs; Ziel 144+ FPS.
- 9.2 Linux-Export.
- 9.3 Unit-Tests für Schadensberechnung/Movement mit GUT oder gdUnit4 (bisher nur eigene Integrationstests).
- 9.4 itch.io-Seite / Steam-Playtest.
- Designfrage aus früheren Runden: Raketen-Direkttreffer + Explosion ergeben bis ~150 Schaden.

**Arbeitsweise, die sich bewährt hat:**
- Kleine Commits pro Feature, deutsche Commit-Nachricht ohne Umlaute, Stichpunkte im Body; jede Änderung mit Test (`check(...)` im passenden `tests/*.gd`).
- Maps nur über die Generatoren ändern und neu bauen, dann `maps_test.gd` laufen lassen.
- LAN-Änderungen: Host bleibt die einzige Instanz, die Spielzustand ändert; Gast-Daten am Host prüfen; `net_test.gd` laufen lassen.
- `addons/` und generierte Dateien (`levels/*.tscn`, `maps/*.map`, `assets/sounds/*.wav` aus Generatoren) nicht von Hand editieren.
