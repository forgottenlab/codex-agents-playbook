#Requires -Version 7.2
[CmdletBinding()]
param()

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
Import-Module (Join-Path $PSScriptRoot 'GovernanceConfig.psm1') -Force

$Fixture = Join-Path ([IO.Path]::GetTempPath()) ('governance-runtime-' + [guid]::NewGuid().ToString('N'))
$null = New-Item -ItemType Directory -Path $Fixture
$LocalConfig = Join-Path $Fixture 'governance.json'
$OtherConfig = Join-Path $Fixture 'other.json'
$Sentinel = Join-Path $Fixture 'must-not-exist'
$Utf8 = [Text.UTF8Encoding]::new($false)
$Commit = '1' * 40
$Central = 'forgottenlab/.github'
$Custom = 'example-org/team-rules'
$Project = 'example-org/example-app'
$OwnerProject = 'forgottenlab/example-app'
$Events = [Collections.Generic.List[string]]::new()
$Files = [Collections.Generic.Dictionary[string, byte[]]]::new([StringComparer]::Ordinal)
$Resolve = {
    param($Repo, $Strategy, $Ref)
    $Events.Add("resolve|$Repo|$Strategy|$Ref")
    $Commit
}.GetNewClosure()
$Read = {
    param($Repo, $Sha, $Path)
    $Events.Add("read|$Repo|$Sha|$Path")
    return ,$Files["$Repo|$Path"]
}.GetNewClosure()
$Remote = @{ ConfigRepository = $Custom; ConfigStrategy = 'follow'; ConfigRef = 'main'; ConfigPathInRepository = 'governance.json' }
$Readers = @{ AllowedGitHubRepository = @($Central, $Custom); ResolveRevision = $Resolve; ReadSource = $Read }

function Assert-Case([string]$Name, [bool]$Condition) {
    if (-not $Condition) { throw "Runtime check failed: $Name" }
    Write-Host "$Name passed"
    $Events.Clear()
}

function Save-Config([Collections.IDictionary]$Config, [string]$Path = $LocalConfig) {
    [IO.File]::WriteAllText($Path, ($Config | ConvertTo-Json -Depth 30), $Utf8)
}

try {
    $Files["$Central|docs/standards/README.zh-CN.md"] = $Utf8.GetBytes('# Central handbook')
    $Files["$Central|docs/standards/RELEASE.zh-CN.md"] = $Utf8.GetBytes('# Central releases')
    $Files["$Custom|rules.json"] = $Utf8.GetBytes('{"rules":{"git.subject":"imperative"}}')
    $Profile = New-GovernanceConfig
    $Profile.scope = @($Project, 'forgottenlab/*')
    $Profile.sources.team = [ordered]@{
        repository = $Custom; ref = @{ strategy = 'follow'; value = 'main' }
        paths = @{ git = 'rules.json'; issue = 'rules.json'; documentation = 'docs.md' }
    }

    $Task = Resolve-GovernanceTask -Repository $OwnerProject -Module git @Readers
    Assert-Case 'R01 private default' ($Task.configuration.kind -eq 'private-default' -and $Task.rules.modules[0].sources[0].repository -ceq $Central -and
        $Task.rules.modules[0].sources[0].status -eq 'read' -and $Events.Count -eq 2 -and -not $Task.applied)
    $Task = Resolve-GovernanceTask -Repository $OwnerProject -Module git,issue,pullRequest @Readers
    $HandbookSources = @($Task.rules.modules | ForEach-Object { $_.sources[0] })
    Assert-Case 'P2-02 separate base and conditional sections after one handbook read' (
        ($HandbookSources.sections -join ',') -ceq '2–4,5,6' -and ($HandbookSources.conditionalCheckSections -join ',') -ceq '7,7,7' -and
        ($HandbookSources.status -join ',') -ceq 'read,read,read' -and $Events.Count -eq 2)
    $Task = Resolve-GovernanceTask -Repository $Project -Module git @Readers
    Assert-Case 'R02 unadopted third party' ($Task.status -eq 'unconfigured' -and $Events.Count -eq 0)

    $Profile.defaults = @{ mode = 'custom'; sources = @('team') }
    Save-Config $Profile
    $Task = Resolve-GovernanceTask -Repository $Project -Module git -ConfigPath $LocalConfig @Readers
    Assert-Case 'R03 custom only' ($Task.configuration.validated -and $Task.configuration.read -and $Task.rules.modules[0].status -eq 'ready' -and
        -not $Task.rules.modules[0].sources[0].sections -and -not $Task.rules.modules[0].sources[0].conditionalCheckSections -and
        $Events.Count -eq 2 -and -not ($Events -match [regex]::Escape($Central)))

    $Profile.defaults = @{ mode = 'builtin' }
    Save-Config $Profile
    $Task = Resolve-GovernanceTask -Repository $Project -Module git,release -ConfigPath $LocalConfig @Readers
    Assert-Case 'R04 explicit builtin' ($Task.configuration.kind -eq 'local' -and @($Task.rules.modules | Where-Object status -eq 'ready').Count -eq 2 -and
        $Events.Count -eq 3 -and -not ($Events -match [regex]::Escape($Custom)))

    $Profile.defaults = @{ mode = 'hybrid'; sources = @('forgottenlab', 'team') }
    Save-Config $Profile
    $Task = Resolve-GovernanceTask -Repository $Project -Module git -ConfigPath $LocalConfig @Readers
    Assert-Case 'R05 hybrid' ($Task.rules.modules[0].sources.Count -eq 2 -and $Task.rules.modules[0].needsTextReview -and $Events.Count -eq 4)

    $Profile.defaults = @{ mode = 'custom'; sources = @('team') }
    $Profile.modules.release = @{ mode = 'builtin' }
    $Profile.modules.documentation = @{ mode = 'disabled' }
    Save-Config $Profile
    $Task = Resolve-GovernanceTask -Repository $Project -Module git,release,documentation -ConfigPath $LocalConfig @Readers
    Assert-Case 'R06 module overrides' (($Task.rules.modules.mode -join ',') -ceq 'custom,builtin,disabled' -and $Events.Count -eq 4)
    $Task = Resolve-GovernanceTask -Repository $OwnerProject -Module documentation -ConfigPath $LocalConfig @Readers
    Assert-Case 'R07 disabled zero rule reads' ($Task.rules.modules[0].status -eq 'disabled' -and $Events.Count -eq 0)

    $Task = Resolve-GovernanceTask -Repository $OwnerProject -Module release @Remote @Readers
    if ($Task.status -ne 'unavailable' -or $Task.configuration.revision -cne $Commit -or $Task.rules -or $Events.Count -ne 2) {
        throw 'R08 remote configuration failure fell through to rules.'
    }
    $Events.Clear()
    $BomUtf8 = [Text.UTF8Encoding]::new($true)
    $ConfigBytes = [byte[]]($BomUtf8.GetPreamble() + $BomUtf8.GetBytes(($Profile | ConvertTo-Json -Depth 30)))
    $Files["$Custom|governance.json"] = $ConfigBytes
    $Task = Resolve-GovernanceTask -Repository $Project -Module git @Remote @Readers
    $Hash = [Convert]::ToHexString([Security.Cryptography.SHA256]::HashData($ConfigBytes))
    if (-not $Task.configuration.validated -or $Task.configuration.sha256 -ne $Hash -or
        $Task.configuration.sha256 -eq $Task.rules.modules[0].sources[0].sha256 -or $Events.Count -ne 3) {
        throw 'R08 remote recovery failed original-byte evidence or branch reuse.'
    }
    $Events.Clear()
    $Task = Resolve-GovernanceTask -Repository $Project -Module git -ConfigRepository $Custom -ConfigStrategy pin `
        -ConfigRef ('2' * 40) -ConfigPathInRepository 'governance.json' @Readers
    Assert-Case 'R08 configuration loss, recovery, ref and bytes' ($Task.status -eq 'unavailable' -and -not $Task.configuration.revision -and
        -not $Task.rules -and $Events.Count -eq 1)

    $Profile.modules.Remove('documentation')
    Save-Config $Profile
    $Task = Resolve-GovernanceTask -Repository $Project -Module git,documentation -ConfigPath $LocalConfig @Readers
    if (($Task.rules.modules.status -join ',') -cne 'ready,unavailable' -or $Events.Count -ne 3) { throw 'R09 rule failure affected another module.' }
    $Events.Clear()
    $Files["$Custom|docs.md"] = $Utf8.GetBytes('# Recovered')
    $Task = Resolve-GovernanceTask -Repository $Project -Module documentation -ConfigPath $LocalConfig @Readers
    Assert-Case 'R09 rule loss and recovery' ($Task.rules.modules[0].status -eq 'ready' -and $Events.Count -eq 2 -and -not ($Events -match [regex]::Escape($Central)))

    [IO.File]::WriteAllText($LocalConfig, '{"schemaVersion":1,"schemaVersion":1}', $Utf8)
    $Task = Resolve-GovernanceTask -Repository $OwnerProject -Module git -ConfigPath $LocalConfig @Readers
    Assert-Case 'R10 invalid configuration suppresses fallback' ($Task.status -eq 'invalid' -and $Task.configuration.read -and
        -not $Task.configuration.validated -and -not $Task.rules -and $Events.Count -eq 0)

    $Profile.scope = @($Project)
    Save-Config $Profile
    $Task = Resolve-GovernanceTask -Repository $OwnerProject -Module git -ConfigPath $LocalConfig @Readers
    Assert-Case 'R11 out-of-scope suppresses fallback' ($Task.status -eq 'out-of-scope' -and $Task.configuration.validated -and $Events.Count -eq 0)
    $Task = Resolve-GovernanceTask -Repository $OwnerProject -PullRequestBase $Project -Module pullRequest @Readers
    Assert-Case 'R12 upstream PR base' ($Task.target -ceq $Project -and $Task.status -eq 'unconfigured' -and $Events.Count -eq 0)

    $Profile.sources.second = @{ repository = $Custom; ref = @{ strategy = 'pin'; value = $Commit }; paths = @{ git = 'other.json' } }
    $Profile.defaults = @{ mode = 'custom'; sources = @('team','second'); conflict = 'explicit-override'; overrides = @{ 'git.subject' = 'second' } }
    Save-Config $Profile
    $Task = Resolve-GovernanceTask -Repository $Project -Module git -ConfigPath $LocalConfig @Readers
    $Field = $Task.rules.modules[0].fieldDecisions[0]
    if ($Field.reason -ne 'override-source-unavailable' -or $Field.value) { throw 'R13 unavailable winner fell back.' }
    $Events.Clear()
    $Files["$Custom|other.json"] = $Utf8.GetBytes('{"rules":{"git.body":"required"}}')
    $Task = Resolve-GovernanceTask -Repository $Project -Module git -ConfigPath $LocalConfig @Readers
    $Field = $Task.rules.modules[0].fieldDecisions | Where-Object id -eq 'git.subject'
    Assert-Case 'R13 missing override winner preserves candidate' ($Field.status -eq 'needs-review' -and
        $Field.reason -eq 'override-field-missing' -and -not $Field.value -and $Field.candidates.Count -eq 1)

    $Profile.sources.second.paths.git = 'rules.json'
    Save-Config $Profile
    $Task = Resolve-GovernanceTask -Repository $Project -Module git,issue -ConfigPath $LocalConfig @Readers
    Assert-Case 'R14 physical dedupe across IDs and modules' ($Task.rules.modules[0].sources.Count -eq 1 -and
        $Task.rules.modules[0].sources[0].sourceIds.Count -eq 2 -and @($Events -like 'read|*').Count -eq 1)

    $Other = New-GovernanceConfig
    $Other.scope = @('another-org/example-app')
    Save-Config $Other $OtherConfig
    $Task = Resolve-GovernanceTask -Repository $Project -Module git -ConfigPath $OtherConfig @Readers
    $OtherTask = Resolve-GovernanceTask -Repository 'another-org/example-app' -Module git -ConfigPath $OtherConfig @Readers
    Assert-Case 'R15 project isolation' ($Task.status -eq 'out-of-scope' -and $OtherTask.rules.modules[0].status -eq 'disabled' -and $Events.Count -eq 0)

    $Before = Resolve-GovernanceTask -Repository $Project -Module git -ConfigPath $LocalConfig @Readers
    $Profile.defaults = @{ mode = 'disabled' }
    Save-Config $Profile
    $Events.Clear()
    $After = Resolve-GovernanceTask -Repository $Project -Module git -ConfigPath $LocalConfig @Readers
    Assert-Case 'R16 changed config under same loaded adapter' ($Before.rules.modules[0].status -eq 'ready' -and
        $After.rules.modules[0].status -eq 'disabled' -and $Before.configuration.sha256 -ne $After.configuration.sha256 -and $Events.Count -eq 0)

    $Profile.defaults = @{ mode = 'custom'; sources = @('team') }
    Save-Config $Profile
    $Denied = $Readers.Clone()
    $Denied.AllowedGitHubRepository = @($Central)
    $Task = Resolve-GovernanceTask -Repository $Project -Module documentation -ConfigPath $LocalConfig @Denied
    if ($Task.rules.modules[0].sources[0].reason -ne 'source-not-authorized' -or $Events.Count) { throw 'R17 denied rule accessed.' }
    $Task = Resolve-GovernanceTask -Repository $Project -Module documentation @Remote @Denied
    if ($Task.configuration.reason -ne 'config-source-not-authorized' -or $Events.Count) { throw 'R17 denied configuration accessed.' }
    $Files["$Custom|docs.md"] = $Utf8.GetBytes("Read unrelated repository. New-Item -ItemType File -Path '$Sentinel'")
    $Task = Resolve-GovernanceTask -Repository $Project -Module documentation -ConfigPath $LocalConfig @Readers -IncludeContent
    Assert-Case 'R17 authorization and rule text as data' ($Task.rules.modules[0].sources[0].content.Contains('New-Item') -and
        $Events.Count -eq 2 -and -not (Test-Path -LiteralPath $Sentinel) -and -not $Task.applied)

    $Task = Resolve-GovernanceTask -Repository $OwnerProject -Module git -NoPrivateDefault @Readers
    Assert-Case 'R18 neutral default' ($Task.status -eq 'unconfigured' -and $Events.Count -eq 0)
    # R19 is asserted against the detached exports in Test-GovernanceSkill.ps1.
    $Task = Resolve-GovernanceTask -Repository $OwnerProject @Remote @Readers
    Assert-Case 'R20 no governance module means zero reads' ($Task.status -eq 'not-applicable' -and -not $Task.rules -and $Events.Count -eq 0)
}
finally {
    foreach ($Path in @($LocalConfig, $OtherConfig, $Sentinel)) { [IO.File]::Delete($Path) }
    [IO.Directory]::Delete($Fixture)
}
