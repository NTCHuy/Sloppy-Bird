# Sloppy Bird

[![Release](https://img.shields.io/github/v/release/ntchuy/sloppy-bird?color=4CE8FF&label=Release)](https://github.com/ntchuy/sloppy-bird/releases)
[![License: MIT](https://img.shields.io/badge/License-MIT-F5B841.svg)](LICENSE)
[![Godot 4.3](https://img.shields.io/badge/Godot-4.3%20(Vulkan%20Mobile)-478CBF?logo=godot-engine&logoColor=white)](https://godotengine.org/)

An educational Solar System flight adventure built in **Godot 4.3** (GDScript), blending vibrant flat-vector-in-3D cel-toon visuals, wordless *Sky: Children of the Light*-inspired emotional storytelling, true planetary physics, and procedural synthesized audio.

- **Play in Browser (GitHub Pages):** https://ntchuy.github.io/Sloppy-Bird/
- **Download Binaries (Android APK, Windows, Linux):** https://github.com/ntchuy/sloppy-bird/releases

---

## Screenshots

![3D Winter Approach — Sloppy Bird](docs/screenshots/01_snow_3d_approach.png)
*3D Story Prologue tracking Sloppy Bird through falling winter snow toward the coastal obstacles and the `'13` roadside billboard.*

| | |
| :---: | :---: |
| ![Supersonic Mach 1](docs/screenshots/02_supersonic_mach1.png)<br>*Rare IASA Full Suit breaking Mach 1 with Prandtl-Glauert vapor cone & SpaceX telemetry* | ![Freeplay Rain Skyline](docs/screenshots/03_freeplay_rain_skyline.png)<br>*Earth Freeplay bare flight through a Rain Squall over the Metropolitan skyline* |
| ![IASA Aerospace Lab](docs/screenshots/04_iasa_aerospace_lab.png)<br>*5-beat IASA Aerospace Tower cutscene with translucent glass & 3D trajectory hologram* | ![Saturn Rings Flight](docs/screenshots/05_saturn_rings_flight.png)<br>*Armored EVA Sloppy Bird gliding beneath Saturn's sunlit rings & Cryo telemetry* |

---

## Features

- **Unified 2D-Gameplay-in-3D-World Rig:** Crisp side-scrolling flight locked to `Z = 0` that smoothly transitions into 3D orbital escapes, lunar retro-descents, hypersonic atmospheric re-entry burns, and boss sweeps.
- **Equipment-Gated SpaceX-Adapted Telemetry HUD:**
  - In **Bare Wings** (Act I & bare Earth Freeplay), only the lower-center score and `HI-SCORE` are shown.
  - Once equipped with the **IASA Flight Visor / Armored EVA**, the HUD unlocks true 180° half-circle `SPEED` (`KM/H`) and `ALTITUDE` (`KM`) gauges, a clean stage progress arc, borderless `G / WT / PRESS / HULL / SYS` telemetry, and curved focal visor arcs.
- **Visceral Physical Wind Gusts & Power-Ups:** Active crosswind corridors apply physical deceleration, 3D pitch/roll turbulence wobble, trailing vortex particles, 3-axis trauma camera shake, and roaring wind audio—counterable with rapid rhythmic flaps or **Gyroscope Stabilizer (`GYRO • WIND LOCK`)**, alongside **Aerogel Thermal Shield (`HEAT` / `CRYO`)**, **Ion Boost**, and **Nanobot Hull Patch**.
- **Story Mode (Complete 5-Act Campaign — Chapters 1–12):**
  - **Act I — Bare Wings:** Earth Coastal Cliffs, Stratospheric Gale, and the 5-beat IASA Aerospace Tower cutscene.
  - **Act II — Cradle of Gravity:** Moon, Mars, and Venus.
  - **Act III — Lords of the Storm:** Jupiter, Saturn, and The Ice Giants (Uranus & Neptune) culminating at **IASA-Voyager**.
  - **Act IV — The Golden Plaque:** Heliopause & Oort Cloud (Voyager escort & bow-shock waves) and Proxima Centauri b (tidally locked twilight zone, stellar flares & **Voyager Guardian**).
  - **Act V — Singularity:** The Accretion Spiral (tidal gravity `18 → 32 m/s²`), Photon Sphere & **The Singularity Core** final boss, and the **Pale Blue Dot** epilogue.
- **Earth Freeplay Mode (6 Endless Biomes + Dynamic Weather):** Endless procedural flight cycling through **Rural & Farmland**, **Coastal & Archipelago**, **Suburban & Industrial**, **Skyscraper Metropolitan**, **Dense Forests & Mountains**, and **Desert & Canyons** with a 5-state dynamic weather cycle (**Clear Golden**, **Rain Squall**, **Snowfall**, **Autumn Breeze**, **Morning Mist**) and persistent per-world high scores (`user://save_data.cfg`).

---

## Playable Worlds & Physics Constants

| Ch. | World | Gravity ($g$) | Pressure | Ambient Thermal | Signature Mechanics & Boss |
| :-: | :--- | :---: | :---: | :---: | :--- |
| **1** | **Earth — Coastal Cliffs** | `9.81 m/s²` | `1.0 atm` | Neutral | Buoyant sea-level lift, coastal updrafts, 5-layer parallax coast |
| **2** | **Earth — Stratospheric Gale** | `9.81 m/s²` | `1.0 atm` | Neutral | Storm shear layers, slanted rain, IASA Wind-Tunnel 3D climax |
| **3** | **Moon** | `1.62 m/s²` | `0 atm` | Neutral | Airless vacuum inertia, cold-gas RCS puffs, `2.7x` wide spire spacing |
| **4** | **Mars** | `3.72 m/s²` | `0.006 atm` | Neutral | Thin $\text{CO}_2$ lift, canyon dust eddies, **Dust Devil Colossus** |
| **5** | **Venus** | `8.87 m/s²` | `92 atm` | Extreme Heat (`HEAT`) | Dense supercritical drag, convective dive heat, **Sulfuric Super-Cell** |
| **6** | **Jupiter** | `24.79 m/s²` | `2.4 atm` | Neutral | Crushing `2.53 g` pull, opposing jet-stream bands, **Great Red Spot Leviathan** |
| **7** | **Saturn** | `10.44 m/s²` | `1.4 atm` | Cryo Cold (`CRYO`) | Sweeping sunlit ice rings, tumbling ring shards, **Cryovolcano Geyser** |
| **8** | **Uranus → Neptune** | `8.69 → 11.15 m/s²` | `1.3 → 1.5 atm` | Cryo Cold (`CRYO`) | Tilted methane crosswinds → supersonic cobalt twilight, **Great Dark Spot Vortex** |
| **9** | **Heliopause & Oort Cloud** | `0.001 m/s²` | `0 atm` | Neutral | Microgravity RCS escort beside **IASA-Voyager**, cosmic-ray bow-shock waves |
| **10** | **Proxima Centauri b** | `11.2 m/s²` | `0.8 atm` | Extreme Heat (`HEAT`) | Tidally locked twilight zone, stellar flare surges, **Voyager Guardian** |
| **11** | **The Accretion Spiral** | `18 → 32 m/s²` | `0.05 atm` | Extreme Heat (`HEAT`) | Altitude-dependent tidal gravity, Doppler-shifted black hole sky shader |
| **12** | **Photon Sphere** | `20 → 34 m/s²` | `0.02 atm` | Extreme Heat (`HEAT`) | Frame-dragging escape, **The Singularity Core** boss, Pale Blue Dot epilogue |

---

## Controls

| Action | Mobile / Touch | Desktop (Keyboard / Mouse) |
| :--- | :--- | :--- |
| **Flap / RCS Up** | Tap screen (right side on Moon) | `Space` / `W` / `Up Arrow` / `Left Click` |
| **RCS Counter-Thrust** | Tap left side of screen (Moon) | `A` / `Left Arrow` |
| **Hold to Skip Cutscene** | Hold anywhere on screen | Hold `Space` / `Enter` / `Left Click` |
| **Pause / Logbook** | Top-right `II` button | `Esc` / `P` |
| **Dev Chapter Unlock** | — | `F12` (toggles all chapters in Chapter Select) |

---

## Graphics Presets

Accessible from the Title Screen gear icon or Pause menu (`user://settings.cfg`):

- **Low:** `0.65x` 3D render scale, MSAA off, Glow off, `0.35x` particles, `60 FPS` (or `30 FPS` battery saver) — tuned for mid-range mobile GPUs (e.g. Adreno 610 / Redmi Note 13).
- **Medium (Default on Mobile):** `0.80x` 3D render scale, MSAA off, Low Glow, `0.65x` particles.
- **High:** `1.00x` native render scale, `2x` MSAA, full Glow, `1.00x` particles.

---

## Running & Building Locally

1. Install **Godot 4.3** (Standard, GDScript).
2. Clone the repository and open `project.godot` in Godot 4.3, or run directly from CLI:
   ```bash
   godot --path .
   ```
3. To validate scripts headless without opening the editor:
   ```bash
   godot --headless --path . --check-only --quit
   ```
4. Multi-platform export presets (`Android Normal`, `Android Debug`, `Windows Desktop`, `Linux`, and single-threaded `Web`) are preconfigured in [`export_presets.cfg`](export_presets.cfg) and automated via [`.github/workflows/release.yml`](.github/workflows/release.yml).

---

## About & Contact

- **Developer:** Huy Nguyen
- **GitHub:** [ntchuy/Sloppy-Bird](https://github.com/ntchuy/Sloppy-Bird)
- **Facebook:** [Nguyễn Trần Công Huy](https://www.facebook.com/nguyentranconghuy09/)
- **Discord:** [`huy1612`](https://discord.com/users/561504993870479364)
- **X:** [Huy Nguyen](https://x.com/huy161209)

## License

Released under the **MIT License** — see [`LICENSE`](LICENSE) for details.
