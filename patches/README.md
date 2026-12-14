# Patches

`larp-<base>.patch`: the edits FixFSRVI makes to existing LarpCity files, made against the
LarpCity version named in the file. `apply.ps1` tries them all and uses the first that applies.

| File | Made against |
|---|---|
| `larp-v1.3.0.patch` | `v1.3.0` (`f2d29fe`) |
| `larp-v1.3.1-amd-rc.3.patch` | `v1.3.1-amd-rc.3` (`d61fde2`) |
| `larp-v1.4-rc.1.patch` | `v1.4-rc.1` (`5bbbfdb`) |

When a new LarpCity version changes the code around a hook so that no patch applies, the
automatic build stops and opens an issue; making the next `larp-<base>.patch` is then a small
port by hand (check out the new version, apply the newest patch with `git apply --3way`, settle
the conflicts, `git diff` the six files).

The fgcar module, the vendored FidelityFX files and the shader patches are not in these
patches: they are new files, copied from `new-files/`, and do not change between versions.
