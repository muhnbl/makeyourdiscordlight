<#
.SYNOPSIS
    MakeYourDiscordLight - Lightweight Discord Debloater + OpenAsar Patcher with WPF GUI.
.DESCRIPTION
    Run directly via:
      irm https://raw.githubusercontent.com/muhnbl/makeyourdiscordlight/main/patch.ps1 | iex
    Supports Stable, PTB, and Canary channels on Windows PowerShell 5.1 and PowerShell 7+.
    Preserves animations, voice/video/screen share, and game activity/Rich Presence by default.
#>
param(
    [switch]$Silent,
    [switch]$Restore,
    [switch]$NoGui,
    [ValidateSet('Auto', 'Discord', 'DiscordPTB', 'DiscordCanary')]
    [string]$Channel = 'Auto',
    [ValidateSet('Gamer', 'Balanced', 'Safe')]
    [string]$Preset = 'Gamer'
)

$ErrorActionPreference = 'Stop'
$Script:AppName = 'MakeYourDiscordLight'
$Script:AppVersion = '1.0.0'
$Script:OpenAsarUrl = 'https://github.com/GooseMod/OpenAsar/releases/download/nightly/app.asar'
$Script:TaskName = 'MakeYourDiscordLight-AutoRepatch'
$Script:StateDir = Join-Path $env:LOCALAPPDATA 'MakeYourDiscordLight'
$Script:ConfigPath = Join-Path $Script:StateDir 'config.json'
$Script:RepatchScriptPath = Join-Path $Script:StateDir 'repatch.ps1'
$Script:HasExplicitPreset = $PSBoundParameters.ContainsKey('Preset')

# Ensure TLS 1.2 for Windows PowerShell 5.1
try {
    [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
} catch {}

# ---------------------------------------------------------------------------
# Core Helpers (Pure functions, testable without GUI)
# ---------------------------------------------------------------------------

function Write-Utf8NoBom {
    param(
        [Parameter(Mandatory = $true)][string]$Path,
        [Parameter(Mandatory = $true)][string]$Content
    )
    $parent = Split-Path -Parent $Path
    if ($parent -and -not (Test-Path $parent)) {
        New-Item -ItemType Directory -Force -Path $parent | Out-Null
    }
    $enc = New-Object System.Text.UTF8Encoding($false)
    [System.IO.File]::WriteAllText($Path, $Content, $enc)
}

function Get-LatestAppDir {
    param([string]$LocalRoot)
    if (-not (Test-Path $LocalRoot)) { return $null }
    $dirs = @(Get-ChildItem -Path $LocalRoot -Directory -Filter 'app-*' -ErrorAction SilentlyContinue)
    if ($dirs.Count -eq 0) { return $null }

    $sorted = $dirs | Sort-Object -Descending -Property {
        $verText = $_.Name -replace '^app-', ''
        try {
            [version]$verText
        } catch {
            [version]'0.0.0.0'
        }
    }, Name
    return ($sorted | Select-Object -First 1)
}

function Get-DiscordChannels {
    $defs = @(
        @{ Key = 'Discord';       Label = 'Discord (Stable)'; LocalName = 'Discord';       RoamName = 'discord';       ExeName = 'Discord.exe';       ProcName = 'Discord' }
        @{ Key = 'DiscordPTB';    Label = 'Discord PTB';      LocalName = 'DiscordPTB';    RoamName = 'discordptb';    ExeName = 'DiscordPTB.exe';    ProcName = 'DiscordPTB' }
        @{ Key = 'DiscordCanary'; Label = 'Discord Canary';   LocalName = 'DiscordCanary'; RoamName = 'discordcanary'; ExeName = 'DiscordCanary.exe'; ProcName = 'DiscordCanary' }
    )

    $found = @()
    foreach ($d in $defs) {
        $localRoot = Join-Path $env:LOCALAPPDATA $d.LocalName
        if (-not (Test-Path $localRoot)) { continue }

        $appDir = Get-LatestAppDir -LocalRoot $localRoot
        if (-not $appDir) { continue }

        $asarPath = Join-Path $appDir.FullName 'resources\app.asar'
        $asarSize = if (Test-Path $asarPath) { (Get-Item $asarPath).Length } else { 0 }
        $isOpenAsar = ($asarSize -gt 0 -and $asarSize -lt 150000)
        $roamRoot = Join-Path $env:APPDATA $d.RoamName

        $found += [PSCustomObject]@{
            Key        = $d.Key
            Label      = $d.Label
            LocalRoot  = $localRoot
            AppDir     = $appDir.FullName
            AppVersion = $appDir.Name
            RoamRoot   = $roamRoot
            ExeName    = $d.ExeName
            ExePath    = Join-Path $appDir.FullName $d.ExeName
            UpdateExe  = Join-Path $localRoot 'Update.exe'
            ProcName   = $d.ProcName
            AsarPath   = $asarPath
            AsarSize   = $asarSize
            IsOpenAsar = $isOpenAsar
        }
    }
    return $found
}

function Get-PresetOptions {
    param([ValidateSet('Gamer', 'Balanced', 'Safe')][string]$PresetName)

    switch ($PresetName) {
        'Gamer' {
            return [PSCustomObject]@{
                InstallOpenAsar  = $true
                RemoveKrisp      = $true
                RemoveOverlay    = $true
                RemoveSpellcheck = $true
                RemoveLegacy     = $true
                CleanLocales     = $true
                CleanCache       = $true
                AutoRepatch      = $false
            }
        }
        'Balanced' {
            return [PSCustomObject]@{
                InstallOpenAsar  = $true
                RemoveKrisp      = $false
                RemoveOverlay    = $true
                RemoveSpellcheck = $false
                RemoveLegacy     = $true
                CleanLocales     = $true
                CleanCache       = $true
                AutoRepatch      = $false
            }
        }
        'Safe' {
            return [PSCustomObject]@{
                InstallOpenAsar  = $true
                RemoveKrisp      = $false
                RemoveOverlay    = $false
                RemoveSpellcheck = $false
                RemoveLegacy     = $true
                CleanLocales     = $false
                CleanCache       = $true
                AutoRepatch      = $false
            }
        }
    }
}

function Test-ValidAsarFile {
    param([string]$Path)
    if (-not (Test-Path $Path)) { return $false }
    $len = (Get-Item $Path).Length
    if ($len -lt 5000 -or $len -gt 500000) { return $false }
    $bytes = [System.IO.File]::ReadAllBytes($Path)
    if ($bytes.Length -lt 8) { return $false }
    # ASAR binary header starts with uint32(4) = 0x04 0x00 0x00 0x00
    return ($bytes[0] -eq 4 -and $bytes[1] -eq 0 -and $bytes[2] -eq 0 -and $bytes[3] -eq 0)
}

function Get-ModulePrefixesToRemove {
    param([PSCustomObject]$Options)
    $prefixes = @()
    if ($Options.RemoveLegacy)     { $prefixes += @('discord_cloudsync-', 'discord_dispatch-') }
    if ($Options.RemoveOverlay)    { $prefixes += @('discord_overlay2-', 'discord_desktop_overlay-') }
    if ($Options.RemoveKrisp)      { $prefixes += @('discord_krisp-') }
    if ($Options.RemoveSpellcheck) { $prefixes += @('discord_spellcheck-') }
    return $prefixes
}

function Get-RunningChannelProcesses {
    param([PSCustomObject]$ChannelInfo)
    $rootPrefix = ($ChannelInfo.LocalRoot.TrimEnd('\') + '\').ToLowerInvariant()
    $candidates = @()
    $candidates += @(Get-Process -Name $ChannelInfo.ProcName -ErrorAction SilentlyContinue)
    $candidates += @(Get-Process -Name 'Update' -ErrorAction SilentlyContinue)
    if ($ChannelInfo.Key -eq 'Discord') {
        $candidates += @(Get-Process -Name 'DiscordSystemHelper' -ErrorAction SilentlyContinue)
    }

    $matched = @()
    foreach ($p in $candidates) {
        $pPath = $null
        try { $pPath = $p.Path } catch {}
        if ($pPath) {
            if ($pPath.ToLowerInvariant().StartsWith($rootPrefix)) {
                $matched += $p
            }
        } elseif ($p.ProcessName -eq $ChannelInfo.ProcName) {
            $matched += $p
        }
    }
    return $matched
}

function Stop-DiscordChannel {
    param(
        [PSCustomObject]$ChannelInfo,
        [scriptblock]$Log = { param($m) Write-Host $m }
    )
    $procs = @(Get-RunningChannelProcesses -ChannelInfo $ChannelInfo)
    if ($procs.Count -eq 0) { return }

    & $Log ("Closing {0} ({1} processes)..." -f $ChannelInfo.Label, $procs.Count)
    $procs | Stop-Process -Force -ErrorAction SilentlyContinue

    # Poll up to 10s until processes exit and release file locks
    for ($i = 0; $i -lt 20; $i++) {
        Start-Sleep -Milliseconds 500
        $rem = @(Get-RunningChannelProcesses -ChannelInfo $ChannelInfo)
        if ($rem.Count -eq 0) { break }
    }
}

function Start-DiscordChannel {
    param(
        [PSCustomObject]$ChannelInfo,
        [scriptblock]$Log = { param($m) Write-Host $m }
    )
    if ($ChannelInfo.UpdateExe -and (Test-Path $ChannelInfo.UpdateExe)) {
        & $Log ("Launching {0} via Squirrel bootstrap..." -f $ChannelInfo.Label)
        Start-Process -FilePath $ChannelInfo.UpdateExe -ArgumentList ('--processStart {0}' -f $ChannelInfo.ExeName)
    } elseif ($ChannelInfo.ExePath -and (Test-Path $ChannelInfo.ExePath)) {
        & $Log ("Launching {0}..." -f $ChannelInfo.Label)
        Start-Process -FilePath 'explorer.exe' -ArgumentList ('"{0}"' -f $ChannelInfo.ExePath)
    }
}

function Test-ChannelHasBackup {
    param([PSCustomObject]$ChannelInfo)
    if (-not $ChannelInfo) { return $false }
    $resourcesDir = Join-Path $ChannelInfo.AppDir 'resources'
    if (Test-Path (Join-Path $resourcesDir 'app.asar.bak-original')) { return $true }
    $anyBak = @(Get-ChildItem -Path $resourcesDir -Filter 'app.asar.bak-*' -ErrorAction SilentlyContinue)
    if ($anyBak.Count -gt 0) { return $true }
    if ($ChannelInfo.IsOpenAsar) { return $true }
    if (Test-AutoRepatchRegistered) { return $true }
    return $false
}

function Get-RepatchScriptContent {
    return @'
$ErrorActionPreference = 'SilentlyContinue'
try {
    [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
} catch {}

$stateDir = Join-Path $env:LOCALAPPDATA 'MakeYourDiscordLight'
$cfgPath  = Join-Path $stateDir 'config.json'
if (-not (Test-Path $cfgPath)) { exit 0 }

$cfg = Get-Content -Path $cfgPath -Raw | ConvertFrom-Json
$allowed = @('Discord', 'DiscordPTB', 'DiscordCanary')
if ($allowed -notcontains $cfg.Channel) { exit 0 }

$localRoot = Join-Path $env:LOCALAPPDATA $cfg.Channel
if (-not (Test-Path $localRoot)) { exit 0 }

$appDirs = @(Get-ChildItem -Path $localRoot -Directory -Filter 'app-*')
if ($appDirs.Count -eq 0) { exit 0 }
$appDir = $appDirs | Sort-Object -Descending -Property {
    try { [version]($_.Name -replace '^app-', '') } catch { [version]'0.0.0.0' }
}, Name | Select-Object -First 1

$asarPath = Join-Path $appDir.FullName 'resources\app.asar'
if (-not (Test-Path $asarPath)) { exit 0 }
$asarLen = (Get-Item $asarPath).Length
$openAsarActive = ($asarLen -gt 0 -and $asarLen -lt 150000)

# Fast-exit (<0.1s) when version unchanged and OpenAsar (if wanted) is still active
$versionMatches = ($cfg.LastPatchedVersion -eq $appDir.Name)
if ($cfg.InstallOpenAsar) {
    if ($versionMatches -and $openAsarActive) { exit 0 }
} else {
    if ($versionMatches) { exit 0 }
}

# Local-only repatch (never downloads or executes remote PowerShell code at logon)
$rootPrefix = ($localRoot.TrimEnd('\') + '\').ToLowerInvariant()
Get-Process -Name $cfg.Channel -ErrorAction SilentlyContinue | Where-Object {
    $p = $null; try { $p = $_.Path } catch {}
    (-not $p) -or $p.ToLowerInvariant().StartsWith($rootPrefix)
} | Stop-Process -Force -ErrorAction SilentlyContinue
Start-Sleep -Seconds 2

$resourcesDir = Join-Path $appDir.FullName 'resources'
$asarBackup = Join-Path $resourcesDir 'app.asar.bak-original'
if ((-not (Test-Path $asarBackup)) -and ($asarLen -gt 150000)) {
    Copy-Item -Path $asarPath -Destination $asarBackup -Force
}

$prefixes = @()
if ($cfg.RemoveLegacy)     { $prefixes += @('discord_cloudsync-', 'discord_dispatch-') }
if ($cfg.RemoveOverlay)    { $prefixes += @('discord_overlay2-', 'discord_desktop_overlay-') }
if ($cfg.RemoveKrisp)      { $prefixes += @('discord_krisp-') }
if ($cfg.RemoveSpellcheck) { $prefixes += @('discord_spellcheck-') }

$modulesDir = Join-Path $appDir.FullName 'modules'
if ($prefixes.Count -gt 0 -and (Test-Path $modulesDir)) {
    Get-ChildItem -Path $modulesDir -Directory | ForEach-Object {
        foreach ($p in $prefixes) {
            if ($_.Name -like ($p + '*')) {
                Remove-Item -Path $_.FullName -Recurse -Force
                break
            }
        }
    }
}

if ($cfg.CleanLocales) {
    $localesDir = Join-Path $appDir.FullName 'locales'
    if (Test-Path $localesDir) {
        $ui = Get-UICulture
        $keep = @('en-US.pak', 'id.pak', ($ui.Name + '.pak'), ($ui.TwoLetterISOLanguageName + '.pak')) | Select-Object -Unique
        Get-ChildItem -Path $localesDir -File -Filter '*.pak' | Where-Object { $keep -notcontains $_.Name } | Remove-Item -Force
    }
}

if ($cfg.InstallOpenAsar -and (-not $openAsarActive)) {
    $prevProg = $ProgressPreference
    $tmpAsar = Join-Path $resourcesDir ('openasar-' + [guid]::NewGuid().ToString('N') + '.tmp')
    try {
        $ProgressPreference = 'SilentlyContinue'
        Invoke-WebRequest -Uri 'https://github.com/GooseMod/OpenAsar/releases/download/nightly/app.asar' -OutFile $tmpAsar -TimeoutSec 20 -UseBasicParsing
        $bytes = [System.IO.File]::ReadAllBytes($tmpAsar)
        if ($bytes.Length -ge 5000 -and $bytes.Length -le 500000 -and $bytes[0] -eq 4 -and $bytes[1] -eq 0 -and $bytes[2] -eq 0 -and $bytes[3] -eq 0) {
            Move-Item -Path $tmpAsar -Destination $asarPath -Force
        }
    } finally {
        $ProgressPreference = $prevProg
        if (Test-Path $tmpAsar) { Remove-Item -Path $tmpAsar -Force }
    }
}

$cfg | Add-Member -NotePropertyName 'LastPatchedVersion' -NotePropertyValue $appDir.Name -Force
$enc = New-Object System.Text.UTF8Encoding($false)
[System.IO.File]::WriteAllText($cfgPath, ($cfg | ConvertTo-Json -Depth 5), $enc)
'@
}

function Save-PatchConfig {
    param(
        [PSCustomObject]$ChannelInfo,
        [PSCustomObject]$Options
    )
    New-Item -ItemType Directory -Force -Path $Script:StateDir | Out-Null
    $saved = [PSCustomObject]@{
        Channel            = $ChannelInfo.Key
        LastPatchedVersion = $ChannelInfo.AppVersion
        InstallOpenAsar    = [bool]$Options.InstallOpenAsar
        RemoveKrisp        = [bool]$Options.RemoveKrisp
        RemoveOverlay      = [bool]$Options.RemoveOverlay
        RemoveSpellcheck   = [bool]$Options.RemoveSpellcheck
        RemoveLegacy       = [bool]$Options.RemoveLegacy
        CleanLocales       = [bool]$Options.CleanLocales
        CleanCache         = [bool]$Options.CleanCache
    }
    Write-Utf8NoBom -Path $Script:ConfigPath -Content ($saved | ConvertTo-Json -Depth 5)
}

function Register-AutoRepatchTask {
    param(
        [PSCustomObject]$ChannelInfo,
        [PSCustomObject]$Options,
        [scriptblock]$Log = { param($m) Write-Host $m }
    )
    Save-PatchConfig -ChannelInfo $ChannelInfo -Options $Options
    Write-Utf8NoBom -Path $Script:RepatchScriptPath -Content (Get-RepatchScriptContent)

    $cmd = 'powershell.exe -NoProfile -WindowStyle Hidden -ExecutionPolicy Bypass -File "{0}"' -f $Script:RepatchScriptPath
    $prevEap = $ErrorActionPreference
    try {
        $ErrorActionPreference = 'Continue'
        $out = schtasks.exe /Create /TN $Script:TaskName /TR $cmd /SC ONLOGON /RL LIMITED /F 2>&1
        $rc = $LASTEXITCODE
    } finally {
        $ErrorActionPreference = $prevEap
    }
    if ($rc -eq 0) {
        & $Log ("Auto-Repatch task registered ({0}, local-only)." -f $Script:TaskName)
    } else {
        & $Log ("Warning: Could not register Scheduled Task: {0}" -f ($out -join ' '))
    }
}

function Unregister-AutoRepatchTask {
    param(
        [switch]$CleanStateFiles,
        [scriptblock]$Log = { param($m) Write-Host $m }
    )
    if (Test-AutoRepatchRegistered) {
        $prevEap = $ErrorActionPreference
        try {
            $ErrorActionPreference = 'Continue'
            $null = schtasks.exe /Delete /TN $Script:TaskName /F 2>&1
        } finally {
            $ErrorActionPreference = $prevEap
        }
        & $Log ("Auto-Repatch task removed ({0})." -f $Script:TaskName)
    }
    if ($CleanStateFiles -and (Test-Path $Script:StateDir)) {
        Remove-Item -Path $Script:StateDir -Recurse -Force -ErrorAction SilentlyContinue
        & $Log "Cleaned local MakeYourDiscordLight state folder."
    }
}

function Test-AutoRepatchRegistered {
    $prevEap = $ErrorActionPreference
    try {
        $ErrorActionPreference = 'Continue'
        $null = schtasks.exe /Query /TN $Script:TaskName 2>&1
        return ($LASTEXITCODE -eq 0)
    } finally {
        $ErrorActionPreference = $prevEap
    }
}

function Invoke-DiscordPatch {
    param(
        [PSCustomObject]$ChannelInfo,
        [PSCustomObject]$Options,
        [switch]$SkipRelaunch,
        [switch]$SkipProcessStop,
        [scriptblock]$Log = { param($m) Write-Host $m }
    )

    & $Log ("=== Patching {0} ({1}) ===" -f $ChannelInfo.Label, $ChannelInfo.AppVersion)
    if (-not $SkipProcessStop) {
        Stop-DiscordChannel -ChannelInfo $ChannelInfo -Log $Log
    }

    $freedBytes = 0
    $resourcesDir = Join-Path $ChannelInfo.AppDir 'resources'
    $asarPath = $ChannelInfo.AsarPath
    $asarBackup = Join-Path $resourcesDir 'app.asar.bak-original'
    $settingsPath = Join-Path $ChannelInfo.RoamRoot 'settings.json'
    $settingsBackup = Join-Path $ChannelInfo.RoamRoot 'settings.json.bak-original'

    # 1. Safe Backup (preserve stock >150KB app.asar even across repeat runs)
    if ((Test-Path $asarPath) -and -not (Test-Path $asarBackup)) {
        if ((Get-Item $asarPath).Length -gt 150000) {
            Copy-Item -Path $asarPath -Destination $asarBackup -Force
            & $Log "Backed up stock app.asar -> app.asar.bak-original"
        }
    }
    if ((Test-Path $settingsPath) -and -not (Test-Path $settingsBackup)) {
        Copy-Item -Path $settingsPath -Destination $settingsBackup -Force
        & $Log "Backed up settings.json -> settings.json.bak-original"
    }

    # 2. Debloat selected modules (verify deletion before counting)
    $prefixes = Get-ModulePrefixesToRemove -Options $Options
    $modulesDir = Join-Path $ChannelInfo.AppDir 'modules'
    $removedMods = @()
    if ($prefixes.Count -gt 0 -and (Test-Path $modulesDir)) {
        $dirs = Get-ChildItem -Path $modulesDir -Directory -ErrorAction SilentlyContinue
        foreach ($dir in $dirs) {
            foreach ($p in $prefixes) {
                if ($dir.Name -like ($p + '*')) {
                    $sz = (Get-ChildItem -Path $dir.FullName -Recurse -File -ErrorAction SilentlyContinue | Measure-Object Length -Sum).Sum
                    Remove-Item -Path $dir.FullName -Recurse -Force -ErrorAction SilentlyContinue
                    if (-not (Test-Path $dir.FullName)) {
                        if ($sz) { $freedBytes += $sz }
                        $removedMods += $dir.Name
                    } else {
                        & $Log ("Warning: Could not remove locked module {0}." -f $dir.Name)
                    }
                    break
                }
            }
        }
    }
    if ($removedMods.Count -gt 0) {
        & $Log ("Removed {0} modules: {1}" -f $removedMods.Count, ($removedMods -join ', '))
    } else {
        & $Log "No selected bloat modules found to remove."
    }

    # 3. Clean unused locales (keep en-US + OS UI language + id)
    if ($Options.CleanLocales) {
        $localesDir = Join-Path $ChannelInfo.AppDir 'locales'
        if (Test-Path $localesDir) {
            $uiCulture = Get-UICulture
            $keepLocales = @('en-US.pak', 'id.pak', ($uiCulture.Name + '.pak'), ($uiCulture.TwoLetterISOLanguageName + '.pak')) | Select-Object -Unique
            $removedCount = 0
            Get-ChildItem -Path $localesDir -File -Filter '*.pak' -ErrorAction SilentlyContinue | ForEach-Object {
                if ($keepLocales -notcontains $_.Name) {
                    $fileLen = $_.Length
                    Remove-Item -Path $_.FullName -Force -ErrorAction SilentlyContinue
                    if (-not (Test-Path $_.FullName)) {
                        $freedBytes += $fileLen
                        $removedCount++
                    }
                }
            }
            & $Log ("Cleaned {0} unused locales (kept: {1})." -f $removedCount, ($keepLocales -join ', '))
        }
    }

    # 4. Clear caches (preserves Local Storage / IndexedDB login session)
    if ($Options.CleanCache) {
        $cacheDirs = @('Cache', 'Code Cache', 'GPUCache')
        $cacheBytes = 0
        foreach ($c in $cacheDirs) {
            $cPath = Join-Path $ChannelInfo.RoamRoot $c
            if (Test-Path $cPath) {
                $beforeSz = (Get-ChildItem -Path $cPath -Recurse -File -ErrorAction SilentlyContinue | Measure-Object Length -Sum).Sum
                Get-ChildItem -Path $cPath -Force -ErrorAction SilentlyContinue | Remove-Item -Recurse -Force -ErrorAction SilentlyContinue
                $afterSz = (Get-ChildItem -Path $cPath -Recurse -File -ErrorAction SilentlyContinue | Measure-Object Length -Sum).Sum
                $delta = ([long]$beforeSz) - ([long]$afterSz)
                if ($delta -gt 0) { $cacheBytes += $delta }
            }
        }
        $freedBytes += $cacheBytes
        & $Log ("Cleared {0} MB of cache (login session preserved)." -f ([math]::Round($cacheBytes / 1MB, 1)))
    }

    # 5. Update settings.json (BOM-free UTF-8; preserves animations & hardware accel)
    if (Test-Path $settingsPath) {
        try {
            $cfg = Get-Content -Path $settingsPath -Raw | ConvertFrom-Json
            if ($Options.RemoveOverlay) {
                $cfg | Add-Member -NotePropertyName 'DESKTOP_TTI_LEGACY_OVERLAY_WORKER' -NotePropertyValue $false -Force
            }
            if ($Options.InstallOpenAsar) {
                $cfg | Add-Member -NotePropertyName 'openasar' -NotePropertyValue ([PSCustomObject]@{ setup = $true }) -Force
            }
            Write-Utf8NoBom -Path $settingsPath -Content ($cfg | ConvertTo-Json -Depth 10)
            & $Log "Updated settings.json (UTF-8 no BOM; animations & GPU accel preserved)."
        } catch {
            & $Log ("Warning: Could not parse settings.json ({0}). Skipping JSON edit." -f $_.Exception.Message)
        }
    }

    # 6. Install OpenAsar (same-volume temp staging, format check, retry move)
    if ($Options.InstallOpenAsar) {
        & $Log "Downloading OpenAsar (GooseMod/OpenAsar nightly)..."
        $tmpAsar = Join-Path $resourcesDir ('openasar-' + [guid]::NewGuid().ToString('N') + '.tmp')
        $prevProg = $ProgressPreference
        try {
            $ProgressPreference = 'SilentlyContinue'
            Invoke-WebRequest -Uri $Script:OpenAsarUrl -OutFile $tmpAsar -TimeoutSec 20 -UseBasicParsing
            if (-not (Test-ValidAsarFile -Path $tmpAsar)) {
                throw "Downloaded file failed ASAR header format check."
            }
            $newSize = (Get-Item $tmpAsar).Length
            $moved = $false
            for ($attempt = 1; $attempt -le 3; $attempt++) {
                try {
                    Move-Item -Path $tmpAsar -Destination $asarPath -Force
                    $moved = $true
                    break
                } catch {
                    if ($attempt -eq 3) { throw }
                    Start-Sleep -Milliseconds 600
                }
            }
            if ($moved) {
                & $Log ("OpenAsar installed ({0} KB)." -f ([math]::Round($newSize / 1KB, 1)))
            }
        } catch {
            if (Test-Path $tmpAsar) { Remove-Item $tmpAsar -Force -ErrorAction SilentlyContinue }
            & $Log ("ERROR installing OpenAsar: {0}" -f $_.Exception.Message)
            if (Test-Path $asarBackup) {
                Copy-Item -Path $asarBackup -Destination $asarPath -Force
                & $Log "Rolled back app.asar from backup."
            }
            throw
        } finally {
            $ProgressPreference = $prevProg
        }
    }

    # 7. Auto-Repatch Scheduled Task (opt-in, local-only)
    if ($Options.AutoRepatch) {
        Register-AutoRepatchTask -ChannelInfo $ChannelInfo -Options $Options -Log $Log
    } else {
        Unregister-AutoRepatchTask -Log $Log
    }

    $freedMB = [math]::Round($freedBytes / 1MB, 1)
    & $Log ("Done! Freed {0} MB on disk." -f $freedMB)
    if (-not $SkipRelaunch) {
        Start-DiscordChannel -ChannelInfo $ChannelInfo -Log $Log
    }

    return [PSCustomObject]@{
        Success     = $true
        FreedMB     = $freedMB
        RemovedMods = $removedMods
        OpenAsar    = [bool]$Options.InstallOpenAsar
    }
}

function Invoke-DiscordRestore {
    param(
        [PSCustomObject]$ChannelInfo,
        [switch]$SkipRelaunch,
        [switch]$SkipProcessStop,
        [scriptblock]$Log = { param($m) Write-Host $m }
    )

    & $Log ("=== Restoring {0} ({1}) ===" -f $ChannelInfo.Label, $ChannelInfo.AppVersion)
    if (-not $SkipProcessStop) {
        Stop-DiscordChannel -ChannelInfo $ChannelInfo -Log $Log
    }

    $resourcesDir = Join-Path $ChannelInfo.AppDir 'resources'
    $asarPath = $ChannelInfo.AsarPath
    $asarBackup = Join-Path $resourcesDir 'app.asar.bak-original'
    if (-not (Test-Path $asarBackup)) {
        $alt = Get-ChildItem -Path $resourcesDir -Filter 'app.asar.bak-*' -ErrorAction SilentlyContinue |
            Sort-Object LastWriteTime -Descending | Select-Object -First 1
        if ($alt) { $asarBackup = $alt.FullName }
    }

    $restoredAsar = $false
    if (Test-Path $asarBackup) {
        Copy-Item -Path $asarBackup -Destination $asarPath -Force
        $restoredAsar = $true
        & $Log ("Restored stock app.asar from {0}." -f (Split-Path $asarBackup -Leaf))
    } else {
        & $Log "No app.asar backup found (stock app.asar already active or reinstall Discord to reset)."
    }

    # Surgically clean only patched keys in settings.json so newer user preferences stay intact
    $settingsPath = Join-Path $ChannelInfo.RoamRoot 'settings.json'
    if (Test-Path $settingsPath) {
        try {
            $cfg = Get-Content -Path $settingsPath -Raw | ConvertFrom-Json
            if ($cfg.PSObject.Properties['openasar']) {
                $cfg.PSObject.Properties.Remove('openasar')
            }
            if ($cfg.PSObject.Properties['DESKTOP_TTI_LEGACY_OVERLAY_WORKER']) {
                $cfg.DESKTOP_TTI_LEGACY_OVERLAY_WORKER = $true
            }
            Write-Utf8NoBom -Path $settingsPath -Content ($cfg | ConvertTo-Json -Depth 10)
            & $Log "Cleaned patched keys in settings.json (other user settings preserved)."
        } catch {
            $settingsBackup = Join-Path $ChannelInfo.RoamRoot 'settings.json.bak-original'
            if (Test-Path $settingsBackup) {
                Copy-Item -Path $settingsBackup -Destination $settingsPath -Force
                & $Log "Restored settings.json from backup."
            }
        }
    }

    Unregister-AutoRepatchTask -CleanStateFiles -Log $Log
    if (-not $SkipRelaunch) {
        Start-DiscordChannel -ChannelInfo $ChannelInfo -Log $Log
    }
    & $Log "Restore complete. Deleted modules return automatically on next Discord update (or reinstall)."

    return [PSCustomObject]@{
        Success      = $true
        RestoredAsar = $restoredAsar
    }
}

# ---------------------------------------------------------------------------
# WPF GUI (Dark-mode Discord style, DPI-safe, keyboard accessible, async ops)
# ---------------------------------------------------------------------------

function Get-MainWindowXaml {
    return @'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
        xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        Title="MakeYourDiscordLight"
        Height="640" Width="640"
        MinHeight="480" MinWidth="560"
        WindowStartupLocation="CenterScreen"
        Background="#1E1F22" Foreground="#F2F3F5"
        FontFamily="Segoe UI" FontSize="13">
    <Window.Resources>
        <Style x:Key="CardBorder" TargetType="Border">
            <Setter Property="Background" Value="#2B2D31"/>
            <Setter Property="BorderBrush" Value="#3F4147"/>
            <Setter Property="BorderThickness" Value="1"/>
            <Setter Property="CornerRadius" Value="8"/>
            <Setter Property="Padding" Value="14,10"/>
            <Setter Property="Margin" Value="0,0,0,10"/>
        </Style>

        <Style x:Key="PrimaryBtn" TargetType="Button">
            <Setter Property="Background" Value="#5865F2"/>
            <Setter Property="Foreground" Value="#FFFFFF"/>
            <Setter Property="FontWeight" Value="SemiBold"/>
            <Setter Property="Padding" Value="18,9"/>
            <Setter Property="BorderThickness" Value="2"/>
            <Setter Property="BorderBrush" Value="Transparent"/>
            <Setter Property="Cursor" Value="Hand"/>
            <Setter Property="Template">
                <Setter.Value>
                    <ControlTemplate TargetType="Button">
                        <Border x:Name="bg" Background="{TemplateBinding Background}" BorderBrush="{TemplateBinding BorderBrush}" BorderThickness="{TemplateBinding BorderThickness}" CornerRadius="6" Padding="{TemplateBinding Padding}">
                            <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/>
                        </Border>
                        <ControlTemplate.Triggers>
                            <Trigger Property="IsMouseOver" Value="True">
                                <Setter TargetName="bg" Property="Background" Value="#4752C4"/>
                            </Trigger>
                            <Trigger Property="IsKeyboardFocused" Value="True">
                                <Setter TargetName="bg" Property="BorderBrush" Value="#FFFFFF"/>
                            </Trigger>
                            <Trigger Property="IsEnabled" Value="False">
                                <Setter TargetName="bg" Property="Background" Value="#3C4270"/>
                                <Setter Property="Foreground" Value="#949BA4"/>
                            </Trigger>
                        </ControlTemplate.Triggers>
                    </ControlTemplate>
                </Setter.Value>
            </Setter>
        </Style>

        <Style x:Key="SecondaryBtn" TargetType="Button">
            <Setter Property="Background" Value="#4E5058"/>
            <Setter Property="Foreground" Value="#F2F3F5"/>
            <Setter Property="FontWeight" Value="SemiBold"/>
            <Setter Property="Padding" Value="14,9"/>
            <Setter Property="BorderThickness" Value="2"/>
            <Setter Property="BorderBrush" Value="Transparent"/>
            <Setter Property="Cursor" Value="Hand"/>
            <Setter Property="Template">
                <Setter.Value>
                    <ControlTemplate TargetType="Button">
                        <Border x:Name="bg" Background="{TemplateBinding Background}" BorderBrush="{TemplateBinding BorderBrush}" BorderThickness="{TemplateBinding BorderThickness}" CornerRadius="6" Padding="{TemplateBinding Padding}">
                            <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/>
                        </Border>
                        <ControlTemplate.Triggers>
                            <Trigger Property="IsMouseOver" Value="True">
                                <Setter TargetName="bg" Property="Background" Value="#6D6F78"/>
                            </Trigger>
                            <Trigger Property="IsKeyboardFocused" Value="True">
                                <Setter TargetName="bg" Property="BorderBrush" Value="#FFFFFF"/>
                            </Trigger>
                            <Trigger Property="IsEnabled" Value="False">
                                <Setter TargetName="bg" Property="Background" Value="#35373C"/>
                                <Setter Property="Foreground" Value="#72767D"/>
                            </Trigger>
                        </ControlTemplate.Triggers>
                    </ControlTemplate>
                </Setter.Value>
            </Setter>
        </Style>

        <Style x:Key="PresetBtn" TargetType="Button">
            <Setter Property="Background" Value="#35373C"/>
            <Setter Property="Foreground" Value="#DBDEE1"/>
            <Setter Property="Padding" Value="12,6"/>
            <Setter Property="Margin" Value="0,0,8,4"/>
            <Setter Property="BorderBrush" Value="#4E5058"/>
            <Setter Property="BorderThickness" Value="1"/>
            <Setter Property="Cursor" Value="Hand"/>
            <Setter Property="Template">
                <Setter.Value>
                    <ControlTemplate TargetType="Button">
                        <Border x:Name="bg" Background="{TemplateBinding Background}" BorderBrush="{TemplateBinding BorderBrush}" BorderThickness="{TemplateBinding BorderThickness}" CornerRadius="5" Padding="{TemplateBinding Padding}">
                            <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/>
                        </Border>
                        <ControlTemplate.Triggers>
                            <Trigger Property="IsMouseOver" Value="True">
                                <Setter TargetName="bg" Property="Background" Value="#43464D"/>
                            </Trigger>
                            <Trigger Property="IsKeyboardFocused" Value="True">
                                <Setter TargetName="bg" Property="BorderBrush" Value="#FFFFFF"/>
                            </Trigger>
                        </ControlTemplate.Triggers>
                    </ControlTemplate>
                </Setter.Value>
            </Setter>
        </Style>

        <Style x:Key="DarkComboBox" TargetType="ComboBox">
            <Setter Property="Background" Value="#1E1F22"/>
            <Setter Property="Foreground" Value="#F2F3F5"/>
            <Setter Property="BorderBrush" Value="#4E5058"/>
            <Setter Property="BorderThickness" Value="1"/>
            <Setter Property="Padding" Value="10,5"/>
            <Setter Property="Template">
                <Setter.Value>
                    <ControlTemplate TargetType="ComboBox">
                        <Grid>
                            <ToggleButton x:Name="ToggleBtn" Grid.Column="2" Focusable="False"
                                          IsChecked="{Binding Path=IsDropDownOpen, Mode=TwoWay, RelativeSource={RelativeSource TemplatedParent}}"
                                          ClickMode="Press">
                                <ToggleButton.Template>
                                    <ControlTemplate TargetType="ToggleButton">
                                        <Border x:Name="border" Background="#1E1F22" BorderBrush="#4E5058" BorderThickness="1" CornerRadius="5">
                                            <Grid>
                                                <Grid.ColumnDefinitions>
                                                    <ColumnDefinition Width="*"/>
                                                    <ColumnDefinition Width="24"/>
                                                </Grid.ColumnDefinitions>
                                                <Path Grid.Column="1" HorizontalAlignment="Center" VerticalAlignment="Center" Data="M 0 0 L 4 4 L 8 0 Z" Fill="#B5BAC1"/>
                                            </Grid>
                                        </Border>
                                        <ControlTemplate.Triggers>
                                            <Trigger Property="IsMouseOver" Value="True">
                                                <Setter TargetName="border" Property="BorderBrush" Value="#5865F2"/>
                                            </Trigger>
                                        </ControlTemplate.Triggers>
                                    </ControlTemplate>
                                </ToggleButton.Template>
                            </ToggleButton>
                            <ContentPresenter x:Name="ContentSite" IsHitTestVisible="False"
                                              Content="{TemplateBinding SelectionBoxItem}"
                                              ContentTemplate="{TemplateBinding SelectionBoxItemTemplate}"
                                              Margin="10,4,26,4" VerticalAlignment="Center" HorizontalAlignment="Left"/>
                            <Popup x:Name="Popup" Placement="Bottom" IsOpen="{TemplateBinding IsDropDownOpen}" AllowsTransparency="True" Focusable="False" PopupAnimation="Slide">
                                <Border Background="#1E1F22" BorderBrush="#4E5058" BorderThickness="1" CornerRadius="5" MinWidth="{TemplateBinding ActualWidth}" MaxHeight="200">
                                    <ScrollViewer Margin="2" SnapsToDevicePixels="True">
                                        <StackPanel IsItemsHost="True" KeyboardNavigation.DirectionalNavigation="Contained"/>
                                    </ScrollViewer>
                                </Border>
                            </Popup>
                        </Grid>
                    </ControlTemplate>
                </Setter.Value>
            </Setter>
        </Style>

        <Style TargetType="ComboBoxItem">
            <Setter Property="Background" Value="#1E1F22"/>
            <Setter Property="Foreground" Value="#F2F3F5"/>
            <Setter Property="Padding" Value="10,6"/>
            <Setter Property="Template">
                <Setter.Value>
                    <ControlTemplate TargetType="ComboBoxItem">
                        <Border x:Name="bd" Background="{TemplateBinding Background}" Padding="{TemplateBinding Padding}" CornerRadius="3">
                            <ContentPresenter/>
                        </Border>
                        <ControlTemplate.Triggers>
                            <Trigger Property="IsHighlighted" Value="True">
                                <Setter TargetName="bd" Property="Background" Value="#35373C"/>
                            </Trigger>
                            <Trigger Property="IsSelected" Value="True">
                                <Setter TargetName="bd" Property="Background" Value="#5865F2"/>
                                <Setter Property="Foreground" Value="#FFFFFF"/>
                            </Trigger>
                        </ControlTemplate.Triggers>
                    </ControlTemplate>
                </Setter.Value>
            </Setter>
        </Style>

        <Style TargetType="CheckBox">
            <Setter Property="Foreground" Value="#DBDEE1"/>
            <Setter Property="Margin" Value="0,4,0,4"/>
            <Setter Property="Cursor" Value="Hand"/>
            <Setter Property="Template">
                <Setter.Value>
                    <ControlTemplate TargetType="CheckBox">
                        <StackPanel Orientation="Horizontal" VerticalAlignment="Center">
                            <Border x:Name="box" Width="16" Height="16" Background="#1E1F22" BorderBrush="#6D6F78" BorderThickness="1.5" CornerRadius="3" Margin="0,0,8,0">
                                <Path x:Name="checkMark" Visibility="Collapsed" Data="M 3 8 L 6.5 11.5 L 13 4.5" Stroke="#FFFFFF" StrokeThickness="2" StrokeStartLineCap="Round" StrokeEndLineCap="Round"/>
                            </Border>
                            <ContentPresenter VerticalAlignment="Center"/>
                        </StackPanel>
                        <ControlTemplate.Triggers>
                            <Trigger Property="IsChecked" Value="True">
                                <Setter TargetName="box" Property="Background" Value="#5865F2"/>
                                <Setter TargetName="box" Property="BorderBrush" Value="#5865F2"/>
                                <Setter TargetName="checkMark" Property="Visibility" Value="Visible"/>
                            </Trigger>
                            <Trigger Property="IsMouseOver" Value="True">
                                <Setter TargetName="box" Property="BorderBrush" Value="#949BA4"/>
                            </Trigger>
                            <Trigger Property="IsKeyboardFocused" Value="True">
                                <Setter TargetName="box" Property="BorderBrush" Value="#FFFFFF"/>
                            </Trigger>
                        </ControlTemplate.Triggers>
                    </ControlTemplate>
                </Setter.Value>
            </Setter>
        </Style>
    </Window.Resources>

    <Grid Margin="18">
        <Grid.RowDefinitions>
            <RowDefinition Height="Auto"/>
            <RowDefinition Height="Auto"/>
            <RowDefinition Height="Auto"/>
            <RowDefinition Height="*"/>
            <RowDefinition Height="Auto"/>
        </Grid.RowDefinitions>

        <!-- Header -->
        <Grid Grid.Row="0" Margin="0,0,0,12">
            <Grid.ColumnDefinitions>
                <ColumnDefinition Width="*"/>
                <ColumnDefinition Width="Auto"/>
            </Grid.ColumnDefinitions>
            <StackPanel Grid.Column="0">
                <TextBlock Text="MakeYourDiscordLight" FontSize="21" FontWeight="Bold" Foreground="#FFFFFF"/>
                <TextBlock Text="Debloat Discord + OpenAsar while keeping animations, voice, and game activity." FontSize="12" Foreground="#B5BAC1" Margin="0,2,0,0"/>
            </StackPanel>
            <Border x:Name="StatusBadge" Grid.Column="1" Background="#23A55A" CornerRadius="12" Padding="10,4" VerticalAlignment="Center">
                <TextBlock x:Name="StatusText" Text="Scanning..." FontSize="11" FontWeight="SemiBold" Foreground="#FFFFFF"/>
            </Border>
        </Grid>

        <!-- Channel + Quick Presets -->
        <Border Grid.Row="1" Style="{StaticResource CardBorder}">
            <Grid>
                <Grid.ColumnDefinitions>
                    <ColumnDefinition Width="220"/>
                    <ColumnDefinition Width="*"/>
                </Grid.ColumnDefinitions>
                <StackPanel Grid.Column="0" Margin="0,0,14,0">
                    <TextBlock Text="DISCORD CHANNEL" FontSize="11" FontWeight="Bold" Foreground="#949BA4" Margin="0,0,0,6"/>
                    <ComboBox x:Name="ChannelCombo" Height="32" Style="{StaticResource DarkComboBox}"/>
                </StackPanel>
                <StackPanel Grid.Column="1">
                    <TextBlock Text="QUICK PRESETS" FontSize="11" FontWeight="Bold" Foreground="#949BA4" Margin="0,0,0,6"/>
                    <WrapPanel Orientation="Horizontal">
                        <Button x:Name="PresetGamerBtn" Content="Gamer (Default)" Style="{StaticResource PresetBtn}"/>
                        <Button x:Name="PresetBalancedBtn" Content="Balanced" Style="{StaticResource PresetBtn}"/>
                        <Button x:Name="PresetSafeBtn" Content="Safe" Style="{StaticResource PresetBtn}"/>
                    </WrapPanel>
                </StackPanel>
            </Grid>
        </Border>

        <!-- Options Checkboxes -->
        <Border Grid.Row="2" Style="{StaticResource CardBorder}">
            <StackPanel>
                <TextBlock Text="PATCH &amp; DEBLOAT OPTIONS" FontSize="11" FontWeight="Bold" Foreground="#949BA4" Margin="0,0,0,6"/>
                <Grid>
                    <Grid.ColumnDefinitions>
                        <ColumnDefinition Width="*"/>
                        <ColumnDefinition Width="*"/>
                    </Grid.ColumnDefinitions>
                    <StackPanel Grid.Column="0" Margin="0,0,10,0">
                        <CheckBox x:Name="ChkOpenAsar" Content="Install OpenAsar (2-4x faster startup)" IsChecked="True"/>
                        <CheckBox x:Name="ChkKrisp" Content="Remove Krisp Noise Suppression" IsChecked="True"/>
                        <CheckBox x:Name="ChkOverlay" Content="Remove Game Overlay" IsChecked="True"/>
                        <CheckBox x:Name="ChkSpellcheck" Content="Remove Spellcheck" IsChecked="True"/>
                    </StackPanel>
                    <StackPanel Grid.Column="1">
                        <CheckBox x:Name="ChkLegacy" Content="Remove Legacy Store/Cloud Bloat" IsChecked="True"/>
                        <CheckBox x:Name="ChkLocales" Content="Clean Unused Locales (EN + OS)" IsChecked="True"/>
                        <CheckBox x:Name="ChkCache" Content="Clear Cache (keeps login session)" IsChecked="True"/>
                        <CheckBox x:Name="ChkAutoRepatch" Content="Auto-Repatch on Login (on Apply)" IsChecked="False"/>
                    </StackPanel>
                </Grid>
                <TextBlock Text="Always kept: Animations, Hardware Acceleration, Voice/Video/Screen Share, Game Activity (RPC)." FontSize="11" Foreground="#949BA4" Margin="0,8,0,0" TextWrapping="Wrap"/>
            </StackPanel>
        </Border>

        <!-- Live Output Log -->
        <Border Grid.Row="3" Style="{StaticResource CardBorder}" Padding="10">
            <Grid>
                <Grid.RowDefinitions>
                    <RowDefinition Height="Auto"/>
                    <RowDefinition Height="*"/>
                </Grid.RowDefinitions>
                <TextBlock Grid.Row="0" Text="LIVE LOG" FontSize="11" FontWeight="Bold" Foreground="#949BA4" Margin="2,0,0,6"/>
                <TextBox x:Name="LogBox" Grid.Row="1"
                         IsReadOnly="True" TextWrapping="Wrap"
                         VerticalScrollBarVisibility="Auto"
                         Background="#18191C" Foreground="#DBDEE1"
                         BorderThickness="0" Padding="8"
                         FontFamily="Consolas" FontSize="12"/>
            </Grid>
        </Border>

        <!-- Action Footer -->
        <Grid Grid.Row="4" Margin="0,2,0,0">
            <Grid.ColumnDefinitions>
                <ColumnDefinition Width="*"/>
                <ColumnDefinition Width="Auto"/>
            </Grid.ColumnDefinitions>
            <TextBlock Grid.Column="0" Text="Auto-backups app.asar &amp; settings.json before patching." FontSize="11" Foreground="#949BA4" VerticalAlignment="Center" TextWrapping="Wrap"/>
            <StackPanel Grid.Column="1" Orientation="Horizontal">
                <Button x:Name="RestoreBtn" Content="Restore Backup" Style="{StaticResource SecondaryBtn}" Margin="0,0,8,0"/>
                <Button x:Name="ApplyBtn" Content="Apply Patch" Style="{StaticResource PrimaryBtn}"/>
            </StackPanel>
        </Grid>
    </Grid>
</Window>
'@
}

function Show-DiscordLightGui {
    if ([System.Threading.Thread]::CurrentThread.ApartmentState -ne 'STA') {
        throw "WPF GUI requires an STA thread. Run PowerShell with -STA or use -Silent / -Restore CLI flags."
    }

    Add-Type -AssemblyName PresentationFramework
    Add-Type -AssemblyName PresentationCore
    Add-Type -AssemblyName WindowsBase

    [xml]$xaml = Get-MainWindowXaml
    $reader = New-Object System.Xml.XmlNodeReader $xaml
    $window = [Windows.Markup.XamlReader]::Load($reader)

    # Cap window height to screen work area for 1366x768 / high-DPI displays
    $maxH = [System.Windows.SystemParameters]::WorkArea.Height - 40
    if ($window.Height -gt $maxH -and $maxH -ge 480) {
        $window.Height = $maxH
    }

    $ctrl = @{}
    @(
        'StatusBadge', 'StatusText', 'ChannelCombo',
        'PresetGamerBtn', 'PresetBalancedBtn', 'PresetSafeBtn',
        'ChkOpenAsar', 'ChkKrisp', 'ChkOverlay', 'ChkSpellcheck',
        'ChkLegacy', 'ChkLocales', 'ChkCache', 'ChkAutoRepatch',
        'LogBox', 'RestoreBtn', 'ApplyBtn'
    ) | ForEach-Object { $ctrl[$_] = $window.FindName($_) }

    $writeLog = {
        param([string]$msg)
        $ts = Get-Date -Format 'HH:mm:ss'
        $ctrl.LogBox.AppendText("[$ts] $msg`r`n")
        $ctrl.LogBox.ScrollToEnd()
    }

    $Script:DetectedChannels = @(Get-DiscordChannels)
    $Script:IsBusy = $false
    $Script:SuppressPresetClear = $false

    $setActivePresetStyle = {
        param([string]$activeName)
        $map = @{
            'Gamer'    = $ctrl.PresetGamerBtn
            'Balanced' = $ctrl.PresetBalancedBtn
            'Safe'     = $ctrl.PresetSafeBtn
        }
        foreach ($k in $map.Keys) {
            if ($k -eq $activeName) {
                $map[$k].Background = '#5865F2'
                $map[$k].BorderBrush = '#7983F5'
                $map[$k].Foreground = '#FFFFFF'
            } else {
                $map[$k].Background = '#35373C'
                $map[$k].BorderBrush = '#4E5058'
                $map[$k].Foreground = '#DBDEE1'
            }
        }
    }

    $updateButtonStates = {
        if ($Script:IsBusy -or $Script:DetectedChannels.Count -eq 0) {
            $ctrl.ApplyBtn.IsEnabled = $false
            $ctrl.RestoreBtn.IsEnabled = $false
            return
        }
        $idx = $ctrl.ChannelCombo.SelectedIndex
        if ($idx -lt 0 -or $idx -ge $Script:DetectedChannels.Count) { return }
        $active = $Script:DetectedChannels[$idx]

        $ctrl.ApplyBtn.IsEnabled = $true
        $hasBak = Test-ChannelHasBackup -ChannelInfo $active
        $ctrl.RestoreBtn.IsEnabled = $hasBak
        $ctrl.RestoreBtn.ToolTip = if ($hasBak) {
            'Restore stock app.asar, clean patched settings, and remove Auto-Repatch task.'
        } else {
            'No backup or active patch detected for this channel.'
        }

        if ($active.IsOpenAsar) {
            $ctrl.StatusText.Text = 'OpenAsar Active'
            $ctrl.StatusBadge.Background = '#23A55A'
        } else {
            $ctrl.StatusText.Text = 'Stock Discord'
            $ctrl.StatusBadge.Background = '#4E5058'
        }
    }

    $refreshStatus = {
        $Script:DetectedChannels = @(Get-DiscordChannels)
        $selIdx = $ctrl.ChannelCombo.SelectedIndex
        if ($selIdx -lt 0) { $selIdx = 0 }
        $ctrl.ChannelCombo.Items.Clear()
        foreach ($ch in $Script:DetectedChannels) {
            [void]$ctrl.ChannelCombo.Items.Add(("{0} ({1})" -f $ch.Label, $ch.AppVersion))
        }
        if ($Script:DetectedChannels.Count -eq 0) {
            [void]$ctrl.ChannelCombo.Items.Add('No Discord installation found')
            $ctrl.ChannelCombo.SelectedIndex = 0
            $ctrl.StatusText.Text = 'Not Found'
            $ctrl.StatusBadge.Background = '#DA373C'
            & $writeLog 'No Discord installation found under %LOCALAPPDATA%.'
        } else {
            if ($selIdx -ge $Script:DetectedChannels.Count) { $selIdx = 0 }
            $ctrl.ChannelCombo.SelectedIndex = $selIdx
        }
        & $updateButtonStates
    }

    $applyPresetToUi = {
        param([string]$name)
        $Script:SuppressPresetClear = $true
        try {
            $p = Get-PresetOptions -PresetName $name
            $ctrl.ChkOpenAsar.IsChecked = $p.InstallOpenAsar
            $ctrl.ChkKrisp.IsChecked = $p.RemoveKrisp
            $ctrl.ChkOverlay.IsChecked = $p.RemoveOverlay
            $ctrl.ChkSpellcheck.IsChecked = $p.RemoveSpellcheck
            $ctrl.ChkLegacy.IsChecked = $p.RemoveLegacy
            $ctrl.ChkLocales.IsChecked = $p.CleanLocales
            $ctrl.ChkCache.IsChecked = $p.CleanCache
        } finally {
            $Script:SuppressPresetClear = $false
        }
        & $setActivePresetStyle $name
        & $writeLog ("Loaded preset: {0}" -f $name)
    }

    foreach ($chkName in @('ChkOpenAsar','ChkKrisp','ChkOverlay','ChkSpellcheck','ChkLegacy','ChkLocales','ChkCache')) {
        $ctrl[$chkName].Add_Click({
            if (-not $Script:SuppressPresetClear) {
                & $setActivePresetStyle ''
            }
        })
    }

    $ctrl.ChkAutoRepatch.IsChecked = (Test-AutoRepatchRegistered)
    $ctrl.ChannelCombo.Add_SelectionChanged({ & $updateButtonStates })
    $ctrl.PresetGamerBtn.Add_Click({ & $applyPresetToUi 'Gamer' })
    $ctrl.PresetBalancedBtn.Add_Click({ & $applyPresetToUi 'Balanced' })
    $ctrl.PresetSafeBtn.Add_Click({ & $applyPresetToUi 'Safe' })

    # Background runspace runner so WPF UI stays responsive during downloads & sleeps
    $runAsyncAction = {
        param(
            [string]$ActionType,
            [PSCustomObject]$TargetChannel,
            [PSCustomObject]$Options
        )
        $Script:IsBusy = $true
        & $updateButtonStates

        $logQueue = [System.Collections.Concurrent.ConcurrentQueue[string]]::new()

        # Package core function definitions into the background runspace
        $fnNames = @(
            'Write-Utf8NoBom', 'Get-LatestAppDir', 'Test-ValidAsarFile',
            'Get-ModulePrefixesToRemove', 'Get-RunningChannelProcesses',
            'Stop-DiscordChannel', 'Start-DiscordChannel', 'Get-RepatchScriptContent',
            'Save-PatchConfig', 'Register-AutoRepatchTask', 'Unregister-AutoRepatchTask',
            'Test-AutoRepatchRegistered', 'Invoke-DiscordPatch', 'Invoke-DiscordRestore'
        )
        $fnDefs = ($fnNames | ForEach-Object {
            $def = (Get-Item ("function:$_")).Definition
            "function $_ {`r`n$def`r`n}"
        }) -join "`r`n"

        $workerCode = @"
`$ErrorActionPreference = 'Stop'
try { [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12 } catch {}
`$Script:OpenAsarUrl = '$($Script:OpenAsarUrl)'
`$Script:TaskName = '$($Script:TaskName)'
`$Script:StateDir = '$($Script:StateDir)'
`$Script:ConfigPath = '$($Script:ConfigPath)'
`$Script:RepatchScriptPath = '$($Script:RepatchScriptPath)'
$fnDefs
`$logSb = { param([string]`$m) `$Queue.Enqueue(`$m) }
if (`$Action -eq 'Patch') {
    `$null = Invoke-DiscordPatch -ChannelInfo `$Channel -Options `$Opts -Log `$logSb
} else {
    `$null = Invoke-DiscordRestore -ChannelInfo `$Channel -Log `$logSb
}
"@

        $ps = [powershell]::Create()
        $rs = [runspacefactory]::CreateRunspace()
        $rs.Open()
        $rs.SessionStateProxy.SetVariable('Queue', $logQueue)
        $rs.SessionStateProxy.SetVariable('Action', $ActionType)
        $rs.SessionStateProxy.SetVariable('Channel', $TargetChannel)
        $rs.SessionStateProxy.SetVariable('Opts', $Options)
        $ps.Runspace = $rs
        [void]$ps.AddScript($workerCode)
        $asyncResult = $ps.BeginInvoke()

        $timer = New-Object System.Windows.Threading.DispatcherTimer
        $timer.Interval = [TimeSpan]::FromMilliseconds(120)
        $timer.Add_Tick({
            $line = $null
            while ($logQueue.TryDequeue([ref]$line)) {
                & $writeLog $line
            }
            if ($asyncResult.IsCompleted) {
                $timer.Stop()
                try {
                    $null = $ps.EndInvoke($asyncResult)
                    if ($ps.Streams.Error.Count -gt 0) {
                        foreach ($err in $ps.Streams.Error) {
                            & $writeLog ("ERROR: {0}" -f $err.ToString())
                        }
                    }
                } catch {
                    & $writeLog ("FAILED: {0}" -f $_.Exception.Message)
                } finally {
                    $ps.Dispose()
                    $rs.Close()
                    $rs.Dispose()
                    $Script:IsBusy = $false
                    if ($ActionType -eq 'Restore') {
                        $ctrl.ChkAutoRepatch.IsChecked = $false
                    }
                    & $refreshStatus
                }
            }
        })
        $timer.Start()
    }

    $confirmCloseIfRunning = {
        param([PSCustomObject]$Target, [string]$ActionLabel)
        $running = @(Get-RunningChannelProcesses -ChannelInfo $Target)
        if ($running.Count -eq 0) { return $true }
        $msg = "{0} is currently running ({1} processes).`r`n`r`n{2} will close Discord and relaunch it (active voice calls or streams will disconnect). Continue?" -f $Target.Label, $running.Count, $ActionLabel
        $res = [System.Windows.MessageBox]::Show($msg, $Script:AppName, [System.Windows.MessageBoxButton]::YesNo, [System.Windows.MessageBoxImage]::Question)
        return ($res -eq [System.Windows.MessageBoxResult]::Yes)
    }

    $ctrl.ApplyBtn.Add_Click({
        if ($Script:IsBusy) { return }
        $idx = $ctrl.ChannelCombo.SelectedIndex
        if ($idx -lt 0 -or $idx -ge $Script:DetectedChannels.Count) { return }
        $target = $Script:DetectedChannels[$idx]

        if (-not (& $confirmCloseIfRunning $target 'Apply Patch')) {
            & $writeLog 'Apply cancelled by user.'
            return
        }

        $opts = [PSCustomObject]@{
            InstallOpenAsar  = [bool]$ctrl.ChkOpenAsar.IsChecked
            RemoveKrisp      = [bool]$ctrl.ChkKrisp.IsChecked
            RemoveOverlay    = [bool]$ctrl.ChkOverlay.IsChecked
            RemoveSpellcheck = [bool]$ctrl.ChkSpellcheck.IsChecked
            RemoveLegacy     = [bool]$ctrl.ChkLegacy.IsChecked
            CleanLocales     = [bool]$ctrl.ChkLocales.IsChecked
            CleanCache       = [bool]$ctrl.ChkCache.IsChecked
            AutoRepatch      = [bool]$ctrl.ChkAutoRepatch.IsChecked
        }

        & $runAsyncAction 'Patch' $target $opts
    })

    $ctrl.RestoreBtn.Add_Click({
        if ($Script:IsBusy) { return }
        $idx = $ctrl.ChannelCombo.SelectedIndex
        if ($idx -lt 0 -or $idx -ge $Script:DetectedChannels.Count) { return }
        $target = $Script:DetectedChannels[$idx]

        if (-not (& $confirmCloseIfRunning $target 'Restore Backup')) {
            & $writeLog 'Restore cancelled by user.'
            return
        }

        & $runAsyncAction 'Restore' $target $null
    })

    & $setActivePresetStyle 'Gamer'
    & $refreshStatus
    & $writeLog ("MakeYourDiscordLight v{0} ready. Select options and click Apply Patch." -f $Script:AppVersion)
    [void]$window.ShowDialog()
}

# ---------------------------------------------------------------------------
# Entrypoint
# ---------------------------------------------------------------------------

if (-not $NoGui) {
    if ($Silent -or $Restore) {
        $channels = @(Get-DiscordChannels)
        if ($channels.Count -eq 0) {
            Write-Error "No Discord installation found under $env:LOCALAPPDATA."
            exit 1
        }
        $target = if ($Channel -eq 'Auto') {
            $channels[0]
        } else {
            $channels | Where-Object { $_.Key -eq $Channel } | Select-Object -First 1
        }
        if (-not $target) {
            Write-Error "Discord channel '$Channel' not found."
            exit 1
        }

        if ($Restore) {
            $null = Invoke-DiscordRestore -ChannelInfo $target
        } else {
            $opts = Get-PresetOptions -PresetName $Preset
            if ((-not $Script:HasExplicitPreset) -and (Test-Path $Script:ConfigPath)) {
                try {
                    $saved = Get-Content $Script:ConfigPath -Raw | ConvertFrom-Json
                    $opts = [PSCustomObject]@{
                        InstallOpenAsar  = [bool]$saved.InstallOpenAsar
                        RemoveKrisp      = [bool]$saved.RemoveKrisp
                        RemoveOverlay    = [bool]$saved.RemoveOverlay
                        RemoveSpellcheck = [bool]$saved.RemoveSpellcheck
                        RemoveLegacy     = [bool]$saved.RemoveLegacy
                        CleanLocales     = [bool]$saved.CleanLocales
                        CleanCache       = [bool]$saved.CleanCache
                        AutoRepatch      = (Test-AutoRepatchRegistered)
                    }
                } catch {}
            }
            $null = Invoke-DiscordPatch -ChannelInfo $target -Options $opts
        }
    } else {
        Show-DiscordLightGui
    }
}
