# Quicken 2017 offline patcher
# Copyright (C) 2026 barberd
#
# This program is free software: you can redistribute it and/or modify
# it under the terms of the GNU General Public License as published by
# the Free Software Foundation, either version 3 of the License, or
# (at your option) any later version. See the LICENSE file for details.
#
# This program is distributed WITHOUT ANY WARRANTY; without even the
# implied warranty of MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.

# Quicken 2017 offline binary patcher for R20.5 and R20.6.
# Patches files in place; ships no Intuit binaries.
# Usage (elevated):  powershell -ExecutionPolicy Bypass -File patch.ps1 [-QuickenDir <path>] [-Restore] [-KeepUpdater]
param(
    [string]$QuickenDir = '',
    [switch]$Restore,
    [switch]$KeepUpdater
)
$ErrorActionPreference = 'Stop'

# The only binary change is a single IL byte in qw.exe: the WPF main-window
# content setter 'set_UserControlContent' is made to return immediately
# (IL[0] ldarg.0 0x02 -> ret 0x2A), so the Quicken ID sign-in overlay is never
# rendered into the main window. This leaves all other logic (including the
# true, unauthenticated state) intact and does not depend on faking a
# signed-up/registered state, so it also suppresses the white screen on data
# files that carry a dataset/registration flag.
#
# The setter lives in the embedded managed 'qw' assembly at the same file
# offset (0x14320) in both R20.5 and R20.6 (the managed method is byte-identical
# across the two releases; the file-size difference is elsewhere).
#
# For each release and file: stock MD5, patched MD5, and the byte edits.
# Each edit is Offset (int), Pre (context bytes immediately before Offset),
# Old, New. Pre/Old/New are hex strings; Pre is verified before patching.
$Releases = @{
    'R20.5' = @{
        'qw.exe' = @{
            Stock = '48c8bfc0abe3ca991ab1fbd8e175418b'; Patched = 'e5eeb51104214589a101bdd2b8c029ab'
            Edits = @(
                @{ Offset = 0x14320; Pre = '03007900000000000000'; Old = '02'; New = '2a' }
            )
        }
    }
    'R20.6' = @{
        'qw.exe' = @{
            Stock = '8b7ce0ecaf8703b56ba1b833dff3c6bf'; Patched = '0b5b9909542320abf6878b7d038458eb'
            Edits = @(
                @{ Offset = 0x14320; Pre = '03007900000000000000'; Old = '02'; New = '2a' }
            )
        }
    }
}

# Files this patcher touches (used for detection, patch, backup, and restore).
$TargetFiles = @('qw.exe')

function Get-Md5([string]$Path) {
    $md5 = [System.Security.Cryptography.MD5]::Create()
    $fs = [System.IO.File]::OpenRead($Path)
    try { return ([BitConverter]::ToString($md5.ComputeHash($fs)) -replace '-', '').ToLower() }
    finally { $fs.Close() }
}
function HexToBytes([string]$h) {
    $b = New-Object byte[] ($h.Length / 2)
    for ($i = 0; $i -lt $b.Length; $i++) { $b[$i] = [Convert]::ToByte($h.Substring($i * 2, 2), 16) }
    return ,$b
}
function Match-At([byte[]]$Data, [int]$Off, [byte[]]$Expect) {
    if ($Off -lt 0 -or $Off + $Expect.Length -gt $Data.Length) { return $false }
    for ($i = 0; $i -lt $Expect.Length; $i++) { if ($Data[$Off + $i] -ne $Expect[$i]) { return $false } }
    return $true
}

# Locate the Quicken install folder.
if (-not $QuickenDir) {
    $candidates = @()
    $ini = Join-Path $env:ProgramData 'Intuit\Quicken\Config\QUICKEN.INI'
    if (Test-Path $ini) {
        $m = Select-String -Path $ini -Pattern '^\s*InstallPath\s*=\s*(.+)$' | Select-Object -First 1
        if ($m) { $candidates += $m.Matches[0].Groups[1].Value.Trim() }
    }
    if (${env:ProgramFiles(x86)}) { $candidates += (Join-Path ${env:ProgramFiles(x86)} 'Quicken') }
    $candidates += (Join-Path $env:ProgramFiles 'Quicken')
    foreach ($c in $candidates) { if (Test-Path (Join-Path $c 'qw.exe')) { $QuickenDir = $c; break } }
}
if (-not $QuickenDir -or -not (Test-Path (Join-Path $QuickenDir 'qw.exe'))) {
    throw "Quicken folder not found. Pass -QuickenDir `"C:\path\to\Quicken`"."
}
Write-Host "Quicken folder: $QuickenDir"
if (Get-Process -Name qw -ErrorAction SilentlyContinue) { throw 'Quicken (qw.exe) is running. Close it and try again.' }

$updater   = Join-Path $QuickenDir 'quickenPatch.exe'
$updaterOff = "$updater.disabled"
$iniPath   = Join-Path $env:ProgramData 'Intuit\Quicken\Config\QUICKEN.INI'

# ---------------------------------------------------------------- restore
if ($Restore) {
    foreach ($f in $TargetFiles) {
        $dst = Join-Path $QuickenDir $f; $bak = "$dst.prepatch"
        if (Test-Path $bak) { Copy-Item $bak $dst -Force; Write-Host "Restored $f from $f.prepatch" }
        else { Write-Host "No backup for $f, left as is" }
    }
    if ((Test-Path $updaterOff) -and -not (Test-Path $updater)) { Rename-Item $updaterOff 'quickenPatch.exe'; Write-Host 'Re-enabled quickenPatch.exe' }
    if (Test-Path "$iniPath.prepatch") { Copy-Item "$iniPath.prepatch" $iniPath -Force; Write-Host 'Restored QUICKEN.INI from QUICKEN.INI.prepatch' }
    Write-Host 'Restore complete.'
    return
}

# ---------------------------------------------------------------- detect release
$release = $null
foreach ($r in $Releases.Keys) {
    $ok = $true
    foreach ($f in $Releases[$r].Keys) {
        $spec = $Releases[$r][$f]; $h = Get-Md5 (Join-Path $QuickenDir $f)
        if ($h -ne $spec.Stock -and $h -ne $spec.Patched) { $ok = $false }
    }
    if ($ok) { $release = $r; break }
}
if (-not $release) {
    Write-Host 'Installed files match neither R20.5 nor R20.6 (stock or patched):'
    foreach ($f in $TargetFiles) { Write-Host ("  {0}: {1}" -f $f, (Get-Md5 (Join-Path $QuickenDir $f))) }
    throw 'Unknown version. Nothing changed. This patcher supports Quicken 2017 R20.5 and R20.6 only.'
}
Write-Host "Detected release: $release"

# ---------------------------------------------------------------- patch each file in place
foreach ($f in $Releases[$release].Keys) {
    $spec = $Releases[$release][$f]; $dst = Join-Path $QuickenDir $f
    $h = Get-Md5 $dst
    if ($h -eq $spec.Patched) { Write-Host "$f already patched"; continue }
    if ($h -ne $spec.Stock)   { throw "$f hash $h is neither stock nor patched for $release; aborting." }

    $bytes = [System.IO.File]::ReadAllBytes($dst)
    foreach ($e in $spec.Edits) {
        $pre = HexToBytes $e.Pre; $old = HexToBytes $e.Old; $new = HexToBytes $e.New
        if (-not (Match-At $bytes ($e.Offset - $pre.Length) $pre)) { throw "$f: context bytes before offset 0x$('{0:X}' -f $e.Offset) do not match; aborting." }
        if (-not (Match-At $bytes $e.Offset $old)) { throw "$f: bytes at offset 0x$('{0:X}' -f $e.Offset) do not match expected; aborting." }
    }
    $bak = "$dst.prepatch"
    if (-not (Test-Path $bak)) { Copy-Item $dst $bak; Write-Host "Backed up $f to $f.prepatch" }
    foreach ($e in $spec.Edits) {
        $new = HexToBytes $e.New
        for ($i = 0; $i -lt $new.Length; $i++) { $bytes[$e.Offset + $i] = $new[$i] }
    }
    [System.IO.File]::WriteAllBytes($dst, $bytes)
    $after = Get-Md5 $dst
    if ($after -ne $spec.Patched) { Copy-Item $bak $dst -Force; throw "$f: patched hash $after != expected $($spec.Patched); file restored from backup." }
    Write-Host "Patched $f"
}

# ---------------------------------------------------------------- updater
if ($KeepUpdater) {
    Write-Host 'Leaving quickenPatch.exe enabled (-KeepUpdater).'
} elseif (Test-Path $updater) {
    if (Test-Path $updaterOff) { Remove-Item $updaterOff -Force }
    Rename-Item $updater 'quickenPatch.exe.disabled'
    Write-Host 'Disabled quickenPatch.exe (renamed to quickenPatch.exe.disabled)'
} else { Write-Host 'quickenPatch.exe already disabled' }

# ---------------------------------------------------------------- QUICKEN.INI [Registration]
if (-not (Test-Path $iniPath)) { throw "QUICKEN.INI not found at $iniPath. Run Quicken once, close it, then re-run this script." }
if (-not (Test-Path "$iniPath.prepatch")) { Copy-Item $iniPath "$iniPath.prepatch"; Write-Host 'Backed up QUICKEN.INI to QUICKEN.INI.prepatch' }
$wantKeys = @('RegisteredVersion', 'SkipQuickenIDReg')
$wantVals = @{ 'RegisteredVersion' = '2600'; 'SkipQuickenIDReg' = 'TRUE' }
$lines = [System.Collections.Generic.List[string]]([System.IO.File]::ReadAllLines($iniPath, [System.Text.Encoding]::Default))
$start = -1
for ($i = 0; $i -lt $lines.Count; $i++) { if ($lines[$i].Trim() -ieq '[Registration]') { $start = $i; break } }
if ($start -lt 0) { $lines.Add('[Registration]'); $start = $lines.Count - 1 }
$end = $lines.Count
for ($i = $start + 1; $i -lt $lines.Count; $i++) { if ($lines[$i].TrimStart().StartsWith('[')) { $end = $i; break } }
for ($i = $end - 1; $i -gt $start; $i--) {
    $k = ($lines[$i] -split '=', 2)[0].Trim()
    if ($wantKeys -contains $k) { $lines.RemoveAt($i); $end-- }
}
$ins = $end
foreach ($k in $wantKeys) { $lines.Insert($ins, "$k=$($wantVals[$k])"); $ins++ }
[System.IO.File]::WriteAllLines($iniPath, $lines, [System.Text.Encoding]::Default)
Write-Host 'QUICKEN.INI [Registration]: RegisteredVersion=2600, SkipQuickenIDReg=TRUE'

Write-Host ''
Write-Host "Done. Quicken 2017 $release is patched."
