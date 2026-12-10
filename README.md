# FixFSRVI

Fixes the **car ghosting of FSR 3.1 frame generation** in
[LarpCity](https://github.com/larpcity/larp): the cut-off bumper, the smeared road under the car
and the broken, flickering shadow.

![Before and after](docs/before-after-wide.jpg)

> **No shader recompile.** Your existing shader and pipeline cache stay valid; nothing here
> touches what the cache key is made of. [Details](#no-shader-recompile)

## What you get

| | Before | After |
|---|---|---|
| Car bumper and exhaust | cut off by a hard horizontal line | whole |
| Road under and behind the car | smeared, blocky | clean |
| Car shadow | stair-stepped, doubled edge | smooth |

More pictures: [2](docs/before-after-2.jpg), [3](docs/before-after-3.jpg), [1](docs/before-after-1.jpg).

**About these pictures.** They are real frames captured in the game (a red car on a highway).
*Before* is the frame FSR 3.1 generated, as captured. *After* is the same frame with this
patch's vehicle pass run over it, offline, on a GPU, with this repository's code (patched onto
v1.3.0). It is the same input, so the difference is only the patch. They are not a recording of
the patched game; that has not been done.

## Download and install (no build needed)

Take **`FixFSRVI-<version>-amd.zip`** from the [Releases](https://github.com/P2xe1/FixFSRVI/releases)
page, for your LarpCity version (Windows AMD build).

1. Extract the zip into the folder that holds your `larp.exe` (the one with the `fsr` and
   `dlss` folders, usually `Larp\bin`).
2. Close the game, double-click **`install.bat`**.
3. Start the game with FSR frame generation on.

`uninstall.bat` puts your original `larp.exe` back. `install.bat` checks first that your
`larp.exe` is exactly the LarpCity version the zip is for, and refuses otherwise; it keeps a
backup of what it replaces. Only `larp.exe` is touched, so **no shader recompile**.

`logs\play.log` shows it is on:

```
FSR frame generation fixes: AMD's passes swapped for ours
FSR frame generation vehicle pass: running (said once)
```

### New LarpCity versions come by themselves

A GitHub Action looks for new LarpCity releases every 3 hours and builds a FixFSRVI release for
each one: it applies the patch to that version's source, builds it, runs the tests and publishes
the zip here as a **pre-release**. So the Releases page follows LarpCity (the newest stable
version and the newest AMD pre-release). If a new version changes the code the patch hooks into,
the build stops and an [issue](https://github.com/P2xe1/FixFSRVI/issues) says so until the patch
is ported; there is no release for that version in the meantime.

## Build it yourself instead

Needs Windows, the Rust toolchain LarpCity names, Visual Studio Build Tools and a Windows SDK
(it has `dxc.exe`; `build.rs` uses it for AMD's patched passes, and the game's shaders are not
involved). `apply.ps1` picks the patch that fits the checked-out version:

```powershell
git clone https://github.com/larpcity/larp
git -C larp checkout v1.3.0
git clone https://github.com/P2xe1/FixFSRVI
.\FixFSRVI\apply.ps1 -Larp .\larp          # add -Check to only test whether it applies
cd larp
cargo build --release -p larp --locked
```

Copy `target\release\larp.exe` over your `larp.exe` as LarpCity's own README says. To take the
patch out of the source tree: `git -C larp checkout . ; git -C larp clean -fd`.

## Settings

All on by default. Set a variable to `0` to turn that part off.

| Variable | What it does |
|---|---|
| `LARP_FG_CAR_FIX` | Marks the car and swaps AMD's disocclusion and interpolation passes for patched ones. |
| `LARP_FG_CAR_SHADOW` | With the car fix: the shadow's part of the interpolation pass. |
| `LARP_FG_CAR_ALL` | With the car fix: marks every vehicle, not only the player's. |
| `LARP_FG_VEHICLE_PASS` | Lays our own halfway picture over AMD's frame around the car and its shadow. |

## No shader recompile

* **The game's shaders are not touched.** The cache key is built from the shader
  translator's sources, `shader_cache.rs`, the translation limits and a few switches. This
  patch edits `build.rs`, `dlssfg.rs`, `draw.rs`, `fsrfg.rs`, `lib.rs` and
  `.gitattributes` and adds the `fgcar` module and the FidelityFX files; none of them is
  an input of the key. If you reach a LarpCity version whose own key changed, that
  recompile comes from that version, not from this patch.
* **AMD's frame-generation passes** are built once, when you build larp (`dxc`).
* **The vehicle pass** has about thirty small shaders of its own, built in the background
  the first time frame generation runs after each start, in a second or two. They are not
  part of the game's cache.

## Limits

* **FSR 3.1's generator only.** FSR 4's ML generator, DLSS frame generation and the other
  backends are left alone. It needs the `amd_fidelityfx_framegeneration_dx12.dll` 4.0.2.4555
  LarpCity ships (AMD's passes are found by their checksums); with another one the fix stays
  off and `play.log` says so.
* **The player's own car.** Other vehicles and pedestrians are left to AMD's generator.
  Motorcycles may be taken for a player on foot, and first person is not verified.
* **Cost.** On the author's machine (RX 7600M XT over Thunderbolt 3): about 3 to 4 ms of GPU time
  per generated frame while driving, about 0.6 ms on foot, roughly 70 to 80 MB of video
  memory (an estimate).
* **The exe is built by CI, not by LarpCity.** It is the same source built with `cargo build --release -p larp --locked`, which is how LarpCity documents it, but it is not byte for byte the official `larp.exe` (the official build steps are not public). The installer therefore compares your `larp.exe` with the official one, not with this build.
* **Tested on one machine.** The code comes from the build the author plays (LarpCity 1.2.4
  based, with later changes ported). It applies to **v1.3.0**, compiles there without
  warnings and its unit tests pass, but it has not been played on a v1.3.0 build.
* **No screen-edge fade.** The author's build also fades the screen's edges; that is not
  part of this patch set (see [How it works](#how-it-works)).

An earlier form of this work went to LarpCity as
[#4130](https://github.com/larpcity/larp/pull/4130) and
[#4132](https://github.com/larpcity/larp/pull/4132). Neither is merged.

## How it works

1. **Car mask** (`fgcar/mask.rs`): each frame the car is marked in a distortion field that
   AMD's generator already accepts as an input.
2. **Patched AMD passes** (`ffx/`, `patches/fsr3-*.patch`, `fgcar/swap.rs`): while the FSR
   context is made, AMD's disocclusion and interpolation passes are swapped for patched
   builds of FidelityFX SDK v2.4.0 files. Road the car hid in one real frame takes its colour
   from the other real frame, and the shadow is no longer drawn twice.
3. **Vehicle pass** (`fgcar/compose.rs`): after AMD's frame is made, our own halfway picture
   from both real frames is laid over it around the car and its sun shadow. The shadow is the
   title's own sun-shadow mask, noted when its pass is dispatched (`draw.rs`). On foot the
   pass skips its work on the GPU.

The car shadow patch is written on top of AMD-edge-fade patch, so `fsr3-edge-fade.patch`
stays in `ffx/`, but the pass is built with `LARP_NO_EDGE_FADE=1`, which turns the fade off.

| Path | What |
|---|---|
| `new-files/crates/larp-gpu/src/fgcar/` | The module and its tests. |
| `new-files/crates/larp-gpu/ffx/` | The thirteen FidelityFX SDK v2.4.0 files the patched passes are built from (MIT, AMD). |
| `new-files/patches/`, `new-files/tools/` | The patches that make them, and the script that applies them to an SDK checkout. |
| `patches/larp-<version>.patch` | The edits to existing LarpCity files, one per LarpCity version that needs its own ([how](patches/README.md)). |
| `package/`, `tools/make-package.ps1` | What goes into the player's zip (`install.bat`, `uninstall.bat`). |
| `tools/detect-upstream.ps1`, `.github/workflows/build.yml` | The automatic build of a release for each new LarpCity version. |

## Verification

On clean `v1.3.0` (`f2d29fe`) and `v1.3.1-amd-rc.3` (`d61fde2`) checkouts with `apply.ps1` applied (Windows, Rust 1.98.1):

* `cargo check -p larp-gpu --lib --tests --locked`: no errors, no warnings.
* `cargo test -p larp-gpu --lib fgcar`: 3 passed, 1 ignored (it needs a real GPU and capture
  files that are not part of this repository).
* A full release build and a run of the game were **not** done on the v1.3.0 tree.

## Licence

LarpCity is GPL-3.0-or-later and so is this work (`LICENSE`). The files under
`new-files/crates/larp-gpu/ffx/` are AMD's FidelityFX SDK, MIT licensed, with their notice
kept (`NOTICE.md`). No game files, code or assets are included, and this project is not
affiliated with LarpCity, AMD or the developer or publisher of any game.
