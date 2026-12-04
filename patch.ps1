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
$Script:RepoRawUrl = 'https://raw.githubusercontent.com/muhnbl/makeyourdiscordlight/main/patch.ps1'
$Script:OpenAsarUrl = 'https://github.com/GooseMod/OpenAsar/releases/download/nightly/app.asar'
$Script:TaskName = 'MakeYourDiscordLight-AutoRepatch'
$Script:StateDir = Join-Path $env:APPDATA 'MakeYourDiscordLight'
$Script:ConfigPath = Join-Path $Script:StateDir 'config.json'
$Script:RepatchScriptPath = Join-Path $Script:StateDir 'repatch.ps1'

# Ensure TLS 1.2 for Windows PowerShell 5.1
try {
    [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
} catch {}

# ---------------------------------------------------------------------------
# Core Helpers (Pure functions, testable without GUI)
# ---------------------------------------------------------------------------

function Get-DiscordChannels {
    $defs = @(
        @{ Key = 'Discord';       Label = 'Discord (Stable)'; LocalName = 'Discord';       RoamName = 'discord';       ExeName = 'Discord.exe';       ProcName = 'Discord*' }
        @{ Key = 'DiscordPTB';    Label = 'Discord PTB';      LocalName = 'DiscordPTB';    RoamName = 'discordptb';    ExeName = 'DiscordPTB.exe';    ProcName = 'DiscordPTB*' }
        @{ Key = 'DiscordCanary'; Label = 'Discord Canary';   LocalName = 'DiscordCanary'; RoamName = 'discordcanary'; ExeName = 'DiscordCanary.exe'; ProcName = 'DiscordCanary*' }
    )

    $found = @()
    foreach ($d in $defs) {
        $localRoot = Join-Path $env:LOCALAPPDATA $d.LocalName
        if (-not (Test-Path $localRoot)) { continue }

        $appDir = Get-ChildItem -Path $localRoot -Directory -Filter 'app-*' -ErrorAction SilentlyContinue |
            Sort-Object Name -Descending |
            Select-Object -First 1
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
            ExePath    = Join-Path $appDir.FullName $d.ExeName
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

function Stop-DiscordChannel {
    param(
        [PSCustomObject]$ChannelInfo,
        [scriptblock]$Log = { param($m) Write-Host $m }
    )
    $procs = Get-Process -Name $ChannelInfo.ProcName -ErrorAction SilentlyContinue
    if ($procs) {
        & $Log ("Closing {0} ({1} processes)..." -f $ChannelInfo.Label, $procs.Count)
        $procs | Stop-Process -Force -ErrorAction SilentlyContinue
        Start-Sleep -Seconds 2
    }
}

function Start-DiscordChannel {
    param(
        [PSCustomObject]$ChannelInfo,
        [scriptblock]$Log = { param($m) Write-Host $m }
    )
    if (Test-Path $ChannelInfo.ExePath) {
        & $Log ("Launching {0}..." -f $ChannelInfo.Label)
        # Launch via explorer.exe so Discord detaches cleanly from the PowerShell host process
        Start-Process -FilePath 'explorer.exe' -ArgumentList ('"{0}"' -f $ChannelInfo.ExePath)
    }
}

function Register-AutoRepatchTask {
    param(
        [PSCustomObject]$ChannelInfo,
        [PSCustomObject]$Options,
        [scriptblock]$Log = { param($m) Write-Host $m }
    )
    New-Item -ItemType Directory -Force -Path $Script:StateDir | Out-Null

    $saved = [PSCustomObject]@{
        Channel          = $ChannelInfo.Key
        InstallOpenAsar  = [bool]$Options.InstallOpenAsar
        RemoveKrisp      = [bool]$Options.RemoveKrisp
        RemoveOverlay    = [bool]$Options.RemoveOverlay
        RemoveSpellcheck = [bool]$Options.RemoveSpellcheck
        RemoveLegacy     = [bool]$Options.RemoveLegacy
        CleanLocales     = [bool]$Options.CleanLocales
        CleanCache       = [bool]$Options.CleanCache
    }
    $saved | ConvertTo-Json -Depth 5 | Set-Content -Path $Script:ConfigPath -Encoding UTF8

    $repatchCode = @'
$ErrorActionPreference = 'SilentlyContinue'
$stateDir = Join-Path $env:APPDATA 'MakeYourDiscordLight'
$cfgPath  = Join-Path $stateDir 'config.json'
if (-not (Test-Path $cfgPath)) { exit 0 }
$cfg = Get-Content $cfgPath -Raw | ConvertFrom-Json
$localRoot = Join-Path $env:LOCALAPPDATA $cfg.Channel
$appDir = Get-ChildItem -Path $localRoot -Directory -Filter 'app-*' | Sort-Object Name -Descending | Select-Object -First 1
if (-not $appDir) { exit 0 }
$asar = Join-Path $appDir.FullName 'resources\app.asar'
if (-not (Test-Path $asar)) { exit 0 }
# Fast-exit (<0.1s) if OpenAsar is still active and no host update overwrote it
if ($cfg.InstallOpenAsar -and ((Get-Item $asar).Length -lt 150000)) { exit 0 }
$url = 'https://raw.githubusercontent.com/muhnbl/makeyourdiscordlight/main/patch.ps1'
$script = Invoke-RestMethod -Uri $url -UseBasicParsing
if ($script) {
    $sb = [scriptblock]::Create($script)
    & $sb -Silent -Channel $cfg.Channel
}
'@
    Set-Content -Path $Script:RepatchScriptPath -Value $repatchCode -Encoding ASCII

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
        & $Log ("Auto-Repatch task registered ({0})." -f $Script:TaskName)
    } else {
        & $Log ("Warning: Could not register Scheduled Task: {0}" -f ($out -join ' '))
    }
}

function Unregister-AutoRepatchTask {
    param([scriptblock]$Log = { param($m) Write-Host $m })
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
        [scriptblock]$Log = { param($m) Write-Host $m }
    )

    & $Log ("=== Patching {0} ({1}) ===" -f $ChannelInfo.Label, $ChannelInfo.AppVersion)
    Stop-DiscordChannel -ChannelInfo $ChannelInfo -Log $Log

    $freedBytes = 0
    $resourcesDir = Join-Path $ChannelInfo.AppDir 'resources'
    $asarPath = $ChannelInfo.AsarPath
    $asarBackup = Join-Path $resourcesDir 'app.asar.bak-original'
    $settingsPath = Join-Path $ChannelInfo.RoamRoot 'settings.json'
    $settingsBackup = Join-Path $ChannelInfo.RoamRoot 'settings.json.bak-original'

    # 1. Safe Backup (only overwrite original backup if current app.asar is stock >150KB)
    if ((Test-Path $asarPath) -and -not (Test-Path $asarBackup)) {
        if ((Get-Item $asarPath).Length -gt 150000) {
            Copy-Item -Path $asarPath -Destination $asarBackup -Force
            & $Log ("Backed up stock app.asar -> app.asar.bak-original")
        }
    }
    if ((Test-Path $settingsPath) -and -not (Test-Path $settingsBackup)) {
        Copy-Item -Path $settingsPath -Destination $settingsBackup -Force
        & $Log ("Backed up settings.json -> settings.json.bak-original")
    }

    # 2. Debloat selected modules
    $prefixes = Get-ModulePrefixesToRemove -Options $Options
    $modulesDir = Join-Path $ChannelInfo.AppDir 'modules'
    $removedMods = @()
    if ($prefixes.Count -gt 0 -and (Test-Path $modulesDir)) {
        $dirs = Get-ChildItem -Path $modulesDir -Directory -ErrorAction SilentlyContinue
        foreach ($dir in $dirs) {
            foreach ($p in $prefixes) {
                if ($dir.Name -like ($p + '*')) {
                    $sz = (Get-ChildItem -Path $dir.FullName -Recurse -File -ErrorAction SilentlyContinue | Measure-Object Length -Sum).Sum
                    if ($sz) { $freedBytes += $sz }
                    Remove-Item -Path $dir.FullName -Recurse -Force -ErrorAction SilentlyContinue
                    $removedMods += $dir.Name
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

    # 3. Clean unused locales (keep en-US + system UI culture + id)
    if ($Options.CleanLocales) {
        $localesDir = Join-Path $ChannelInfo.AppDir 'locales'
        if (Test-Path $localesDir) {
            $uiCulture = Get-UICulture
            $keepLocales = @('en-US.pak', 'id.pak', ($uiCulture.Name + '.pak'), ($uiCulture.TwoLetterISOLanguageName + '.pak')) | Select-Object -Unique
            $removedCount = 0
            Get-ChildItem -Path $localesDir -File -Filter '*.pak' -ErrorAction SilentlyContinue | ForEach-Object {
                if ($keepLocales -notcontains $_.Name) {
                    $freedBytes += $_.Length
                    Remove-Item -Path $_.FullName -Force -ErrorAction SilentlyContinue
                    $removedCount++
                }
            }
            & $Log ("Cleaned {0} unused locales (kept: {1})." -f $removedCount, ($keepLocales -join ', '))
        }
    }

    # 4. Clear caches (preserves Local Storage / login session)
    if ($Options.CleanCache) {
        $cacheDirs = @('Cache', 'Code Cache', 'GPUCache')
        $cacheBytes = 0
        foreach ($c in $cacheDirs) {
            $cPath = Join-Path $ChannelInfo.RoamRoot $c
            if (Test-Path $cPath) {
                $sz = (Get-ChildItem -Path $cPath -Recurse -File -ErrorAction SilentlyContinue | Measure-Object Length -Sum).Sum
                if ($sz) { $cacheBytes += $sz }
                Get-ChildItem -Path $cPath -Force -ErrorAction SilentlyContinue | Remove-Item -Recurse -Force -ErrorAction SilentlyContinue
            }
        }
        $freedBytes += $cacheBytes
        & $Log ("Cleared {0} MB of cache (login session preserved)." -f ([math]::Round($cacheBytes / 1MB, 1)))
    }

    # 5. Update settings.json (keep animations & hardware acceleration intact)
    if (Test-Path $settingsPath) {
        try {
            $cfg = Get-Content -Path $settingsPath -Raw | ConvertFrom-Json
            if ($Options.RemoveOverlay) {
                $cfg | Add-Member -NotePropertyName 'DESKTOP_TTI_LEGACY_OVERLAY_WORKER' -NotePropertyValue $false -Force
            }
            if ($Options.InstallOpenAsar) {
                $cfg | Add-Member -NotePropertyName 'openasar' -NotePropertyValue ([PSCustomObject]@{ setup = $true }) -Force
            }
            $cfg | ConvertTo-Json -Depth 10 | Set-Content -Path $settingsPath -Encoding UTF8
            & $Log "Updated settings.json (animations & GPU accel preserved)."
        } catch {
            & $Log ("Warning: Could not parse settings.json ({0}). Skipping JSON edit." -f $_.Exception.Message)
        }
    }

    # 6. Install OpenAsar (download to temp, verify ASAR magic header, atomic replace)
    if ($Options.InstallOpenAsar) {
        & $Log "Downloading OpenAsar (GooseMod/OpenAsar nightly)..."
        $tmpAsar = Join-Path $env:TEMP ('openasar-' + [guid]::NewGuid().ToString('N') + '.asar')
        try {
            Invoke-WebRequest -Uri $Script:OpenAsarUrl -OutFile $tmpAsar -UseBasicParsing
            if (-not (Test-ValidAsarFile -Path $tmpAsar)) {
                throw "Downloaded file failed ASAR integrity check."
            }
            $newSize = (Get-Item $tmpAsar).Length
            Move-Item -Path $tmpAsar -Destination $asarPath -Force
            & $Log ("OpenAsar installed ({0} KB)." -f ([math]::Round($newSize / 1KB, 1)))
        } catch {
            if (Test-Path $tmpAsar) { Remove-Item $tmpAsar -Force -ErrorAction SilentlyContinue }
            & $Log ("ERROR installing OpenAsar: {0}" -f $_.Exception.Message)
            if (Test-Path $asarBackup) {
                Copy-Item -Path $asarBackup -Destination $asarPath -Force
                & $Log "Rolled back app.asar from backup."
            }
            throw
        }
    }

    # 7. Auto-Repatch Scheduled Task (opt-in)
    if ($Options.AutoRepatch) {
        Register-AutoRepatchTask -ChannelInfo $ChannelInfo -Options $Options -Log $Log
    } else {
        Unregister-AutoRepatchTask -Log $Log
    }

    $freedMB = [math]::Round($freedBytes / 1MB, 1)
    & $Log ("Done! Freed {0} MB on disk." -f $freedMB)
    Start-DiscordChannel -ChannelInfo $ChannelInfo -Log $Log

    return [PSCustomObject]@{
        Success      = $true
        FreedMB      = $freedMB
        RemovedMods  = $removedMods
        OpenAsar     = [bool]$Options.InstallOpenAsar
    }
}

function Invoke-DiscordRestore {
    param(
        [PSCustomObject]$ChannelInfo,
        [scriptblock]$Log = { param($m) Write-Host $m }
    )

    & $Log ("=== Restoring {0} ({1}) ===" -f $ChannelInfo.Label, $ChannelInfo.AppVersion)
    Stop-DiscordChannel -ChannelInfo $ChannelInfo -Log $Log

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

    $settingsPath = Join-Path $ChannelInfo.RoamRoot 'settings.json'
    $settingsBackup = Join-Path $ChannelInfo.RoamRoot 'settings.json.bak-original'
    if (-not (Test-Path $settingsBackup)) {
        $altCfg = Get-ChildItem -Path $ChannelInfo.RoamRoot -Filter 'settings.json.bak-*' -ErrorAction SilentlyContinue |
            Sort-Object LastWriteTime -Descending | Select-Object -First 1
        if ($altCfg) { $settingsBackup = $altCfg.FullName }
    }
    if (Test-Path $settingsBackup) {
        Copy-Item -Path $settingsBackup -Destination $settingsPath -Force
        & $Log ("Restored settings.json from {0}." -f (Split-Path $settingsBackup -Leaf))
    }

    Unregister-AutoRepatchTask -Log $Log
    Start-DiscordChannel -ChannelInfo $ChannelInfo -Log $Log
    & $Log "Restore complete. Deleted modules will re-download automatically on next Discord update if needed."

    return [PSCustomObject]@{
        Success      = $true
        RestoredAsar = $restoredAsar
    }
}

# ---------------------------------------------------------------------------
# WPF GUI (Chris Titus WinUtil style - inline XAML, zero external files)
# ---------------------------------------------------------------------------

function Get-MainWindowXaml {
    return @'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
        xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        Title="MakeYourDiscordLight"
        Height="660" Width="620"
        MinHeight="620" MinWidth="580"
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
            <Setter Property="BorderThickness" Value="0"/>
            <Setter Property="Cursor" Value="Hand"/>
            <Setter Property="Template">
                <Setter.Value>
                    <ControlTemplate TargetType="Button">
                        <Border x:Name="bg" Background="{TemplateBinding Background}" CornerRadius="6" Padding="{TemplateBinding Padding}">
                            <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/>
                        </Border>
                        <ControlTemplate.Triggers>
                            <Trigger Property="IsMouseOver" Value="True">
                                <Setter TargetName="bg" Property="Background" Value="#4752C4"/>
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
            <Setter Property="BorderThickness" Value="0"/>
            <Setter Property="Cursor" Value="Hand"/>
            <Setter Property="Template">
                <Setter.Value>
                    <ControlTemplate TargetType="Button">
                        <Border x:Name="bg" Background="{TemplateBinding Background}" CornerRadius="6" Padding="{TemplateBinding Padding}">
                            <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/>
                        </Border>
                        <ControlTemplate.Triggers>
                            <Trigger Property="IsMouseOver" Value="True">
                                <Setter TargetName="bg" Property="Background" Value="#6D6F78"/>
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
            <Setter Property="Margin" Value="0,0,8,0"/>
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
                        </ControlTemplate.Triggers>
                    </ControlTemplate>
                </Setter.Value>
            </Setter>
        </Style>

        <Style TargetType="CheckBox">
            <Setter Property="Foreground" Value="#DBDEE1"/>
            <Setter Property="Margin" Value="0,4,0,4"/>
            <Setter Property="Cursor" Value="Hand"/>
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
                    <ColumnDefinition Width="210"/>
                    <ColumnDefinition Width="*"/>
                </Grid.ColumnDefinitions>
                <StackPanel Grid.Column="0" Margin="0,0,14,0">
                    <TextBlock Text="DISCORD CHANNEL" FontSize="11" FontWeight="Bold" Foreground="#949BA4" Margin="0,0,0,6"/>
                    <ComboBox x:Name="ChannelCombo" Height="30" Padding="8,4" Background="#1E1F22" Foreground="#1E1F22"/>
                </StackPanel>
                <StackPanel Grid.Column="1">
                    <TextBlock Text="QUICK PRESETS" FontSize="11" FontWeight="Bold" Foreground="#949BA4" Margin="0,0,0,6"/>
                    <StackPanel Orientation="Horizontal">
                        <Button x:Name="PresetGamerBtn" Content="Gamer (Default)" Style="{StaticResource PresetBtn}"/>
                        <Button x:Name="PresetBalancedBtn" Content="Balanced" Style="{StaticResource PresetBtn}"/>
                        <Button x:Name="PresetSafeBtn" Content="Safe Debloat" Style="{StaticResource PresetBtn}"/>
                    </StackPanel>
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
                        <CheckBox x:Name="ChkLocales" Content="Clean Unused Locales (keep EN + OS)" IsChecked="True"/>
                        <CheckBox x:Name="ChkCache" Content="Clear Cache (keeps login session)" IsChecked="True"/>
                        <CheckBox x:Name="ChkAutoRepatch" Content="Auto-Repatch on Login (opt-in task)" IsChecked="False"/>
                    </StackPanel>
                </Grid>
                <TextBlock Text="Always kept: Animations, Hardware Acceleration, Voice/Video/Screen Share, Game Activity (RPC)." FontSize="11" Foreground="#949BA4" Margin="0,8,0,0"/>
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
            <TextBlock Grid.Column="0" Text="Auto-backups app.asar &amp; settings.json before patching." FontSize="11" Foreground="#949BA4" VerticalAlignment="Center"/>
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
    Add-Type -AssemblyName PresentationFramework
    Add-Type -AssemblyName PresentationCore
    Add-Type -AssemblyName WindowsBase

    [xml]$xaml = Get-MainWindowXaml
    $reader = New-Object System.Xml.XmlNodeReader $xaml
    $window = [Windows.Markup.XamlReader]::Load($reader)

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
        [System.Windows.Threading.Dispatcher]::CurrentDispatcher.Invoke([action]{}, [System.Windows.Threading.DispatcherPriority]::Background)
    }

    $Script:DetectedChannels = @(Get-DiscordChannels)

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
            $ctrl.ApplyBtn.IsEnabled = $false
            $ctrl.RestoreBtn.IsEnabled = $false
            $ctrl.StatusText.Text = 'Not Found'
            $ctrl.StatusBadge.Background = '#DA373C'
            & $writeLog 'No Discord installation found under %LOCALAPPDATA%.'
        } else {
            if ($selIdx -ge $Script:DetectedChannels.Count) { $selIdx = 0 }
            $ctrl.ChannelCombo.SelectedIndex = $selIdx
            $active = $Script:DetectedChannels[$selIdx]
            if ($active.IsOpenAsar) {
                $ctrl.StatusText.Text = 'OpenAsar Active'
                $ctrl.StatusBadge.Background = '#23A55A'
            } else {
                $ctrl.StatusText.Text = 'Stock Discord'
                $ctrl.StatusBadge.Background = '#4E5058'
            }
        }
    }

    $applyPresetToUi = {
        param([string]$name)
        $p = Get-PresetOptions -PresetName $name
        $ctrl.ChkOpenAsar.IsChecked = $p.InstallOpenAsar
        $ctrl.ChkKrisp.IsChecked = $p.RemoveKrisp
        $ctrl.ChkOverlay.IsChecked = $p.RemoveOverlay
        $ctrl.ChkSpellcheck.IsChecked = $p.RemoveSpellcheck
        $ctrl.ChkLegacy.IsChecked = $p.RemoveLegacy
        $ctrl.ChkLocales.IsChecked = $p.CleanLocales
        $ctrl.ChkCache.IsChecked = $p.CleanCache
        & $writeLog ("Loaded preset: {0}" -f $name)
    }

    $ctrl.ChkAutoRepatch.IsChecked = (Test-AutoRepatchRegistered)

    $ctrl.ChannelCombo.Add_SelectionChanged({
        $idx = $ctrl.ChannelCombo.SelectedIndex
        if ($idx -ge 0 -and $idx -lt $Script:DetectedChannels.Count) {
            $active = $Script:DetectedChannels[$idx]
            if ($active.IsOpenAsar) {
                $ctrl.StatusText.Text = 'OpenAsar Active'
                $ctrl.StatusBadge.Background = '#23A55A'
            } else {
                $ctrl.StatusText.Text = 'Stock Discord'
                $ctrl.StatusBadge.Background = '#4E5058'
            }
        }
    })

    $ctrl.PresetGamerBtn.Add_Click({ & $applyPresetToUi 'Gamer' })
    $ctrl.PresetBalancedBtn.Add_Click({ & $applyPresetToUi 'Balanced' })
    $ctrl.PresetSafeBtn.Add_Click({ & $applyPresetToUi 'Safe' })

    $ctrl.ApplyBtn.Add_Click({
        $idx = $ctrl.ChannelCombo.SelectedIndex
        if ($idx -lt 0 -or $idx -ge $Script:DetectedChannels.Count) { return }
        $target = $Script:DetectedChannels[$idx]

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

        $ctrl.ApplyBtn.IsEnabled = $false
        $ctrl.RestoreBtn.IsEnabled = $false
        try {
            $null = Invoke-DiscordPatch -ChannelInfo $target -Options $opts -Log $writeLog
            & $refreshStatus
        } catch {
            & $writeLog ("FAILED: {0}" -f $_.Exception.Message)
        } finally {
            $ctrl.ApplyBtn.IsEnabled = $true
            $ctrl.RestoreBtn.IsEnabled = $true
        }
    })

    $ctrl.RestoreBtn.Add_Click({
        $idx = $ctrl.ChannelCombo.SelectedIndex
        if ($idx -lt 0 -or $idx -ge $Script:DetectedChannels.Count) { return }
        $target = $Script:DetectedChannels[$idx]

        $ctrl.ApplyBtn.IsEnabled = $false
        $ctrl.RestoreBtn.IsEnabled = $false
        try {
            $null = Invoke-DiscordRestore -ChannelInfo $target -Log $writeLog
            $ctrl.ChkAutoRepatch.IsChecked = $false
            & $refreshStatus
        } catch {
            & $writeLog ("FAILED: {0}" -f $_.Exception.Message)
        } finally {
            $ctrl.ApplyBtn.IsEnabled = $true
            $ctrl.RestoreBtn.IsEnabled = $true
        }
    })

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
            if (Test-Path $Script:ConfigPath) {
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
