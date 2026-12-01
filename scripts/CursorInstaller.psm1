Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
Import-Module (Join-Path $PSScriptRoot 'InstructionTools.psm1')

$Modules = @('execution','git-safety','verification','context','history','recovery','handoff')
$PathTokens = @(
    '{{WORKSPACE_ROOT}}','{{PROJECTS_DIR}}','{{AUTOMATIONS_DIR}}','{{SANDBOX_DIR}}',
    '{{ARCHIVED_DIR}}','{{TEMPLATES_DIR}}','{{USER_PROFILE}}'
)

function Get-CursorLayout {
    [pscustomobject]@{
        EntryRelative = Join-Path 'rules' 'playbook-strict.mdc'
        EntrySource = 'cursor/strict/playbook-strict.mdc'
        UserRuleSource = 'cursor/strict/user-rule.md'
        CloudRuleSource = 'cursor/strict/cloud-user-rule.md'
        # Paths stay in backticks. @file is not inlined, so the table is an instruction to read files.
        RoutePattern = '`\.\./playbook-strict/([^`]+\.md)`'
    }
}

function Resolve-CursorHome([string]$Path) {
    if ([string]::IsNullOrWhiteSpace($Path)) { throw 'Empty Cursor target directory.' }
    $Provider = $null
    $Drive = $null
    $FullPath = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($Path, [ref]$Provider, [ref]$Drive)
    if ($Provider.Name -ne 'FileSystem') { throw 'Cursor requires a filesystem directory.' }
    [IO.Path]::TrimEndingDirectorySeparator([IO.Path]::GetFullPath($FullPath))
}

# A linked directory would write outside the Cursor home. Missing parents are allowed
# so WhatIf can describe a home that does not exist yet.
function Assert-CursorPath([string]$Path, [bool]$Directory) {
    $Parent = [IO.Path]::GetDirectoryName($Path)
    if ($Parent) { Assert-CursorPath $Parent $true }
    try { $Attributes = [IO.File]::GetAttributes($Path) }
    catch [IO.FileNotFoundException] { return }
    catch [IO.DirectoryNotFoundException] { return }
    if (($Attributes -band [IO.FileAttributes]::ReparsePoint) -or
        ([bool]($Attributes -band [IO.FileAttributes]::Directory) -ne $Directory)) {
        throw "Conflicting file type or link: $Path"
    }
}

function Get-CursorPackage($ProfileRoot, $Replacements, $Layout) {
    $Package = [ordered]@{}
    foreach ($Name in $Modules) {
        $Source = "strict/personal-rules/$Name.md"
        $Template = Get-Content -LiteralPath (Join-Path $ProfileRoot $Source) -Raw
        if ([string]::IsNullOrWhiteSpace($Template)) { throw "Empty Cursor package source: $Source" }
        $Package[(Join-Path 'playbook-strict' "$Name.md")] =
            Convert-InstructionContent -Content $Template -Replacements $Replacements
    }
    $EntryTemplate = Get-Content -LiteralPath (Join-Path $ProfileRoot $Layout.EntrySource) -Raw
    if ([string]::IsNullOrWhiteSpace($EntryTemplate)) { throw 'Empty Cursor entry source.' }
    $Body = Convert-InstructionContent -Content $EntryTemplate -Replacements $Replacements
    $Routes = @([regex]::Matches($Body, $Layout.RoutePattern) | ForEach-Object { $_.Groups[1].Value })
    if (Compare-Object @($Modules | ForEach-Object { "$_.md" }) $Routes -CaseSensitive) {
        throw 'Invalid Cursor routing table.'
    }
    if ($Body -notmatch '(?m)^alwaysApply:\s*true\s*$') { throw 'Cursor entry must set alwaysApply: true.' }
    if ($Body -match 'personal-rules/|\.\./playbook/modules/|SKILL\.md') {
        throw 'Cursor entry must route to sibling modules, not a skill or another client layout.'
    }
    if ($Body -match '(?m)^# Execution and workspace') { throw 'Cursor entry must not inline a shared module.' }
    $LineCount = @($Body -split "`n").Count
    if ($LineCount -ge 500) { throw "Cursor always-on entry is $LineCount lines; keep it under 500." }
    $Package[$Layout.EntryRelative] = $Body
    $Package
}

# Account pastes are copied by hand into Cursor Customize. They must not carry a
# machine path: Cloud Agent VMs do not have the home-folder modules.
function Get-CursorPaste($ProfileRoot, $Source, $Replacements) {
    $Template = Get-Content -LiteralPath (Join-Path $ProfileRoot $Source) -Raw
    if ([string]::IsNullOrWhiteSpace($Template)) { throw "Empty Cursor paste source: $Source" }
    if ($Template -match '\{\{(?:WORKSPACE_ROOT|PROJECTS_DIR|AUTOMATIONS_DIR|SANDBOX_DIR|ARCHIVED_DIR|TEMPLATES_DIR|USER_PROFILE|GITHUB_USERNAME)\}\}') {
        throw "Cursor account paste must not include a machine-path placeholder: $Source"
    }
    $Rendered = Convert-InstructionContent -Content $Template -Replacements $Replacements
    foreach ($Token in $PathTokens) {
        $Value = [string]$Replacements[$Token]
        if ([string]::IsNullOrWhiteSpace($Value)) { continue }
        if ($Rendered.IndexOf($Value, [StringComparison]::OrdinalIgnoreCase) -ge 0) {
            throw "Cursor account paste contains a machine path: $Source"
        }
    }
    $Rendered
}

function Write-CursorManualSteps([string]$UserRule, [string]$CloudRule) {
    Write-Output ''
    Write-Output 'Account User Rules are not a file this installer can write.'
    Write-Output 'Local ~/.cursor/rules does not reach Cloud Agents. Home-folder modules are not on the hosted VM.'
    Write-Output 'Paste ONE block into Cursor Customize → Rules. The second block is a shorter alternative, not an extra rule.'
    Write-Output '----- BEGIN CURSOR USER RULE -----'
    Write-Output $UserRule.TrimEnd()
    Write-Output '----- END CURSOR USER RULE -----'
    Write-Output 'Optional shorter Cloud paste: Auto/fast advice, and follow Strict when modules are in the repo.'
    Write-Output '----- BEGIN CURSOR CLOUD RULE -----'
    Write-Output $CloudRule.TrimEnd()
    Write-Output '----- END CURSOR CLOUD RULE -----'
}

# Publish a new file by renaming a complete temp file in the same directory.
# An existing destination is never replaced, including when -Force is set on the script.
function Set-CursorNewFile([string]$Path, [string]$Text) {
    if ([IO.File]::Exists($Path)) { throw "Refusing to overwrite existing Cursor playbook file: $Path" }
    $Parent = [IO.Path]::GetDirectoryName($Path)
    Assert-CursorPath $Parent $true
    [IO.Directory]::CreateDirectory($Parent) | Out-Null
    Assert-CursorPath $Parent $true
    $Temp = Join-Path $Parent ([guid]::NewGuid().ToString('N') + '.tmp')
    try {
        [IO.File]::WriteAllText($Temp, $Text, [Text.UTF8Encoding]::new($false))
        [IO.File]::Move($Temp, $Path)
    }
    finally {
        if ([IO.File]::Exists($Temp)) { [IO.File]::Delete($Temp) }
    }
}

function Install-CursorStrict {
    [CmdletBinding(SupportsShouldProcess)]
    param(
        [string]$TargetDirectory,
        [string]$ProfileRoot,
        [System.Collections.IDictionary]$Replacements
    )
    $Layout = Get-CursorLayout
    $Root = Resolve-CursorHome $TargetDirectory
    if ([IO.File]::Exists($Root) -or [IO.Directory]::Exists($Root)) { Assert-CursorPath $Root $true }
    $Package = Get-CursorPackage $ProfileRoot $Replacements $Layout
    $UserPaste = Get-CursorPaste $ProfileRoot $Layout.UserRuleSource $Replacements
    $CloudPaste = Get-CursorPaste $ProfileRoot $Layout.CloudRuleSource $Replacements
    $Pending = [System.Collections.Generic.List[string]]::new()
    foreach ($Relative in $Package.Keys) {
        $Path = Join-Path $Root $Relative
        Assert-CursorPath $Path $false
        if ([IO.File]::Exists($Path)) {
            $Current = [IO.File]::ReadAllText($Path)
            if ($Current -cne $Package[$Relative]) {
                throw "Refusing to overwrite existing Cursor playbook file: $Path. The existing file was left unchanged."
            }
            Write-Output "Unchanged $Path"
        }
        else {
            Write-Output "Create $Path"
            $Pending.Add($Relative)
        }
    }
    if ($Pending.Count -gt 0) {
        $EntryPath = Join-Path $Root $Layout.EntryRelative
        if (-not $PSCmdlet.ShouldProcess($EntryPath, "Install Cursor Strict ($($Pending.Count) new files)")) {
            Write-CursorManualSteps $UserPaste $CloudPaste
            return
        }
        foreach ($Relative in $Pending) {
            Set-CursorNewFile (Join-Path $Root $Relative) $Package[$Relative]
        }
        Write-Output "Installed $($Pending.Count) file(s) for Cursor strict."
    }
    else {
        Write-Output "Cursor Strict already matches $($Package.Count) file(s) under $Root."
    }
    Write-CursorManualSteps $UserPaste $CloudPaste
}

Export-ModuleMember -Function Install-CursorStrict
