# Applies FixFSRVI to a LarpCity source tree.
# usage: .\apply.ps1 -Larp <path of a larpcity/larp checkout at the commit in BASE> [-Check]
param(
    [Parameter(Mandatory)] [string] $Larp,
    [switch] $Check
)
$ErrorActionPreference = 'Stop'
$here = Split-Path -Parent $MyInvocation.MyCommand.Path
$larp = (Resolve-Path $Larp).Path
$patch = Join-Path $here 'patches\0001-larp-hooks.patch'
$base = (Get-Content (Join-Path $here 'BASE') | Where-Object { $_ -match '^[0-9a-f]{40}\b' } | Select-Object -First 1).Substring(0, 40)

if (-not (Test-Path (Join-Path $larp 'crates\larp-gpu\src\dlssfg.rs'))) {
    throw "$larp is not a LarpCity checkout (no crates\larp-gpu\src\dlssfg.rs)"
}
$head = (git -C $larp rev-parse HEAD).Trim()
if ($head -ne $base) {
    Write-Warning "HEAD is $head, the patch was made against $base; it may not apply."
}
if (Test-Path (Join-Path $larp 'crates\larp-gpu\src\fgcar')) {
    throw "$larp already has crates\larp-gpu\src\fgcar: the patch set is applied, or the tree is not clean."
}
# --ignore-whitespace: the working tree may be CRLF (core.autocrlf) where the patch is LF.
git -C $larp apply --check --ignore-whitespace --whitespace=nowarn $patch
if ($LASTEXITCODE -ne 0) { throw 'patches\0001-larp-hooks.patch does not apply to this tree' }
if ($Check) {
    Write-Host 'the patch applies'
    return
}
Copy-Item -Recurse -Force (Join-Path $here 'new-files\*') $larp
git -C $larp apply --ignore-whitespace --whitespace=nowarn $patch
if ($LASTEXITCODE -ne 0) { throw 'patches\0001-larp-hooks.patch failed to apply' }
Write-Host "FixFSRVI applied to $larp. Build with: cargo build --release -p larp --locked"
