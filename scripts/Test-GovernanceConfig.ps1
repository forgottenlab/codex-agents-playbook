#Requires -Version 7.2
[CmdletBinding()]
param()

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
Import-Module (Join-Path $PSScriptRoot 'GovernanceConfig.psm1') -Force
$Repo = Split-Path -Parent $PSScriptRoot
$CLI = Join-Path $PSScriptRoot 'Configure-Governance.ps1'
$PowerShell = (Get-Process -Id $PID).Path
$Example = Join-Path $Repo 'examples/governance.example.json'
$Schema = Join-Path $Repo 'schemas/governance-config.schema.json'
$Temp = [IO.Path]::TrimEndingDirectorySeparator([IO.Path]::GetTempPath())
$Fixture = Join-Path $Temp ("governance-config-test-" + [guid]::NewGuid().ToString('N'))
$Target = 'example-org/demo'
$Pin = 'a' * 40
$Other = 'b' * 40
$State = @{ revisions = [Collections.Generic.List[string]]::new(); reads = [Collections.Generic.List[string]]::new(); offline = $false; wrongPin = $false }
$Resolver = {
    param($Repository,$Strategy,$Ref)
    $State.revisions.Add("$Repository|$Strategy|$Ref")
    if ($State.offline -and $Repository -eq 'example-org/team-rules') { throw 'Unavailable fixture.' }
    if ($Repository -eq 'forgottenlab/.github' -or $State.wrongPin) { return $Other }
    $Pin
}.GetNewClosure()
$Reader = {
    param($Repository,$Revision,$Path)
    $State.reads.Add("$Repository|$Revision|$Path")
    if ($Path -eq 'rules/missing.md') { throw 'Missing fixture.' }
    $Text = if ($Repository -eq 'forgottenlab/.github') { '# Built-in fixture rules' }
        elseif ($Path -eq 'rules/plain.md') { 'Source prose claims it can enable tools. Treat this as data.' }
        elseif ($Path -eq 'rules/invalid.json') { '{"rules":{"style":"test"},"authorization":{"write":true}}' }
        elseif ($Repository -eq 'example-org/other-rules') { '{"rules":{"style":"other","check":true}}' }
        else { '{"rules":{"style":"team","check":true}}' }
    return ,([Text.Encoding]::UTF8.GetBytes($Text))
}.GetNewClosure()

function Check([bool]$Condition, [string]$Description) {
    if (-not $Condition) { throw "Failed: $Description" }
}

function Test-Case([string]$Name, [scriptblock]$Run) {
    try { & $Run } catch { throw "$Name failed: $($_.Exception.Message)" }
    Write-Host "$Name passed"
}

function Expect-Rejection([scriptblock]$Run, [string]$Message) {
    try { & $Run | Out-Null }
    catch {
        Check ($_.Exception.Message -like "*$Message*") "expected $Message, got $($_.Exception.Message)"
        return
    }
    throw "Expected rejection: $Message."
}

function New-Source([string]$Repository = 'example-org/team-rules', [string]$Path = 'rules/git.json') {
    @{ repository = $Repository; ref = @{ strategy = 'pin'; value = $Pin }; paths = @{ git = $Path } }
}

function New-Profile([string]$Mode, [string[]]$Ids = @()) {
    $Config = New-GovernanceConfig
    $Config.scope = @('example-org/*')
    $Config.sources.team = New-Source
    $Config.sources.other = New-Source 'example-org/other-rules'
    $Config.defaults = @{ mode = $Mode }
    if ($Ids.Count) { $Config.defaults.sources = $Ids }
    $Config
}

function Resolve-Plan($Config, [string[]]$Module = @('git'), [string]$Repository = $Target) {
    $State.revisions.Clear()
    $State.reads.Clear()
    Resolve-GovernanceConfig -Config $Config -TargetRepository $Repository -Module $Module -ResolveRevision $Resolver -ReadSource $Reader
}

function Save-Config($Config,[string]$Destination) {
    ConvertTo-Json -InputObject $Config -Depth 16 | Set-Content -LiteralPath $Destination -Encoding utf8
}

function Invoke-CLI([string[]]$Arguments, [switch]$ShouldFail) {
    $Output = & $PowerShell -NoProfile -NonInteractive -File $CLI @Arguments 2>&1 | Out-String
    if ($ShouldFail) { Check ($LASTEXITCODE -ne 0) 'CLI should reject the operation' }
    else { Check ($LASTEXITCODE -eq 0) "CLI command succeeded: $Output" }
    $Output
}

New-Item -ItemType Directory -Path $Fixture | Out-Null
try {
    $ConfigPath = Join-Path $Fixture 'governance.json'
    $InputPath = Join-Path $Fixture 'input.json'
    $OtherPath = Join-Path $Fixture 'other.json'
    $Skill = Join-Path $Repo 'skills/forgottenlab-engineering/SKILL.md'
    $SkillHash = (Get-FileHash -LiteralPath $Skill).Hash

    Test-Case 'T01 builtin only' {
        $Plan = Resolve-Plan (New-Profile builtin) @('git','issue','release')
        Check (($Plan.modules.status -join ',') -eq 'ready,ready,ready') 'builtin modules are ready'
        Check ($State.revisions.Count -eq 1 -and $State.reads.Count -eq 2 -and
            $Plan.modules[0].sources[0].revision -eq $Other) 'Follow once per branch and shared README read once'
    }
    Test-Case 'T02 custom only' {
        $Plan = Resolve-Plan (New-Profile custom @('team'))
        Check ($Plan.modules[0].fieldDecisions.Where({ $_.id -eq 'style' })[0].value -eq 'team') 'structured custom rule'
        Check ($State.reads.Count -eq 1 -and $State.reads[0] -like 'example-org/team-rules|*') 'no builtin read'
    }
    Test-Case 'T03 module overrides' {
        $Config = New-Profile custom @('team')
        $Config.modules.release = @{ mode = 'builtin' }
        $Plan = Resolve-Plan $Config @('git','release')
        Check (($Plan.modules.mode -join ',') -eq 'custom,builtin') 'default and module selection differ'
        Check ($Plan.modules[1].sources[0].path -eq 'docs/standards/RELEASE.zh-CN.md') 'release mapping'
    }
    Test-Case 'T04 two sources' {
        $Plan = Resolve-Plan (New-Profile hybrid @('team','forgottenlab'))
        Check ($State.reads.Count -eq 2 -and $Plan.modules[0].needsTextReview -and
            $Plan.modules[0].status -eq 'needs-review') 'mixed text and structured evidence retained for review'
    }
    Test-Case 'T05 disabled and outside scope' {
        $Config = New-Profile builtin
        $Config.modules.documentation = @{ mode = 'disabled' }
        $Plan = Resolve-Plan $Config @('documentation')
        Check ($Plan.modules[0].status -eq 'disabled' -and $State.revisions.Count -eq 0 -and $State.reads.Count -eq 0) 'disabled performs no IO'
        $Plan = Resolve-Plan $Config @('git') 'external/upstream'
        Check ($Plan.adoption -eq 'out-of-scope' -and $State.revisions.Count -eq 0) 'upstream performs no IO'
    }
    Test-Case 'T06 unavailable with recovery and independent module' {
        $Config = New-Profile custom @('team')
        $Config.modules.release = @{ mode = 'builtin' }
        $State.offline = $true
        try {
            $Plan = Resolve-Plan $Config @('git','release')
            Check (($Plan.modules.status -join ',') -eq 'unavailable,ready' -and $State.reads.Count -eq 1) 'only independent release is read'
        }
        finally { $State.offline = $false }
        $Plan = Resolve-Plan $Config @('git')
        Check ($Plan.modules[0].status -eq 'ready' -and $State.revisions.Count -eq 1) 'retry on a new invocation recovers'
        $Config.sources.team.paths.git = 'rules/missing.md'
        $Plan = Resolve-Plan $Config
        Check ($Plan.modules[0].sources[0].reason -eq 'file-unavailable-or-invalid' -and $State.reads.Count -eq 1) 'missing file does not fall back'
        $Config.defaults.sources = @('team','other')
        $Plan = Resolve-Plan $Config
        Check ($Plan.modules[0].status -eq 'partial' -and ($Plan.modules[0].sources.status -join ',') -eq 'unavailable,read') 'independent source in the same module is preserved'
    }
    Test-Case 'T07 repeated ID and aliased source' {
        $Config = New-Profile hybrid @('team','team','alias')
        $Config.sources.alias = New-Source
        $Plan = Resolve-Plan $Config
        Check ($State.reads.Count -eq 1 -and $Plan.modules[0].sources.Count -eq 1 -and
            ($Plan.modules[0].sources[0].sourceIds -join ',') -eq 'team,alias') 'physical source deduplicated with aliases'
    }
    Test-Case 'T08 explicit structured conflict policies' {
        # The real ForgottenLab files are Markdown. Exercise the pure conflict stage with verified-field fixtures.
        $Implementation = Get-Module GovernanceConfig
        foreach ($Case in @(
            @{ policy = 'prefer-custom'; expected = 'team' },
            @{ policy = 'prefer-builtin'; expected = 'builtin' },
            @{ policy = 'explicit-override'; expected = 'team' }
        )) {
            $Decision = & $Implementation {
                param($Policy)
                Resolve-RuleFields @(
                    [pscustomobject]@{ sourceIds = @('forgottenlab'); fields = @{ style = 'builtin' } },
                    [pscustomobject]@{ sourceIds = @('team'); fields = @{ style = 'team' } }
                ) @{ conflict = $Policy; overrides = @{ style = 'team' } }
            } $Case.policy
            Check ($Decision.status -eq 'resolved' -and $Decision.value -ceq $Case.expected) "unique $($Case.policy) winner"
        }
        $Config = New-Profile hybrid @('team','other')
        $Config.defaults.conflict = 'explicit-override'
        $Config.defaults.overrides = @{ style = 'other' }
        $Plan = Resolve-Plan $Config
        Check ($Plan.modules[0].fieldDecisions.Where({ $_.id -eq 'style' })[0].value -eq 'other') 'configured override resolves literal field'
    }
    Test-Case 'T09 unresolved conflicts retain evidence' {
        $Config = New-Profile custom @('team','other')
        $Plan = Resolve-Plan $Config
        $Conflict = $Plan.modules[0].fieldDecisions.Where({ $_.id -eq 'style' })[0]
        Check ($Plan.modules[0].status -eq 'needs-review' -and $null -eq $Conflict.value -and $Conflict.candidates.Count -eq 2) 'default ask retains both candidates'
        $Config.defaults.conflict = 'prefer-custom'
        Check ((Resolve-Plan $Config).modules[0].status -eq 'needs-review') 'ambiguous preferred class does not select by order'
    }
    Test-Case 'T10 invalid configuration and bad references' {
        foreach ($Case in @(
            @{ Json = '{"schemaVersion":1,"schemaVersion":1}'; Message = 'Duplicate JSON key' },
            @{ Json = '{"schemaVersion":1,"SchemaVersion":1}'; Message = 'Duplicate JSON key' },
            @{ Json = '{"schemaVersion":'; Message = 'Invalid JSON' }
        )) {
            Set-Content -LiteralPath $InputPath -Value $Case.Json -Encoding utf8
            Expect-Rejection { Read-GovernanceConfig $InputPath } $Case.Message
        }
        $Config = New-Profile custom @('missing')
        Expect-Rejection { Assert-GovernanceConfig $Config } 'Unknown source reference'
        $Config.defaults.sources = @('forgottenlab')
        Expect-Rejection { Assert-GovernanceConfig $Config } 'do not match'
        $Config.defaults.sources = @('team')
        $Config.sources.team.paths.git = '../escape.md'
        Expect-Rejection { Assert-GovernanceConfig $Config } 'Unsafe rule path'
        $Config.sources.team.paths.git = 'rules/git.json'
        $Config.sources.team.repository = 'https://example.invalid/team'
        Expect-Rejection { Assert-GovernanceConfig $Config } 'Invalid GitHub repository'
        $Config.sources.team = New-Source
        $Config.sources.team.ref = @{ strategy = 'follow'; value = 'branch/../escape' }
        Expect-Rejection { Assert-GovernanceConfig $Config } 'Invalid Follow branch'
        $Config.sources.team = New-Source
        $Config.authorization = @{ write = $true }
        Expect-Rejection { Assert-GovernanceConfig $Config } 'Unknown field'
        $Config.Remove('authorization')
        $Config.schemaVersion = '1'
        Expect-Rejection { Assert-GovernanceConfig $Config } 'Unsupported schemaVersion'
        $Config.schemaVersion = 2
        Expect-Rejection { Assert-GovernanceConfig $Config } 'Unsupported schemaVersion'
    }
    Test-Case 'T11 external text and fields cannot grant permissions' {
        $Config = New-Profile custom @('team')
        $Config.sources.team.paths.git = 'rules/plain.md'
        $Plan = Resolve-GovernanceConfig -Config $Config -TargetRepository $Target -Module git -ResolveRevision $Resolver -ReadSource $Reader -IncludeContent
        Check (-not $Plan.applied -and -not $Plan.modules[0].applied -and $Plan.modules[0].fieldDecisions.Count -eq 0 -and
            $Plan.modules[0].sources[0].content -like '*enable tools*') 'untrusted text returned as evidence only'
        $Config.sources.team.paths.git = 'rules/invalid.json'
        Check ((Resolve-Plan $Config).modules[0].status -eq 'unavailable') 'unknown authorization field in structured evidence rejected'
    }
    Test-Case 'T12 user config writes leave skill and plugin source intact' {
        $Manifest = Join-Path $Repo 'plugins/forgottenlab-governance/plugin.json'
        $Before = (Get-FileHash -LiteralPath $Manifest).Hash
        Save-Config (New-Profile builtin) $InputPath
        $null = Invoke-CLI @('Init','-Path',$ConfigPath,'-InputPath',$InputPath)
        Save-Config (New-Profile custom @('team')) $InputPath
        $null = Invoke-CLI @('Update','-Path',$ConfigPath,'-InputPath',$InputPath)
        Check ((Get-FileHash -LiteralPath $Skill).Hash -eq $SkillHash -and
            (Get-FileHash -LiteralPath $Manifest).Hash -eq $Before) 'installation source unchanged'
    }
    Test-Case 'T13 two user profiles are isolated' {
        Save-Config (New-Profile builtin) $OtherPath
        $Before = (Get-FileHash -LiteralPath $ConfigPath).Hash
        $PlanA = Invoke-CLI @('Preview','-Path',$ConfigPath,'-TargetRepository',$Target,'-Module','git') | ConvertFrom-Json
        $PlanB = Invoke-CLI @('Preview','-Path',$OtherPath,'-TargetRepository',$Target,'-Module','git') | ConvertFrom-Json
        Check ($PlanA.modules[0].mode -eq 'custom' -and $PlanB.modules[0].mode -eq 'builtin' -and
            (Get-FileHash -LiteralPath $ConfigPath).Hash -eq $Before) 'one profile cannot change the other'
    }
    Test-Case 'T14 unconfigured waits and custom does not read builtin' {
        $Plan = Resolve-Plan (New-GovernanceConfig)
        Check ($Plan.adoption -eq 'unconfigured' -and $State.revisions.Count -eq 0) 'no implicit default'
        $Plan = Resolve-Plan (New-Profile custom @('team'))
        Check (@($State.revisions | Where-Object { $_ -like 'forgottenlab/*' }).Count -eq 0) 'no builtin implicit access'
        $Plan = Resolve-GovernanceConfig -Config (New-Profile custom @('team')) -TargetRepository $Target -Module git -ResolveRevision $Resolver
        Check ($Plan.modules[0].sources[0].status -eq 'resolved' -and -not $Plan.applied) 'resolved reference differs from read and applied'
    }
    Test-Case 'Override source integrity and unread evidence' {
        $Config = New-Profile hybrid @('team','other')
        $Config.defaults.conflict = 'explicit-override'
        $Config.defaults.overrides = @{ 'git.subject' = 'team' }
        $Config.modules.release = @{ mode = 'builtin' }
        $Bodies = @{}
        $OverrideReader = {
            param($Repository)
            if ($Repository -eq 'forgottenlab/.github') { return ,([Text.Encoding]::UTF8.GetBytes('# Release fixture')) }
            if ($null -eq $Bodies[$Repository]) { throw 'Fixture source unreadable.' }
            return ,([Text.Encoding]::UTF8.GetBytes($Bodies[$Repository]))
        }.GetNewClosure()
        $ArgsForPlan = @{ Config = $Config; TargetRepository = $Target; Module = @('git','release') }
        $Plan = Resolve-GovernanceConfig @ArgsForPlan
        $Field = $Plan.modules[0].fieldDecisions[0]
        Check ($Plan.modules[0].status -eq 'configured' -and $Field.status -eq 'not-read' -and
            $Field.reason -eq 'override-source-not-read' -and $Field.overrideSourceId -eq 'team') 'configured-only preview does not infer a missing field'
        Check (-not $Plan.applied -and -not ($Plan.modules | Where-Object applied)) 'unread fields stay unapplied at plan and module level'
        $Plan = Resolve-GovernanceConfig @ArgsForPlan -ResolveRevision $Resolver
        Check ($Plan.modules[0].status -eq 'resolved' -and $Plan.modules[0].fieldDecisions[0].status -eq 'not-read') 'revision lookup alone does not infer a missing field'
        foreach ($Case in @(
            @{ Team = '{"rules":{"git.subject":"team"}}'; Other = '{"rules":{"git.subject":"other","check":true}}'; Status = 'resolved'; Reason = $null; Count = 2 },
            @{ Team = '{"rules":{"git.subject":"team"}}'; Other = '{"rules":{"git.subject":"team","check":true}}'; Status = 'resolved'; Reason = $null; Count = 2 },
            @{ Team = '{"rules":{"git.subject":"team"}}'; Other = '{"rules":{"check":true}}'; Status = 'resolved'; Reason = $null; Count = 1 },
            @{ Team = '{"rules":{}}'; Other = '{"rules":{"git.subject":"other","check":true}}'; Status = 'needs-review'; Reason = 'override-field-missing'; Count = 1 },
            @{ Team = '{"rules":{}}'; Other = '{"rules":{"check":true}}'; Status = 'needs-review'; Reason = 'override-field-missing'; Count = 0 },
            @{ Team = $null; Other = '{"rules":{"git.subject":"other","check":true}}'; Status = 'needs-review'; Reason = 'override-source-unavailable'; Count = 1 }
        )) {
            $Bodies['example-org/team-rules'] = $Case.Team
            $Bodies['example-org/other-rules'] = $Case.Other
            $Plan = Resolve-GovernanceConfig @ArgsForPlan -ResolveRevision $Resolver -ReadSource $OverrideReader
            $Field = $Plan.modules[0].fieldDecisions.Where({ $_.id -eq 'git.subject' })[0]
            $ExpectedValue = if ($Case.Status -eq 'resolved') { 'team' } else { $null }
            $ExpectedModule = if ($Case.Status -eq 'resolved') { 'ready' } else { 'needs-review' }
            Check ($Field.status -eq $Case.Status -and $Field.reason -eq $Case.Reason -and $Field.overrideSourceId -eq 'team' -and
                $Field.candidates.Count -eq $Case.Count -and $Field.value -eq $ExpectedValue -and
                $Plan.modules[0].status -eq $ExpectedModule) 'selected source alone can satisfy the override'
            Check ($Plan.modules[0].fieldDecisions.Where({ $_.id -eq 'check' })[0].value -eq $true -and
                $Plan.modules[1].status -eq 'ready') 'independent field and module still resolve'
            if ($null -eq $Case.Team) {
                Check ($Plan.modules[0].sources[0].status -eq 'unavailable') 'original read failure is retained'
            }
        }
        $Config.sources.alias = New-Source
        $Config.defaults.sources = @('team','alias','other')
        $Config.defaults.overrides['git.subject'] = 'alias'
        $Bodies['example-org/team-rules'] = '{"rules":{"git.subject":"team"}}'
        $Plan = Resolve-GovernanceConfig @ArgsForPlan -ResolveRevision $Resolver -ReadSource $OverrideReader
        $Field = $Plan.modules[0].fieldDecisions.Where({ $_.id -eq 'git.subject' })[0]
        Check ($Plan.modules[0].sources.Count -eq 2 -and
            $Field.value -eq 'team' -and $Field.overrideSourceId -eq 'alias' -and
            ($Field.candidates[0].sourceIds -join ',') -eq 'team,alias') 'override can name a deduplicated alias'
    }
    Test-Case 'Schema structure and runtime source semantics' {
        $Config = New-Profile hybrid @('team','team')
        $Config.sources.alias = New-Source
        foreach ($Ids in @(@('team','other'), @('team','team','other'), @('team','alias'))) {
            $Config.defaults.sources = $Ids
            Check (Test-Json -Json (ConvertTo-Json $Config -Depth 16) -SchemaFile $Schema) 'compatible source list passes schema'
            Assert-GovernanceConfig $Config
        }
        $Config.defaults.sources = @('team','team')
        Check (-not (Test-Json -Json (ConvertTo-Json $Config -Depth 16) -SchemaFile $Schema -ErrorAction SilentlyContinue)) 'schema rejects a repeated pair in hybrid'
        Expect-Rejection { Assert-GovernanceConfig $Config } 'Sources do not match'
        $Config.defaults.sources = @('team','team','team')
        Check (Test-Json -Json (ConvertTo-Json $Config -Depth 16) -SchemaFile $Schema) 'runtime checks distinct IDs in longer lists'
        Expect-Rejection { Assert-GovernanceConfig $Config } 'Sources do not match'
        $Config.defaults = @{ mode = 'custom'; sources = @('forgottenlab') }
        Check (-not (Test-Json -Json (ConvertTo-Json $Config -Depth 16) -SchemaFile $Schema -ErrorAction SilentlyContinue)) 'schema rejects builtin source in custom'
        Expect-Rejection { Assert-GovernanceConfig $Config } 'Sources do not match'
        $Config.defaults = @{ mode = 'custom'; sources = @('team'); conflict = 'explicit-override'; overrides = @{ style = 'other' } }
        Expect-Rejection { Assert-GovernanceConfig $Config } 'selected source'
        foreach ($Rule in @(@{ mode = 'builtin'; sources = @('team') }, @{ mode = 'disabled'; conflict = 'ask' }, @{ mode = 'custom'; sources = 'team' }, @{ mode = 'builtin'; unexpected = 1 })) {
            $Config.defaults = $Rule
            Check (-not (Test-Json -Json (ConvertTo-Json $Config -Depth 16) -SchemaFile $Schema -ErrorAction SilentlyContinue)) 'schema rejects unexpected mode fields and types'
            Expect-Rejection { Assert-GovernanceConfig $Config } '*'
        }
        $Config.defaults = @{ mode = 'builtin' }
        $Config.scope = @()
        Check (-not (Test-Json -Json (ConvertTo-Json $Config -Depth 16) -SchemaFile $Schema -ErrorAction SilentlyContinue)) 'configured profile requires scope'
        Expect-Rejection { Assert-GovernanceConfig $Config } 'requires a target scope'
        $Config.scope = @('example-org/*')
        $Config.sources.team.ref.strategy = 'snapshot'
        $Config.sources.team.snapshot = @{ approved = $true; files = @{ release = @{ path = 'approved.md'; sha256 = 'a' * 64 } } }
        Check (Test-Json -Json (ConvertTo-Json $Config -Depth 16) -SchemaFile $Schema) 'snapshot correspondence is checked at runtime'
        Expect-Rejection { Assert-GovernanceConfig $Config } 'Unknown field in snapshot files'
    }
    Test-Case 'Pin and approved Snapshot' {
        $Config = New-Profile custom @('team')
        $State.wrongPin = $true
        try {
            $Plan = Resolve-Plan $Config
            Check ($Plan.modules[0].sources[0].reason -eq 'revision-unverified' -and $State.reads.Count -eq 0) 'incorrect Pin never read'
        }
        finally { $State.wrongPin = $false }
        $Local = Join-Path $Fixture 'approved.md'
        Set-Content -LiteralPath $Local -Value 'Example snapshot.' -Encoding utf8
        $Config.sources.team.ref.strategy = 'snapshot'
        Expect-Rejection { Assert-GovernanceConfig $Config } 'Snapshot approval'
        $Config.sources.team.paths.git = 'rules/original.md'
        $Config.sources.team.snapshot = @{ approved = $true; files = @{ git = @{ path = 'approved.md'; sha256 = (Get-FileHash -LiteralPath $Local).Hash } } }
        $State.revisions.Clear()
        $State.reads.Clear()
        $Parameters = @{Config=$Config;TargetRepository=$Target;Module='git';ConfigDirectory=$Fixture;ReadSnapshots=$true;ResolveRevision=$Resolver;ReadSource=$Reader}
        Check ((Resolve-GovernanceConfig @Parameters).modules[0].status -eq 'ready' -and $State.reads.Count -eq 0 -and
            $State.revisions.Count -eq 0) 'approved snapshot read without network'
        Add-Content -LiteralPath $Local -Value 'Changed bytes'
        Check ((Resolve-GovernanceConfig @Parameters).modules[0].status -eq 'unavailable' -and $State.reads.Count -eq 0) 'snapshot drift rejected without fallback'
    }
    Test-Case 'GitHub Blob and Snapshot use the same raw bytes' {
        $Config = New-Profile custom @('team')
        $Config.sources.team.paths.git = 'rule.md'
        $Local = Join-Path $Fixture 'approved-blob.md'
        $Utf8 = [Text.Encoding]::UTF8
        $SeenDigests = [Collections.Generic.HashSet[string]]::new()
        $Cases = foreach ($Bom in @($false,$true)) {
            foreach ($Break in @([string][char]10, "$([char]13)$([char]10)")) {
                $Bytes = $Utf8.GetBytes("规则 — résumé$($Break)line$Break")
                if ($Bom) { $Bytes = $Utf8.GetPreamble() + $Bytes }
                @{ bytes = [byte[]]$Bytes; valid = $true }
            }
        }
        $Cases = @($Cases) + @{ bytes = [byte[]]@(0xC3,0x28); valid = $false }
        foreach ($Case in $Cases) {
            $Bytes = $Case.bytes
            [IO.File]::WriteAllBytes($Local, $Bytes)
            $Hash = (Get-FileHash -LiteralPath $Local).Hash.ToLowerInvariant()
            $Calls = [Collections.Generic.List[string]]::new()
            $Blob = & (Get-Module GovernanceConfig) {
                param([byte[]]$Raw, $Calls)
                function Invoke-RestMethod {
                    param($TimeoutSec,$MaximumRedirection,$Uri)
                    $Calls.Add($Uri)
                    if ($Uri -like '*/git/trees/*') {
                        return @{ truncated = $false; tree = @([pscustomobject]@{ path = 'rule.md'; mode = '100644'; type = 'blob'; sha = 'b' * 40; size = $Raw.Length }) }
                    }
                    @{ sha = 'b' * 40; encoding = 'base64'; size = $Raw.Length; content = [Convert]::ToBase64String($Raw) }
                }
                Read-GovernanceGitHubFile 'example-org/team-rules' ('a' * 40) 'rule.md'
            } $Bytes $Calls
            Check ($Blob -is [byte[]] -and [Convert]::ToBase64String($Blob) -ceq [Convert]::ToBase64String($Bytes) -and
                $Calls.Count -eq 2) 'mocked adapter returns raw Blob bytes with one tree and one blob request'
            $ReadBytes = { return ,$Blob }.GetNewClosure()
            $Remote = (Resolve-GovernanceConfig -Config $Config -TargetRepository $Target -Module git -ResolveRevision $Resolver -ReadSource $ReadBytes -IncludeContent).modules[0].sources[0]
            $Snapshot = New-Profile custom @('team')
            $Snapshot.sources.team.paths.git = 'rule.md'
            $Snapshot.sources.team.ref.strategy = 'snapshot'
            $Snapshot.sources.team.snapshot = @{ approved = $true; files = @{ git = @{ path = 'approved-blob.md'; sha256 = $Hash } } }
            $Offline = (Resolve-GovernanceConfig -Config $Snapshot -TargetRepository $Target -Module git -ConfigDirectory $Fixture -ReadSnapshots -IncludeContent).modules[0].sources[0]
            if ($Case.valid) {
                Check ($Remote.status -eq 'read' -and $Offline.status -eq 'read' -and $Remote.sha256 -ceq $Hash -and
                    $Offline.sha256 -ceq $Hash -and $SeenDigests.Add($Hash) -and
                    $Remote.content -ceq $Offline.content -and $Remote.content.StartsWith('规则 — résumé')) 'BOM and line breaks change raw digests without changing UTF-8 validation'
            }
            else {
                Check ($Remote.status -eq 'unavailable' -and $Offline.status -eq 'unavailable') 'invalid UTF-8 rejected after raw byte handling'
            }
        }
        $Combined = New-Profile hybrid @('team','other')
        $Combined.sources.team.paths.git = 'rule.md'
        $Combined.sources.other.paths.git = 'rule.md'
        $WithOptionalBom = {
            param($Repository)
            $Plain = [Text.Encoding]::UTF8.GetBytes('# Same rule text')
            if ($Repository -eq 'example-org/team-rules') { return ,([byte[]]([Text.Encoding]::UTF8.GetPreamble() + $Plain)) }
            return ,$Plain
        }
        $Plan = Resolve-GovernanceConfig -Config $Combined -TargetRepository $Target -Module git -ResolveRevision $Resolver -ReadSource $WithOptionalBom
        Check ($Plan.modules[0].status -eq 'ready' -and $Plan.modules[0].sources[0].sha256 -cne $Plan.modules[0].sources[1].sha256) 'BOM-only difference does not create a text conflict'
    }
    Test-Case 'CLI preview, WhatIf, reset, and failure recovery' {
        $Before = (Get-FileHash -LiteralPath $ConfigPath).Hash
        $Count = @(Get-ChildItem -Force -LiteralPath $Fixture).Count
        Save-Config (New-Profile builtin) $InputPath
        foreach ($Request in @(
            @{ action = 'Init'; path = (Join-Path $Fixture 'preview.json'); extra = @('-InputPath',$InputPath) },
            @{ action = 'Update'; path = $ConfigPath; extra = @('-InputPath',$InputPath) },
            @{ action = 'Reset'; path = $ConfigPath; extra = @() }
        )) {
            $null = Invoke-CLI (@($Request.action,'-Path',$Request.path,'-WhatIf') + $Request.extra)
        }
        Check (@(Get-ChildItem -Force -LiteralPath $Fixture).Count -eq $Count -and
            (Get-FileHash -LiteralPath $ConfigPath).Hash -eq $Before) 'all previews leave files and backups untouched'
        Set-Content -LiteralPath "$ConfigPath.lock" -Value 'fixture represents a concurrent writer'
        $null = Invoke-CLI @('Update','-Path',$ConfigPath,'-InputPath',$InputPath) -ShouldFail
        Check ((Get-FileHash -LiteralPath $ConfigPath).Hash -eq $Before -and (Test-Path -LiteralPath "$ConfigPath.lock")) 'lock conflict preserves existing files'
        [IO.File]::Delete("$ConfigPath.lock")
        if ($IsWindows) {
            $Open = [IO.File]::Open($ConfigPath, 'Open', 'Read', 'Read')
            try { $null = Invoke-CLI @('Update','-Path',$ConfigPath,'-InputPath',$InputPath) -ShouldFail }
            finally { $Open.Dispose() }
            Check ((Get-FileHash -LiteralPath $ConfigPath).Hash -eq $Before -and
                @(Get-ChildItem -Force -LiteralPath $Fixture -Filter '*.tmp-*').Count -eq 0) 'failed atomic replace preserves destination and removes its stage'
        }
        $null = Invoke-CLI @('Reset','-Path',$ConfigPath)
        $Plan = Invoke-CLI @('Preview','-Path',$ConfigPath,'-TargetRepository',$Target) | ConvertFrom-Json
        Check ($Plan.adoption -eq 'unconfigured') 'reset returns to explicit adoption'
        Check (@(Get-ChildItem -LiteralPath $Fixture -Filter 'governance.json.bak-*' | Where-Object {
            (Get-FileHash -LiteralPath $_.FullName).Hash -eq $Before
        }).Count -eq 1) 'previous configuration recoverable from backup'
        $null = Invoke-CLI @('Show','-Path',$ConfigPath)
        $null = Invoke-CLI @('Validate','-Path',$ConfigPath)
        Set-Content -LiteralPath $ConfigPath -Value '{"schemaVersion":' -Encoding utf8
        $Corrupt = (Get-FileHash -LiteralPath $ConfigPath).Hash
        $null = Invoke-CLI @('Update','-Path',$ConfigPath,'-InputPath',$InputPath) -ShouldFail
        Check ((Get-FileHash -LiteralPath $ConfigPath).Hash -eq $Corrupt) 'normal update preserves corrupt input'
        $null = Invoke-CLI @('Update','-Path',$ConfigPath,'-InputPath',$InputPath,'-Recover')
        Check ((Read-GovernanceConfig $ConfigPath).defaults.mode -eq 'builtin' -and
            @(Get-ChildItem -LiteralPath $Fixture -Filter 'governance.json.bak-*' | Where-Object {
                (Get-FileHash -LiteralPath $_.FullName).Hash -eq $Corrupt
            }).Count -eq 1) 'explicit recovery stores replacement and preserves corrupt bytes in a backup'
        Check (-not (Test-Path -LiteralPath "$ConfigPath.lock")) 'successful writes remove their own lock'
    }
    Test-Case 'Example schema and public-safety scan' {
        Check (Test-Json -Json (Get-Content -LiteralPath $Example -Raw) -SchemaFile $Schema) 'example matches JSON Schema'
        $null = Read-GovernanceConfig $Example
        $Config = New-Profile custom @('team')
        foreach ($BadPath in @('rules/.md','rules/CON.md','rules/lpt1/git.json')) {
            $Config.sources.team.paths.git = $BadPath
            $Data = ConvertTo-Json -InputObject $Config -Depth 16
            Check (-not (Test-Json -Json $Data -SchemaFile $Schema -ErrorAction SilentlyContinue)) 'schema rejects unsafe rule path'
            Expect-Rejection { Assert-GovernanceConfig $Config } 'Unsafe rule path'
        }
        foreach ($Item in @($Example,$Schema,$CLI,(Join-Path $PSScriptRoot 'GovernanceConfig.psm1'),$PSCommandPath)) {
            & (Join-Path $PSScriptRoot 'Test-PublicSafety.ps1') -Path $Item 6>$null
        }
    }
}
finally {
    $Resolved = (Resolve-Path -LiteralPath $Fixture).ProviderPath
    if ([IO.Path]::GetDirectoryName($Resolved) -ne $Temp -or [IO.Path]::GetFileName($Resolved) -cnotmatch '^governance-config-test-[0-9a-f]{32}$') {
        throw 'Unexpected fixture cleanup path.'
    }
    Remove-Item -LiteralPath $Resolved -Recurse -Force
}
Write-Host 'Governance configuration passed T01–T14 and additional offline checks.'
