[CmdletBinding()]
param()

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$repositoryRoot = Split-Path -Parent $PSScriptRoot
$failures = [System.Collections.Generic.List[string]]::new()
$requiredFiles = @(
    'README.md',
    'LICENSE',
    '.gitignore',
    'config.example.json',
    'Install.ps1',
    'scripts\Start-YouTubeResearch.ps1',
    'workflow\youtube-research-once.template.md'
)

foreach ($relativePath in $requiredFiles) {
    if (-not (Test-Path -LiteralPath (Join-Path $repositoryRoot $relativePath))) {
        $failures.Add("Missing required file: $relativePath")
    }
}

$powershellFiles = Get-ChildItem -LiteralPath $repositoryRoot -Recurse -File -Filter '*.ps1' |
    Where-Object { $_.FullName -notmatch '[\\/]\.git[\\/]' }
foreach ($file in $powershellFiles) {
    $tokens = $null
    $parseErrors = $null
    [void][System.Management.Automation.Language.Parser]::ParseFile(
        $file.FullName,
        [ref]$tokens,
        [ref]$parseErrors
    )
    foreach ($parseError in $parseErrors) {
        $failures.Add("PowerShell parse error in $($file.Name): $($parseError.Message)")
    }
}

try {
    $exampleConfig = Get-Content -LiteralPath (Join-Path $repositoryRoot 'config.example.json') -Raw | ConvertFrom-Json
    foreach ($property in @('codexThreadId', 'chromeProfileDirectory', 'maxResults')) {
        if (-not $exampleConfig.PSObject.Properties[$property]) {
            $failures.Add("config.example.json is missing '$property'.")
        }
    }
}
catch {
    $failures.Add("config.example.json is invalid JSON: $($_.Exception.Message)")
}

$templatePath = Join-Path $repositoryRoot 'workflow\youtube-research-once.template.md'
if (Test-Path -LiteralPath $templatePath) {
    $template = Get-Content -LiteralPath $templatePath -Raw
    foreach ($placeholder in @(
        '{{STATE_PATH}}',
        '{{MARKER_PATH}}',
        '{{SUMMARY_DIRECTORY}}',
        '{{REPORT_DIRECTORY}}',
        '{{MAX_RESULTS}}'
    )) {
        if (-not $template.Contains($placeholder)) {
            $failures.Add("Workflow template is missing placeholder $placeholder.")
        }
    }
}

$repositoryFiles = Get-ChildItem -LiteralPath $repositoryRoot -Recurse -File |
    Where-Object { $_.FullName -notmatch '[\\/]\.git[\\/]' }
$machinePathPattern = '[A-Za-z]:' + [regex]::Escape('\Users\') + '[^\\\s`]+'
$personalTokens = @(
    ('n' + 'etwo'),
    ('01a00c21' + '-5189-7160-a469-f88573d8329f'),
    ('bgp pa ' + 'configuration'),
    ('melodic techno ' + 'bass sound design')
)

foreach ($file in $repositoryFiles) {
    $content = Get-Content -LiteralPath $file.FullName -Raw -ErrorAction SilentlyContinue
    if ($null -eq $content) {
        continue
    }

    if ([regex]::IsMatch($content, $machinePathPattern, [System.Text.RegularExpressions.RegexOptions]::IgnoreCase)) {
        $failures.Add("Machine-specific user path found in $($file.FullName.Substring($repositoryRoot.Length + 1)).")
    }

    foreach ($token in $personalTokens) {
        if ($content.IndexOf($token, [System.StringComparison]::OrdinalIgnoreCase) -ge 0) {
            $failures.Add("Personalized token found in $($file.FullName.Substring($repositoryRoot.Length + 1)).")
        }
    }
}

$forbiddenArtifacts = Get-ChildItem -LiteralPath $repositoryRoot -Recurse -File |
    Where-Object {
        $_.Name -in @('youtube-search-state.json', 'youtube-shortcut-armed.json') -or
        $_.DirectoryName -match '[\\/](youtube-summaries|outputs|reports|data)([\\/]|$)'
    }
foreach ($artifact in $forbiddenArtifacts) {
    $failures.Add("Runtime artifact must not be committed: $($artifact.FullName.Substring($repositoryRoot.Length + 1))")
}

if ($failures.Count -gt 0) {
    $failures | ForEach-Object { Write-Error $_ }
    throw "Package validation failed with $($failures.Count) issue(s)."
}

Write-Host "Package validation passed: $($repositoryFiles.Count) files scanned." -ForegroundColor Green
