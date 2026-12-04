<#
.SYNOPSIS
    Automated verification suite for MakeYourDiscordLight (patch.ps1).
    Verifies: Pure ASCII, PowerShell AST syntax (main + embedded repatch.ps1),
    WPF XAML parsing, presets, protected modules, ASAR validation, semver sorting,
    schtasks safety under Stop, and mock-FS patch/restore (BOM-free JSON + surgical restore).
#>
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$patchPath = Join-Path $root 'patch.ps1'
$failed = 0

function Assert-True {
    param([bool]$Condition, [string]$Message)
    if ($Condition) {
        Write-Host "[PASS] $Message"
    } else {
        Write-Host "[FAIL] $Message"
        $script:failed++
    }
}

# 1. Pure ASCII check (prevents Windows PowerShell 5.1 irm UTF-8 mojibake)
$rawBytes = [System.IO.File]::ReadAllBytes($patchPath)
$nonAscii = ($rawBytes | Where-Object { $_ -gt 127 }).Count
Assert-True ($nonAscii -eq 0) "patch.ps1 is 100% pure ASCII ($nonAscii non-ASCII bytes)"

# 2. PowerShell AST syntax check
$tokens = $null
$errors = $null
$null = [System.Management.Automation.Language.Parser]::ParseFile($patchPath, [ref]$tokens, [ref]$errors)
Assert-True ($errors.Count -eq 0) "patch.ps1 parses cleanly with 0 AST errors"
if ($errors.Count -gt 0) {
    $errors | ForEach-Object { Write-Host "  AST Error: $($_.Message) at line $($_.Extent.StartLineNumber)" }
}

# 3. Dot-source patch.ps1 in -NoGui mode to test functions
. $patchPath -NoGui

# 4. Embedded repatch.ps1 AST syntax & local-only security check
$repatchCode = Get-RepatchScriptContent
$rtokens = $null
$rerrors = $null
$null = [System.Management.Automation.Language.Parser]::ParseInput($repatchCode, [ref]$rtokens, [ref]$rerrors)
Assert-True ($rerrors.Count -eq 0) "Embedded repatch.ps1 parses cleanly with 0 AST errors"
Assert-True (($repatchCode -notmatch 'raw\.githubusercontent\.com') -and ($repatchCode -notmatch 'scriptblock\]::Create')) "Embedded repatch.ps1 is local-only (no remote script execution at logon)"

# 5. WPF XAML loads cleanly and exposes all 17 named controls (STA guarded)
if ([System.Threading.Thread]::CurrentThread.ApartmentState -eq 'STA') {
    Add-Type -AssemblyName PresentationFramework
    [xml]$xaml = Get-MainWindowXaml
    $reader = New-Object System.Xml.XmlNodeReader $xaml
    $window = [Windows.Markup.XamlReader]::Load($reader)
    $requiredControls = @(
        'StatusBadge', 'StatusText', 'ChannelCombo',
        'PresetGamerBtn', 'PresetBalancedBtn', 'PresetSafeBtn',
        'ChkOpenAsar', 'ChkKrisp', 'ChkOverlay', 'ChkSpellcheck',
        'ChkLegacy', 'ChkLocales', 'ChkCache', 'ChkAutoRepatch',
        'LogBox', 'RestoreBtn', 'ApplyBtn'
    )
    $missing = @($requiredControls | Where-Object { $null -eq $window.FindName($_) })
    Assert-True ($missing.Count -eq 0) "WPF XAML loads and exposes all $($requiredControls.Count) named controls"
    $window.Close()
} else {
    Write-Host "[SKIP] WPF XAML check requires STA (run powershell -STA)"
}

# 6. Preset differentiation
$gamer = Get-PresetOptions -PresetName 'Gamer'
$balanced = Get-PresetOptions -PresetName 'Balanced'
$safe = Get-PresetOptions -PresetName 'Safe'
Assert-True ($gamer.InstallOpenAsar -and $gamer.RemoveKrisp -and $gamer.RemoveOverlay) "Gamer preset enables OpenAsar + full debloat"
Assert-True ($balanced.InstallOpenAsar -and (-not $balanced.RemoveKrisp) -and $balanced.RemoveOverlay) "Balanced preset keeps Krisp, removes Overlay"
Assert-True ($safe.InstallOpenAsar -and (-not $safe.RemoveKrisp) -and (-not $safe.RemoveOverlay) -and $safe.RemoveLegacy) "Safe preset keeps Krisp & Overlay, removes legacy bloat"

# 7. Protected core modules are NEVER targeted
$prefixes = Get-ModulePrefixesToRemove -Options $gamer
$protected = @('discord_voice-1', 'discord_media-1', 'discord_hook-1', 'discord_game_utils-1', 'discord_rpc-1', 'discord_erlpack-1', 'discord_zstd-1', 'discord_desktop_core-1')
$accidental = @()
foreach ($mod in $protected) {
    foreach ($p in $prefixes) {
        if ($mod -like ($p + '*')) { $accidental += $mod }
    }
}
Assert-True ($accidental.Count -eq 0) "Protected core/voice/RPC modules are never targeted for removal"

# 8. ASAR header validation unit test
$tmpGood = Join-Path $env:TEMP ('test-good-' + [guid]::NewGuid().ToString('N') + '.asar')
$tmpBad  = Join-Path $env:TEMP ('test-bad-'  + [guid]::NewGuid().ToString('N') + '.asar')
try {
    $goodBytes = New-Object byte[] 6000
    $goodBytes[0] = 4; $goodBytes[1] = 0; $goodBytes[2] = 0; $goodBytes[3] = 0
    [System.IO.File]::WriteAllBytes($tmpGood, $goodBytes)
    [System.IO.File]::WriteAllText($tmpBad, '<html>404 Not Found</html>')
    Assert-True (Test-ValidAsarFile -Path $tmpGood) "Test-ValidAsarFile accepts valid ASAR header"
    Assert-True (-not (Test-ValidAsarFile -Path $tmpBad)) "Test-ValidAsarFile rejects HTML/corrupt file"
} finally {
    Remove-Item $tmpGood, $tmpBad -Force -ErrorAction SilentlyContinue
}

# 9. SemVer app-* sorting test (app-1.0.1000 must beat app-1.0.999)
$mockRoot = Join-Path $env:TEMP ('mydl-test-' + [guid]::NewGuid().ToString('N'))
try {
    $localDir = Join-Path $mockRoot 'LocalDiscord'
    $roamDir  = Join-Path $mockRoot 'RoamDiscord'
    New-Item -ItemType Directory -Force -Path (Join-Path $localDir 'app-1.0.999') | Out-Null
    $latestDir = Join-Path $localDir 'app-1.0.1000'
    New-Item -ItemType Directory -Force -Path (Join-Path $latestDir 'resources'), (Join-Path $latestDir 'modules\discord_krisp-1'), (Join-Path $latestDir 'modules\discord_voice-1'), (Join-Path $latestDir 'locales') | Out-Null
    New-Item -ItemType Directory -Force -Path (Join-Path $roamDir 'Cache'), (Join-Path $roamDir 'Local Storage') | Out-Null

    $picked = Get-LatestAppDir -LocalRoot $localDir
    Assert-True ($picked.Name -eq 'app-1.0.1000') "Get-LatestAppDir picks app-1.0.1000 over app-1.0.999 (semver sort)"

    # 10. Mock-FS Invoke-DiscordPatch & Invoke-DiscordRestore (BOM-free JSON + surgical restore)
    $stockAsarPath = Join-Path $latestDir 'resources\app.asar'
    $stockBytes = New-Object byte[] 200000
    $stockBytes[0] = 4
    [System.IO.File]::WriteAllBytes($stockAsarPath, $stockBytes)
    Set-Content -Path (Join-Path $latestDir 'modules\discord_krisp-1\krisp.dll') -Value 'bloat'
    Set-Content -Path (Join-Path $latestDir 'modules\discord_voice-1\voice.dll') -Value 'core'
    Set-Content -Path (Join-Path $latestDir 'locales\en-US.pak') -Value 'en'
    Set-Content -Path (Join-Path $latestDir 'locales\id.pak') -Value 'id'
    Set-Content -Path (Join-Path $latestDir 'locales\fr.pak') -Value 'fr'
    Set-Content -Path (Join-Path $roamDir 'Cache\data_0') -Value 'cached'
    Set-Content -Path (Join-Path $roamDir 'Local Storage\session') -Value 'keepme'
    Write-Utf8NoBom -Path (Join-Path $roamDir 'settings.json') -Content '{"BACKGROUND_COLOR":"#121214","DESKTOP_TTI_LEGACY_OVERLAY_WORKER":true}'

    $mockChannel = [PSCustomObject]@{
        Key        = 'Discord'
        Label      = 'Mock Discord'
        LocalRoot  = $localDir
        AppDir     = $latestDir
        AppVersion = 'app-1.0.1000'
        RoamRoot   = $roamDir
        ExeName    = 'Discord.exe'
        ExePath    = Join-Path $latestDir 'Discord.exe'
        UpdateExe  = Join-Path $localDir 'Update.exe'
        ProcName   = 'Discord'
        AsarPath   = $stockAsarPath
        AsarSize   = 200000
        IsOpenAsar = $false
    }
    $mockOpts = [PSCustomObject]@{
        InstallOpenAsar  = $false
        RemoveKrisp      = $true
        RemoveOverlay    = $true
        RemoveSpellcheck = $true
        RemoveLegacy     = $true
        CleanLocales     = $true
        CleanCache       = $true
        AutoRepatch      = $false
    }

    $null = Invoke-DiscordPatch -ChannelInfo $mockChannel -Options $mockOpts -SkipRelaunch -SkipProcessStop -Log { param($m) }
    Assert-True (Test-Path (Join-Path $latestDir 'resources\app.asar.bak-original')) "Patch backs up stock >150KB app.asar"
    Assert-True ((-not (Test-Path (Join-Path $latestDir 'modules\discord_krisp-1'))) -and (Test-Path (Join-Path $latestDir 'modules\discord_voice-1'))) "Patch removes Krisp and keeps protected Voice module"
    Assert-True ((Test-Path (Join-Path $latestDir 'locales\en-US.pak')) -and (Test-Path (Join-Path $latestDir 'locales\id.pak')) -and (-not (Test-Path (Join-Path $latestDir 'locales\fr.pak')))) "Patch cleans fr.pak while keeping en-US.pak and id.pak"
    Assert-True ((-not (Test-Path (Join-Path $roamDir 'Cache\data_0'))) -and (Test-Path (Join-Path $roamDir 'Local Storage\session'))) "Patch clears Cache while preserving Local Storage session"

    $cfgBytes = [System.IO.File]::ReadAllBytes((Join-Path $roamDir 'settings.json'))
    $hasBom = ($cfgBytes.Length -ge 3 -and $cfgBytes[0] -eq 0xEF -and $cfgBytes[1] -eq 0xBB -and $cfgBytes[2] -eq 0xBF)
    Assert-True (-not $hasBom) "Patched settings.json is UTF-8 without BOM (Electron JSON.parse safe)"

    # Add a newer user preference + simulated openasar key, then test surgical restore
    $cfgObj = Get-Content (Join-Path $roamDir 'settings.json') -Raw | ConvertFrom-Json
    $cfgObj | Add-Member -NotePropertyName 'openasar' -NotePropertyValue ([PSCustomObject]@{ setup = $true }) -Force
    $cfgObj | Add-Member -NotePropertyName 'USER_NEW_PREF' -NotePropertyValue 'keep-me' -Force
    Write-Utf8NoBom -Path (Join-Path $roamDir 'settings.json') -Content ($cfgObj | ConvertTo-Json -Depth 5)

    $null = Invoke-DiscordRestore -ChannelInfo $mockChannel -SkipRelaunch -SkipProcessStop -Log { param($m) }
    $restoredObj = Get-Content (Join-Path $roamDir 'settings.json') -Raw | ConvertFrom-Json
    $restoredBytes = [System.IO.File]::ReadAllBytes((Join-Path $roamDir 'settings.json'))
    $restoredBom = ($restoredBytes.Length -ge 3 -and $restoredBytes[0] -eq 0xEF -and $restoredBytes[1] -eq 0xBB -and $restoredBytes[2] -eq 0xBF)
    Assert-True ((-not $restoredObj.PSObject.Properties['openasar']) -and ($restoredObj.USER_NEW_PREF -eq 'keep-me') -and (-not $restoredBom)) "Surgical restore removes openasar key, preserves newer user settings, and keeps BOM-free UTF-8"
} finally {
    Remove-Item $mockRoot -Recurse -Force -ErrorAction SilentlyContinue
}

# 11. Regression: Test-AutoRepatchRegistered must not throw under ErrorActionPreference=Stop
$regCheckOk = $false
try {
    $ErrorActionPreference = 'Stop'
    $isReg = Test-AutoRepatchRegistered
    $regCheckOk = ($isReg -is [bool])
} catch {
    Write-Host "  Threw: $($_.Exception.Message)"
}
Assert-True $regCheckOk "Test-AutoRepatchRegistered returns bool without throwing under Stop"

# 12. Channel detection runs without error
$channels = @(Get-DiscordChannels)
Assert-True ($channels.Count -ge 0) "Get-DiscordChannels executes cleanly (found: $($channels.Count))"

if ($failed -gt 0) {
    Write-Host "`nRESULT: $failed test(s) failed."
    exit 1
} else {
    Write-Host "`nRESULT: All tests passed!"
    exit 0
}
