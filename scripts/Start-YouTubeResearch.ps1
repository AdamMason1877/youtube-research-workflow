param(
    [string]$ConfigPath = (Join-Path $PSScriptRoot 'config.json'),
    [switch]$ValidateOnly
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

function Show-LaunchError {
    param([string]$Message)

    if ($ValidateOnly) {
        return
    }

    Add-Type -AssemblyName System.Windows.Forms -ErrorAction SilentlyContinue
    [void][System.Windows.Forms.MessageBox]::Show(
        "The YouTube research shortcut could not start Codex.`n`n$Message",
        'YouTube Research',
        [System.Windows.Forms.MessageBoxButtons]::OK,
        [System.Windows.Forms.MessageBoxIcon]::Error
    )
}

trap {
    Show-LaunchError -Message $_.Exception.Message
    break
}

if (-not (Test-Path -LiteralPath $ConfigPath)) {
    throw "Configuration file not found: $ConfigPath. Run Install.ps1 first."
}

$config = Get-Content -LiteralPath $ConfigPath -Raw | ConvertFrom-Json
$requiredProperties = @(
    'codexThreadId',
    'codexTaskTitle',
    'chromePath',
    'chromeProfileDirectory',
    'instructionsPath',
    'markerPath',
    'statePath'
)
foreach ($property in $requiredProperties) {
    if (-not $config.PSObject.Properties[$property] -or [string]::IsNullOrWhiteSpace([string]$config.$property)) {
        throw "Configuration property '$property' is missing or empty. Run Install.ps1 again."
    }
}

if (-not (Test-Path -LiteralPath $config.chromePath)) {
    throw "Google Chrome was not found at: $($config.chromePath)"
}

if (-not (Test-Path -LiteralPath $config.instructionsPath)) {
    throw "The generated workflow instructions are missing: $($config.instructionsPath)"
}

if (-not (Test-Path -LiteralPath $config.statePath)) {
    throw "The workflow state file is missing: $($config.statePath)"
}

function Get-CodexMainProcess {
    Get-Process -Name 'ChatGPT', 'Codex' -ErrorAction SilentlyContinue |
        Where-Object { $_.MainWindowHandle -ne 0 -and $_.MainWindowTitle -like 'Codex*' } |
        Select-Object -First 1
}

function Get-DescendantButton {
    param(
        [System.Windows.Automation.AutomationElement]$Root,
        [scriptblock]$NameMatches
    )

    $buttons = $Root.FindAll(
        [System.Windows.Automation.TreeScope]::Descendants,
        (New-Object System.Windows.Automation.PropertyCondition(
            [System.Windows.Automation.AutomationElement]::ControlTypeProperty,
            [System.Windows.Automation.ControlType]::Button
        ))
    )

    for ($index = 0; $index -lt $buttons.Count; $index += 1) {
        $button = $buttons.Item($index)
        if (& $NameMatches $button.Current.Name) {
            return $button
        }
    }

    return $null
}

function Invoke-AutomationButton {
    param([System.Windows.Automation.AutomationElement]$Button)

    if ($null -eq $Button) {
        return $false
    }

    $pattern = $Button.GetCurrentPattern([System.Windows.Automation.InvokePattern]::Pattern)
    if ($null -eq $pattern) {
        return $false
    }

    $pattern.Invoke()
    return $true
}

if ($ValidateOnly) {
    $validationProcess = Get-CodexMainProcess
    [pscustomobject]@{
        ConfigFound = $true
        ChromeFound = Test-Path -LiteralPath $config.chromePath
        InstructionsFound = Test-Path -LiteralPath $config.instructionsPath
        StateFound = Test-Path -LiteralPath $config.statePath
        CodexFound = $null -ne $validationProcess
        ThreadId = $config.codexThreadId
        ChromeProfileDirectory = $config.chromeProfileDirectory
    }
    return
}

Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName UIAutomationClient
Add-Type -AssemblyName UIAutomationTypes

$armedAt = (Get-Date).ToUniversalTime()
$validityHours = if ($config.PSObject.Properties['markerValidityHours']) {
    [double]$config.markerValidityHours
}
else {
    4
}

$marker = [ordered]@{
    version = 1
    status = 'armed'
    runId = [guid]::NewGuid().ToString()
    armedAtUtc = $armedAt.ToString('o')
    expiresAtUtc = $armedAt.AddHours($validityHours).ToString('o')
}
$marker | ConvertTo-Json | Set-Content -LiteralPath $config.markerPath -Encoding UTF8

$profileArgument = "--profile-directory=`"$($config.chromeProfileDirectory)`""
Start-Process -FilePath $config.chromePath -ArgumentList @(
    $profileArgument,
    '--new-window',
    'https://www.youtube.com/'
) -WindowStyle Normal

$taskLink = "codex://threads/$($config.codexThreadId)"
Start-Process -FilePath 'explorer.exe' -ArgumentList $taskLink

$codexProcess = $null
for ($attempt = 0; $attempt -lt 120 -and $null -eq $codexProcess; $attempt += 1) {
    Start-Sleep -Milliseconds 250
    $codexProcess = Get-CodexMainProcess
}

if ($null -eq $codexProcess) {
    throw 'Codex could not be opened.'
}

$codexRoot = [System.Windows.Automation.AutomationElement]::FromHandle($codexProcess.MainWindowHandle)
$taskButton = Get-DescendantButton -Root $codexRoot -NameMatches {
    param($name)
    $name -like "$($config.codexTaskTitle)*"
}

if ($null -ne $taskButton) {
    [void](Invoke-AutomationButton -Button $taskButton)
    Start-Sleep -Milliseconds 800
    $codexRoot = [System.Windows.Automation.AutomationElement]::FromHandle($codexProcess.MainWindowHandle)
}

$replyButton = Get-DescendantButton -Root $codexRoot -NameMatches {
    param($name)
    $name -eq "Reply to $($config.codexTaskTitle)"
}

if ($null -ne $replyButton) {
    [void](Invoke-AutomationButton -Button $replyButton)
    Start-Sleep -Milliseconds 800
}

$shell = New-Object -ComObject WScript.Shell
if (-not $shell.AppActivate($codexProcess.Id)) {
    [void]$shell.AppActivate('Codex')
}
Start-Sleep -Milliseconds 400

$triggerText = "Run the one-shot YouTube research workflow in $($config.instructionsPath). This request was launched by the desktop shortcut. Do not create or enable a recurring automation."
$clipboardBackup = [System.Windows.Forms.Clipboard]::GetDataObject()
try {
    [System.Windows.Forms.Clipboard]::SetText($triggerText)
    [System.Windows.Forms.SendKeys]::SendWait('^a')
    [System.Windows.Forms.SendKeys]::SendWait('^v')
    Start-Sleep -Milliseconds 250
    [System.Windows.Forms.SendKeys]::SendWait('{ENTER}')
    Start-Sleep -Milliseconds 750
}
finally {
    if ($null -ne $clipboardBackup) {
        try {
            [System.Windows.Forms.Clipboard]::SetDataObject($clipboardBackup, $true)
        }
        catch {
            # Submission has already occurred; clipboard restoration is best effort.
        }
    }
}

$youtubeWindow = Get-Process -Name 'chrome' -ErrorAction SilentlyContinue |
    Where-Object { $_.MainWindowHandle -ne 0 -and $_.MainWindowTitle -match 'YouTube' } |
    Sort-Object StartTime -Descending |
    Select-Object -First 1

if ($null -ne $youtubeWindow) {
    [void]$shell.AppActivate($youtubeWindow.Id)
}
