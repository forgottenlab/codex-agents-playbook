[CmdletBinding(SupportsShouldProcess = $true)]
param(
    [ValidateSet('minimal', 'standard', 'strict')] [string]$Profile = 'standard',
    [string]$SettingsPath,
    [string]$TargetPath,
    [switch]$Force,
    [Alias('Platform')] [ValidateSet('Codex','Grok','GrokBot','Cursor')] [string]$Client = 'Codex',
    [ValidateNotNullOrEmpty()] [string]$TargetDirectory
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
Import-Module (Join-Path $PSScriptRoot 'InstructionTools.psm1') -Force
$RepoRoot = Split-Path -Parent $PSScriptRoot
if ($Client -eq 'Grok' -or $Client -eq 'GrokBot') {
    if ($Profile -ne 'strict') { throw "$Client supports only -Profile strict." }
    if ($PSBoundParameters.ContainsKey('TargetPath')) { throw "Use -TargetDirectory for $Client." }
    if ([string]::IsNullOrWhiteSpace($SettingsPath)) { throw "$Client requires -SettingsPath." }
    if (-not $PSBoundParameters.ContainsKey('TargetDirectory')) {
        if ($Client -eq 'GrokBot') {
            # Skills root, not the playbook-strict folder. The pack is written beneath it.
            $TargetDirectory = $env:GROK_BOT_SKILLS
            if ([string]::IsNullOrWhiteSpace($TargetDirectory)) {
                $TargetDirectory = Join-Path (Join-Path $HOME 'agent-data') 'workflows'
            }
        }
        else {
            $TargetDirectory = $env:GROK_HOME
            if ([string]::IsNullOrWhiteSpace($TargetDirectory)) { $TargetDirectory = Join-Path $HOME '.grok' }
        }
    }
    Import-Module (Join-Path $PSScriptRoot 'GrokInstaller.psm1') -Force
    $Preview = @{ WhatIf = $WhatIfPreference }
    if ($PSBoundParameters.ContainsKey('Confirm')) { $Preview.Confirm = $PSBoundParameters['Confirm'] }
    Install-GrokStrict -Client $Client -TargetDirectory $TargetDirectory -ProfileRoot (Join-Path $RepoRoot 'profiles') `
        -Replacements (Get-InstructionReplacements -SettingsPath $SettingsPath) @Preview
    return
}
if ($Client -eq 'Cursor') {
    if ($Profile -ne 'strict') { throw 'Cursor supports only -Profile strict.' }
    if ($PSBoundParameters.ContainsKey('TargetPath')) { throw 'Use -TargetDirectory for Cursor.' }
    if ([string]::IsNullOrWhiteSpace($SettingsPath)) { throw 'Cursor requires -SettingsPath.' }
    if (-not $PSBoundParameters.ContainsKey('TargetDirectory')) {
        $HomeRoot = $env:USERPROFILE
        if ([string]::IsNullOrWhiteSpace($HomeRoot)) { $HomeRoot = $HOME }
        if ([string]::IsNullOrWhiteSpace($HomeRoot)) { throw 'Cursor requires USERPROFILE or HOME, or -TargetDirectory.' }
        # User-level Cursor home. Never the repository and never ~/.codex.
        $TargetDirectory = Join-Path $HomeRoot '.cursor'
    }
    Import-Module (Join-Path $PSScriptRoot 'CursorInstaller.psm1') -Force
    $Preview = @{ WhatIf = $WhatIfPreference }
    if ($PSBoundParameters.ContainsKey('Confirm')) { $Preview.Confirm = $PSBoundParameters['Confirm'] }
    Install-CursorStrict -TargetDirectory $TargetDirectory -ProfileRoot (Join-Path $RepoRoot 'profiles') `
        -Replacements (Get-InstructionReplacements -SettingsPath $SettingsPath) @Preview
    return
}
if ($PSBoundParameters.ContainsKey('TargetDirectory')) { throw 'Use -TargetPath for Codex.' }
if (-not $PSBoundParameters.ContainsKey('TargetPath')) { $TargetPath = Join-Path $env:USERPROFILE '.codex/AGENTS.md' }
$TemplatePath = Join-Path $RepoRoot "profiles/$Profile/AGENTS.template.md"
if ([string]::IsNullOrWhiteSpace($SettingsPath)) {
    $DefaultWorkspace = if (Test-Path -LiteralPath 'D:\') { 'D:\Codex' } else { Join-Path $env:USERPROFILE 'Codex' }
    $Workspace = Read-Host "Workspace root [$DefaultWorkspace]"
    if ([string]::IsNullOrWhiteSpace($Workspace)) { $Workspace = $DefaultWorkspace }
    $Identity = Read-Host 'GitHub username or organization [example-user]'
    if ([string]::IsNullOrWhiteSpace($Identity)) { $Identity = 'example-user' }
    $Language = Read-Host 'Preferred user-facing language [Simplified Chinese]'
    if ([string]::IsNullOrWhiteSpace($Language)) { $Language = 'Simplified Chinese' }
    $Replacements = Get-InstructionReplacements -Settings @{
        WorkspaceRoot = $Workspace; GitHubUsername = $Identity; PreferredLanguage = $Language
    }
}
else { $Replacements = Get-InstructionReplacements -SettingsPath $SettingsPath }
$Template = Get-Content -LiteralPath $TemplatePath -Raw
if ($Profile -eq 'strict') {
    $Template = $Template.Replace('# Codex AGENTS Playbook — Strict Profile Template', '# Personal Codex Rules — Modular Entry v2')
    $Template = $Template.Replace('Render this entry and its sibling personal-rules/ through the installer. Keep private values in .local/; never commit rendered local instructions.', 'Active global Codex instructions. Read the relevant sibling personal-rules modules according to the routing table below.')
}
$TargetPath = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($TargetPath)
$TargetDirectory = Split-Path -Parent $TargetPath
if ([string]::IsNullOrWhiteSpace($TargetDirectory)) { throw 'TargetPath must include a parent directory.' }
$Outputs = [ordered]@{}
# Modules first, entry last. Validate the complete package before backups or writes.
foreach ($Name in @(Get-InstructionModuleNames -Content $Template)) {
    $ModulePath = Join-Path (Split-Path -Parent $TemplatePath) "personal-rules/$Name"
    if (-not (Test-Path -LiteralPath $ModulePath -PathType Leaf)) { throw "Required supporting module not found: $Name" }
    $Outputs[(Join-Path $TargetDirectory "personal-rules/$Name")] =
        Convert-InstructionContent -Content (Get-Content -LiteralPath $ModulePath -Raw) -Replacements $Replacements
}
$Outputs[$TargetPath] = Convert-InstructionContent -Content $Template -Replacements $Replacements
# Confirm the whole package once so an existing file can never be replaced after
# its backup was declined separately. WhatIf performs no backup or install writes.
if (-not $PSCmdlet.ShouldProcess($TargetPath, "Back up and install $Profile profile ($($Outputs.Count) files)")) { return }
$BackupSuffix = (Get-Date -Format 'yyyyMMdd-HHmmssfff') + '-' + [guid]::NewGuid().ToString('N')
foreach ($Destination in $Outputs.Keys) {
    if (Test-Path -LiteralPath $Destination) {
        if (-not (Test-Path -LiteralPath $Destination -PathType Leaf)) { throw 'Install destination is not a regular file.' }
        Copy-Item -LiteralPath $Destination -Destination "$Destination.bak-$BackupSuffix" -ErrorAction Stop -Confirm:$false
    }
}
foreach ($Entry in $Outputs.GetEnumerator()) {
    New-Item -ItemType Directory -Path (Split-Path -Parent $Entry.Key) -Force -Confirm:$false | Out-Null
    [IO.File]::WriteAllText($Entry.Key, $Entry.Value, [Text.UTF8Encoding]::new($false))
}
Write-Host "Installed $($Outputs.Count) file(s) for profile '$Profile'."
