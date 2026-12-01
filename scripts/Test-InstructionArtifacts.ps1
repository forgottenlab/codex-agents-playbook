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
$Cursor = Join-Path $RepoRoot 'profiles/cursor/strict/playbook-strict.mdc'
$CursorUserRule = Join-Path $RepoRoot 'profiles/cursor/strict/user-rule.md'
$CursorCloudRule = Join-Path $RepoRoot 'profiles/cursor/strict/cloud-user-rule.md'
$Index = Join-Path $RepoRoot 'profiles/strict/personal-rules/INDEX.md'
# Check the actual routing rows. Mentioning a topic elsewhere cannot route a task.
foreach ($File in @($Strict, $Grok, $GrokBot, $Cursor, $Index)) {
    foreach ($Route in @{
        'git-safety.md' = @('Git changes', 'staging', 'commits', 'GitHub', 'issues', 'PRs', 'reviews')
        'execution.md' = @('development environment', 'network troubleshooting')
    }.GetEnumerator()) {
        $Target = if ($File -eq $Grok) { "../playbook/modules/$($Route.Key)" }
            elseif ($File -eq $GrokBot) { "modules/$($Route.Key)" }
            elseif ($File -eq $Cursor) { "../playbook-strict/$($Route.Key)" }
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
$CursorEntry = Get-Content -LiteralPath $Cursor -Raw
$CursorLines = @($CursorEntry -split "`n").Count
if ($CursorLines -ge 500) { throw "Cursor always-on entry is $CursorLines lines; keep it under 500." }
if ($CursorEntry -notmatch '(?m)^alwaysApply:\s*true\s*$') { throw 'Cursor entry must set alwaysApply: true.' }
if ($CursorEntry -match '(?m)^name:\s*playbook-strict\s*$') { throw 'Cursor entry must not be a skill manifest.' }
if ($CursorEntry -notmatch '\{\{WORKSPACE_ROOT\}\}' -or $CursorEntry -notmatch '\{\{PREFERRED_LANGUAGE\}\}') {
    throw 'Cursor entry must keep its placeholders until install time.'
}
foreach ($Phrase in @(
    'You are Cursor Agent',
    'not a ChatGPT or Codex pairing',
    'use a file-reading tool and read every module',
    'Do not clone or fetch the playbook repository',
    'Do not default to Auto',
    'do not use Fast unless the user explicitly asks',
    'cannot lock the model picker',
    'cannot switch Auto or Fast',
    'Do not claim this rule changed the running model'
)) {
    if ($CursorEntry -notmatch [regex]::Escape($Phrase)) { throw "Cursor entry omits: $Phrase" }
}
if ($CursorEntry -match '# Execution and workspace') { throw 'Cursor entry inlines a shared module.' }
if ($CursorEntry -match 'personal-rules/|\.\./playbook/modules/|SKILL\.md') { throw 'Cursor entry uses another client layout.' }
$ModelParagraph = 'Choose the model by the task. Do not default to Auto. If Auto is in use, do not use Fast unless the user explicitly asks. This rule cannot lock the model picker and cannot switch Auto or Fast.'
foreach ($Paste in @($CursorUserRule, $CursorCloudRule)) {
    $PasteText = Get-Content -LiteralPath $Paste -Raw
    if ($PasteText -notmatch [regex]::Escape($ModelParagraph)) { throw "Cursor paste omits the model paragraph: $Paste" }
    if ($PasteText -notmatch '\{\{PREFERRED_LANGUAGE\}\}') { throw "Cursor paste must keep the language placeholder: $Paste" }
    if ($PasteText -match '\{\{(?:WORKSPACE_ROOT|USER_PROFILE|PROJECTS_DIR)\}\}') {
        throw "Cursor paste must not embed a machine-path placeholder: $Paste"
    }
}
if ((Get-Content -LiteralPath $CursorCloudRule -Raw) -notmatch 'When this repository contains the Strict playbook modules') {
    throw 'Cloud paste must say to follow Strict when modules are in the repository.'
}
foreach ($Template in @($Cursor, $CursorUserRule, $CursorCloudRule)) {
    $TemplateText = Get-Content -LiteralPath $Template -Raw
    if ($TemplateText.Contains('/home/') -or $TemplateText.Contains('\Users\')) {
        throw "Cursor template contains a rendered home path: $Template"
    }
}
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
