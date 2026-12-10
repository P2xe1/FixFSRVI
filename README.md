# FixFSRVI

A patch set for [LarpCity](https://github.com/larpcity/larp) that fixes the ghosting of
the player's car under **FSR 3.1 frame generation**.

It is not a program of its own. The fix lives inside LarpCity's frame generation code, so
this repository holds the new files, a small patch for the files they hook into, and a
script that applies both to a LarpCity source tree.

## The problem

In a chase camera the car stays still on screen while the road streams under it. FSR 3.1
frame generation has no idea which pixels are the car, so in the generated frames it drags
the car's colour across the road above and below the car, draws the car's sun shadow twice
along its edge, and the shadow flickers at speed.

## What the patch does

1. **Car mask** (`fgcar/mask.rs`, `mask.hlsl`): each frame the car is marked in a
   distortion field that AMD's generator already accepts as an input.
2. **Patched AMD passes** (`ffx/`, `patches/fsr3-*.patch`, `fgcar/swap.rs`): AMD's
   disocclusion and interpolation passes are swapped for patched builds while the FSR
   context is made. They are found by the DXBC checksums of the passes in AMD's shipped
   `amd_fidelityfx_framegeneration_dx12.dll` 4.0.2.4555 (FidelityFX SDK v2.4.0). Road the
   car hid in one real frame then takes its colour from the other real frame, and the shadow
   is no longer drawn twice.
3. **Vehicle pass** (`fgcar/compose.rs`, `compose.hlsl`): after AMD's generation of the
   one frame in between, our own halfway picture, made from both real frames, is laid over
   it around the player's car and its sun shadow. The shadow is the title's own sun shadow
   mask, noted when its pass is dispatched (`draw.rs`). While the player is on foot the pass
   skips its work on the GPU.

## Limits

* **FSR 3.1's generator only.** FSR 4's ML generator, DLSS frame generation and the other
  backends are left alone.
* **The player's own car.** Other vehicles and pedestrians are left to AMD's generator.
  Motorcycles may be taken for a player on foot; this is not verified. First person and
  very thin objects close to the camera are not verified either.
* **Cost.** On the author's machine (RX 7600M XT over Thunderbolt 3) the vehicle pass takes
  about 4 ms of GPU time per generated frame while driving, about 0.6 ms on foot, and
  about 70 to 80 MB of video memory (an estimate).
* **Tested only on the author's machine.** The code was extracted from the build the author
  plays (a LarpCity 1.2.4 based build with some later changes ported). The patch applies to
  LarpCity **v1.3.0**, compiles there without warnings, and its `fgcar` unit tests pass
  (see [Verification](#verification)). It has not been played on a v1.3.0 based build.
* The screen-edge fade that the author's build also has (`LARP_FG_EDGE_FIX`) is **not**
  part of this patch set. The car shadow patch is written on top of the fade's patch, so
  the fade's source stays in `ffx/` (`patches/fsr3-edge-fade.patch`), but it is built with
  `LARP_NO_EDGE_FADE=1`, which turns it off.

An earlier form of this work was sent to LarpCity as
[larpcity/larp#4130](https://github.com/larpcity/larp/pull/4130) and
[larpcity/larp#4132](https://github.com/larpcity/larp/pull/4132). Neither is merged.

## Switches

All on by default; set a variable to `0` (or `off`, `false`, `no`) to turn it off.

| Variable | What it does |
|---|---|
| `LARP_FG_CAR_FIX` | The car mask and the patched disocclusion and interpolation passes. |
| `LARP_FG_CAR_SHADOW` | With the car fix: the shadow's guess in the interpolation pass. Left out while the vehicle pass is on and one frame is generated, as the vehicle pass handles the shadow itself. |
| `LARP_FG_CAR_ALL` | With the car fix: every vehicle is marked in the mask, not only the player's car. |
| `LARP_FG_VEHICLE_PASS` | The vehicle pass over AMD's generated frame. |

`play.log` says what is on and whether AMD's passes were found:

```
FSR frame generation fixes: AMD's passes swapped for ours
FSR frame generation vehicle pass: running (said once)
```

If the first line is a warning that the passes were not found, the FSR runtime is not the
version the checksums were taken from, and the fix stays off.

## Using it

You need Windows, the Rust toolchain LarpCity names (`rust-toolchain.toml`), Visual Studio
Build Tools, and a Windows SDK with `dxc.exe` and `dxil.dll` side by side (`build.rs`
compiles the patched passes; set `DXC` to name another compiler). Then:

```powershell
git clone https://github.com/larpcity/larp
git -C larp checkout v1.3.0
git clone https://github.com/P2xe1/FixFSRVI
.\FixFSRVI\apply.ps1 -Larp .\larp
cd larp
cargo build --release -p larp --locked
```

`apply.ps1` checks that the tree is the commit in `BASE`, copies `new-files\` over it and
applies `patches\0001-larp-hooks.patch`. `-Check` only tests whether the patch would apply.

If you build a LarpCity tree that is not `v1.3.0` the patch may need hand work around
`dlssfg.rs`, which changes often.

### What is in the repository

| Path | What |
|---|---|
| `new-files/crates/larp-gpu/src/fgcar/` | The module: `mask`, `compose`, `swap` and the tests. |
| `new-files/crates/larp-gpu/ffx/` | The thirteen FidelityFX SDK v2.4.0 files the patched passes are built from, patches applied (MIT, AMD). |
| `new-files/patches/` | The three patches that make those files from the SDK. |
| `new-files/tools/vendor-ffx-fg-sources.ps1` | Rewrites `ffx/` from an SDK v2.4.0 checkout and the patches. |
| `patches/0001-larp-hooks.patch` | The edits to existing LarpCity files: `build.rs`, `dlssfg.rs`, `draw.rs`, `fsrfg.rs`, `lib.rs`, `.gitattributes`. |
| `BASE` | The LarpCity commit the patch was made against. |

## Verification

On a clean checkout of `v1.3.0` (`f2d29fe`) with this patch set applied by `apply.ps1`
(Windows, Rust 1.98.1):

* `cargo check -p larp-gpu --lib --tests --locked`: no errors, no warnings.
* `cargo test -p larp-gpu --lib fgcar`: 3 passed, 1 ignored. The three check that the
  patched passes are signed DXIL containers, that each pass is swapped only when asked, and
  that the car's mark in the field moves no lookup. The ignored one runs the vehicle pass on
  a captured frame on a real GPU and needs capture files that are not part of this
  repository.
* The full `cargo build --release` and a run of the game were **not** done on the v1.3.0
  tree.

## Licence

LarpCity is GPL-3.0-or-later, and so is this work (see `LICENSE`). The files under
`new-files/crates/larp-gpu/ffx/` are AMD's FidelityFX SDK, MIT licensed, and keep their
notice (see `NOTICE.md`).

This project has no game files, code or assets and is not affiliated with LarpCity, AMD or
the developer or publisher of any game.
