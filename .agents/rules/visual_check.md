# Visual Self-Check Rule

After any change to 3D scenes, cutscenes, shaders, or UI/HUD:

1. **Capture real rendered PNGs** using the native Godot 4 screenshot harness (`tools/capture_shots.gd`):
   - On headless servers with Xvfb:
     ```bash
     xvfb-run -a godot --path . -s tools/capture_shots.gd -- --preset=<relevant_preset> --out_dir=/tmp/sloppy_shots
     ```
   - On an active X11 desktop without `xvfb-run`:
     ```bash
     DISPLAY=:0 godot --path . --windowed --resolution 1280x720 -s tools/capture_shots.gd -- --preset=<relevant_preset> --out_dir=/tmp/sloppy_shots
     ```
   - Available presets: `prologue`, `freeplay`, `iasa`, `act2`, `act3`, `all`.
   - If Vulkan software/desktop rendering is unavailable, add `--rendering-driver opengl3`.

2. **Visually inspect every generated PNG** in `/tmp/sloppy_shots` (using `read_file`) before committing to verify:
   - Camera framing, rule-of-thirds composition, and unobstructed silhouettes.
   - Lighting balance (no blown-out whites or pitch-black subjects).
   - HUD alignment, safe-area margins, and text/icon legibility.
   - Seamless parallax backgrounds with zero tile seams or clipping.

3. **Clean up `/tmp/sloppy_shots`** once visual inspection is complete and any spotted issues have been fixed and re-verified.
