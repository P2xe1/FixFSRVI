# Which LarpCity releases still need a FixFSRVI build?
#
# Looks at the upstream releases that carry a Windows AMD UPDATE package, takes the newest
# stable one and the newest pre-release if that is newer, and drops the ones this repository
# has already released (tag "<upstream tag>-fixfsrvi") or whose last build failed (open issue).
#
#   -Tag <tag>   build this upstream release regardless (a manual run)
#   -Force       with -Tag: also when it was released before
# Prints the answer as JSON; with GITHUB_OUTPUT set it also writes `matrix` and `any` for Actions.
param(
    [string] $Tag,
    [switch] $Force,
    [string] $Upstream = 'larpcity/larp',
    [string] $Mine = $env:GITHUB_REPOSITORY
)
$ErrorActionPreference = 'Stop'
if (-not $Mine) { $Mine = 'P2xe1/FixFSRVI' }

# (GraphQL: the REST release list answers with nothing for this repository.)
$owner, $name = $Upstream -split '/'
$query = 'query($o:String!,$n:String!){repository(owner:$o,name:$n){releases(first:60,orderBy:{field:CREATED_AT,direction:DESC}){nodes{tagName isDraft isPrerelease publishedAt releaseAssets(first:30){nodes{name}}}}}}'
$answer = gh api graphql -f query=$query -f o=$owner -f n=$name | ConvertFrom-Json
if ($LASTEXITCODE -ne 0 -or -not $answer.data) { throw "could not list the releases of $Upstream" }
$releases = @($answer.data.repository.releases.nodes | ForEach-Object {
    [pscustomobject]@{
        tag_name = $_.tagName; draft = $_.isDraft; prerelease = $_.isPrerelease; published_at = $_.publishedAt
        assets = @($_.releaseAssets.nodes | ForEach-Object { [pscustomobject]@{ name = $_.name } })
    }
})
if ($releases.Count -eq 0) { throw "no releases found for $Upstream" }

# The Windows AMD package is named ...windows-amd-UPDATE.zip in stable releases
# (larp-v1.3.0-amd-windows-amd-UPDATE.zip) and in the AMD pre-releases
# (larp-v1.3.1-amd-rc.3-windows-amd-UPDATE.zip). The NVIDIA, Arc and Linux ones do not match.
$amd = @($releases | Where-Object { -not $_.draft -and ($_.assets | Where-Object { $_.name -like '*windows-amd-UPDATE.zip' }) })

if ($Tag) {
    $picked = @($amd | Where-Object { $_.tag_name -eq $Tag })
    if ($picked.Count -eq 0) { throw "release $Tag of $Upstream has no Windows AMD UPDATE package" }
} else {
    $stable = $amd | Where-Object { -not $_.prerelease } | Select-Object -First 1
    $pre = $amd | Where-Object { $_.prerelease } | Select-Object -First 1
    $picked = @()
    if ($stable) { $picked += $stable }
    if ($pre -and (-not $stable -or [datetime]$pre.published_at -gt [datetime]$stable.published_at)) { $picked += $pre }
}

$have = @(gh release list --repo $Mine --limit 200 --json tagName | ConvertFrom-Json | ForEach-Object { $_.tagName })
# A version whose build failed has an open issue; do not try it again every few hours.
# (A manual run with -Tag does.)
$stuck = @(gh issue list --repo $Mine --state open --limit 100 --json title | ConvertFrom-Json | ForEach-Object { $_.title })
$todo = @()
foreach ($r in $picked) {
    $ours = "$($r.tag_name)-fixfsrvi"
    if (($have -contains $ours) -and -not ($Tag -and $Force)) { continue }
    if (-not $Tag -and ($stuck -contains "Cannot build FixFSRVI for LarpCity $($r.tag_name)")) { continue }
    $asset = $r.assets | Where-Object { $_.name -like '*windows-amd-UPDATE.zip' } | Select-Object -First 1
    $todo += [ordered]@{
        upstream_tag = $r.tag_name
        upstream_prerelease = [bool]$r.prerelease
        asset = $asset.name
        release_tag = $ours
    }
}
$json = @{ include = $todo } | ConvertTo-Json -Compress -Depth 5
$json
if ($env:GITHUB_OUTPUT) {
    "matrix=$json" | Add-Content -Path $env:GITHUB_OUTPUT
    "any=$(if ($todo.Count) { 'true' } else { 'false' })" | Add-Content -Path $env:GITHUB_OUTPUT
}
