# Makes the player's download: FixFSRVI-<upstream tag>-amd.zip, SHA256SUMS.txt and release-notes.md.
#   -Exe          the patched larp.exe this repository's build made
#   -BaseExe      the upstream larp.exe of the same version (what the installer checks for)
param(
    [Parameter(Mandatory)] [string] $Exe,
    [Parameter(Mandatory)] [string] $BaseExe,
    [Parameter(Mandatory)] [string] $UpstreamTag,
    [Parameter(Mandatory)] [string] $UpstreamCommit,
    [Parameter(Mandatory)] [string] $Out,
    [string] $FixCommit = 'unknown',
    [string] $RunUrl = '',
    [string] $FsrDllVersion = '4.0.2.4555',
    [switch] $Prerelease
)
$ErrorActionPreference = 'Stop'
$repo = Split-Path -Parent (Split-Path -Parent $MyInvocation.MyCommand.Path)
function Sha([string] $path) { (Get-FileHash -Algorithm SHA256 -LiteralPath $path).Hash.ToLowerInvariant() }

New-Item -ItemType Directory -Force $Out | Out-Null
$Out = (Resolve-Path $Out).Path
$stage = Join-Path $Out 'stage'
if (Test-Path $stage) { Remove-Item -Recurse -Force $stage }
New-Item -ItemType Directory $stage | Out-Null

Copy-Item $Exe (Join-Path $stage 'larp.fixfsrvi.exe')
foreach ($f in 'install.bat', 'uninstall.bat', 'install.ps1', 'README.txt') { Copy-Item (Join-Path $repo "package\$f") $stage }
foreach ($f in 'LICENSE', 'NOTICE.md') { Copy-Item (Join-Path $repo $f) $stage }

$manifest = [ordered]@{
    name = 'FixFSRVI'
    upstream_tag = $UpstreamTag
    upstream_commit = $UpstreamCommit
    fixfsrvi_commit = $FixCommit
    base_exe_sha256 = Sha $BaseExe
    patched_exe_sha256 = Sha $Exe
    fsr_dll_version = $FsrDllVersion
    built = (Get-Date).ToUniversalTime().ToString('yyyy-MM-ddTHH:mm:ssZ')
    build_run = $RunUrl
    source = 'https://github.com/P2xe1/FixFSRVI'
    build_command = 'cargo build --release -p larp --locked (after apply.ps1)'
}
$manifest | ConvertTo-Json | Set-Content -Encoding UTF8 (Join-Path $stage 'manifest.json')

$zip = Join-Path $Out "FixFSRVI-$UpstreamTag-amd.zip"
if (Test-Path $zip) { Remove-Item $zip }
Compress-Archive -Path (Join-Path $stage '*') -DestinationPath $zip
Remove-Item -Recurse -Force $stage
$zipSha = Sha $zip
"$zipSha  $(Split-Path -Leaf $zip)" | Set-Content -Encoding ASCII (Join-Path $Out 'SHA256SUMS.txt')

$notes = @"
**FixFSRVI for LarpCity $UpstreamTag (Windows, AMD build).** Fixes the car ghosting of FSR 3.1 frame generation: cut-off bumper, smeared road under the car, broken shadow.

### Install (30 seconds)
1. Download ``FixFSRVI-$UpstreamTag-amd.zip`` and extract it into the folder that holds your ``larp.exe`` (the one with the ``fsr`` and ``dlss`` folders, usually ``Larp\bin``).
2. Close the game, double-click ``install.bat``.
3. Start the game with FSR frame generation on. ``uninstall.bat`` puts your original back.

**No shader recompile**: your shader and pipeline caches stay valid. Only ``larp.exe`` is replaced, and it is checked first: this build installs only over LarpCity $UpstreamTag.

### What this is
* Preview build, made by GitHub Actions from public source ([run]($RunUrl)). Not play-tested by the maintainer on every version.
* LarpCity $UpstreamTag (``$UpstreamCommit``) with the [FixFSRVI patch](https://github.com/P2xe1/FixFSRVI/tree/$FixCommit) applied; ``cargo build --release -p larp --locked``; the ``fgcar`` unit tests passed in the same run.
* Only the player's own car. FSR 3.1 frame generation only (``amd_fidelityfx_framegeneration_dx12.dll`` $FsrDllVersion).
* GPL-3.0-or-later, like LarpCity. Not affiliated with LarpCity, AMD or any game's developer or publisher.

### Checks
| | |
|---|---|
| ``larp.exe`` it replaces (SHA-256) | ``$($manifest.base_exe_sha256)`` |
| ``larp.fixfsrvi.exe`` (SHA-256) | ``$($manifest.patched_exe_sha256)`` |
| zip (SHA-256) | ``$zipSha`` |
"@
$notes | Set-Content -Encoding UTF8 (Join-Path $Out 'release-notes.md')
Write-Host "wrote $zip"
