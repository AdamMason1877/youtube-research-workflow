[CmdletBinding(SupportsShouldProcess)]
param(
    [string]$InstallPath = (Join-Path $env:LOCALAPPDATA 'YouTubeResearchWorkflow'),
    [string]$CodexTask,
    [string]$TaskTitle = 'YouTube Research',
    [string]$ChromeProfileDirectory,
    [switch]$NoDesktopShortcut,
    [switch]$NonInteractive
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

function Resolve-ChromeExecutable {
    $candidates = @(
        (Join-Path $env:ProgramFiles 'Google\Chrome\Application\chrome.exe')
        (Join-Path $env:LOCALAPPDATA 'Google\Chrome\Application\chrome.exe')
    )
    if (${env:ProgramFiles(x86)}) {
        $candidates += Join-Path ${env:ProgramFiles(x86)} 'Google\Chrome\Application\chrome.exe'
    }

    $match = $candidates | Where-Object { Test-Path -LiteralPath $_ } | Select-Object -First 1
    if (-not $match) {
        throw 'Google Chrome was not found. Install Chrome and run this installer again.'
    }

    return $match
}

function Get-ChromeProfiles {
    $localStatePath = Join-Path $env:LOCALAPPDATA 'Google\Chrome\User Data\Local State'
    if (-not (Test-Path -LiteralPath $localStatePath)) {
        return @()
    }

    try {
        $localState = Get-Content -LiteralPath $localStatePath -Raw | ConvertFrom-Json
        if (-not $localState.profile.info_cache) {
            return @()
        }

        return @(
            $localState.profile.info_cache.PSObject.Properties | ForEach-Object {
                [pscustomobject]@{
                    Directory = $_.Name
                    Name = [string]$_.Value.name
                }
            } | Sort-Object Directory
        )
    }
    catch {
        Write-Warning "Chrome profiles could not be enumerated: $($_.Exception.Message)"
        return @()
    }
}

function Resolve-CodexThreadId {
    param([string]$InputValue)

    if ([string]::IsNullOrWhiteSpace($InputValue)) {
        return $null
    }

    $match = [regex]::Match(
        $InputValue,
        '(?i)[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}'
    )
    if ($match.Success) {
        return $match.Value.ToLowerInvariant()
    }

    return $null
}

if ($env:OS -ne 'Windows_NT') {
    throw 'This installer currently supports Windows only.'
}

$chromePath = Resolve-ChromeExecutable
$profiles = @(Get-ChromeProfiles)

if (-not $ChromeProfileDirectory) {
    if ($NonInteractive) {
        throw 'ChromeProfileDirectory is required in non-interactive mode.'
    }

    if ($profiles.Count -gt 0) {
        Write-Host ''
        Write-Host 'Available Chrome profiles:' -ForegroundColor Cyan
        foreach ($profile in $profiles) {
            Write-Host ("  {0,-16} {1}" -f $profile.Directory, $profile.Name)
        }
    }

    $ChromeProfileDirectory = Read-Host 'Chrome profile directory (for example, Default or Profile 4)'
}

if ([string]::IsNullOrWhiteSpace($ChromeProfileDirectory)) {
    throw 'A Chrome profile directory is required.'
}

if ($profiles.Count -gt 0 -and -not ($profiles.Directory -contains $ChromeProfileDirectory)) {
    Write-Warning "Chrome profile '$ChromeProfileDirectory' was not found in Chrome's current profile list."
}

if (-not $CodexTask) {
    if ($NonInteractive) {
        throw 'CodexTask is required in non-interactive mode.'
    }

    Write-Host ''
    Write-Host 'Open the dedicated Codex task, copy its task link, and paste it below.' -ForegroundColor Cyan
    $CodexTask = Read-Host 'Codex task link or thread ID'
}

$threadId = Resolve-CodexThreadId -InputValue $CodexTask
if (-not $threadId) {
    throw 'The Codex task value did not contain a valid thread ID.'
}

if ([string]::IsNullOrWhiteSpace($TaskTitle)) {
    throw 'TaskTitle cannot be empty.'
}

$sourceLauncher = Join-Path $PSScriptRoot 'scripts\Start-YouTubeResearch.ps1'
$sourceTemplate = Join-Path $PSScriptRoot 'workflow\youtube-research-once.template.md'
if (-not (Test-Path -LiteralPath $sourceLauncher) -or -not (Test-Path -LiteralPath $sourceTemplate)) {
    throw 'The installer package is incomplete. Clone or download the full repository and try again.'
}

$resolvedInstallPath = [System.IO.Path]::GetFullPath($InstallPath)
$dataPath = Join-Path $resolvedInstallPath 'data'
$generatedPath = Join-Path $resolvedInstallPath 'generated'
$summaryPath = Join-Path $dataPath 'youtube-summaries'
$reportPath = Join-Path $dataPath 'reports'
$markerPath = Join-Path $dataPath 'youtube-shortcut-armed.json'
$statePath = Join-Path $dataPath 'youtube-search-state.json'
$instructionsPath = Join-Path $generatedPath 'youtube-research-once.md'
$configPath = Join-Path $resolvedInstallPath 'config.json'
$launcherPath = Join-Path $resolvedInstallPath 'Start-YouTubeResearch.ps1'

$installationSummary = [pscustomobject]@{
    InstallPath = $resolvedInstallPath
    ChromePath = $chromePath
    ChromeProfileDirectory = $ChromeProfileDirectory
    CodexThreadId = $threadId
    CodexTaskTitle = $TaskTitle
    DesktopShortcut = -not $NoDesktopShortcut
}

if (-not $PSCmdlet.ShouldProcess($resolvedInstallPath, 'Install the YouTube research workflow')) {
    $installationSummary
    return
}

foreach ($directory in @($resolvedInstallPath, $dataPath, $generatedPath, $summaryPath, $reportPath)) {
    [void](New-Item -ItemType Directory -Force -Path $directory)
}

Copy-Item -LiteralPath $sourceLauncher -Destination $launcherPath -Force

$template = Get-Content -LiteralPath $sourceTemplate -Raw
$replacements = [ordered]@{
    '{{STATE_PATH}}' = $statePath
    '{{MARKER_PATH}}' = $markerPath
    '{{SUMMARY_DIRECTORY}}' = $summaryPath
    '{{REPORT_DIRECTORY}}' = $reportPath
    '{{MAX_RESULTS}}' = '20'
}
foreach ($entry in $replacements.GetEnumerator()) {
    $template = $template.Replace($entry.Key, [string]$entry.Value)
}
$template | Set-Content -LiteralPath $instructionsPath -Encoding UTF8

$configuration = [ordered]@{
    version = 1
    codexThreadId = $threadId
    codexTaskTitle = $TaskTitle
    chromePath = $chromePath
    chromeProfileDirectory = $ChromeProfileDirectory
    installRoot = $resolvedInstallPath
    instructionsPath = $instructionsPath
    markerPath = $markerPath
    statePath = $statePath
    summaryDirectory = $summaryPath
    reportDirectory = $reportPath
    markerValidityHours = 4
    maxResults = 20
}
$configuration | ConvertTo-Json -Depth 4 | Set-Content -LiteralPath $configPath -Encoding UTF8

if (-not (Test-Path -LiteralPath $statePath)) {
    [ordered]@{
        version = 1
        updatedAtUtc = (Get-Date).ToUniversalTime().ToString('o')
        searches = [ordered]@{}
    } | ConvertTo-Json -Depth 6 | Set-Content -LiteralPath $statePath -Encoding UTF8
}

if (-not (Test-Path -LiteralPath $markerPath)) {
    [ordered]@{
        version = 1
        status = 'idle'
    } | ConvertTo-Json | Set-Content -LiteralPath $markerPath -Encoding UTF8
}

if (-not $NoDesktopShortcut) {
    $desktopPath = [Environment]::GetFolderPath('Desktop')
    $shortcutPath = Join-Path $desktopPath 'YouTube Research.lnk'
    $powershellPath = Join-Path $PSHOME 'powershell.exe'
    $shell = New-Object -ComObject WScript.Shell
    $shortcut = $shell.CreateShortcut($shortcutPath)
    $shortcut.TargetPath = $powershellPath
    $shortcut.Arguments = "-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File `"$launcherPath`" -ConfigPath `"$configPath`""
    $shortcut.WorkingDirectory = $resolvedInstallPath
    $shortcut.IconLocation = "$chromePath,0"
    $shortcut.Description = 'Start a one-shot YouTube research run in Codex'
    $shortcut.Save()
}

Write-Host ''
Write-Host 'YouTube Research installed successfully.' -ForegroundColor Green
Write-Host "Install folder: $resolvedInstallPath"
Write-Host "Chrome profile: $ChromeProfileDirectory"
if (-not $NoDesktopShortcut) {
    Write-Host 'A YouTube Research shortcut was added to the desktop.'
    Write-Host 'Right-click that shortcut and choose Pin to taskbar if desired.'
}
Write-Host ''
Write-Host 'Before the first run, enable the ChatGPT browser extension in the selected Chrome profile.' -ForegroundColor Yellow
