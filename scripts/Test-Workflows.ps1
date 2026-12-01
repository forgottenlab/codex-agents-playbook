[CmdletBinding()]
param()

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
$RepoRoot = Split-Path -Parent $PSScriptRoot
$Executable = (Get-Process -Id $PID).Path
$Fixture = Join-Path $RepoRoot ('.local/validation-' + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $Fixture | Out-Null
foreach ($Name in @('scripts','profiles','examples','chatgpt')) {
    Copy-Item -LiteralPath (Join-Path $RepoRoot $Name) -Destination $Fixture -Recurse
}
function Invoke-Fixture {
    param([string]$Script, [string[]]$Arguments = @(), [switch]$ExpectFailure)
    $Output = & $Executable -NoLogo -NoProfile -NonInteractive -File (Join-Path $Fixture "scripts/$Script") @Arguments 2>&1 | Out-String
    $Code = $LASTEXITCODE
    if ($ExpectFailure) {
        if ($Code -eq 0) { throw "Expected failure was accepted: $Script" }
    }
    elseif ($Code -ne 0) { throw "Fixture check failed: $Script`n$Output" }
    return $Output
}
function Assert-True {
    param([bool]$Condition, [string]$Message)
    if (-not $Condition) { throw $Message }
}
$Settings = Join-Path $Fixture '.local/user-settings.psd1'
$InitArgs = @('-WorkspaceRoot',(Join-Path $Fixture 'private-root'),'-GitHubUsername','fixture-user')
Invoke-Fixture 'Initialize-LocalWorkspace.ps1' ($InitArgs + '-WhatIf') | Out-Null
Assert-True (-not (Test-Path $Settings)) 'Initializer WhatIf wrote settings.'
Invoke-Fixture 'Initialize-LocalWorkspace.ps1' $InitArgs | Out-Null
Assert-True (Test-Path (Join-Path $Fixture '.local/AGENTS.source.md')) 'Private source missing.'
Assert-True (Test-Path (Join-Path $Fixture '.local/personal-rules/history.md')) 'Private supporting module missing.'
$PrivateStatus = Get-Content (Join-Path $Fixture '.local/AGENTS.source.md') -Raw
Assert-True ($PrivateStatus.Contains('Private generation source') -and -not $PrivateStatus.Contains('Active global Codex instructions.')) 'Private source misrepresents installed status.'
foreach ($Profile in @('minimal','standard','strict')) {
    $Target = Join-Path $Fixture "installed-$Profile/AGENTS.md"
    Invoke-Fixture 'Install-CodexAgents.ps1' @('-Profile',$Profile,'-SettingsPath',$Settings,'-TargetPath',$Target) | Out-Null
    if ($Profile -eq 'strict') {
        $Status = Get-Content $Target -Raw
        Assert-True ($Status.StartsWith('# Personal Codex Rules — Modular Entry v2') -and $Status.Contains('Active global Codex instructions.')) 'Strict installation status incorrect.'
        Assert-True ($Status -notmatch 'during candidate|not installed|Render this entry') 'Stale status survives installation.'
    }
    $Installed = @(Get-ChildItem (Split-Path $Target) -File -Recurse)
    $Expected = if ($Profile -eq 'strict') { 9 } else { 1 }
    Assert-True ($Installed.Count -eq $Expected) "Incorrect file inventory for $Profile."
    foreach ($File in $Installed) {
        Assert-True ((Get-Content $File.FullName -Raw) -notmatch '\{\{[A-Z0-9_]+\}\}') 'Unresolved installed placeholder.'
    }
}
$Target = Join-Path $Fixture 'installed-strict/AGENTS.md'
$Module = Join-Path $Fixture 'installed-strict/personal-rules/history.md'
$Unrelated = Join-Path $Fixture 'installed-strict/personal-rules/custom.md'
[IO.File]::WriteAllText($Target, 'existing entry')
[IO.File]::WriteAllText($Module, 'existing module')
[IO.File]::WriteAllText($Unrelated, 'unrelated user module')
Invoke-Fixture 'Install-CodexAgents.ps1' @('-Profile','strict','-SettingsPath',$Settings,'-TargetPath',$Target,'-WhatIf') | Out-Null
Assert-True ((Get-Content $Target -Raw) -eq 'existing entry') 'Installer WhatIf changed the entry.'
Assert-True (@(Get-ChildItem (Split-Path $Target) -Filter '*.bak-*' -Recurse).Count -eq 0) 'WhatIf created backups.'
Invoke-Fixture 'Install-CodexAgents.ps1' @('-Profile','strict','-SettingsPath',$Settings,'-TargetPath',$Target) | Out-Null
Assert-True (@(Get-ChildItem (Split-Path $Target) -Filter 'AGENTS.md.bak-*' | Where-Object { (Get-Content $_.FullName -Raw) -eq 'existing entry' }).Count -eq 1) 'Entry backup missing.'
Assert-True (@(Get-ChildItem (Split-Path $Module) -Filter 'history.md.bak-*' | Where-Object { (Get-Content $_.FullName -Raw) -eq 'existing module' }).Count -eq 1) 'Module backup missing.'
Assert-True ((Get-Content $Unrelated -Raw) -eq 'unrelated user module') 'Unrelated module changed.'
$Missing = Join-Path $Fixture 'profiles/strict/personal-rules/execution.md'
Rename-Item -LiteralPath $Missing -NewName 'execution.held'
$Before = (Get-FileHash $Target).Hash
Invoke-Fixture 'Install-CodexAgents.ps1' @('-Profile','strict','-SettingsPath',$Settings,'-TargetPath',$Target) -ExpectFailure | Out-Null
Assert-True ((Get-FileHash $Target).Hash -eq $Before) 'Missing-module failure changed entry.'
Rename-Item -LiteralPath (Join-Path (Split-Path $Missing) 'execution.held') -NewName 'execution.md'
$Generated = Join-Path $Fixture 'generated/AGENTS.template.md'
Invoke-Fixture 'New-PublicSnapshot.ps1' @('-OutputPath',$Generated) | Out-Null
foreach ($File in Get-ChildItem (Join-Path $Fixture 'profiles/strict') -File -Recurse) {
    $Relative = [IO.Path]::GetRelativePath((Join-Path $Fixture 'profiles/strict'),$File.FullName)
    Assert-True ((Get-FileHash $File.FullName).Hash -eq (Get-FileHash (Join-Path (Split-Path $Generated) $Relative)).Hash) "Strict round-trip mismatch: $Relative"
}
$ChatSource = Join-Path $Fixture '.local/chatgpt-custom-instructions.source.txt'
$ChatOutput = Join-Path $Fixture 'generated/chatgpt.txt'
[IO.File]::WriteAllText($ChatSource, '默认使用简体中文回答。')
Invoke-Fixture 'New-PublicSnapshot.ps1' @('-Kind','ChatGPT','-OutputPath',$ChatOutput) | Out-Null
$ChatBefore = (Get-FileHash $ChatOutput).Hash
Rename-Item -LiteralPath $ChatSource -NewName 'chatgpt.held'
Invoke-Fixture 'New-PublicSnapshot.ps1' @('-Kind','ChatGPT','-OutputPath',$ChatOutput) -ExpectFailure | Out-Null
Rename-Item -LiteralPath (Join-Path (Split-Path $ChatSource) 'chatgpt.held') -NewName 'chatgpt-custom-instructions.source.txt'
[IO.File]::WriteAllText($ChatSource, '')
Invoke-Fixture 'New-PublicSnapshot.ps1' @('-Kind','ChatGPT','-OutputPath',$ChatOutput) -ExpectFailure | Out-Null
[IO.File]::WriteAllText($ChatSource, ('长' * 5001))
Invoke-Fixture 'New-PublicSnapshot.ps1' @('-Kind','ChatGPT','-OutputPath',$ChatOutput) -ExpectFailure | Out-Null
Assert-True ((Get-FileHash $ChatOutput).Hash -eq $ChatBefore) 'Rejected ChatGPT input overwrote output.'
$Secret = 'sk-' + ('X' * 30)
$ModuleSource = Join-Path $Fixture '.local/personal-rules/history.md'
$Original = Get-Content $ModuleSource -Raw
[IO.File]::WriteAllText($ModuleSource, $Original + $Secret)
$GeneratedBefore = (Get-FileHash $Generated).Hash
$Failure = Invoke-Fixture 'New-PublicSnapshot.ps1' @('-OutputPath',$Generated) -ExpectFailure
Assert-True (-not $Failure.Contains($Secret)) 'Safety failure printed the secret.'
Assert-True ((Get-FileHash $Generated).Hash -eq $GeneratedBefore) 'Sensitive module detected after entry publication.'
[IO.File]::WriteAllText($ModuleSource, $Original)
$Template = Join-Path $Fixture 'profiles/minimal/AGENTS.template.md'
Add-Content $Template '{{UNKNOWN_TOKEN}}'
$Rejected = Join-Path $Fixture 'rejected/AGENTS.md'
Invoke-Fixture 'Install-CodexAgents.ps1' @('-Profile','minimal','-SettingsPath',$Settings,'-TargetPath',$Rejected) -ExpectFailure | Out-Null
Assert-True (-not (Test-Path $Rejected)) 'Unknown placeholder installed.'
$PrivateOutput = Join-Path $Fixture 'private-output.txt'
$PrivateValue = Join-Path $Fixture 'private-root'
[IO.File]::WriteAllText($PrivateOutput, $PrivateValue)
$Failure = Invoke-Fixture 'Test-PublicSafety.ps1' @('-Path',$PrivateOutput,'-SettingsPath',$Settings) -ExpectFailure
Assert-True (-not $Failure.Contains($PrivateValue)) 'Private-value failure printed the value.'
# Change only the PowerShell location; .NET process cwd remains elsewhere.
# Relative output paths must still resolve under this isolated fixture.
$Driver = Join-Path $Fixture 'relative-check.ps1'
@'
param([string]$Root)
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
Set-Location -LiteralPath $Root
& ./scripts/Install-CodexAgents.ps1 -Profile strict -SettingsPath ./.local/user-settings.psd1 -TargetPath './relative install/AGENTS.md'
& ./scripts/New-PublicSnapshot.ps1 -OutputPath './relative generated/AGENTS.template.md'
'@ | Set-Content -LiteralPath $Driver -Encoding utf8
$DriverOutput = & $Executable -NoLogo -NoProfile -NonInteractive -File $Driver -Root $Fixture 2>&1 | Out-String
if ($LASTEXITCODE -ne 0) { throw "Relative-path workflow failed: $DriverOutput" }
Assert-True (Test-Path (Join-Path $Fixture 'relative install/personal-rules/history.md')) 'Relative install escaped the PowerShell location.'
Assert-True (Test-Path (Join-Path $Fixture 'relative generated/personal-rules/history.md')) 'Relative generation escaped the PowerShell location.'

# Grok Strict uses the existing fixture runner and only fixture-owned homes.
$GrokRoot = Join-Path $Fixture 'Grok home'
$Installer = 'Install-CodexAgents.ps1'
$GrokArgs = @('-Client','Grok','-Profile','strict','-SettingsPath',$Settings,'-TargetDirectory',$GrokRoot)
$Entry = Join-Path $GrokRoot 'rules/playbook-entry.md'
$Backups = Join-Path $GrokRoot 'playbook/backups'
$GrokExecution = Join-Path $GrokRoot 'playbook/modules/execution.md'
Invoke-Fixture $Installer ($GrokArgs + '-WhatIf') | Out-Null
Assert-True (-not (Test-Path $GrokRoot)) 'Grok WhatIf created its home.'
foreach ($BadProfile in @('minimal','standard')) {
    Invoke-Fixture $Installer @('-Client','Grok','-Profile',$BadProfile,'-SettingsPath',$Settings,'-TargetDirectory',$GrokRoot) -ExpectFailure | Out-Null
}
Invoke-Fixture $Installer @('-Client','Codex','-TargetDirectory',$GrokRoot) -ExpectFailure | Out-Null
Invoke-Fixture $Installer ($GrokArgs + @('-TargetPath',$Entry)) -ExpectFailure | Out-Null
$SourceModule = Join-Path $Fixture 'profiles/strict/personal-rules/handoff.md'
Rename-Item -LiteralPath $SourceModule -NewName 'handoff.held'
Invoke-Fixture $Installer $GrokArgs -ExpectFailure | Out-Null
Rename-Item -LiteralPath (Join-Path (Split-Path $SourceModule) 'handoff.held') -NewName 'handoff.md'
$OriginalBody = [IO.File]::ReadAllText($SourceModule)
[IO.File]::AppendAllText($SourceModule, '{{MISSING_SETTING}}')
Invoke-Fixture $Installer $GrokArgs -ExpectFailure | Out-Null
[IO.File]::WriteAllText($SourceModule, $OriginalBody)
Assert-True (-not (Test-Path $GrokRoot)) 'Rejected Grok package created output.'

$Keep = @('AGENTS.md','rules/custom.md','skills/sample/SKILL.md','config.toml','trusted_folders.toml')
foreach ($File in $Keep) {
    $Path = Join-Path $GrokRoot $File
    [IO.Directory]::CreateDirectory((Split-Path $Path)) | Out-Null
    [IO.File]::WriteAllText($Path, "fixture $File")
}
[IO.File]::WriteAllText($Entry, 'user-owned rule')
Invoke-Fixture $Installer ($GrokArgs + '-Force') -ExpectFailure | Out-Null
Assert-True ((Get-Content $Entry -Raw) -eq 'user-owned rule' -and -not (Test-Path $Backups)) 'Conflict backed up or replaced a user file.'
Rename-Item -LiteralPath $Entry -NewName 'held.txt'
if ($IsWindows) {
    $Outside = Join-Path $Fixture 'outside-modules'
    [IO.Directory]::CreateDirectory($Outside) | Out-Null
    $LinkedHome = Join-Path $Fixture 'linked-home'
    [IO.Directory]::CreateDirectory($LinkedHome) | Out-Null
    New-Item -ItemType Junction -Path (Join-Path $LinkedHome 'playbook') -Target $Outside | Out-Null
    Invoke-Fixture $Installer @('-Client','Grok','-Profile','strict','-SettingsPath',$Settings,'-TargetDirectory',$LinkedHome) -ExpectFailure | Out-Null
    Assert-True (@(Get-ChildItem $Outside).Count -eq 0) 'Grok traversed a linked directory.'
}
Invoke-Fixture $Installer $GrokArgs | Out-Null
$Batch = @(Get-ChildItem -LiteralPath $Backups -Directory)
Assert-True ($Batch.Count -eq 1) 'First installation did not record its batch.'
$FirstBatch = $Batch[0].Name
$EntryBody = Get-Content $Entry -Raw
foreach ($Name in @('execution','git-safety','verification','context','history','recovery','handoff')) {
    $Relative = "../playbook/modules/$Name.md"
    $InstalledBody = Get-Content (Join-Path (Split-Path $Entry) $Relative) -Raw
    $CodexBody = Get-Content (Join-Path $Fixture ".local/personal-rules/$Name.md") -Raw
    Assert-True ($EntryBody.Contains($Relative) -and $InstalledBody.StartsWith($CodexBody, [StringComparison]::Ordinal)) "Incomplete companion: $Name"
}
Assert-True (@(Get-ChildItem (Join-Path $GrokRoot 'rules') -Filter '*.md').Count -eq 2) 'Extra native Grok rules installed.'
Assert-True (@(Get-ChildItem (Join-Path $GrokRoot 'playbook/modules') -File).Count -eq 7) 'Wrong companion inventory.'
$OldTime = (Get-Item $Entry).LastWriteTimeUtc
Invoke-Fixture $Installer $GrokArgs | Out-Null
Assert-True ((Get-Item $Entry).LastWriteTimeUtc -eq $OldTime -and @(Get-ChildItem $Backups).Count -eq 1) 'Identical reinstall wrote files.'

$ChangedSettings = Join-Path $Fixture 'changed-settings.psd1'
$NewSettings = (Get-Content $Settings -Raw).Replace('private-root','alternative-root').Replace('Simplified Chinese','French')
[IO.File]::WriteAllText($ChangedSettings, $NewSettings)
$UpdateArgs = @('-Client','Grok','-Profile','strict','-SettingsPath',$ChangedSettings,'-TargetDirectory',$GrokRoot)
$OldHash = (Get-FileHash $GrokExecution).Hash
Invoke-Fixture $Installer ($UpdateArgs + '-WhatIf') | Out-Null
Assert-True ((Get-FileHash $GrokExecution).Hash -eq $OldHash -and @(Get-ChildItem $Backups).Count -eq 1) 'Update preview wrote files.'
if ($IsWindows) {
    # Allow backup reads but deny replacement of the last file in this batch.
    $Lock = [IO.File]::Open($Entry, 'Open','Read','Read')
    try { $Failure = Invoke-Fixture $Installer $UpdateArgs -ExpectFailure }
    finally { $Lock.Dispose() }
    Assert-True ($Failure.Contains('Restore-GrokAgents.ps1') -and (Get-FileHash $GrokExecution).Hash -ne $OldHash) 'Missing partial-install recovery boundary.'
} else { Invoke-Fixture $Installer $UpdateArgs | Out-Null }
$UpdateBatch = Get-ChildItem $Backups -Directory | Where-Object Name -ne $FirstBatch
$RestoreArgs = @('-TargetDirectory',$GrokRoot,'-Batch',$UpdateBatch.Name)
$ChangedHash = (Get-FileHash $GrokExecution).Hash
Invoke-Fixture 'Restore-GrokAgents.ps1' ($RestoreArgs + '-WhatIf') | Out-Null
Assert-True ((Get-FileHash $GrokExecution).Hash -eq $ChangedHash) 'Restore preview changed a file.'
$EditedBody = [IO.File]::ReadAllText($GrokExecution)
[IO.File]::AppendAllText($GrokExecution, 'manual change')
Invoke-Fixture 'Restore-GrokAgents.ps1' $RestoreArgs -ExpectFailure | Out-Null
Invoke-Fixture $Installer $UpdateArgs -ExpectFailure | Out-Null
Assert-True ((Get-Content $GrokExecution -Raw).EndsWith('manual change')) 'Manual change lost.'
[IO.File]::WriteAllText($GrokExecution, $EditedBody)
Invoke-Fixture 'Restore-GrokAgents.ps1' $RestoreArgs | Out-Null
Assert-True ((Get-FileHash $GrokExecution).Hash -eq $OldHash -and (Get-Content $Entry -Raw) -ceq $EntryBody) 'Batch did not restore old package.'
Invoke-Fixture $Installer $UpdateArgs | Out-Null
Assert-True ((Get-Content $Entry -Raw).Contains('Use French')) 'Managed update did not enable new entry.'
$Latest = Get-ChildItem $Backups -Directory | Where-Object { $_.Name -notin @($FirstBatch,$UpdateBatch.Name) }
Invoke-Fixture 'Restore-GrokAgents.ps1' @('-TargetDirectory',$GrokRoot,'-Batch',$Latest.Name) | Out-Null
Invoke-Fixture 'Restore-GrokAgents.ps1' @('-TargetDirectory',$GrokRoot,'-Batch',$FirstBatch) | Out-Null
Assert-True (-not (Test-Path $Entry) -and @(Get-ChildItem (Join-Path $GrokRoot 'playbook/modules')).Count -eq 0) 'New files survived batch recovery.'
foreach ($File in $Keep) { Assert-True ((Get-Content (Join-Path $GrokRoot $File) -Raw) -ceq "fixture $File") "Changed unrelated Grok file: $File" }
Write-Host 'Grok Strict workflow passed: routes, content, guards, preview, repeat install, backups and batch recovery.'

# Grok Bot installs the same Strict modules as a skill pack, not as a Grok home.
$BotRoot = Join-Path $Fixture 'Grok Bot home'
$BotArgs = @('-Client','GrokBot','-Profile','strict','-SettingsPath',$Settings,'-TargetDirectory',$BotRoot)
$SkillEntry = Join-Path $BotRoot 'playbook-strict/SKILL.md'
$BotBackups = Join-Path $BotRoot 'playbook-recovery'
$BotExecution = Join-Path $BotRoot 'playbook-strict/modules/execution.md'
$TemplateEntry = Join-Path $Fixture 'profiles/grok-bot/strict/SKILL.md'
$TemplateModule = Join-Path $Fixture 'profiles/strict/personal-rules/execution.md'
$TemplateEntryHash = (Get-FileHash $TemplateEntry).Hash
$TemplateModuleHash = (Get-FileHash $TemplateModule).Hash
$ExampleSettings = Join-Path $Fixture 'examples/user-settings.example.psd1'
$ExampleHash = (Get-FileHash $ExampleSettings).Hash
Invoke-Fixture $Installer ($BotArgs + '-WhatIf') | Out-Null
Assert-True (-not (Test-Path $BotRoot)) 'Grok Bot WhatIf created its skills root.'
foreach ($BadProfile in @('minimal','standard')) {
    Invoke-Fixture $Installer @('-Client','GrokBot','-Profile',$BadProfile,'-SettingsPath',$Settings,'-TargetDirectory',$BotRoot) -ExpectFailure | Out-Null
}
Invoke-Fixture $Installer ($BotArgs + @('-TargetPath',$SkillEntry)) -ExpectFailure | Out-Null
Invoke-Fixture $Installer @('-Client','GrokBot','-Profile','strict','-TargetDirectory',$BotRoot) -ExpectFailure | Out-Null
$SourceModule = Join-Path $Fixture 'profiles/strict/personal-rules/handoff.md'
Rename-Item -LiteralPath $SourceModule -NewName 'handoff.held'
Invoke-Fixture $Installer $BotArgs -ExpectFailure | Out-Null
Rename-Item -LiteralPath (Join-Path (Split-Path $SourceModule) 'handoff.held') -NewName 'handoff.md'
$OriginalBody = [IO.File]::ReadAllText($SourceModule)
[IO.File]::AppendAllText($SourceModule, '{{MISSING_SETTING}}')
Invoke-Fixture $Installer $BotArgs -ExpectFailure | Out-Null
[IO.File]::WriteAllText($SourceModule, $OriginalBody)
Assert-True (-not (Test-Path $BotRoot)) 'Rejected Grok Bot package created output.'
Assert-True ((Get-FileHash $TemplateEntry).Hash -eq $TemplateEntryHash) 'Rejected Grok Bot package rewrote the skill template.'

$Keep = @('other-skill/SKILL.md','notes.md')
foreach ($File in $Keep) {
    $Path = Join-Path $BotRoot $File
    [IO.Directory]::CreateDirectory((Split-Path $Path)) | Out-Null
    [IO.File]::WriteAllText($Path, "fixture $File")
}
[IO.Directory]::CreateDirectory((Split-Path $SkillEntry)) | Out-Null
[IO.File]::WriteAllText($SkillEntry, 'user-owned skill')
Invoke-Fixture $Installer ($BotArgs + '-Force') -ExpectFailure | Out-Null
Assert-True ((Get-Content $SkillEntry -Raw) -eq 'user-owned skill' -and -not (Test-Path $BotBackups)) 'Conflict backed up or replaced a user skill.'
Rename-Item -LiteralPath $SkillEntry -NewName 'held.txt'
if ($IsWindows) {
    $Outside = Join-Path $Fixture 'bot-outside'
    [IO.Directory]::CreateDirectory($Outside) | Out-Null
    $LinkedHome = Join-Path $Fixture 'bot-linked'
    [IO.Directory]::CreateDirectory($LinkedHome) | Out-Null
    New-Item -ItemType Junction -Path (Join-Path $LinkedHome 'playbook-strict') -Target $Outside | Out-Null
    Invoke-Fixture $Installer @('-Client','GrokBot','-Profile','strict','-SettingsPath',$Settings,'-TargetDirectory',$LinkedHome) -ExpectFailure | Out-Null
    Assert-True (@(Get-ChildItem $Outside).Count -eq 0) 'Grok Bot traversed a linked directory.'
}
else {
    $Outside = Join-Path $Fixture 'bot-outside'
    [IO.Directory]::CreateDirectory($Outside) | Out-Null
    $LinkedHome = Join-Path $Fixture 'bot-linked'
    [IO.Directory]::CreateDirectory($LinkedHome) | Out-Null
    New-Item -ItemType SymbolicLink -Path (Join-Path $LinkedHome 'playbook-strict') -Target $Outside | Out-Null
    Invoke-Fixture $Installer @('-Client','GrokBot','-Profile','strict','-SettingsPath',$Settings,'-TargetDirectory',$LinkedHome) -ExpectFailure | Out-Null
    Assert-True (@(Get-ChildItem $Outside -Force).Count -eq 0) 'Grok Bot traversed a linked directory.'
}
Invoke-Fixture $Installer $BotArgs | Out-Null
$Batch = @(Get-ChildItem -LiteralPath $BotBackups -Directory)
Assert-True ($Batch.Count -eq 1) 'First Grok Bot installation did not record its batch.'
$FirstBatch = $Batch[0].Name
Assert-True (-not (Test-Path (Join-Path $BotBackups "$FirstBatch/SKILL.md"))) 'Recovery batch is itself a skill entry.'
$EntryBody = Get-Content $SkillEntry -Raw
$PrivateRoot = Join-Path $Fixture 'private-root'
foreach ($Name in @('execution','git-safety','verification','context','history','recovery','handoff')) {
    $Relative = "modules/$Name.md"
    $InstalledBody = Get-Content (Join-Path (Split-Path $SkillEntry) $Relative) -Raw
    $CodexBody = Get-Content (Join-Path $Fixture ".local/personal-rules/$Name.md") -Raw
    Assert-True ($EntryBody.Contains($Relative) -and $InstalledBody.StartsWith($CodexBody, [StringComparison]::Ordinal)) "Incomplete Grok Bot companion: $Name"
    Assert-True ($InstalledBody -notmatch '\{\{[A-Z0-9_]+\}\}') "Unresolved placeholder in installed $Name"
}
Assert-True ($EntryBody.Contains('name: playbook-strict') -and $EntryBody.Contains('Use Simplified Chinese')) 'Skill entry was not rendered.'
Assert-True ($EntryBody.Contains('execution agent is Grok Bot') -and $EntryBody.Contains('cannot lock the UI model picker')) 'Skill entry lost its client section.'
Assert-True ($EntryBody -notmatch '# Execution and workspace') 'Skill entry inlined a module.'
Assert-True ((Get-Content $BotExecution -Raw).Contains($PrivateRoot)) 'Installed module did not receive private settings.'
Assert-True ((Get-Content (Join-Path $BotRoot 'playbook-strict/held.txt') -Raw) -eq 'user-owned skill') 'User skill draft was removed.'
Assert-True (@(Get-ChildItem (Join-Path $BotRoot 'playbook-strict') -File).Count -eq 2) 'Extra files installed beside SKILL.md.'
Assert-True (@(Get-ChildItem (Join-Path $BotRoot 'playbook-strict/modules') -File).Count -eq 7) 'Wrong Grok Bot module inventory.'
Assert-True (-not (Test-Path (Join-Path $BotRoot 'rules/playbook-entry.md'))) 'Grok Bot wrote a Grok Build rule.'
$Safety = Invoke-Fixture 'Test-PublicSafety.ps1' @('-Path',$BotExecution,'-SettingsPath',$Settings) -ExpectFailure
Assert-True (-not $Safety.Contains($PrivateRoot)) 'Installed-skill safety failure printed the private path.'
Invoke-Fixture 'Test-PublicSafety.ps1' @('-Path',$TemplateModule,'-SettingsPath',$Settings) | Out-Null
Assert-True ((Get-FileHash $TemplateEntry).Hash -eq $TemplateEntryHash -and (Get-FileHash $TemplateModule).Hash -eq $TemplateModuleHash) 'Install wrote back into public templates.'
Invoke-Fixture 'Restore-GrokAgents.ps1' @('-TargetDirectory',$BotRoot,'-Batch',$FirstBatch) -ExpectFailure | Out-Null
Assert-True ((Get-Content $SkillEntry -Raw) -ceq $EntryBody) 'Grok Build restore changed the Grok Bot skill.'
$OldTime = (Get-Item $SkillEntry).LastWriteTimeUtc
Invoke-Fixture $Installer $BotArgs | Out-Null
Assert-True ((Get-Item $SkillEntry).LastWriteTimeUtc -eq $OldTime -and @(Get-ChildItem $BotBackups).Count -eq 1) 'Identical Grok Bot reinstall wrote files.'

$UpdateArgs = @('-Client','GrokBot','-Profile','strict','-SettingsPath',$ChangedSettings,'-TargetDirectory',$BotRoot)
$OldHash = (Get-FileHash $BotExecution).Hash
Invoke-Fixture $Installer ($UpdateArgs + '-WhatIf') | Out-Null
Assert-True ((Get-FileHash $BotExecution).Hash -eq $OldHash -and @(Get-ChildItem $BotBackups).Count -eq 1) 'Grok Bot update preview wrote files.'
if ($IsWindows) {
    $Lock = [IO.File]::Open($SkillEntry, 'Open','Read','Read')
    try { $Failure = Invoke-Fixture $Installer $UpdateArgs -ExpectFailure }
    finally { $Lock.Dispose() }
    Assert-True ($Failure.Contains('Restore-GrokAgents.ps1') -and $Failure.Contains('-Client GrokBot') -and (Get-FileHash $BotExecution).Hash -ne $OldHash) 'Missing Grok Bot partial-install recovery boundary.'
} else { Invoke-Fixture $Installer $UpdateArgs | Out-Null }
$UpdateBatch = Get-ChildItem $BotBackups -Directory | Where-Object Name -ne $FirstBatch
Assert-True ((Test-Path (Join-Path $UpdateBatch.FullName 'playbook-strict__SKILL.md')) -and -not (Test-Path (Join-Path $UpdateBatch.FullName 'SKILL.md'))) 'Skill backup was stored under the skill entry name.'
$RestoreArgs = @('-TargetDirectory',$BotRoot,'-Batch',$UpdateBatch.Name,'-Client','GrokBot')
$ChangedHash = (Get-FileHash $BotExecution).Hash
Invoke-Fixture 'Restore-GrokAgents.ps1' ($RestoreArgs + '-WhatIf') | Out-Null
Assert-True ((Get-FileHash $BotExecution).Hash -eq $ChangedHash) 'Grok Bot restore preview changed a file.'
$EditedBody = [IO.File]::ReadAllText($BotExecution)
[IO.File]::AppendAllText($BotExecution, 'manual change')
Invoke-Fixture 'Restore-GrokAgents.ps1' $RestoreArgs -ExpectFailure | Out-Null
Invoke-Fixture $Installer $UpdateArgs -ExpectFailure | Out-Null
Assert-True ((Get-Content $BotExecution -Raw).EndsWith('manual change')) 'Grok Bot manual change lost.'
[IO.File]::WriteAllText($BotExecution, $EditedBody)
Invoke-Fixture 'Restore-GrokAgents.ps1' $RestoreArgs | Out-Null
Assert-True ((Get-FileHash $BotExecution).Hash -eq $OldHash -and (Get-Content $SkillEntry -Raw) -ceq $EntryBody) 'Grok Bot batch did not restore the old pack.'
Invoke-Fixture $Installer $UpdateArgs | Out-Null
Assert-True ((Get-Content $SkillEntry -Raw).Contains('Use French') -and (Get-Content $BotExecution -Raw).Contains('alternative-root')) 'Managed Grok Bot update did not render new settings.'
$Latest = Get-ChildItem $BotBackups -Directory | Where-Object { $_.Name -notin @($FirstBatch,$UpdateBatch.Name) }
Invoke-Fixture 'Restore-GrokAgents.ps1' @('-TargetDirectory',$BotRoot,'-Batch',$Latest.Name,'-Client','GrokBot') | Out-Null
Invoke-Fixture 'Restore-GrokAgents.ps1' @('-TargetDirectory',$BotRoot,'-Batch',$FirstBatch,'-Client','GrokBot') | Out-Null
Assert-True (-not (Test-Path $SkillEntry) -and @(Get-ChildItem (Join-Path $BotRoot 'playbook-strict/modules')).Count -eq 0) 'New Grok Bot files survived batch recovery.'
foreach ($File in $Keep) { Assert-True ((Get-Content (Join-Path $BotRoot $File) -Raw) -ceq "fixture $File") "Changed unrelated Grok Bot file: $File" }

$PreviewRoot = Join-Path $Fixture 'example preview'
Invoke-Fixture $Installer @('-Client','GrokBot','-Profile','strict','-SettingsPath',$ExampleSettings,'-TargetDirectory',$PreviewRoot,'-WhatIf') | Out-Null
Assert-True (-not (Test-Path $PreviewRoot)) 'Example-settings WhatIf created a skill pack.'
Invoke-Fixture $Installer @('-Client','GrokBot','-Profile','strict','-SettingsPath',$ExampleSettings,'-TargetDirectory',$PreviewRoot) | Out-Null
$PreviewExecution = Get-Content (Join-Path $PreviewRoot 'playbook-strict/modules/execution.md') -Raw
$PreviewEntry = Get-Content (Join-Path $PreviewRoot 'playbook-strict/SKILL.md') -Raw
Assert-True ($PreviewExecution.Contains('D:\Codex\01-Projects') -and $PreviewExecution.Contains('D:\Codex') -and $PreviewEntry.Contains('Use Simplified Chinese')) 'Example settings were not rendered into the skill pack.'
Assert-True ($PreviewExecution -notmatch '\{\{[A-Z0-9_]+\}\}' -and $PreviewEntry -notmatch '\{\{[A-Z0-9_]+\}\}') 'Example preview left a placeholder.'
Assert-True ($PreviewExecution -notmatch 'private-root') 'Example preview received another profile''s private root.'
Assert-True ((Get-Content $TemplateModule -Raw).Contains('{{WORKSPACE_ROOT}}') -and (Get-Content $TemplateModule -Raw).Contains('{{PROJECTS_DIR}}')) 'Public module lost its placeholders.'
Assert-True ((Get-Content $TemplateEntry -Raw).Contains('{{PREFERRED_LANGUAGE}}')) 'Public skill entry lost its placeholder.'
Assert-True ((Get-FileHash $TemplateEntry).Hash -eq $TemplateEntryHash -and (Get-FileHash $TemplateModule).Hash -eq $TemplateModuleHash -and (Get-FileHash $ExampleSettings).Hash -eq $ExampleHash) 'Preview install wrote back into public files.'

$SharedRoot = Join-Path $Fixture 'Grok Bot shared'
$SharedModule = Join-Path $Fixture 'profiles/strict/personal-rules/verification.md'
$SharedOriginal = [IO.File]::ReadAllText($SharedModule)
[IO.File]::AppendAllText($SharedModule, "`nShared module export marker.`n")
Invoke-Fixture $Installer @('-Client','GrokBot','-Profile','strict','-SettingsPath',$Settings,'-TargetDirectory',$SharedRoot) | Out-Null
Assert-True ((Get-Content (Join-Path $SharedRoot 'playbook-strict/modules/verification.md') -Raw).Contains('Shared module export marker.')) 'Shared module edit did not reach the Grok Bot export.'
[IO.File]::WriteAllText($SharedModule, $SharedOriginal)
Assert-True (-not (Test-Path (Join-Path $GrokRoot 'playbook-strict'))) 'Grok Bot export wrote into the Grok home.'

$EnvRoot = Join-Path $Fixture 'env skills'
$EnvDriver = Join-Path $Fixture 'grok-bot-env.ps1'
@"
param([string]`$Root, [string]`$Settings, [string]`$SkillsRoot)
Set-StrictMode -Version Latest
`$ErrorActionPreference = 'Stop'
`$env:GROK_BOT_SKILLS = `$SkillsRoot
`$env:GROK_HOME = Join-Path `$Root 'unused-grok-home'
Set-Location -LiteralPath `$Root
& ./scripts/Install-CodexAgents.ps1 -Client GrokBot -Profile strict -SettingsPath `$Settings
"@ | Set-Content -LiteralPath $EnvDriver -Encoding utf8
$EnvOutput = & $Executable -NoLogo -NoProfile -NonInteractive -File $EnvDriver -Root $Fixture -Settings $Settings -SkillsRoot $EnvRoot 2>&1 | Out-String
if ($LASTEXITCODE -ne 0) { throw "GROK_BOT_SKILLS install failed: $EnvOutput" }
Assert-True (Test-Path (Join-Path $EnvRoot 'playbook-strict/SKILL.md')) 'GROK_BOT_SKILLS did not receive the skill pack.'
Assert-True (-not (Test-Path (Join-Path $Fixture 'unused-grok-home'))) 'Grok Bot install used GROK_HOME.'
Write-Host 'Grok Bot Strict workflow passed: routes, render, privacy, preview, shared-module export, guards and batch recovery.'

# Cursor Strict is a user-level .mdc plus sibling modules. It never writes the real profile.
$CursorRoot = Join-Path $Fixture 'Cursor home'
$CursorArgs = @('-Client','Cursor','-Profile','strict','-SettingsPath',$Settings,'-TargetDirectory',$CursorRoot)
$CursorEntry = Join-Path $CursorRoot 'rules/playbook-strict.mdc'
$CursorExecution = Join-Path $CursorRoot 'playbook-strict/execution.md'
$CursorTemplate = Join-Path $Fixture 'profiles/cursor/strict/playbook-strict.mdc'
$CursorUserTemplate = Join-Path $Fixture 'profiles/cursor/strict/user-rule.md'
$CursorCloudTemplate = Join-Path $Fixture 'profiles/cursor/strict/cloud-user-rule.md'
$CursorTemplateHash = (Get-FileHash $CursorTemplate).Hash
$CursorUserHash = (Get-FileHash $CursorUserTemplate).Hash
$CursorCloudHash = (Get-FileHash $CursorCloudTemplate).Hash
$RealCursorRule = Join-Path $HOME '.cursor/rules/playbook-strict.mdc'
$RealCursorExisted = Test-Path -LiteralPath $RealCursorRule
$Preview = Invoke-Fixture $Installer ($CursorArgs + '-WhatIf')
Assert-True (-not (Test-Path $CursorRoot)) 'Cursor WhatIf created its home.'
Assert-True ($Preview.Contains('----- BEGIN CURSOR USER RULE -----') -and $Preview.Contains('----- END CURSOR USER RULE -----')) 'WhatIf omitted the account User Rule.'
Assert-True ($Preview.Contains('----- BEGIN CURSOR CLOUD RULE -----') -and $Preview.Contains('follow Strict when modules are in the repo')) 'WhatIf omitted the Cloud paste.'
Assert-True ($Preview.Contains('Customize') -and $Preview.Contains('Do not default to Auto') -and $Preview.Contains('cannot lock the model picker')) 'WhatIf omitted the picker limitation.'
Assert-True ($Preview.Contains('playbook-strict.mdc') -and -not $Preview.Contains($PrivateRoot)) 'WhatIf printed a private workspace path.'
foreach ($BadProfile in @('minimal','standard')) {
    Invoke-Fixture $Installer @('-Client','Cursor','-Profile',$BadProfile,'-SettingsPath',$Settings,'-TargetDirectory',$CursorRoot) -ExpectFailure | Out-Null
}
$Decoy = Join-Path $Fixture 'cursor-decoy-agents.md'
Invoke-Fixture $Installer @('-Client','Cursor','-Profile','strict','-SettingsPath',$Settings,'-TargetPath',$Decoy,'-TargetDirectory',$CursorRoot) -ExpectFailure | Out-Null
Invoke-Fixture $Installer @('-Client','Cursor','-Profile','strict','-TargetDirectory',$CursorRoot) -ExpectFailure | Out-Null
Assert-True (-not (Test-Path $Decoy) -and -not (Test-Path $CursorRoot)) 'Rejected Cursor routing wrote a file.'
$SourceModule = Join-Path $Fixture 'profiles/strict/personal-rules/handoff.md'
Rename-Item -LiteralPath $SourceModule -NewName 'handoff.held'
Invoke-Fixture $Installer $CursorArgs -ExpectFailure | Out-Null
Rename-Item -LiteralPath (Join-Path (Split-Path $SourceModule) 'handoff.held') -NewName 'handoff.md'
$OriginalBody = [IO.File]::ReadAllText($SourceModule)
[IO.File]::AppendAllText($SourceModule, '{{MISSING_SETTING}}')
Invoke-Fixture $Installer $CursorArgs -ExpectFailure | Out-Null
[IO.File]::WriteAllText($SourceModule, $OriginalBody)
$OriginalEntry = [IO.File]::ReadAllText($CursorTemplate)
[IO.File]::AppendAllText($CursorTemplate, '{{MISSING_SETTING}}')
Invoke-Fixture $Installer $CursorArgs -ExpectFailure | Out-Null
[IO.File]::WriteAllText($CursorTemplate, $OriginalEntry)
$OriginalPaste = [IO.File]::ReadAllText($CursorUserTemplate)
[IO.File]::AppendAllText($CursorUserTemplate, '{{WORKSPACE_ROOT}}')
$PasteFailure = Invoke-Fixture $Installer $CursorArgs -ExpectFailure
[IO.File]::WriteAllText($CursorUserTemplate, $OriginalPaste)
Assert-True (-not (Test-Path $CursorRoot)) 'Rejected Cursor package created output.'
Assert-True (-not $PasteFailure.Contains($PrivateRoot)) 'Machine-path paste failure printed the private path.'
Assert-True ((Get-FileHash $CursorTemplate).Hash -eq $CursorTemplateHash) 'Rejected Cursor package rewrote the entry template.'

$Keep = @('rules/custom.mdc','rules/ignored.md','skills/demo/SKILL.md','AGENTS.md')
foreach ($File in $Keep) {
    $Path = Join-Path $CursorRoot $File
    [IO.Directory]::CreateDirectory((Split-Path $Path)) | Out-Null
    [IO.File]::WriteAllText($Path, "fixture $File")
}
[IO.File]::WriteAllText($CursorEntry, 'user-owned cursor rule')
Invoke-Fixture $Installer ($CursorArgs + '-Force') -ExpectFailure | Out-Null
Assert-True ((Get-Content $CursorEntry -Raw) -eq 'user-owned cursor rule' -and -not (Test-Path $CursorExecution)) 'Conflict replaced a user rule or wrote modules.'
Rename-Item -LiteralPath $CursorEntry -NewName 'held.txt'
$RulesFileHome = Join-Path $Fixture 'cursor-rules-file'
[IO.Directory]::CreateDirectory($RulesFileHome) | Out-Null
[IO.File]::WriteAllText((Join-Path $RulesFileHome 'rules'), 'not a directory')
Invoke-Fixture $Installer @('-Client','Cursor','-Profile','strict','-SettingsPath',$Settings,'-TargetDirectory',$RulesFileHome) -ExpectFailure | Out-Null
Assert-True ((Get-Content (Join-Path $RulesFileHome 'rules') -Raw) -eq 'not a directory' -and -not (Test-Path (Join-Path $RulesFileHome 'playbook-strict'))) 'A rules file was treated as a directory.'
$ModuleConflict = Join-Path $Fixture 'cursor-module-conflict'
$ConflictModule = Join-Path $ModuleConflict 'playbook-strict/execution.md'
[IO.Directory]::CreateDirectory((Split-Path $ConflictModule)) | Out-Null
[IO.File]::WriteAllText($ConflictModule, 'user module')
Invoke-Fixture $Installer @('-Client','Cursor','-Profile','strict','-SettingsPath',$Settings,'-TargetDirectory',$ModuleConflict) -ExpectFailure | Out-Null
Assert-True ((Get-Content $ConflictModule -Raw) -eq 'user module' -and -not (Test-Path (Join-Path $ModuleConflict 'rules/playbook-strict.mdc'))) 'Module conflict created the always-on rule.'
if ($IsWindows) {
    $Outside = Join-Path $Fixture 'cursor-outside'
    [IO.Directory]::CreateDirectory($Outside) | Out-Null
    $LinkedHome = Join-Path $Fixture 'cursor-linked'
    [IO.Directory]::CreateDirectory($LinkedHome) | Out-Null
    New-Item -ItemType Junction -Path (Join-Path $LinkedHome 'playbook-strict') -Target $Outside | Out-Null
    Invoke-Fixture $Installer @('-Client','Cursor','-Profile','strict','-SettingsPath',$Settings,'-TargetDirectory',$LinkedHome) -ExpectFailure | Out-Null
    Assert-True (@(Get-ChildItem $Outside).Count -eq 0) 'Cursor traversed a linked directory.'
}
else {
    $Outside = Join-Path $Fixture 'cursor-outside'
    [IO.Directory]::CreateDirectory($Outside) | Out-Null
    $LinkedHome = Join-Path $Fixture 'cursor-linked'
    [IO.Directory]::CreateDirectory($LinkedHome) | Out-Null
    New-Item -ItemType SymbolicLink -Path (Join-Path $LinkedHome 'playbook-strict') -Target $Outside | Out-Null
    Invoke-Fixture $Installer @('-Client','Cursor','-Profile','strict','-SettingsPath',$Settings,'-TargetDirectory',$LinkedHome) -ExpectFailure | Out-Null
    Assert-True (@(Get-ChildItem $Outside -Force).Count -eq 0) 'Cursor traversed a linked directory.'
}
$InstalledOutput = Invoke-Fixture $Installer $CursorArgs
Assert-True (-not $InstalledOutput.Contains($PrivateRoot)) 'Cursor install printed the private workspace path.'
Assert-True ($InstalledOutput.Contains('----- BEGIN CURSOR USER RULE -----') -and $InstalledOutput.Contains('Use Simplified Chinese')) 'Install omitted the rendered account User Rule.'
Assert-True ($InstalledOutput.Contains('----- BEGIN CURSOR CLOUD RULE -----') -and $InstalledOutput.Contains('When this repository contains the Strict playbook modules')) 'Install omitted the Cloud paste.'
$EntryBody = [IO.File]::ReadAllText($CursorEntry)
Assert-True ($EntryBody.Contains('alwaysApply: true') -and $EntryBody.Contains('You are Cursor Agent')) 'Cursor rule was not rendered.'
Assert-True ($EntryBody.Contains('Use Simplified Chinese') -and $EntryBody.Contains($PrivateRoot) -and $EntryBody.Contains('cannot switch Auto or Fast')) 'Cursor rule lost settings or the picker limitation.'
Assert-True ($EntryBody -notmatch '\{\{[A-Z0-9_]+\}\}' -and $EntryBody -notmatch '# Execution and workspace') 'Cursor rule kept a placeholder or inlined a module.'
Assert-True (@($EntryBody -split "`n").Count -lt 500) 'Installed Cursor rule is no longer a short entry.'
foreach ($Name in @('execution','git-safety','verification','context','history','recovery','handoff')) {
    $Relative = "../playbook-strict/$Name.md"
    $InstalledBody = [IO.File]::ReadAllText((Join-Path $CursorRoot (Join-Path 'playbook-strict' "$Name.md")))
    $SharedBody = [IO.File]::ReadAllText((Join-Path $Fixture ".local/personal-rules/$Name.md"))
    Assert-True ($EntryBody.Contains($Relative) -and ($InstalledBody -ceq $SharedBody)) "Cursor companion diverged: $Name"
    Assert-True ($InstalledBody -notmatch '\{\{[A-Z0-9_]+\}\}') "Unresolved placeholder in installed $Name"
}
Assert-True (@(Get-ChildItem (Join-Path $CursorRoot 'rules') -File).Count -eq 4) 'Unexpected files written into rules.'
Assert-True (@(Get-ChildItem (Join-Path $CursorRoot 'playbook-strict') -File).Count -eq 7) 'Wrong Cursor module inventory.'
Assert-True (-not (Test-Path (Join-Path $CursorRoot 'rules/playbook-strict.md'))) 'Cursor wrote a plain Markdown rule.'
Assert-True (-not (Test-Path (Join-Path $CursorRoot 'skills/playbook-strict'))) 'Cursor reused the skill directory.'
Assert-True (-not (Test-Path (Join-Path $CursorRoot '.codex/AGENTS.md'))) 'Cursor wrote a Codex AGENTS file.'
Assert-True ((Get-Content (Join-Path $CursorRoot 'rules/held.txt') -Raw) -eq 'user-owned cursor rule') 'User rule draft was removed.'
foreach ($File in $Keep) { Assert-True ((Get-Content (Join-Path $CursorRoot $File) -Raw) -ceq "fixture $File") "Changed unrelated Cursor file: $File" }
Assert-True (-not (Test-Path (Join-Path $Fixture '.cursor')) -and -not (Test-Path (Join-Path $Fixture 'AGENTS.md'))) 'Cursor install wrote into the fixture repository.'
$Safety = Invoke-Fixture 'Test-PublicSafety.ps1' @('-Path',$CursorExecution,'-SettingsPath',$Settings) -ExpectFailure
Assert-True (-not $Safety.Contains($PrivateRoot)) 'Installed Cursor module safety failure printed the private path.'
Invoke-Fixture 'Test-PublicSafety.ps1' @('-Path',$CursorTemplate,'-SettingsPath',$Settings) | Out-Null
Assert-True ((Get-FileHash $CursorTemplate).Hash -eq $CursorTemplateHash -and (Get-FileHash $CursorUserTemplate).Hash -eq $CursorUserHash -and (Get-FileHash $CursorCloudTemplate).Hash -eq $CursorCloudHash) 'Install wrote back into public Cursor templates.'
$OldTime = (Get-Item $CursorEntry).LastWriteTimeUtc
$OldHash = (Get-FileHash $CursorExecution).Hash
Invoke-Fixture $Installer $CursorArgs | Out-Null
Assert-True ((Get-Item $CursorEntry).LastWriteTimeUtc -eq $OldTime -and (Get-FileHash $CursorExecution).Hash -eq $OldHash) 'Identical Cursor reinstall rewrote files.'
$Edited = [IO.File]::ReadAllText($CursorEntry)
[IO.File]::AppendAllText($CursorEntry, 'manual change')
Invoke-Fixture $Installer $CursorArgs -ExpectFailure | Out-Null
Assert-True ([IO.File]::ReadAllText($CursorEntry).EndsWith('manual change') -and (Get-FileHash $CursorExecution).Hash -eq $OldHash) 'Edited Cursor rule was overwritten.'
[IO.File]::WriteAllText($CursorEntry, $Edited)

$UpdateRoot = Join-Path $Fixture 'Cursor updated home'
Invoke-Fixture $Installer @('-Client','Cursor','-Profile','strict','-SettingsPath',$ChangedSettings,'-TargetDirectory',$UpdateRoot) | Out-Null
Assert-True ((Get-Content (Join-Path $UpdateRoot 'rules/playbook-strict.mdc') -Raw).Contains('Use French')) 'Cursor entry did not render the new language.'
Assert-True ((Get-Content (Join-Path $UpdateRoot 'playbook-strict/execution.md') -Raw).Contains('alternative-root')) 'Cursor module did not render the new workspace.'
$ExamplePreview = Join-Path $Fixture 'cursor example preview'
Invoke-Fixture $Installer @('-Client','Cursor','-Profile','strict','-SettingsPath',$ExampleSettings,'-TargetDirectory',$ExamplePreview,'-WhatIf') | Out-Null
Assert-True (-not (Test-Path $ExamplePreview)) 'Example-settings WhatIf created a Cursor home.'
Invoke-Fixture $Installer @('-Client','Cursor','-Profile','strict','-SettingsPath',$ExampleSettings,'-TargetDirectory',$ExamplePreview) | Out-Null
$ExampleEntry = Get-Content (Join-Path $ExamplePreview 'rules/playbook-strict.mdc') -Raw
$ExampleExecution = Get-Content (Join-Path $ExamplePreview 'playbook-strict/execution.md') -Raw
Assert-True ($ExampleExecution.Contains('D:\Codex\01-Projects') -and $ExampleEntry.Contains('D:\Codex') -and $ExampleEntry.Contains('Use Simplified Chinese')) 'Example settings were not rendered for Cursor.'
Assert-True ($ExampleEntry -notmatch '\{\{[A-Z0-9_]+\}\}' -and $ExampleExecution -notmatch 'private-root') 'Example preview leaked another profile or a placeholder.'
Assert-True ((Get-Content $CursorTemplate -Raw).Contains('{{WORKSPACE_ROOT}}') -and (Get-Content $CursorTemplate -Raw).Contains('{{PREFERRED_LANGUAGE}}')) 'Public Cursor entry lost its placeholders.'
$SharedRoot = Join-Path $Fixture 'Cursor shared'
$SharedModule = Join-Path $Fixture 'profiles/strict/personal-rules/verification.md'
$SharedOriginal = [IO.File]::ReadAllText($SharedModule)
[IO.File]::AppendAllText($SharedModule, "`nShared module export marker.`n")
Invoke-Fixture $Installer @('-Client','Cursor','-Profile','strict','-SettingsPath',$Settings,'-TargetDirectory',$SharedRoot) | Out-Null
Assert-True ((Get-Content (Join-Path $SharedRoot 'playbook-strict/verification.md') -Raw).Contains('Shared module export marker.')) 'Shared module edit did not reach the Cursor export.'
[IO.File]::WriteAllText($SharedModule, $SharedOriginal)
Assert-True (-not (Test-Path (Join-Path $GrokRoot 'rules/playbook-strict.mdc'))) 'Cursor export wrote into the Grok home.'
Assert-True (-not (Test-Path (Join-Path $BotRoot 'rules/playbook-strict.mdc'))) 'Cursor export wrote a Cursor rule into the Grok Bot root.'

$EnvHome = Join-Path $Fixture 'cursor-user-profile'
$EnvDriver = Join-Path $Fixture 'cursor-env.ps1'
@"
param([string]`$Root, [string]`$Settings, [string]`$HomeRoot)
Set-StrictMode -Version Latest
`$ErrorActionPreference = 'Stop'
`$env:USERPROFILE = `$HomeRoot
`$env:HOME = `$HomeRoot
Set-Location -LiteralPath `$Root
& ./scripts/Install-CodexAgents.ps1 -Client Cursor -Profile strict -SettingsPath `$Settings
"@ | Set-Content -LiteralPath $EnvDriver -Encoding utf8
$EnvOutput = & $Executable -NoLogo -NoProfile -NonInteractive -File $EnvDriver -Root $Fixture -Settings $Settings -HomeRoot $EnvHome 2>&1 | Out-String
if ($LASTEXITCODE -ne 0) { throw "USERPROFILE Cursor install failed: $EnvOutput" }
Assert-True (Test-Path (Join-Path $EnvHome '.cursor/rules/playbook-strict.mdc')) 'USERPROFILE did not receive the Cursor rule.'
Assert-True (Test-Path (Join-Path $EnvHome '.cursor/playbook-strict/handoff.md')) 'USERPROFILE did not receive Cursor modules.'
Assert-True (-not (Test-Path (Join-Path $EnvHome '.codex/AGENTS.md')) -and -not (Test-Path (Join-Path $EnvHome '.cursor/skills'))) 'Cursor default path wrote Codex or skill files.'
Assert-True ($EnvOutput.Contains('----- BEGIN CURSOR USER RULE -----') -and -not $EnvOutput.Contains($PrivateRoot)) 'Default Cursor install printed a private workspace path.'
if (-not $RealCursorExisted) {
    Assert-True (-not (Test-Path -LiteralPath $RealCursorRule)) 'Cursor tests wrote the real user rule.'
}
Write-Host 'Cursor Strict workflow passed: routes, render, privacy, preview, no-overwrite and default home.'

Write-Host 'Workflow checks passed: initialization, three profiles, module/entry backups, unrelated-file preservation, WhatIf, strict round-trip, empty/over-budget ChatGPT, secret rejection, placeholders, private-value rejection, relative paths with spaces, Grok Bot skill export and Cursor user-level install.'
Write-Host 'Fixtures retained under ignored .local/validation-*; no global installation or network operations.'
