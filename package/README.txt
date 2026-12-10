FixFSRVI - fixes the car ghosting of FSR 3.1 frame generation in LarpCity (Windows AMD build)

INSTALL (30 seconds)
 1. Extract this whole zip into the folder that holds your larp.exe
    (the one with the fsr and dlss folders, usually Larp\bin).
 2. Close the game, double-click  install.bat
 3. Start the game with FSR frame generation on.

UNINSTALL
 Double-click  uninstall.bat  (puts your original larp.exe back).

GOOD TO KNOW
 * No shader recompile. Your shader and pipeline caches stay valid.
 * install.bat only installs over the LarpCity version this zip is named for
   (the exact larp.exe is checked). Take the zip for your version.
 * Only the player's own car is fixed. FSR 3.1 only (AMD FSR frame generation).
 * Preview: built by GitHub Actions from public source, not play-tested by
   the maintainer on every version. If something looks wrong, uninstall.bat.

CHECK IT WORKS
 logs\play.log should contain:
   FSR frame generation fixes: AMD's passes swapped for ours
   FSR frame generation vehicle pass: running

SOURCE AND LICENCE
 GPL-3.0-or-later, as LarpCity. Source: https://github.com/P2xe1/FixFSRVI
 The exact commits this exe was built from are in manifest.json.
