<#
.SYNOPSIS
    Automated verification suite for MakeYourDiscordLight (patch.ps1).
    Verifies: Pure ASCII encoding, PowerShell AST syntax, WPF XAML parsing,
    preset definitions, module prefix protection invariants, and ASAR validation.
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

# 4. WPF XAML loads cleanly and contains all required named controls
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

# 5. Preset differentiation & invariants
$gamer = Get-PresetOptions -PresetName 'Gamer'
$balanced = Get-PresetOptions -PresetName 'Balanced'
$safe = Get-PresetOptions -PresetName 'Safe'
Assert-True ($gamer.InstallOpenAsar -and $gamer.RemoveKrisp -and $gamer.RemoveOverlay) "Gamer preset enables OpenAsar + full debloat"
Assert-True ($balanced.InstallOpenAsar -and (-not $balanced.RemoveKrisp) -and $balanced.RemoveOverlay) "Balanced preset keeps Krisp, removes Overlay"
Assert-True ($safe.InstallOpenAsar -and (-not $safe.RemoveKrisp) -and (-not $safe.RemoveOverlay) -and $safe.RemoveLegacy) "Safe preset keeps Krisp & Overlay, removes legacy bloat"

# 6. Protected core modules are NEVER in removal list
$prefixes = Get-ModulePrefixesToRemove -Options $gamer
$protected = @('discord_voice-1', 'discord_media-1', 'discord_hook-1', 'discord_game_utils-1', 'discord_rpc-1', 'discord_erlpack-1', 'discord_zstd-1', 'discord_desktop_core-1')
$accidental = @()
foreach ($mod in $protected) {
    foreach ($p in $prefixes) {
        if ($mod -like ($p + '*')) { $accidental += $mod }
    }
}
Assert-True ($accidental.Count -eq 0) "Protected core/voice/RPC modules are never targeted for removal"

# 7. ASAR header validation unit test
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

# 8. Channel detection runs without error
$channels = @(Get-DiscordChannels)
Assert-True ($channels.Count -ge 0) "Get-DiscordChannels executes cleanly (found: $($channels.Count))"

# 9. Regression: Test-AutoRepatchRegistered must not throw under ErrorActionPreference=Stop
$regCheckOk = $false
try {
    $ErrorActionPreference = 'Stop'
    $isReg = Test-AutoRepatchRegistered
    $regCheckOk = ($isReg -is [bool])
} catch {
    Write-Host "  Threw: $($_.Exception.Message)"
}
Assert-True $regCheckOk "Test-AutoRepatchRegistered returns bool without throwing under Stop"

if ($failed -gt 0) {
    Write-Host "`nRESULT: $failed test(s) failed."
    exit 1
} else {
    Write-Host "`nRESULT: All tests passed!"
    exit 0
}
