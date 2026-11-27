#Requires -Version 5.1
<#
.SYNOPSIS
    Fetch TinyFarmRPG third-party dependency sources into external/.

.DESCRIPTION
    The repository does not vendor the FetchContent dependencies (see .gitignore).
    This script downloads the exact tags declared in cmake/Dependencies.cmake,
    cmake/ScriptingDependencies.cmake and cmake/EffekseerDependencies.cmake into
    external/<LOCAL_PATH>, so that `cmake --preset debug` works fully offline.

    Downloads go through GitHub mirrors because direct github.com access may be
    blocked. Each archive is extracted, its single top-level folder stripped, and
    the resulting directory is verified against a marker file.

.PARAMETER Only
    Optional list of dependency directory names to fetch (e.g. -Only lua-5.4.8).
    Defaults to every dependency.

.PARAMETER Force
    Re-download and replace directories that already look complete.

.PARAMETER Mirrors
    Mirror prefixes tried in order. Each one is used as "<mirror>/https://github.com/...".
    Pass -Mirrors '' to download directly from github.com.

.PARAMETER DownloadDir
    Where archives are cached. Defaults to build/_deps_fetch (git-ignored).

.EXAMPLE
    powershell -ExecutionPolicy Bypass -File tools/dev/fetch-deps.ps1

.EXAMPLE
    powershell -ExecutionPolicy Bypass -File tools/dev/fetch-deps.ps1 -Only lua-5.4.8,sol2-3.5.0 -Force
#>
[CmdletBinding()]
param(
    [string[]] $Only,
    [switch] $Force,
    [string[]] $Mirrors = @(
        'https://hk.gh-proxy.com',
        'https://ghfast.top',
        'https://gh-proxy.com',
        'https://ghproxy.net'
    ),
    [string] $DownloadDir
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$RepoRoot = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path
$ExternalDir = Join-Path $RepoRoot 'external'
if ([string]::IsNullOrWhiteSpace($DownloadDir)) {
    $DownloadDir = Join-Path $RepoRoot 'build\_deps_fetch'
}
New-Item -ItemType Directory -Force -Path $ExternalDir | Out-Null
New-Item -ItemType Directory -Force -Path $DownloadDir | Out-Null

# Keep in sync with cmake/Dependencies.cmake (LOCAL_PATH + tag) and
# cmake/ScriptingDependencies.cmake / cmake/EffekseerDependencies.cmake.
$Deps = @(
    @{ Name = 'SDL-release-3.4.12';    Repo = 'libsdl-org/SDL';      Tag = 'release-3.4.12'; Marker = 'include/SDL3/SDL.h' }
    @{ Name = 'glm-1.0.3';             Repo = 'g-truc/glm';          Tag = '1.0.3';          Marker = 'glm/glm.hpp' }
    @{ Name = 'json-3.12.0';           Repo = 'nlohmann/json';       Tag = 'v3.12.0';        Marker = 'include/nlohmann/json.hpp' }
    @{ Name = 'spdlog-1.15.3';         Repo = 'gabime/spdlog';       Tag = 'v1.15.3';        Marker = 'include/spdlog/spdlog.h' }
    @{ Name = 'entt-3.16.0';           Repo = 'skypjack/entt';       Tag = 'v3.16.0';        Marker = 'src/entt/entt.hpp' }
    @{ Name = 'freetype-VER-2-14-1';   Repo = 'freetype/freetype';   Tag = 'VER-2-14-1';     Marker = 'include/freetype/freetype.h' }
    @{ Name = 'harfbuzz-12.1.0';       Repo = 'harfbuzz/harfbuzz';   Tag = '12.1.0';         Marker = 'src/hb.h' }
    @{ Name = 'googletest-1.17.0';     Repo = 'google/googletest';   Tag = 'v1.17.0';        Marker = 'googletest/include/gtest/gtest.h' }
    @{ Name = 'RmlUi-6.2';             Repo = 'mikke89/RmlUi';       Tag = '6.2';            Marker = 'Include/RmlUi/Core.h' }
    @{ Name = 'lua-5.4.8';             Repo = 'lua/lua';             Tag = 'v5.4.8';         Marker = 'lua.h' }
    @{ Name = 'sol2-3.5.0';            Repo = 'ThePhD/sol2';         Tag = 'v3.5.0';         Marker = 'include/sol/sol.hpp' }
    @{
        # Official C++ release package; layout must contain src/Effekseer and
        # src/EffekseerRendererGL. A GitHub archive of the repository does NOT
        # match that layout (sources live under Dev/Cpp there).
        Name     = 'EffekseerForCpp1.80.6'
        Repo     = 'effekseer/Effekseer'
        Release  = '1806/EffekseerForCpp1.80.6.zip'
        Sha256   = 'b0004a4961f549aa44031956196388aa07125aaa7e2a364670f03a3602727c70'
        Marker   = 'src/EffekseerRendererGL/CMakeLists.txt'
        Extra    = @('CMakeLists.txt', 'src/Effekseer/CMakeLists.txt')
    }
)

function Invoke-Download {
    param([string] $Url, [string] $OutFile)
    $curl = Get-Command curl.exe -ErrorAction SilentlyContinue
    if ($curl) {
        & $curl.Source --location --fail --silent --show-error --retry 3 --retry-delay 2 --connect-timeout 20 --output $OutFile $Url
        if ($LASTEXITCODE -ne 0) {
            throw "curl exited with $LASTEXITCODE"
        }
    }
    else {
        [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
        Invoke-WebRequest -Uri $Url -OutFile $OutFile -UseBasicParsing
    }
    if (-not (Test-Path -LiteralPath $OutFile)) {
        throw 'download produced no file'
    }
    if ((Get-Item -LiteralPath $OutFile).Length -lt 1024) {
        throw "download is suspiciously small: $((Get-Item -LiteralPath $OutFile).Length) bytes"
    }
}

function Get-RemoteFile {
    param([string] $PathOnGitHub, [string] $OutFile)
    $direct = "https://github.com/$PathOnGitHub"
    if ([string]::IsNullOrWhiteSpace($direct)) { throw 'empty url' }
    foreach ($mirror in $Mirrors) {
        if ([string]::IsNullOrWhiteSpace($mirror)) {
            $url = $direct
        }
        else {
            $url = ($mirror.TrimEnd('/')) + '/' + $direct
        }
        try {
            Write-Host "  GET $url"
            Invoke-Download -Url $url -OutFile $OutFile
            return $url
        }
        catch {
            Write-Warning "  mirror failed ($mirror): $($_.Exception.Message)"
        }
    }
    throw "all mirrors failed for $direct"
}

function Expand-ZipTo {
    param([string] $ZipPath, [string] $Destination)
    $stage = Join-Path $DownloadDir ('_x_' + [guid]::NewGuid().ToString('N'))
    Expand-Archive -LiteralPath $ZipPath -DestinationPath $stage -Force
    $children = @(Get-ChildItem -LiteralPath $stage)
    if ($children.Count -eq 1 -and $children[0].PSIsContainer) {
        $source = $children[0].FullName
    }
    else {
        $source = $stage
    }
    if (Test-Path -LiteralPath $Destination) {
        Remove-Item -LiteralPath $Destination -Recurse -Force
    }
    Move-Item -LiteralPath $source -Destination $Destination
    Remove-Item -LiteralPath $stage -Recurse -Force -ErrorAction SilentlyContinue
}

if ($Only) {
    $unknown = @($Only | Where-Object {
            $wanted = $_
            -not ($Deps | Where-Object { $_.Name -eq $wanted })
        })
    if ($unknown.Count -gt 0) {
        throw "unknown dependency name(s): $($unknown -join ', '). Known: $(($Deps | ForEach-Object { $_.Name }) -join ', ')"
    }
}

$selected = @($Deps | Where-Object { (-not $Only) -or ($Only -contains $_.Name) })
if ($selected.Count -eq 0) {
    throw "no dependency matched -Only $($Only -join ', ')"
}

Write-Host "TinyFarmRPG dependency fetch"
Write-Host "  repo     : $RepoRoot"
Write-Host "  external : $ExternalDir"
Write-Host "  cache    : $DownloadDir"
Write-Host "  mirrors  : $($Mirrors -join ', ')"
Write-Host "  total    : $($selected.Count) dependency(ies)"
Write-Host ''

$failed = @()
$fetched = 0
$skipped = 0
$started = Get-Date

foreach ($dep in $selected) {
    $name = $dep.Name
    $destination = Join-Path $ExternalDir $name
    $marker = Join-Path $destination $dep.Marker

    if ((Test-Path -LiteralPath $marker) -and -not $Force) {
        Write-Host "[skip ] $name"
        $skipped++
        continue
    }
    if ((Test-Path -LiteralPath $destination) -and -not (Test-Path -LiteralPath $marker) -and -not $Force) {
        Write-Warning "[warn ] $name exists but looks incomplete; re-run with -Force to replace it"
        $failed += $name
        continue
    }

    Write-Host "[fetch] $name"
    $zip = Join-Path $DownloadDir ($name + '.zip')
    try {
        if ($dep.ContainsKey('Release')) {
            $path = "$($dep.Repo)/releases/download/$($dep.Release)"
        }
        else {
            $path = "$($dep.Repo)/archive/refs/tags/$($dep.Tag).zip"
        }
        $usedUrl = Get-RemoteFile -PathOnGitHub $path -OutFile $zip

        if ($dep.ContainsKey('Sha256')) {
            $actual = (Get-FileHash -LiteralPath $zip -Algorithm SHA256).Hash.ToLowerInvariant()
            if ($actual -ne $dep.Sha256) {
                throw "sha256 mismatch (expected $($dep.Sha256), got $actual)"
            }
            Write-Host '  sha256 ok'
        }

        Expand-ZipTo -ZipPath $zip -Destination $destination

        $missingMarkers = @()
        $allMarkers = @($dep.Marker)
        if ($dep.ContainsKey('Extra')) {
            $allMarkers += $dep.Extra
        }
        foreach ($relative in $allMarkers) {
            $probe = Join-Path $destination $relative
            if (-not (Test-Path -LiteralPath $probe)) {
                $missingMarkers += $relative
            }
        }
        if ($missingMarkers.Count -gt 0) {
            throw "missing after extract: $($missingMarkers -join ', ')"
        }

        Write-Host "  ok -> $destination"
        Write-Host "  from $usedUrl"
        $fetched++
    }
    catch {
        Write-Warning "[fail ] $name : $($_.Exception.Message)"
        $failed += $name
    }
}

$elapsed = [int]((Get-Date) - $started).TotalSeconds
Write-Host ''
Write-Host "fetched=$fetched skipped=$skipped failed=$($failed.Count) elapsed=${elapsed}s"

$missingAll = @()
foreach ($dep in $Deps) {
    $probe = Join-Path (Join-Path $ExternalDir $dep.Name) $dep.Marker
    if (-not (Test-Path -LiteralPath $probe)) {
        $missingAll += $dep.Name
    }
}

if ($failed.Count -gt 0) {
    Write-Warning "failed this run: $($failed -join ', ')"
}
if ($missingAll.Count -gt 0) {
    Write-Warning "still missing in external/: $($missingAll -join ', ')"
    Write-Warning 'configure will try FetchContent (needs github.com) for those; fix the mirror or place sources manually.'
    exit 1
}

Write-Host ''
Write-Host 'All dependencies are in place. Next:'
Write-Host '  cmake --preset debug'
Write-Host '  cmake --build --preset debug'
Write-Host ''
Write-Host 'Note: assets/ is not tracked in git. Without it the build still succeeds but the'
Write-Host 'game cannot render/play; restore assets/ from your asset package before running.'
exit 0
