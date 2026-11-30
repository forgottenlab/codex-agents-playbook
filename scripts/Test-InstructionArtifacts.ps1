[CmdletBinding()]
param()

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
$RepoRoot = Split-Path -Parent $PSScriptRoot
Import-Module (Join-Path $PSScriptRoot 'InstructionTools.psm1') -Force
$Allowed = @('WORKSPACE_ROOT','PROJECTS_DIR','AUTOMATIONS_DIR','SANDBOX_DIR','ARCHIVED_DIR',
    'TEMPLATES_DIR','USER_PROFILE','GITHUB_USERNAME','PREFERRED_LANGUAGE')
foreach ($File in Get-ChildItem (Join-Path $RepoRoot 'profiles') -File -Recurse) {
    foreach ($Match in [regex]::Matches((Get-Content $File.FullName -Raw), '\{\{([^{}]+)\}\}')) {
        if ($Match.Groups[1].Value -notin $Allowed) { throw "Unknown placeholder in $($File.Name)" }
    }
}
$Strict = Join-Path $RepoRoot 'profiles/strict/AGENTS.template.md'
$Grok = Join-Path $RepoRoot 'profiles/grok/strict/playbook-entry.md'
$GrokBot = Join-Path $RepoRoot 'profiles/grok-bot/strict/SKILL.md'
$Index = Join-Path $RepoRoot 'profiles/strict/personal-rules/INDEX.md'
# Check the actual routing rows. Mentioning a topic elsewhere cannot route a task.
foreach ($File in @($Strict, $Grok, $GrokBot, $Index)) {
    foreach ($Route in @{
        'git-safety.md' = @('Git changes', 'staging', 'commits', 'GitHub', 'issues', 'PRs', 'reviews')
        'execution.md' = @('development environment', 'network troubleshooting')
    }.GetEnumerator()) {
        $Target = if ($File -eq $Grok) { "../playbook/modules/$($Route.Key)" }
            elseif ($File -eq $GrokBot) { "modules/$($Route.Key)" }
            elseif ($File -eq $Strict) { "(personal-rules/$($Route.Key))" }
            else { "($($Route.Key))" }
        $Rows = @(Get-Content -LiteralPath $File | Where-Object { $_.StartsWith('|') -and $_.Contains($Target) })
        if ($Rows.Count -ne 1) { throw "Expected one $($Route.Key) routing row in $File" }
        foreach ($Trigger in $Route.Value) {
            if ($Rows[0] -notmatch [regex]::Escape($Trigger)) { throw "Missing '$Trigger' on $($Route.Key) row in $File" }
        }
    }
}
$BotEntry = Get-Content -LiteralPath $GrokBot -Raw
if ($BotEntry -notmatch '(?m)^name:\s*playbook-strict\s*$') { throw 'Grok Bot skill name must be playbook-strict.' }
foreach ($Phrase in @(
    'execution agent is Grok Bot',
    'Do not default to Auto',
    'do not use fast unless the user explicitly asks',
    'cannot lock the UI model picker',
    'Do not clone or fetch the playbook repository'
)) {
    if ($BotEntry -notmatch [regex]::Escape($Phrase)) { throw "Grok Bot entry omits: $Phrase" }
}
if ($BotEntry -match 'https?://') { throw 'Grok Bot entry must not send the runtime to a remote URL.' }
if ($BotEntry -match '# Execution and workspace') { throw 'Grok Bot entry inlines a shared module.' }
foreach ($Name in @(Get-InstructionModuleNames -Content (Get-Content $Strict -Raw))) {
    if (-not (Test-Path -LiteralPath (Join-Path (Split-Path $Strict) "personal-rules/$Name") -PathType Leaf)) {
        throw "Missing strict module: $Name"
    }
}
$Chat = Get-Content -LiteralPath (Join-Path $RepoRoot 'chatgpt/custom-instructions.zh-CN.txt') -Raw
if ([string]::IsNullOrWhiteSpace($Chat) -or $Chat.Length -gt 5000) { throw 'Invalid ChatGPT instruction length.' }
if ($Chat -match '(?m)^#|^```|\{\{[A-Z0-9_]+\}\}') { throw 'ChatGPT wrappers or unresolved placeholders remain.' }
$Count = 0
$Markdown = Get-ChildItem -LiteralPath $RepoRoot -Filter '*.md' -Recurse -File |
    Where-Object { $_.FullName -notmatch '[\\/](?:\.git|\.local|\.ai)([\\/]|$)' }
foreach ($File in $Markdown) {
    # Only relative file links are checked; external URLs and anchors are not fetched.
    foreach ($Match in [regex]::Matches((Get-Content $File.FullName -Raw), '\]\(([^)\s]+)\)')) {
        $Link = $Match.Groups[1].Value
        if ($Link -match '^[a-z][a-z0-9+.-]*:|^#|^/') { continue }
        $Target = [uri]::UnescapeDataString(($Link -split '#',2)[0])
        if ($Target -and -not (Test-Path -LiteralPath (Join-Path $File.DirectoryName $Target))) {
            throw "Broken relative link in $($File.Name): $Link"
        }
        $Count++
    }
}
Write-Host "Instruction artifacts passed: placeholders, modules, ChatGPT $($Chat.Length)/5000 UTF-16 units, $Count relative links."
