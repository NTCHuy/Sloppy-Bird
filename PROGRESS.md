# Sloppy Bird — Development Progress

**Engine:** Godot 4.3 (`Vulkan Mobile` renderer, GDScript)  
**Aesthetic:** Flat-Vector-in-3D (*Sky: Children of the Light* meets *Kurzgesagt* cel-toon silhouettes)

## Completed Milestones

- **Core Architecture & Campaign Locking**
  - Unified single-3D-scene architecture (`scenes/world/planet_stage.tscn` + `scenes/cinema/cinema_director.gd`) seamlessly blending `Z = 0` side-scrolling flight with 3D camera choreography.
  - Strict Act I campaign locking in `autoload/game_state.gd` and `data/story_acts.gd` (with hidden `F12` developer unlock toggle, off by default).
  - Persistent save system (`user://save.json`) tracking unlocked acts, completed chapters, and preferences.

- **Flat-Vector Geometric Bird (`scenes/bird/sloppy_bird.gd`)**
  - Custom procedural cel-toon `ArrayMesh` teardrop body, round head + crest tuft, sharp two-tone triangular beak, unshaded expressive eyes with crisp white specular circles, articulated flat-wedge wings, and a continuous `ImmediateMesh` ribbon trail.
  - Two diegetic visual states: `BARE` (Act I feathers only) and `IASA_SUITED` (gold-foil poncho, compact thruster pack, curved tinted flight visor).

- **Act I — Bare Wings (Playable)**
  - **Chapter 1: Earth — Coastal Cliffs (`earth`)**: Sunlit 3-stop sky gradient shader (`shaders/coastal_sky.gdshader`), turquoise ocean, 3-layer scrolling parallax hill ridges, geometric coastal sea stacks, rotating white wind turbines, and buoyant $9.81\text{ m/s}^2$ flight with 100% hidden HUD.
  - **Chapter 2: Earth — Stratospheric Gale (`earth_gale`)**: Storm indigo/teal sky gradient, slanted rain-streak `GPUParticles3D`, wind-gust ribbons, opposing wind-shear layers, storm wing-tilt physics, and distant IASA facility silhouette.
  - **3D Climax — IASA Aerospace Tower & 5-Beat Cutscene (`20.5s`)**: Dark-slate concrete & steel tower with angled struts, rooftop radar dish, glowing `"IASA"` sign, semi-transparent tinted glass (`alpha = 0.24`), and 2 color-separated flat-vector scientists. Choreographed across 5 beats: Gust Approach -> Glass Impact, Feather Smudge & Balcony Slide -> 3D Wireframe Trajectory Hologram Solve (red to emerald orbit) -> Workbench Suiting Up Montage -> Starry Visor Boot-Up & HUD Reveal unlocking **Act II**.

- **Synthesized Procedural Audio (`autoload/audio_director.gd`)**
  - Self-contained `AudioStreamGenerator` synthesizer: soft filtered wing-whoosh flaps, airspeed-reactive wind rush, Chapter 2 storm rain ambience, comical glass thud + stick-slip squeak, pentatonic chimes, and a warm major-9th harmonic synth chord on visor boot-up.

- **Cloud Android APK Pipeline**
  - `export_presets.cfg` configured for `arm64-v8a` (`Vulkan Mobile`).
  - `.github/workflows/android_apk.yml` pre-imports assets, runs `--check-only`, exports `build/SloppyBird-debug.apk`, and uploads it as a GitHub Actions artifact on push to `main`.

## Upcoming Roadmap

- **Act II — Cradle of Gravity** (Ch. 3 Moon vacuum RCS, Ch. 4 Mars & Dust Devil Colossus, Ch. 5 Venus & Sulfuric Super-Cell) — physics & prototype hooks ready; narrative/visual polish next.
- **Act III — Lords of the Storm** (Ch. 6 Jupiter, Ch. 7 Saturn rings & Cryovolcano Geyser, Ch. 8 Uranus & Neptune) — prototype hooks ready.
- **Act IV — The Golden Plaque**, **Act V — The Stellar Graveyard**, **Final Act — Event Horizon** — locked `COMING SOON` roadmap cards.
