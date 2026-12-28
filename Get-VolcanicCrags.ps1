<#
Get-VolcanicCrags.ps1 -- download the newest Octos Volcanic Tundra and Crags test build from GitHub in one command.

Usage
  powershell -NoProfile -ExecutionPolicy Bypass -File Get-VolcanicCrags.ps1
  powershell -NoProfile -ExecutionPolicy Bypass -File Get-VolcanicCrags.ps1 -OutDir "D:\Downloads"
  powershell -NoProfile -ExecutionPolicy Bypass -File Get-VolcanicCrags.ps1 -List

What it does
  1. Asks the GitHub API for the newest release of octoprocessor/0cto-tester-set that carries an
     Octos Volcanic Tundra and Crags full set (Octos.Volcanic.Tundra.and.Crags.<version>.7z).
     Update archives are ignored: they apply over an older full set, never over a fresh install.
  2. Downloads every part into <OutDir>\Volcanic-Crags-<version>\ .  A part that is already there
     at the right size is kept, so a stopped run resumes.
  3. Joins the parts, byte for byte, into ONE archive:
         <OutDir>\Octos Volcanic Tundra and Crags <version>.7z
     (the parts are one 7z stream cut into pieces; joining them rebuilds the original archive).
  4. Runs 7z t on the archive: every member's CRC is checked.  That is the proof the download and
     the join are intact.
  5. Prints the last step: drag the .7z into Vortex (Mods -> Install from file).

This is one of the two mods the 0ctoRim Landscape AIO needs.  It provides OctosVolcanicCrags.esm,
which is a master of 0ctoRim Landscape.esp, so the AIO will not load while this mod is missing.

Needs: Windows PowerShell 5.1 or later, curl.exe (ships with Windows 10 1803+), 7-Zip installed
(7-zip.org) for the archive test.  About 2.6 GB free disk space, twice the download.

Exit codes: 0 ok, 1 no release found, 2 download failed, 3 join failed, 4 archive test failed.
#>
param(
    [string]$OutDir = (Join-Path $env:USERPROFILE 'Downloads'),
    [string]$Repo = 'octoprocessor/0cto-tester-set',
    [switch]$List
)

$ErrorActionPreference = 'Stop'

$api = "https://api.github.com/repos/$Repo/releases?per_page=100"
$headers = @{ 'User-Agent' = 'Get-VolcanicCrags'; 'Accept' = 'application/vnd.github+json' }
Write-Host "asking GitHub for the releases of $Repo ..."
try {
    $releases = Invoke-RestMethod -Method Get -Uri $api -Headers $headers
} catch {
    Write-Host "could not reach the GitHub API: $($_.Exception.Message)"
    exit 1
}

$cands = @()
foreach ($r in @($releases)) {
    $full = @($r.assets | Where-Object {
            $_.name -match '^Octos[.\s]Volcanic[.\s]Tundra[.\s]and[.\s]Crags' -and
            $_.name -notmatch 'update' -and
            $_.name -match '\.7z(\.\d{3})?$'
        })
    if ($full.Count -gt 0) {
        $cands += [pscustomobject]@{ Rel = $r; Assets = $full }
    }
}
if ($cands.Count -eq 0) {
    Write-Host "no release of $Repo carries an Octos Volcanic Tundra and Crags full set."
    exit 1
}
$cands = @($cands | Sort-Object -Property @{ Expression = { [datetime]$_.Rel.published_at } } -Descending)
$pick = $cands[0]
$parts = @($pick.Assets | Sort-Object -Property @{ Expression = { if ($_.name -match '\.7z\.(\d{3})$') { [int]$matches[1] } else { 1 } } })

# the version is the one in the archive name (for example 0P0.28.0); an unversioned set falls back to the release tag
$first = $parts[0].name
if ($first -match '\.(0P\d+(?:\.\d+)*)\.7z') { $version = $matches[1] } else { $version = $pick.Rel.tag_name }
$outName = "Octos Volcanic Tundra and Crags $version.7z"
$totalMb = [math]::Round((($parts | Measure-Object Size -Sum).Sum / 1MB), 0)

Write-Host ""
Write-Host "newest Volcanic Crags : $version  ($($pick.Rel.published_at))"
Write-Host "file                  : $outName  ($totalMb MB in $($parts.Count) part(s))"
foreach ($a in $parts) {
    Write-Host ("   {0,10:N0}  {1}" -f $a.size, $a.name)
}
if ($List) { exit 0 }

$dir = Join-Path $OutDir "Volcanic-Crags-$version"
New-Item -ItemType Directory -Force -Path $dir | Out-Null
$haveCurl = [bool](Get-Command curl.exe -ErrorAction SilentlyContinue)
Write-Host ""
Write-Host "downloading into $dir"

$local = @()
foreach ($a in $parts) {
    $dest = Join-Path $dir $a.name
    $local += $dest
    if ((Test-Path -LiteralPath $dest) -and ((Get-Item -LiteralPath $dest).Length -eq $a.size)) {
        Write-Host ("   have   {0}" -f $a.name)
        continue
    }
    Write-Host ("   get    {0}" -f $a.name)
    if ($haveCurl) {
        $curlArgs = @('-L', '--fail', '--retry', '5', '--retry-delay', '3')
        if (Test-Path -LiteralPath $dest) { $curlArgs += @('-C', '-') }
        $curlArgs += @('-o', $dest, $a.browser_download_url)
        & curl.exe @curlArgs
        if ($LASTEXITCODE -ne 0) {
            Write-Host "download failed ($($a.name), curl exit $LASTEXITCODE). Run the script again to resume."
            exit 2
        }
    } else {
        Invoke-WebRequest -Uri $a.browser_download_url -OutFile $dest -UseBasicParsing
    }
    $got = (Get-Item -LiteralPath $dest).Length
    if ($got -ne $a.size) {
        Write-Host "size mismatch for $($a.name): got $got, expected $($a.size). Delete it and run again."
        exit 2
    }
}

$out = Join-Path $OutDir $outName
Write-Host ""
Write-Host "joining $($local.Count) part(s) into $out ..."
if (Test-Path -LiteralPath $out) { Remove-Item -LiteralPath $out -Force }
if ($local.Count -eq 1) {
    Copy-Item -LiteralPath $local[0] -Destination $out -Force
} else {
    $fs = [System.IO.File]::Create($out)
    try {
        foreach ($p in $local) {
            $in = [System.IO.File]::OpenRead($p)
            try { $in.CopyTo($fs, 4194304) } finally { $in.Close() }
        }
    } finally {
        $fs.Close()
    }
}
if (-not (Test-Path -LiteralPath $out)) { Write-Host "join failed: $out was not written."; exit 3 }
Write-Host ("   wrote {0}  ({1:N0} bytes)" -f $out, (Get-Item -LiteralPath $out).Length)

$sevenZip = @(
    (Get-Command 7z.exe -ErrorAction SilentlyContinue | Select-Object -ExpandProperty Source)
    (Join-Path $env:ProgramFiles '7-Zip\7z.exe')
    (Join-Path ${env:ProgramFiles(x86)} '7-Zip\7z.exe')
) + @(
    # 7-Zip can be installed on another drive; it records its own folder here
    (Get-ItemProperty 'HKLM:\SOFTWARE\7-Zip' -ErrorAction SilentlyContinue | ForEach-Object { $_.Path64; $_.Path } | ForEach-Object { if ($_) { Join-Path $_ '7z.exe' } })
) | Where-Object { $_ -and (Test-Path -LiteralPath $_) } | Select-Object -First 1

if ($sevenZip) {
    Write-Host ""
    Write-Host "checking the archive with 7-Zip (CRC of every member) ..."
    & $sevenZip t $out | Select-Object -Last 5
    if ($LASTEXITCODE -ne 0) {
        Write-Host "7-Zip rejected the archive (exit $LASTEXITCODE). Delete $dir and run the script again."
        exit 4
    }
} else {
    Write-Host ""
    Write-Host "7-Zip was not found, so the archive was not test-opened. Install it from https://www.7-zip.org/download.html to check, or to extract by hand."
}

Write-Host ""
Write-Host "done: $out"
Write-Host ""
Write-Host "next steps"
Write-Host "  1. Vortex: Mods -> Install from file -> pick the .7z above (or drag the file onto the Mods pane)."
Write-Host "  2. The mod provides OctosVolcanicCrags.esm. It is a master of the AIO plugin, so the AIO will not load without it."
Write-Host "  3. Enable it above the AIO in the load order. Do not run Clean Masters on it."
Write-Host "  4. Download the other dependency with Get-OctosMountains.ps1 (Octos Mountains.esp)."
Write-Host "  5. Already on an older full set? The same release may carry a small update-<version>.7z to apply over it instead."
Write-Host "  6. Delete the folder $dir when you no longer need the parts."
exit 0
