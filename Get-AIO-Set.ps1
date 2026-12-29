<#
Get-AIO-Set.ps1 -- download every mod the 0ctoRim Landscape AIO needs, in one command.

Usage
  powershell -NoProfile -ExecutionPolicy Bypass -File Get-AIO-Set.ps1
  powershell -NoProfile -ExecutionPolicy Bypass -File Get-AIO-Set.ps1 -OutDir "D:\Downloads"
  powershell -NoProfile -ExecutionPolicy Bypass -File Get-AIO-Set.ps1 -List

What it does
  1. Reads the current builds list from this repository:
         https://raw.githubusercontent.com/octoprocessor/0cto-tester-set/main/current-builds.json
     The list names, for each mod the AIO needs, the newest full-set release, every part with
     its size and download URL, and any update that applies on top of that full set.
  2. Downloads every part into <OutDir>\<mod>-<version>\ .  A part that is already there at
     the right size is kept, so a stopped run resumes.
  3. Joins the parts of each mod, byte for byte, into ONE archive in <OutDir>:
         Octos Mountains.7z
         Octos Volcanic Tundra and Crags <version>.7z
         0ctoRim Landscape AIO <version> FOMOD.7z
     (the parts are one 7z stream cut into pieces; joining them rebuilds the original archive).
  4. Downloads any newer update archive for the AIO into <OutDir> as well.
  5. Runs 7z t on every archive: every member's CRC is checked.
  6. Prints the install order.

Mods it fetches (the three the AIO needs, in install order):
  1. Octo's Mountains                - Octos Mountains.esp
  2. Octos Volcanic Tundra and Crags - OctosVolcanicCrags.esm
  3. 0ctoRim Landscape AIO           - 0ctoRim Landscape.esp (masters both of the above)

Needs: Windows PowerShell 5.1 or later, curl.exe (ships with Windows 10 1803+), 7-Zip installed
(7-zip.org) for the archive test.  About 36 GB free disk space: twice the download.

Exit codes: 0 ok, 1 the list could not be read, 2 download failed, 3 join failed, 4 archive test failed.
#>
param(
    [string]$OutDir = (Join-Path $env:USERPROFILE 'Downloads'),
    [string]$ListUrl = 'https://raw.githubusercontent.com/octoprocessor/0cto-tester-set/main/current-builds.json',
    [switch]$List
)

$ErrorActionPreference = 'Stop'

# Window title and icon: the octopus in a gear from the same repository.  Optional - a failure
# here must never stop the download.
try { $Host.UI.RawUI.WindowTitle = '0cto tester set - download' } catch { }
try {
    $iconUrl = 'https://raw.githubusercontent.com/octoprocessor/0cto-tester-set/main/octo-gear.ico'
    $iconPath = Join-Path $env:TEMP 'octo-gear.ico'
    if (-not (Test-Path -LiteralPath $iconPath)) {
        Invoke-WebRequest -Uri $iconUrl -OutFile $iconPath -UseBasicParsing
    }
    if (-not ('Octo.ConsoleIcon' -as [type])) {
        Add-Type -Namespace Octo -Name ConsoleIcon -MemberDefinition @'
[DllImport("kernel32.dll")] public static extern System.IntPtr GetConsoleWindow();
[DllImport("user32.dll", CharSet = System.Runtime.InteropServices.CharSet.Unicode)]
public static extern System.IntPtr LoadImage(System.IntPtr hInst, string name, uint type, int cx, int cy, uint flags);
[DllImport("user32.dll")] public static extern System.IntPtr SendMessage(System.IntPtr hWnd, uint msg, System.IntPtr wParam, System.IntPtr lParam);
'@
    }
    $hwnd = [Octo.ConsoleIcon]::GetConsoleWindow()
    if ($hwnd -ne [System.IntPtr]::Zero) {
        $hIcon = [Octo.ConsoleIcon]::LoadImage([System.IntPtr]::Zero, $iconPath, 1, 0, 0, 0x10)
        if ($hIcon -ne [System.IntPtr]::Zero) {
            [void][Octo.ConsoleIcon]::SendMessage($hwnd, 0x0080, [System.IntPtr]0, $hIcon)
            [void][Octo.ConsoleIcon]::SendMessage($hwnd, 0x0080, [System.IntPtr]1, $hIcon)
        }
    }
} catch { }

function Format-Size([int64]$Bytes) {
    if ($Bytes -ge 1GB) { return ('{0:N2} GiB' -f ($Bytes / 1GB)) }
    return ('{0:N1} MiB' -f ($Bytes / 1MB))
}

function Find-SevenZip {
    $cands = @()
    $c = Get-Command 7z.exe -ErrorAction SilentlyContinue
    if ($c) { $cands += $c.Source }
    $cands += (Join-Path $env:ProgramFiles '7-Zip\7z.exe')
    $cands += (Join-Path ${env:ProgramFiles(x86)} '7-Zip\7z.exe')
    # 7-Zip can be installed on another drive; it records its own folder here
    $reg = Get-ItemProperty 'HKLM:\SOFTWARE\7-Zip' -ErrorAction SilentlyContinue
    if ($reg) {
        if ($reg.Path64) { $cands += (Join-Path $reg.Path64 '7z.exe') }
        if ($reg.Path) { $cands += (Join-Path $reg.Path '7z.exe') }
    }
    foreach ($x in $cands) { if ($x -and (Test-Path -LiteralPath $x)) { return $x } }
    return $null
}

# A small progress window carrying the octopus-in-a-gear icon.  Windows Terminal does not show a
# console program's own icon, so a classic console host is not enough; this window shows it
# everywhere.  Optional: with -List, or if WinForms is unavailable, the script runs console-only.
$form = $null
$statusLabel = $null
function Show-Status([string]$Text) {
    if ($script:form) {
        try {
            $script:statusLabel.Text = $Text
            [System.Windows.Forms.Application]::DoEvents()
        } catch { }
    }
}
if (-not $List) {
    try {
        Add-Type -AssemblyName System.Windows.Forms
        Add-Type -AssemblyName System.Drawing
        $form = New-Object System.Windows.Forms.Form
        $form.Text = '0cto tester set - download'
        $form.Width = 540
        $form.Height = 150
        $form.StartPosition = 'CenterScreen'
        $form.FormBorderStyle = 'FixedDialog'
        $form.MaximizeBox = $false
        $form.TopMost = $true
        if (Test-Path -LiteralPath $iconPath) { $form.Icon = New-Object System.Drawing.Icon $iconPath }
        $statusLabel = New-Object System.Windows.Forms.Label
        $statusLabel.Dock = 'Fill'
        $statusLabel.Padding = New-Object System.Windows.Forms.Padding(10)
        $statusLabel.Font = New-Object System.Drawing.Font('Segoe UI', 9)
        $statusLabel.Text = 'starting ...'
        $progress = New-Object System.Windows.Forms.ProgressBar
        $progress.Dock = 'Bottom'
        $progress.Height = 16
        $progress.Style = 'Marquee'
        $progress.MarqueeAnimationSpeed = 30
        $form.Controls.Add($statusLabel)
        $form.Controls.Add($progress)
        $form.Show()
        [System.Windows.Forms.Application]::DoEvents()
    } catch {
        $form = $null
    }
}

Write-Host "reading the current builds list from GitHub ..."
try {
    $doc = Invoke-RestMethod -Method Get -Uri $ListUrl -Headers @{ 'User-Agent' = 'Get-AIO-Set' }
} catch {
    Write-Host "could not read the list: $($_.Exception.Message)"
    Write-Host "URL: $ListUrl"
    exit 1
}
$mods = @($doc.mods | Sort-Object order)
if ($mods.Count -eq 0) {
    Write-Host "the list at $ListUrl names no mods."
    exit 1
}

$totalBytes = [int64]0
foreach ($m in $mods) {
    foreach ($p in @($m.parts)) { $totalBytes += [int64]$p.size }
    foreach ($u in @($m.updates)) { $totalBytes += [int64]$u.size }
}

Write-Host ""
Write-Host "list written : $($doc.generated)   ($($doc.repo))"
foreach ($m in $mods) {
    $mb = [int64]0
    foreach ($p in @($m.parts)) { $mb += [int64]$p.size }
    Write-Host ("{0}. {1} {2}  ({3} part(s), {4}) -> {5}" -f $m.order, $m.mod, $m.version, @($m.parts).Count, (Format-Size $mb), $m.archive)
    foreach ($p in @($m.parts)) { Write-Host ("      {0,14:N0}  {1}" -f $p.size, $p.name) }
    foreach ($u in @($m.updates)) { Write-Host ("      update {0}: {1}  ({2})" -f $u.version, $u.name, (Format-Size ([int64]$u.size))) }
}
Write-Host ""
Write-Host "total download: $(Format-Size $totalBytes)"
if ($List) { exit 0 }

$haveCurl = [bool](Get-Command curl.exe -ErrorAction SilentlyContinue)
$sevenZip = Find-SevenZip
New-Item -ItemType Directory -Force -Path $OutDir | Out-Null

function Get-Part([string]$Url, [string]$Dest, [int64]$Size) {
    if ((Test-Path -LiteralPath $Dest) -and ((Get-Item -LiteralPath $Dest).Length -eq $Size)) {
        Write-Host ("   have   {0}" -f (Split-Path -Leaf $Dest))
        Show-Status ("have   " + (Split-Path -Leaf $Dest))
        return $true
    }
    Write-Host ("   get    {0}" -f (Split-Path -Leaf $Dest))
    Show-Status ("downloading " + (Split-Path -Leaf $Dest))
    if ($haveCurl) {
        $curlArgs = @('-L', '--fail', '--retry', '5', '--retry-delay', '3')
        if (Test-Path -LiteralPath $Dest) { $curlArgs += @('-C', '-') }
        $curlArgs += @('-o', $Dest, $Url)
        & curl.exe @curlArgs
        if ($LASTEXITCODE -ne 0) {
            Write-Host "download failed ($(Split-Path -Leaf $Dest), curl exit $LASTEXITCODE). Run the script again to resume."
            return $false
        }
    } else {
        Invoke-WebRequest -Uri $Url -OutFile $Dest -UseBasicParsing
    }
    $got = (Get-Item -LiteralPath $Dest).Length
    if ($got -ne $Size) {
        Write-Host "size mismatch for $(Split-Path -Leaf $Dest): got $got, expected $Size. Delete it and run again."
        return $false
    }
    return $true
}

$done = @()
foreach ($m in $mods) {
    $slug = (($m.mod -replace "'", '') -replace '[^A-Za-z0-9]+', '-').Trim('-') + '-' + $m.version
    $dir = Join-Path $OutDir $slug
    New-Item -ItemType Directory -Force -Path $dir | Out-Null
    Write-Host ""
    Write-Host "$($m.mod) $($m.version)"
    Write-Host "   into $dir"
    Show-Status ("$($m.mod) $($m.version)")

    $parts = @($m.parts)
    $local = @()
    $want = [int64]0
    foreach ($p in $parts) {
        $dest = Join-Path $dir $p.name
        $local += $dest
        $want += [int64]$p.size
        if (-not (Get-Part $p.url $dest ([int64]$p.size))) { exit 2 }
    }

    $out = Join-Path $OutDir $m.archive
    Write-Host ""
    Write-Host "   joining $($local.Count) part(s) into $($m.archive) ..."
    Show-Status ("joining $($m.archive)")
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
    $len = (Get-Item -LiteralPath $out).Length
    if ($len -ne $want) { Write-Host "join size is $len, expected $want."; exit 3 }
    Write-Host ("   wrote {0}  ({1:N0} bytes)" -f $out, $len)

    if ($sevenZip) {
        Show-Status ("checking $($m.archive)")
        & $sevenZip t $out | Select-Object -Last 4
        if ($LASTEXITCODE -ne 0) {
            Write-Host "7-Zip rejected $($m.archive) (exit $LASTEXITCODE). Delete $dir and run the script again."
            exit 4
        }
    } else {
        Write-Host "   7-Zip was not found, so this archive was not test-opened."
    }
    $done += $out
}

foreach ($m in $mods) {
    foreach ($u in @($m.updates)) {
        Write-Host ""
        Write-Host "update for $($m.mod): $($u.name)"
        $dest = Join-Path $OutDir $u.name
        if (-not (Get-Part $u.url $dest ([int64]$u.size))) { exit 2 }
        if ($sevenZip) {
            & $sevenZip t $dest | Select-Object -Last 4
            if ($LASTEXITCODE -ne 0) {
                Write-Host "7-Zip rejected $($u.name) (exit $LASTEXITCODE). Delete it and run the script again."
                exit 4
            }
        }
        $done += $dest
    }
}

if (-not $sevenZip) {
    Write-Host ""
    Write-Host "7-Zip was not found, so the archives were not test-opened. Install it from https://www.7-zip.org/download.html."
}

if ($form) { try { $form.Close(); $form.Dispose() } catch { }; $form = $null }

Write-Host ""
Write-Host "done. Files in $OutDir :"
foreach ($f in $done) { Write-Host "   $f" }
Write-Host ""
Write-Host "next steps"
Write-Host "  1. Vortex: Mods -> Install from file. Install in this order, then enable all three:"
Write-Host "       a. $(@($mods)[0].archive)"
Write-Host "       b. $(@($mods)[1].archive)"
Write-Host "       c. $(@($mods)[2].archive)   (answer the installer page)"
Write-Host "  2. Load order: Octo's Mountains above Octos Volcanic Tundra and Crags, and the AIO last."
Write-Host "  3. Do not run Clean Masters on any of them."
$updates = @()
foreach ($m in $mods) { foreach ($u in @($m.updates)) { $updates += $u } }
if ($updates.Count -gt 0) {
    Write-Host "  4. Then apply the AIO update: Mods pane -> right-click the AIO mod -> Open in Explorer,"
    Write-Host "     and extract into that folder, overwriting the files it carries:"
    foreach ($u in $updates) { Write-Host "       $($u.name)" }
}
Write-Host "  5. Delete the per-mod part folders in $OutDir when you no longer need them."
exit 0
