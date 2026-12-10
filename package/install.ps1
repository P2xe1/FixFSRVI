# FixFSRVI one-click installer. Double-click install.bat (it runs this file).
#   install.bat                     put the patched larp.exe in place (keeps a backup)
#   install.bat -Target <folder>    the folder that holds larp.exe, if it is not found by itself
#   install.bat -Force              install over a larp.exe that is not the version this build is for
#   uninstall.bat                   put the original larp.exe back
param(
    [string] $Target,
    [switch] $Uninstall,
    [switch] $Force
)
$ErrorActionPreference = 'Stop'
$here = Split-Path -Parent $MyInvocation.MyCommand.Path
$patchedName = 'larp.fixfsrvi.exe'
$backupName = 'larp.exe.fixfsrvi-original'

function Say([string] $text, [string] $colour = 'Gray') { Write-Host $text -ForegroundColor $colour }
function Stop-With([string] $text) { Say "`n$text" 'Red'; exit 1 }
function Sha([string] $path) { (Get-FileHash -Algorithm SHA256 -LiteralPath $path).Hash.ToLowerInvariant() }

$manifestPath = Join-Path $here 'manifest.json'
if (-not (Test-Path -LiteralPath $manifestPath)) { Stop-With 'manifest.json is missing: extract the whole zip, not single files.' }
$manifest = Get-Content -Raw -LiteralPath $manifestPath | ConvertFrom-Json

# Where is the game's larp.exe? The one with its runtime folders (fsr, dlss, D3D12) beside it.
function Find-Target {
    $candidates = @($here, (Split-Path -Parent $here)) | Where-Object { $_ }
    foreach ($dir in $candidates) {
        if ((Test-Path -LiteralPath (Join-Path $dir 'larp.exe')) -and
            ((Test-Path -LiteralPath (Join-Path $dir 'fsr')) -or (Test-Path -LiteralPath (Join-Path $dir 'dlss')) -or (Test-Path -LiteralPath (Join-Path $dir 'D3D12')))) {
            return $dir
        }
    }
    foreach ($dir in $candidates) {
        if (Test-Path -LiteralPath (Join-Path $dir 'larp.exe')) { return $dir }
    }
    return $null
}
if (-not $Target) { $Target = Find-Target }
if (-not $Target -or -not (Test-Path -LiteralPath (Join-Path $Target 'larp.exe'))) {
    Stop-With "Cannot find larp.exe.`nExtract this zip into the folder that holds larp.exe (the one with the fsr and dlss folders, usually Larp\bin), or run: install.bat -Target <that folder>"
}
$Target = (Resolve-Path -LiteralPath $Target).Path
$live = Join-Path $Target 'larp.exe'
$backup = Join-Path $Target $backupName

if (Get-Process -Name 'larp' -ErrorAction SilentlyContinue) {
    Stop-With 'larp.exe is running. Close the game and run this again.'
}

if ($Uninstall) {
    if (-not (Test-Path -LiteralPath $backup)) { Stop-With "No backup ($backupName) in ${Target} - nothing to put back." }
    Copy-Item -LiteralPath $backup -Destination $live -Force
    Say "Original larp.exe restored in $Target." 'Green'
    exit 0
}

$patched = Join-Path $here $patchedName
if (-not (Test-Path -LiteralPath $patched)) { Stop-With "$patchedName is missing: extract the whole zip." }
if ((Sha $patched) -ne $manifest.patched_exe_sha256) { Stop-With "$patchedName does not match manifest.json: the download is damaged. Download it again." }

$current = Sha $live
if ($current -eq $manifest.patched_exe_sha256) {
    Say "Already installed in $Target. Nothing to do." 'Green'
    exit 0
}
if ($current -ne $manifest.base_exe_sha256) {
    if (-not $Force) {
        Stop-With ("This larp.exe is not LarpCity $($manifest.upstream_tag) (AMD), the version this build is made for.`n" +
            "Download the FixFSRVI release for your version, or run install.bat -Force to replace it anyway.`n" +
            "(yours: $current`n expected: $($manifest.base_exe_sha256))")
    }
    Say 'Not the expected larp.exe: continuing because of -Force.' 'Yellow'
}

# Keep the file we replace. Never overwrite an older backup of the original.
if (-not (Test-Path -LiteralPath $backup)) {
    Copy-Item -LiteralPath $live -Destination $backup
} elseif ($current -ne $manifest.base_exe_sha256) {
    Copy-Item -LiteralPath $live -Destination ($live + ".fixfsrvi-" + $current.Substring(0, 8))
}
Copy-Item -LiteralPath $patched -Destination $live -Force

Say "Installed in $Target" 'Green'
Say "  backup of the original: $backupName (uninstall.bat puts it back)"
Say '  No shader recompile: your shader and pipeline caches stay valid.'

# FSR runtime: the fix finds AMD's passes by checksum, so it needs the version it was made for.
$dll = Get-ChildItem -LiteralPath (Join-Path $Target 'fsr') -Recurse -Filter 'amd_fidelityfx_framegeneration_dx12.dll' -ErrorAction SilentlyContinue | Select-Object -First 1
if (-not $dll) {
    Say "`nNote: no fsr\amd_fidelityfx_framegeneration_dx12.dll found beside larp.exe; FSR frame generation is not available until it is there." 'Yellow'
} else {
    $version = $dll.VersionInfo.FileVersion
    if ($version -and $manifest.fsr_dll_version -and ($version -notlike "$($manifest.fsr_dll_version)*")) {
        Say "`nNote: your FSR frame generation DLL is $version, this fix is made for $($manifest.fsr_dll_version). With another DLL the fix stays off (play.log says so)." 'Yellow'
    }
}
Say "`nTo check it works: start the game with FSR frame generation, then look in logs\play.log for:"
Say '  FSR frame generation fixes: AMD''s passes swapped for ours'
Say '  FSR frame generation vehicle pass: running'
