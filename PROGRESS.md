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
  - **Dual-APK Cloud CI (`.github/workflows/android_apk.yml`, `export_presets.cfg`)**: Configured side-by-side `Android Normal` (`com.ntchuy.sloppybird`, release) and `Android Debug` (`com.ntchuy.sloppybird.debug`, debug) `arm64-v8a` presets and CI artifact uploads.

- **Act II — Cradle of Gravity (Playable)**
  - **Diegetic IASA Visor HUD (`ui/hud.gd`) & Ghost Trajectory Arc (`scenes/world/planet_stage.gd`)**: Active from Chapter 3 onward with `IASA_SUITED` gear (gold-foil poncho, curved visor, RCS thruster pack), displaying Planet Name, Gravity ($g$), Weight (`10 kg` bird), Pressure (`atm`), dynamic Heat bar (cyan → amber → crimson), and a ~`0.43s` 12-dot predictive Ghost Trajectory Arc.
  - **Chapter 3: Moon (`moon`)**: Vacuum $1.62\text{ m/s}^2$, $0\text{ atm}$ flight with cold-gas RCS nitrogen thruster puffs conserving horizontal momentum, steady tucked vacuum wings, pitch-black starfield with glowing flat-vector Earth overhead, cratered lunar parallax ridges, and faceted lunar basalt spire obstacles.
  - **Chapter 4: Mars (`mars`)**: Thin $0.006\text{ atm}$ $\text{CO}_2$ ($3.72\text{ m/s}^2$) rhythmic flight with canyon dust gusts, Olympus Mons horizon silhouette, layered rust-red canyon mesas, sandstone mesa obstacles, and the Dust Devil Colossus boss.
  - **Chapter 5: Venus (`venus`)**: Dense $92\text{ atm}$ ($8.87\text{ m/s}^2$) buoyant drag flight with slow terminal velocity, convective dive-heat buildup in lower layers & cooling in upper cloud strata, golden sulfuric cloud-sea parallax vistas, obsidian sulfuric column obstacles, and the Sulfuric Super-Cell boss.
  - **3D Interplanetary Launch, Lunar Retro-Descent & Re-Entry Burn (`scenes/cinema/cinema_director.gd`)**: Smooth cubic 3D orbital escape & interplanetary transit with Hold-to-Skip, cold-gas retro-thruster descent onto the Moon, and tapered GLSL compression plasma cone re-entry burns (sunset-orange on Mars, intense white-amber on Venus).
  - **JARVIS / Iron Man Curved Holographic Visor (`ui/hud.gd`, `shaders/visor_vignette.gdshader`)**: Replaced opaque corner HUD boxes with a peripheral curved holographic frame, heat-reactive cyan-to-amber vignette, damped-spring focal-zone curved Thermal/Hull arcs behind the bird (`g | WT | atm`), target-lock brackets, and 0.8s boss projectile telegraph lines.
  - **Mars & Venus Boss Rebalance (`scenes/world/boss_entity.gd`)**: Anchored Dust Devil Colossus and Sulfuric Super-Cell at ~82%–85% viewport width, reduced projectile speeds by ~45%, capped concurrent hazards to 1–2 with wide vertical dodge gaps, and added 0.8s visual wind-up telegraphs.
  - **Mobile Performance Optimization (`planet_stage.gd`, `sloppy_bird.gd`, `settings_manager.gd`)**: Replaced per-frame ribbon/ghost mesh rebuilds with pooled `MultiMeshInstance3D` draw calls, cached shared Act II obstacle and boss meshes/materials, disabled real-time directional shadows on Low/Medium presets and mobile, removed redundant Act II full-screen alpha overdraw, and capped `GPUParticles3D` counts.
  - **Fluid Aerodynamic Wakes, `ARMORED_EVA` Suit & Inter-Act Space Transitions**: Dual density-scaled wingtip vortex wake ribbons (`sloppy_bird.gd`) in atmospheres + inertial RCS/ion plumes in vacuum, thin brushed-metal & gold-alloy `ARMORED_EVA` armor plates, ~5.6s 3D deep-space inter-act transitions with fading Act typography (`cinema_director.gd`, `hud.gd`), rebalanced ~12–15s Venus thermal buildup, 14–16 obstacle normal pacing, and a release-stripped `DebugOverlay` (`ui/debug_overlay.gd`).
  - **Power-Up Clarity, Gyroscope Gimbal & Focal Visor Badges (`ui/hud.gd`, `sloppy_bird.gd`, `planet_stage.gd`)**: Docked depleting power-up badges (`GYRO • WIND LOCK`, `AEROGEL • HEAT SHIELD`, `ION BOOST • +LIFT`) directly below the focal telemetry readout with 1.6s pickup callouts above the visor arc; upgraded Gyroscope Stabilizer to nullify 100% of wind/gusts/vortex suction and render a horizon-locked cyan holographic gimbal ring with `"WIND DEFLECTED"` ripples; added color-coded holographic pickup rings with central `Label3D` emblems (`GYRO`, `SHIELD`, `ION`, `REPAIR`).
  - **Bi-Directional Thermal Physics & 12s Aerogel Lock (`data/planets.gd`, `sloppy_bird.gd`, `planet_stage.gd`, `ui/hud.gd`)**: Removed false subsonic friction burning (plasma shader reserved strictly for 3D re-entry cutscenes); added neutral equilibrium on Earth/Moon/Mars, ~20s ambient heat buildup on Venus (`HEAT`), and ~22–25s ambient cryo freeze on Saturn/Uranus/Neptune (`CRYO`), with `3.5s` saturation hull drain at 100%; guaranteed Aerogel Thermal Shield spawns on thermal worlds that reset the gauge to `0%` and lock insulation for `12s` with polarity-aware visor HUD feedback.

- **Act III — Lords of the Storm (Playable: Ch. 6 – Ch. 8)**
  - **Act II → Act III Deep-Space Transit (`scenes/cinema/cinema_director.gd`, `scenes/world/planet_stage.gd`, `scenes/bird/sloppy_bird.gd`)**: Clearing Venus automatically launches Sloppy Bird (wearing `ARMORED_EVA` metal armor with subtle inner-planet heat-scorch wear) past sunlit 3D Jupiter and its 4 Galilean moons (Io, Europa, Ganymede, Callisto) with fading `"ACT III / LORDS OF THE STORM"` typography (`1.8s / 2.0s / 1.2s`) into an incandescent upper-cloud entry dive.
  - **Chapter 6: Jupiter (`jupiter`)**: Heavy $24.79\text{ m/s}^2$ gravity (`WT: 25.3 kg`) in dense $\text{H}_2/\text{He}$, layered ochre/cream/rust cloud belts with distant lightning flashes, alternating directional jet-stream wind ribbons (Eastward tailwind above, Westward headwind below), cached storm-anvil obstacles, and the rebalanced **Great Red Spot Leviathan** firing telegraphed lightning-plasma bolts.
  - **Chapter 7: Saturn (`saturn`)**: Moderate $10.44\text{ m/s}^2$ gravity with `24s` Cryo-Cold ambient stress (requiring regular **Aerogel Cryo Shields**), pale-gold cloud belts with sweeping diagonal sunlit ice rings and shadow bands, tumbling crystalline ice-ring fragment obstacles, and the **Cryovolcano Geyser** firing telegraphed vertical Enceladus ice plumes.
  - **Chapter 8: The Ice Giants — Uranus & Neptune (`uranus` → `neptune`)**: Two-stage scenic & gravitational shift (`8.69 → 11.15 m/s²`, `-220°C` deep Cryo stress with regular **Aerogel Cryo Shields** and **Gyroscope Stabilizers**): serene pale-cyan Uranus methane haze with a steeply tilted ring arc and slanted magnetic crosswinds, transitioning mid-chapter via a 3D orbital skim into Neptune's deep cobalt-sapphire twilight with a tiny pinpoint Sun, bright white companion cirrus streaks, and scaled `2,100 km/h` supersonic jet streams.
  - **Neptune Boss — Great Dark Spot Vortex (`scenes/world/boss_entity.gd`)**: Deep-indigo vortex surrounded by white companion cirrus clouds anchored at 82% screen width, cycling through 3 telegraphed phases (`0.8s` visor target-lock lines): periodic low-pressure vortex pulls (counterable with flaps or `GYRO • WIND LOCK`), staggered hail-diamond volleys, and narrow wind-shear corridors.
  - **Act III Finale — IASA-Voyager & Act IV Cliffhanger (`cinema_director.gd`, `planet_stage.gd`, `ui/title_screen.gd`)**: Breaking free of Neptune's gravity well toward the gleaming **IASA-Voyager** autonomous star-skiff (with its Golden Plaque), fading in `"ACT IV — THE GOLDEN PLAQUE"` (`COMING SOON`) and unlocking the Act IV preview card on Chapter Select.

## Upcoming Roadmap

- **Act IV — The Golden Plaque**, **Act V — The Stellar Graveyard**, **Final Act — Event Horizon** — locked `COMING SOON` roadmap cards.
