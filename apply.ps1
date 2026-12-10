# Applies FixFSRVI to a LarpCity source tree.
# usage: .\apply.ps1 -Larp <path of a larpcity/larp checkout> [-Check]
#
# patches\larp-<base>.patch are the edits to existing LarpCity files, one per LarpCity
# version whose code differs enough to need its own (see patches\README.md). The first one that
# applies is used; if none does, nothing is changed.
param(
    [Parameter(Mandatory)] [string] $Larp,
    [switch] $Check
)
$ErrorActionPreference = 'Stop'
$here = Split-Path -Parent $MyInvocation.MyCommand.Path
$larp = (Resolve-Path $Larp).Path

if (-not (Test-Path (Join-Path $larp 'crates\larp-gpu\src\dlssfg.rs'))) {
    throw "$larp is not a LarpCity checkout (no crates\larp-gpu\src\dlssfg.rs)"
}
if (Test-Path (Join-Path $larp 'crates\larp-gpu\src\fgcar')) {
    throw "$larp already has crates\larp-gpu\src\fgcar: the patch set is applied, or the tree is not clean."
}
$head = (git -C $larp rev-parse HEAD).Trim()

# --ignore-whitespace: the working tree may be CRLF (core.autocrlf) where the patch is LF.
# -C1: a line of context less, so a small change next to a hook does not stop it.
$chosen = $null
foreach ($patch in (Get-ChildItem (Join-Path $here 'patches') -Filter 'larp-*.patch' | Sort-Object Name -Descending)) {
    foreach ($context in @(@(), @('-C1'))) {
        git -C $larp apply --check --ignore-whitespace --whitespace=nowarn @context $patch.FullName 2>$null
        if ($LASTEXITCODE -eq 0) { $chosen = @{ File = $patch; Context = $context }; break }
    }
    if ($chosen) { break }
}
if (-not $chosen) {
    throw "None of patches\larp-*.patch applies to this tree ($head). It is a LarpCity version FixFSRVI has no patch for yet."
}
Write-Host "using patches\$($chosen.File.Name) on $head"
if ($Check) {
    Write-Host 'the patch applies'
    return
}
Copy-Item -Recurse -Force (Join-Path $here 'new-files\*') $larp
git -C $larp apply --ignore-whitespace --whitespace=nowarn @($chosen.Context) $chosen.File.FullName
if ($LASTEXITCODE -ne 0) { throw "patches\$($chosen.File.Name) failed to apply" }
Write-Host "FixFSRVI applied to $larp. Build with: cargo build --release -p larp --locked"
