#Requires -Version 7.2
[CmdletBinding()]
param()

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
$RepoRoot = Split-Path -Parent $PSScriptRoot
$Executable = (Get-Process -Id $PID).Path
$TempRoot = [IO.Path]::GetTempPath()
$Fixture = Join-Path $TempRoot ('governance-test-' + [guid]::NewGuid().ToString('N'))
$Source = Join-Path $Fixture 'source'
$Utf8 = [Text.UTF8Encoding]::new($false, $true)
$SkillName = 'forgottenlab-engineering'

function Assert-True([bool]$Condition, [string]$Message) {
    if (-not $Condition) { throw $Message }
}

function Invoke-Export([string]$Target, [string]$Output, [string]$Failure, [switch]$Preview) {
    $Arguments = @('-NoLogo', '-NoProfile', '-NonInteractive', '-File', $Exporter, '-Target', $Target, '-OutputDirectory', $Output)
    if ($Preview) { $Arguments += '-WhatIf' }
    $Message = & $Executable @Arguments 2>&1 | Out-String
    if ($Failure) {
        Assert-True ($LASTEXITCODE -ne 0 -and $Message.Contains($Failure)) "Expected rejection: $Failure. Output: $Message"
    }
    else { Assert-True ($LASTEXITCODE -eq 0) "Export failed: $Message" }
}

function Read-Manifest([string]$Bundle) {
    Get-Content -LiteralPath (Join-Path $Bundle 'build-manifest.json') -Raw | ConvertFrom-Json -AsHashtable
}

function Assert-Hash([string]$Path, [string]$Hash) {
    Assert-True ((Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash -eq $Hash) "Hash mismatch: $Path"
}

function Assert-ChecksumList([string]$Bundle) {
    foreach ($Line in Get-Content -LiteralPath (Join-Path $Bundle 'SHA256SUMS.txt')) {
        $Hash, $Path = $Line -split '  ', 2
        Assert-True ($Hash -cmatch '^[a-f0-9]{64}$' -and -not [IO.Path]::IsPathRooted($Path)) 'Malformed SHA256SUMS.txt.'
        Assert-Hash (Join-Path $Bundle $Path) $Hash
    }
}

$null = New-Item -ItemType Directory -Path $Fixture, $Source
$Link = $null
try {
    foreach ($Name in @('plugins', 'skills', 'schemas')) {
        Copy-Item -LiteralPath (Join-Path $RepoRoot $Name) -Destination $Source -Recurse
    }
    $FixtureScripts = Join-Path $Source 'scripts'
    $null = New-Item -ItemType Directory -Path $FixtureScripts
    foreach ($Name in @('Export-GovernanceSkill.ps1', 'Test-PublicSafety.ps1', 'GovernanceConfig.psm1')) {
        Copy-Item -LiteralPath (Join-Path $PSScriptRoot $Name) -Destination $FixtureScripts
    }
    $Exporter = Join-Path $FixtureScripts 'Export-GovernanceSkill.ps1'
    $SkillRelative = "skills/$SkillName/SKILL.md"
    $AgentRelative = "skills/$SkillName/agents/openai.yaml"
    $ManifestPath = Join-Path $Source 'plugins/forgottenlab-governance/plugin.json'
    $MarkPath = Join-Path $Source 'plugins/forgottenlab-governance/assets/mark.svg'
    $SkillPath = Join-Path $Source $SkillRelative
    $AgentPath = Join-Path $Source $AgentRelative
    $PluginJson = [IO.File]::ReadAllText($ManifestPath)
    $AgentYaml = [IO.File]::ReadAllText($AgentPath)

    $Plugin = Join-Path $Fixture 'plugin output'
    $Local = Join-Path $Fixture 'codex output'
    Invoke-Export ChatGPTPlugin $Plugin -Preview
    Invoke-Export CodexSkill $Local -Preview
    Assert-True (@(Get-ChildItem -LiteralPath $Fixture -Force).Count -eq 1) 'WhatIf wrote output.'
    Invoke-Export ChatGPTPlugin $Plugin
    Invoke-Export CodexSkill $Local
    $PluginBuild = Read-Manifest $Plugin
    $LocalBuild = Read-Manifest $Local
    $ZipPath = Join-Path $Plugin $PluginBuild.artifact.path
    foreach ($Bundle in @($Plugin, $Local)) { Assert-ChecksumList $Bundle }
    Assert-Hash $ZipPath $PluginBuild.artifact.sha256
    Assert-Hash (Join-Path $Local 'SHA256SUMS.txt') $LocalBuild.artifact.sha256
    Assert-True ($PluginBuild.allowImplicitInvocation -is [bool] -and $PluginBuild.allowImplicitInvocation -and
        $LocalBuild.allowImplicitInvocation -is [bool] -and -not $LocalBuild.allowImplicitInvocation) 'Invalid invocation flags.'
    Assert-True ($PluginBuild.sourceSha256.Count -eq 6 -and $LocalBuild.sourceSha256.Count -eq 7) 'Missing source hashes.'
    Assert-Hash (Join-Path $FixtureScripts 'GovernanceConfig.psm1') $LocalBuild.sourceSha256['scripts/GovernanceConfig.psm1']
    foreach ($Path in $PluginBuild.sourceSha256.Keys) {
        Assert-Hash (Join-Path $Source $Path) $PluginBuild.sourceSha256[$Path]
        Assert-True ($LocalBuild.sourceSha256[$Path] -ceq $PluginBuild.sourceSha256[$Path]) 'Targets use different inputs.'
    }

    $Zip = [IO.Compression.ZipFile]::OpenRead($ZipPath)
    try {
        $References = @('references/governance-config.schema.json', 'references/runtime.md')
        $Expected = @('assets/mark.svg', 'plugin.json', $SkillRelative, $AgentRelative) + @($References | ForEach-Object { "skills/$SkillName/$_" })
        Assert-True (($Zip.Entries.FullName -join '|') -ceq ($Expected -join '|')) 'Incorrect ZIP inventory or ordering.'
        $Entries = @{}
        for ($Index = 0; $Index -lt $Expected.Count; $Index++) {
            $Entry = $Zip.Entries[$Index]
            $Stream = $Entry.Open()
            try { $Hash = [Convert]::ToHexString([Security.Cryptography.SHA256]::HashData($Stream)) }
            finally { $Stream.Dispose() }
            $Listed = $PluginBuild.files[$Index]
            Assert-True ($Entry.FullName -ceq $Listed.path -and $Entry.Length -eq $Listed.bytes -and $Hash -eq $Listed.sha256) 'ZIP manifest mismatch.'
            Assert-True ($Entry.LastWriteTime.DateTime -eq [datetime]'1980-01-01' -and $Entry.ExternalAttributes -eq 0 -and
                $Entry.CompressedLength -eq $Entry.Length) 'Unexpected ZIP metadata.'
            $Reader = [IO.StreamReader]::new($Entry.Open(), $Utf8, $false)
            try { $Entries[$Entry.FullName] = $Reader.ReadToEnd() }
            finally { $Reader.Dispose() }
        }
        $PluginMetadata = $Entries['plugin.json'] | ConvertFrom-Json -AsHashtable
        Assert-True ($PluginMetadata.name -ceq 'forgottenlab-governance' -and $PluginMetadata.version -ceq $PluginBuild.version -and
            $PluginMetadata['$schema'] -ceq 'https://agent-plugins.org/schemas/1.0.0/plugin.schema.json') 'Incorrect plugin metadata.'
        foreach ($Key in @('logo', 'composerIcon')) {
            $Asset = $PluginMetadata.extensions['com.openai'].interface[$Key]
            Assert-True ($Asset -ceq './assets/mark.svg' -and $Entries.ContainsKey($Asset.Substring(2))) 'Icon is missing.'
        }
        $Svg = [xml]$Entries['assets/mark.svg']
        Assert-True ($Svg.svg.width -ceq '128' -and $Svg.svg.height -ceq '128' -and $Svg.svg.viewBox -ceq '0 0 128 128') 'Unexpected icon geometry.'
        $LocalSkill = Get-Content -LiteralPath (Join-Path $Local "$SkillName/SKILL.md") -Raw
        $LocalYaml = Get-Content -LiteralPath (Join-Path $Local "$SkillName/agents/openai.yaml") -Raw
        Assert-True ($LocalSkill -ceq $Entries[$SkillRelative] -and $LocalSkill -cmatch '\A---\nname: forgottenlab-engineering\n') 'Skill source differs between targets.'
        Assert-True ($Entries[$AgentRelative] -cmatch '(?m)^  allow_implicit_invocation: true$' -and
            $LocalYaml -cmatch '(?m)^  allow_implicit_invocation: false$' -and
            $LocalYaml.Replace('allow_implicit_invocation: false', 'allow_implicit_invocation: true') -ceq $Entries[$AgentRelative]) 'YAML policy is invalid or other target text differs.'
        foreach ($Reference in $References) {
            $LocalReference = Get-Content -LiteralPath (Join-Path $Local "$SkillName/$Reference") -Raw
            Assert-True ($LocalReference -ceq $Entries["skills/$SkillName/$Reference"]) 'Reference differs between targets.'
        }
        Assert-True ($LocalSkill.Contains('(references/runtime.md)') -and
            $Entries["skills/$SkillName/references/runtime.md"].Contains('(governance-config.schema.json)') -and
            $Entries.ContainsKey("skills/$SkillName/references/governance-config.schema.json")) 'A package-relative link is unresolved.'
        $Guide = $Entries["skills/$SkillName/references/runtime.md"]
        Assert-True ($Guide.Contains('`not-read`') -and $Guide.Contains('`conditionalCheckSections`')) 'Reviewed status and section guidance is missing from the shared resource.'
        $ExpectedCodex = @('SKILL.md', 'agents/openai.yaml') + $References + @('scripts/GovernanceConfig.psm1')
        $CodexSkill = Join-Path $Local $SkillName
        $CodexFiles = @(Get-ChildItem -LiteralPath $CodexSkill -Recurse -File -Force | ForEach-Object {
            [IO.Path]::GetRelativePath($CodexSkill, $_.FullName).Replace('\', '/')
        })
        Assert-True (-not (Compare-Object $ExpectedCodex $CodexFiles)) 'Incorrect Codex inventory.'
        foreach ($File in $LocalBuild.files) {
            $Path = Join-Path $Local $File.path
            Assert-Hash $Path $File.sha256
            Assert-True ((Get-Item -LiteralPath $Path).Length -eq $File.bytes) 'Codex manifest byte count mismatch.'
        }
    }
    finally { $Zip.Dispose() }

    foreach ($Case in @(
        @{ Target = 'ChatGPTPlugin'; Path = $Plugin },
        @{ Target = 'CodexSkill'; Path = $Local }
    )) {
        $Repeat = $Case.Path + '-repeat'
        Invoke-Export $Case.Target $Repeat
        foreach ($Name in @('build-manifest.json', 'SHA256SUMS.txt')) {
            Assert-Hash (Join-Path $Repeat $Name) (Get-FileHash -LiteralPath (Join-Path $Case.Path $Name)).Hash
        }
        Assert-ChecksumList $Repeat
        Invoke-Export $Case.Target $Case.Path
    }

    $Reject = Join-Path $Fixture 'must-not-exist'
    $null = New-Item -ItemType Directory -Path (Join-Path $Fixture '.agents')
    Invoke-Export CodexSkill (Join-Path $Fixture '.agents/blocked') 'discovery roots'
    Invoke-Export ChatGPTPlugin (Join-Path $Source 'blocked') 'outside the repository'
    Invoke-Export ChatGPTPlugin (Join-Path $Fixture 'source/../blocked') 'without traversal'
    Invoke-Export CodexSkill (Join-Path $Fixture 'absent-parent/blocked') 'parent is missing'
    $LinkPath = Join-Path $Fixture 'linked-output'
    try {
        if ($IsWindows) {
            $Link = New-Item -ItemType Junction -Path $LinkPath -Target $Source
        }
        else {
            $Link = New-Item -ItemType SymbolicLink -Path $LinkPath -Target $Source
        }
    }
    catch [ComponentModel.Win32Exception] {
        if (-not $IsWindows -or $_.Exception.NativeErrorCode -notin @(5, 1314)) { throw }
        Write-Host 'Junction fixture SKIPPED: the Windows host denied junction creation.'
    }
    if ($null -ne $Link) {
        Invoke-Export CodexSkill (Join-Path $LinkPath 'blocked') 'Reparse points'
        Assert-True (-not (Test-Path -LiteralPath (Join-Path $Source 'blocked'))) 'Rejected link escaped the output root.'
    }

    $Unmanaged = Join-Path $Fixture 'unmanaged'
    $null = New-Item -ItemType Directory -Path $Unmanaged
    $UnmanagedFile = Join-Path $Unmanaged 'keep.txt'
    [IO.File]::WriteAllText($UnmanagedFile, 'user content', $Utf8)
    Invoke-Export ChatGPTPlugin $Unmanaged 'Unexpected or missing'
    Assert-True ([IO.File]::ReadAllText($UnmanagedFile) -ceq 'user content') 'Unmanaged file was changed.'
    [IO.File]::AppendAllText((Join-Path $Local "$SkillName/SKILL.md"), 'user edit', $Utf8)
    Invoke-Export CodexSkill $Local 'Output content drifted'
    Assert-True ((Get-Content -LiteralPath (Join-Path $Local "$SkillName/SKILL.md") -Raw).EndsWith('user edit')) 'Drifted file was changed.'

    foreach ($Missing in @($MarkPath, $SkillPath, (Join-Path $Source "skills/$SkillName/references/runtime.md"))) {
        $Original = [IO.File]::ReadAllBytes($Missing)
        [IO.File]::Delete($Missing)
        Invoke-Export ChatGPTPlugin $Reject 'Unexpected or missing'
        [IO.File]::WriteAllBytes($Missing, $Original)
    }
    foreach ($Case in @(
        @{ Path = $ManifestPath; Body = $PluginJson.Replace('./assets/mark.svg', '../mark.svg'); Failure = 'icon reference' },
        @{ Path = $ManifestPath; Body = $PluginJson.Replace('"author": {', '"author": {"userId":"sample",'); Failure = 'plugin metadata fields' },
        @{ Path = $AgentPath; Body = $AgentYaml.Replace(': true', ': "true"'); Failure = 'Invalid agents/openai.yaml' },
        @{ Path = $SkillPath; Body = 'invalid frontmatter'; Failure = 'Invalid SKILL.md' },
        @{ Path = $SkillPath; Body = 'Contact fixture@example.invalid'; Failure = 'private value' },
        @{ Path = $SkillPath; Body = 'Path C:\private\fixture'; Failure = 'private value' },
        @{ Path = $SkillPath; Body = 'Path \\private-host\share'; Failure = 'private value' },
        @{ Path = $SkillPath; Body = 'Path \\private-host\_share'; Failure = 'private value' },
        @{ Path = $SkillPath; Body = 'Path \\?\UNC\private-host\share'; Failure = 'private value' },
        @{ Path = (Join-Path $Source 'schemas/governance-config.schema.json'); Body = '{"example":"\\\\private-host\\_share"}'; Failure = 'private value' },
        @{ Path = (Join-Path $Source 'schemas/governance-config.schema.json'); Body = '{"example":"\\\\?\\UNC\\private-host\\share"}'; Failure = 'private value' },
        @{ Path = (Join-Path $Source 'schemas/governance-config.schema.json'); Body = '{"example":"fixture@example.invalid"}'; Failure = 'private value' },
        @{ Path = $MarkPath; Body = '<svg xmlns="http://www.w3.org/2000/svg" width="128" height="128" viewBox="0 0 128 128"><script/></svg>'; Failure = 'Unexpected SVG element' }
    )) {
        $Original = [IO.File]::ReadAllBytes($Case.Path)
        [IO.File]::WriteAllText($Case.Path, $Case.Body, $Utf8)
        Invoke-Export ChatGPTPlugin $Reject $Case.Failure
        [IO.File]::WriteAllBytes($Case.Path, $Original)
    }
    $Extra = Join-Path $Source "skills/$SkillName/extra.txt"
    [IO.File]::WriteAllText($Extra, 'unexpected', $Utf8)
    Invoke-Export ChatGPTPlugin $Reject 'Unexpected or missing'
    [IO.File]::Delete($Extra)
    Assert-True (-not (Test-Path -LiteralPath $Reject)) 'A failed export left a published bundle.'

    # Competing targets cannot both publish to one bundle path.
    $Contended = Join-Path $Fixture 'contended'
    $Processes = @(foreach ($Target in @('ChatGPTPlugin', 'CodexSkill')) {
        $Start = [Diagnostics.ProcessStartInfo]::new($Executable)
        $Start.UseShellExecute = $false
        $Start.CreateNoWindow = $true
        $Start.RedirectStandardOutput = $true
        $Start.RedirectStandardError = $true
        foreach ($Argument in @('-NoProfile', '-NonInteractive', '-File', $Exporter, '-Target', $Target, '-OutputDirectory', $Contended)) {
            $Start.ArgumentList.Add($Argument)
        }
        [Diagnostics.Process]::Start($Start)
    })
    $Passed = 0
    foreach ($Process in $Processes) {
        try {
            if (-not $Process.WaitForExit(30000)) { $Process.Kill(); throw 'Export race fixture timed out.' }
            if ($Process.ExitCode -eq 0) { $Passed++ }
        }
        finally { $Process.Dispose() }
    }
    Assert-True ($Passed -eq 1) 'Competing targets did not produce precisely one bundle.'
    $Winner = Read-Manifest $Contended
    $ExpectedWinner = if ($Winner.target -ceq 'ChatGPTPlugin') { $Plugin } else { $Local + '-repeat' }
    Assert-Hash (Join-Path $Contended 'build-manifest.json') (Get-FileHash -LiteralPath (Join-Path $ExpectedWinner 'build-manifest.json')).Hash
    Assert-ChecksumList $Contended
    Assert-True (@(Get-ChildItem -LiteralPath $Fixture -Force -Filter '.governance-*').Count -eq 0) 'A stage directory was left behind.'
    # Detach the standalone skill from its build inputs and invoke its bundled entry point.
    $ResolvedSource = (Resolve-Path -LiteralPath $Source).ProviderPath
    if ([IO.Path]::GetDirectoryName($ResolvedSource) -cne (Resolve-Path -LiteralPath $Fixture).ProviderPath) { throw 'Invalid detach fixture.' }
    [IO.Directory]::Move($ResolvedSource, (Join-Path $Fixture 'detached-source'))
    Import-Module (Join-Path $CodexSkill 'scripts/GovernanceConfig.psm1')
    $Plan = Resolve-GovernanceTask -Repository forgottenlab/example -Module git
    Assert-True ($Plan.configuration.kind -eq 'private-default' -and $Plan.rules.modules[0].mode -eq 'builtin' -and -not $Plan.applied) 'Detached adapter failed.'
    Write-Host 'R19 detached bundle references and standalone adapter passed.'
    Write-Host 'Governance exports passed: inventory, metadata rules, source and payload hashes, reproducibility, invocation policy, privacy, WhatIf, conflicts and race cleanup.'
}
finally {
    # Drop the fixture link itself before removing the uniquely owned test tree.
    if ($null -ne $Link) { $Link.Delete() }
    $Resolved = (Resolve-Path -LiteralPath $Fixture).ProviderPath
    if ([IO.Path]::GetDirectoryName($Resolved) -ne [IO.Path]::TrimEndingDirectorySeparator($TempRoot) -or
        [IO.Path]::GetFileName($Resolved) -cnotmatch '^governance-test-[0-9a-f]{32}$') { throw 'Unexpected fixture cleanup path.' }
    Remove-Item -LiteralPath $Resolved -Recurse -Force
}
