#Requires -Version 7.2
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$script:Modules = @('git', 'issue', 'pullRequest', 'documentation', 'release', 'licensing')
$script:RepositoryPattern = '^[A-Za-z0-9][A-Za-z0-9-]{0,38}/(?!\.{1,2}\z)[A-Za-z0-9_.-]{1,100}\z'
$script:IdPattern = '^[a-z][a-z0-9-]{0,63}\z'
$script:FieldPattern = '^[A-Za-z0-9][A-Za-z0-9_.-]{0,127}\z'
$script:ShaPattern = '^[a-fA-F0-9]{40}\z'
$script:Utf8 = [Text.UTF8Encoding]::new($false, $true)
$script:Builtin = @{
    repository = 'forgottenlab/.github'
    ref = @{ strategy = 'follow'; value = 'main' }
    paths = @{
        git = 'docs/standards/README.zh-CN.md'
        issue = 'docs/standards/README.zh-CN.md'
        pullRequest = 'docs/standards/README.zh-CN.md'
        documentation = 'docs/standards/DOCUMENTATION.zh-CN.md'
        release = 'docs/standards/RELEASE.zh-CN.md'
        licensing = 'docs/standards/LICENSING.zh-CN.md'
    }
}
$script:BuiltinSections = @{ git = '2–4'; issue = '5'; pullRequest = '6' }

function Assert-JsonKeys($Element) {
    if ($Element.ValueKind -eq 'Object') {
        $Names = [Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
        foreach ($Property in $Element.EnumerateObject()) {
            if (-not $Names.Add($Property.Name)) { throw 'Duplicate JSON key (including case variants).' }
            Assert-JsonKeys $Property.Value
        }
    }
    elseif ($Element.ValueKind -eq 'Array') {
        foreach ($Item in $Element.EnumerateArray()) { Assert-JsonKeys $Item }
    }
}

function ConvertFrom-GovernanceJson([string]$Json) {
    try { $Document = [System.Text.Json.JsonDocument]::Parse($Json) }
    catch { throw 'Invalid JSON.' }
    try { Assert-JsonKeys $Document.RootElement }
    finally { $Document.Dispose() }
    ConvertFrom-Json -InputObject $Json -AsHashtable -Depth 64 -NoEnumerate
}

function Get-GovernanceLocalPath {
    param([Parameter(Mandatory)][string]$Path, [switch]$AllowMissing)
    $Provider = $null
    $Drive = $null
    $FullPath = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($Path, [ref]$Provider, [ref]$Drive)
    if ($Provider.Name -ne 'FileSystem' -or $FullPath -match '^[\\/]{2}') { throw 'Choose an explicit local filesystem path.' }
    $FullPath = [IO.Path]::GetFullPath($FullPath)
    $Root = [IO.Path]::GetPathRoot($FullPath)
    $Parts = $FullPath.Substring($Root.Length) -split '[\\/]'
    $Current = $Root
    for ($Index = 0; $Index -lt $Parts.Count; $Index++) {
        if ($Parts[$Index] -match '[:\x00-\x1f]|[. ]$|^(?i:con|prn|aux|nul|com[1-9]|lpt[1-9])(?:\.|$)') {
            throw 'Unsafe filesystem component.'
        }
        $Current = Join-Path $Current $Parts[$Index]
        $Leaf = $Index -eq $Parts.Count - 1
        try { $Item = Get-Item -LiteralPath $Current -Force -ErrorAction Stop }
        catch [System.Management.Automation.ItemNotFoundException] {
            if ($Leaf -and $AllowMissing) { return $FullPath }
            throw 'The configuration, snapshot, or its parent directory does not exist.'
        }
        if ($Item.Attributes -band [IO.FileAttributes]::ReparsePoint) { throw 'Links and reparse points are not permitted.' }
        if ($Item.PSIsContainer -eq $Leaf) { throw 'Expected a file with an existing parent directory.' }
    }
    $FullPath
}

function Get-GovernanceText([string]$Path) {
    if ((Get-Item -LiteralPath $Path).Length -gt 1048576) { throw 'The file exceeds the 1 MiB limit.' }
    try { $script:Utf8.GetString([IO.File]::ReadAllBytes($Path)).TrimStart([char]0xFEFF) }
    catch { throw 'The file could not be read as UTF-8.' }
}

function Assert-Object($Value, [string[]]$Allowed, [string[]]$Required, [string]$Label) {
    if ($Value -isnot [Collections.IDictionary]) { throw "$Label must be an object." }
    foreach ($Key in $Value.Keys) { if ($Key -cnotin $Allowed) { throw "Unknown field in $Label." } }
    foreach ($Key in $Required) { if (-not $Value.Contains($Key)) { throw "Missing required field in $Label." } }
}

function Assert-String($Value, [string]$Pattern, [string]$Label) {
    if ($Value -isnot [string] -or $Value -cnotmatch $Pattern) { throw "Invalid $Label." }
}

function Assert-RelativePath($Value) {
    Assert-String $Value '^[A-Za-z0-9_.-]+(?:/[A-Za-z0-9_.-]+)*\z' 'source path'
    if ($Value.Length -gt 512 -or $Value -match '(?:^|/)(?:\.{1,2}|\.git)(?:/|$)|\.(?:/|$)|(?:^|/)(?:con|prn|aux|nul|com[1-9]|lpt[1-9])(?:\.|/|$)' -or
        $Value -cnotmatch '[A-Za-z0-9_.-]+\.(?:md|json)\z') { throw 'Unsafe rule path or unsupported file type.' }
}

function Assert-GovernanceRef($Strategy, $Ref) {
    if ($Strategy -ceq 'follow') {
        Assert-String $Ref '^[A-Za-z0-9][A-Za-z0-9._/-]{0,127}\z' 'Follow branch'
        if ($Ref -match '\.\.|//|\.$|(?:^|/)\.|\.lock(?:/|$)|/$') { throw 'Invalid Follow branch.' }
    }
    else { Assert-String $Ref $script:ShaPattern 'immutable commit SHA' }
}

function Assert-Rule($Rule, [Collections.IDictionary]$Sources) {
    Assert-Object $Rule @('mode', 'sources', 'conflict', 'overrides') @('mode') 'module selection'
    Assert-String $Rule.mode '^(?:builtin|custom|hybrid|disabled)\z' 'mode'
    $Ids = @()
    if ($Rule.Contains('sources')) {
        if ($Rule.sources -isnot [array] -or -not $Rule.sources.Count -or $Rule.sources.Count -gt 32) { throw 'Sources must be a non-empty array of up to 32 IDs.' }
        foreach ($Id in $Rule.sources) {
            Assert-String $Id $script:IdPattern 'source ID'
            if ($Id -cne 'forgottenlab' -and $Id -cnotin $Sources.Keys) { throw 'Unknown source reference.' }
        }
        $Ids = @($Rule.sources | Select-Object -Unique)
    }
    if (($Rule.mode -in @('disabled', 'builtin') -and $Ids.Count) -or
        ($Rule.mode -eq 'custom' -and (-not $Ids.Count -or 'forgottenlab' -cin $Ids)) -or
        ($Rule.mode -eq 'hybrid' -and $Ids.Count -lt 2)) { throw 'Sources do not match the selected mode.' }
    if ($Rule.Contains('conflict')) {
        Assert-String $Rule.conflict '^(?:ask|prefer-custom|prefer-builtin|explicit-override)\z' 'conflict policy'
        if ($Rule.mode -in @('builtin', 'disabled')) { throw 'Conflict policies require custom or hybrid mode.' }
    }
    if ($Rule.Contains('overrides')) {
        if (-not $Rule.Contains('conflict') -or $Rule.conflict -cne 'explicit-override' -or
            $Rule.overrides -isnot [Collections.IDictionary] -or -not $Rule.overrides.Count) { throw 'Invalid explicit overrides.' }
        foreach ($Field in $Rule.overrides.Keys) {
            Assert-String $Field $script:FieldPattern 'override field'
            if ($Rule.overrides[$Field] -isnot [string] -or $Rule.overrides[$Field] -cnotin $Ids) {
                throw 'An override must refer to a selected source.'
            }
        }
    }
    elseif ($Rule.Contains('conflict') -and $Rule.conflict -ceq 'explicit-override') { throw 'Explicit override requires at least one field mapping.' }
}

function Assert-GovernanceConfig {
    param([Parameter(Mandatory)]$Config)
    $Fields = @('schemaVersion', 'scope', 'defaults', 'sources', 'modules')
    Assert-Object $Config $Fields $Fields 'configuration'
    if (($Config.schemaVersion -isnot [int] -and $Config.schemaVersion -isnot [long]) -or $Config.schemaVersion -ne 1) {
        throw 'Unsupported schemaVersion. Expected integer 1.'
    }
    if ($Config.scope -isnot [array] -or $Config.scope.Count -gt 100) { throw 'Scope must be an array of up to 100 repositories or organization/* entries.' }
    foreach ($Scope in $Config.scope) {
        if ($Scope -isnot [string] -or ($Scope -notmatch $script:RepositoryPattern -and $Scope -notmatch '^[A-Za-z0-9][A-Za-z0-9-]{0,38}/\*\z')) {
            throw 'Invalid repository or organization scope.'
        }
    }
    if ($Config.sources -isnot [Collections.IDictionary] -or $Config.sources.Count -gt 32) { throw 'Expected an object of up to 32 user sources.' }
    foreach ($Id in $Config.sources.Keys) {
        Assert-String $Id $script:IdPattern 'source ID'
        if ($Id -ceq 'forgottenlab') { throw 'The forgottenlab source ID is reserved.' }
        $Source = $Config.sources[$Id]
        Assert-Object $Source @('repository','ref','paths','snapshot') @('repository','ref','paths') 'source'
        Assert-String $Source.repository $script:RepositoryPattern 'GitHub repository'
        Assert-Object $Source.ref @('strategy','value') @('strategy','value') 'ref'
        Assert-String $Source.ref.strategy '^(?:follow|pin|snapshot)\z' 'ref strategy'
        Assert-GovernanceRef $Source.ref.strategy $Source.ref.value
        Assert-Object $Source.paths $script:Modules @() 'module paths'
        if (-not $Source.paths.Count) { throw 'A source needs at least one module path.' }
        foreach ($Path in $Source.paths.Values) { Assert-RelativePath $Path }
        if ($Source.ref.strategy -ceq 'snapshot') {
            if (-not $Source.Contains('snapshot')) { throw 'Snapshot approval is required.' }
            Assert-Object $Source.snapshot @('approved','files') @('approved','files') 'snapshot'
            if ($Source.snapshot.approved -isnot [bool] -or -not $Source.snapshot.approved) { throw 'Snapshot must be explicitly approved.' }
            Assert-Object $Source.snapshot.files @($Source.paths.Keys) @($Source.paths.Keys) 'snapshot files'
            foreach ($File in $Source.snapshot.files.Values) {
                Assert-Object $File @('path','sha256') @('path','sha256') 'snapshot file'
                Assert-RelativePath $File.path
                Assert-String $File.sha256 '^[a-fA-F0-9]{64}\z' 'snapshot SHA-256'
            }
        }
        elseif ($Source.Contains('snapshot')) { throw 'Snapshot data is allowed only for a Snapshot source.' }
    }
    Assert-Object $Config.modules $script:Modules @() 'modules'
    Assert-Rule $Config.defaults $Config.sources
    foreach ($Rule in $Config.modules.Values) { Assert-Rule $Rule $Config.sources }
    if (-not $Config.scope.Count -and ($Config.defaults.mode -ne 'disabled' -or $Config.modules.Count -or $Config.sources.Count)) {
        throw 'A configured profile requires a target scope.'
    }
}

function Read-GovernanceConfig {
    param([Parameter(Mandatory)][string]$Path)
    $Path = Get-GovernanceLocalPath -Path $Path
    $Config = ConvertFrom-GovernanceJson (Get-GovernanceText $Path)
    if ($null -eq $Config) { throw 'Configuration must be an object.' }
    Assert-GovernanceConfig $Config
    $Config
}

function New-GovernanceConfig {
    [ordered]@{ schemaVersion = 1; scope = @(); defaults = [ordered]@{ mode = 'disabled' }; sources = [ordered]@{}; modules = [ordered]@{} }
}

function Get-RuleFields([string]$Text) {
    $Data = ConvertFrom-GovernanceJson $Text
    Assert-Object $Data @('rules') @('rules') 'structured rules'
    if ($Data.rules -isnot [Collections.IDictionary]) { throw 'Structured rules must be an object.' }
    foreach ($Field in $Data.rules.Keys) {
        Assert-String $Field $script:FieldPattern 'rule ID'
        $Value = $Data.rules[$Field]
        if ($Value -isnot [string] -and $Value -isnot [bool] -and $Value -isnot [long] -and $Value -isnot [int] -and
            ($Value -isnot [double] -or -not [double]::IsFinite($Value))) { throw 'Structured rule values must be scalar strings, booleans, or finite numbers.' }
    }
    $Data.rules
}

function Resolve-RuleFields([object[]]$Sources, $Rule) {
    $Fields = [Collections.Generic.Dictionary[string, object]]::new([StringComparer]::Ordinal)
    foreach ($Item in $Sources) {
        if ($null -eq $Item.fields) { continue }
        foreach ($Field in $Item.fields.Keys) {
            if (-not $Fields.ContainsKey($Field)) { $Fields[$Field] = [Collections.Generic.List[object]]::new() }
            $Fields[$Field].Add([pscustomobject]@{ sourceIds = @($Item.sourceIds); value = $Item.fields[$Field] })
        }
    }
    $Policy = if ($Rule.Contains('conflict')) { $Rule.conflict } else { 'ask' }
    if ($Policy -eq 'explicit-override') {
        foreach ($Field in $Rule.overrides.Keys) {
            if (-not $Fields.ContainsKey($Field)) { $Fields[$Field] = [Collections.Generic.List[object]]::new() }
        }
    }
    $Keys = [string[]]@($Fields.Keys)
    [Array]::Sort($Keys, [StringComparer]::Ordinal)
    foreach ($Field in $Keys) {
        $Candidates = @($Fields[$Field].ToArray())
        if ($Policy -eq 'explicit-override' -and $Field -cin $Rule.overrides.Keys) {
            $SourceId = $Rule.overrides[$Field]
            $Winner = $Candidates | Where-Object { $SourceId -cin $_.sourceIds }
            $Source = $Sources | Where-Object { $SourceId -cin $_.sourceIds }
            $Status = 'needs-review'
            $Reason = $null
            $Value = $null
            if ($null -ne $Winner) {
                $Status = 'resolved'
                $Value = $Winner.value
            }
            elseif ($Source.status -eq 'unavailable') { $Reason = 'override-source-unavailable' }
            elseif ($Source.status -ne 'read') {
                $Status = 'not-read'
                $Reason = 'override-source-not-read'
            }
            else { $Reason = 'override-field-missing' }
            [pscustomobject]@{
                id = $Field; status = $Status; value = $Value; candidates = $Candidates
                overrideSourceId = $SourceId; reason = $Reason
            }
            continue
        }
        $Choices = @($Candidates | ForEach-Object { ConvertTo-Json -InputObject $_.value -Compress } | Select-Object -Unique)
        $Winners = $Candidates
        if ($Choices.Count -gt 1) {
            $Winners = @(switch ($Policy) {
                'prefer-custom' { $Candidates | Where-Object { @($_.sourceIds | Where-Object { $_ -cne 'forgottenlab' }).Count } }
                'prefer-builtin' { $Candidates | Where-Object { 'forgottenlab' -cin $_.sourceIds } }
            })
        }
        $Values = @($Winners | ForEach-Object { ConvertTo-Json -InputObject $_.value -Compress } | Select-Object -Unique)
        $Ready = $Values.Count -eq 1
        [pscustomobject]@{
            id = $Field
            status = if ($Ready) { 'resolved' } else { 'needs-review' }
            value = if ($Ready) { $Winners[0].value } else { $null }
            candidates = $Candidates
        }
    }
}

function Resolve-GovernanceConfig {
    [CmdletBinding()]
    param(
        [AllowNull()][Collections.IDictionary]$Config,
        [Parameter(Mandatory)][string]$TargetRepository,
        [ValidateSet('git','issue','pullRequest','documentation','release','licensing')][string[]]$Module = $script:Modules,
        [string]$ConfigDirectory,
        [scriptblock]$ResolveRevision,
        [scriptblock]$ReadSource, # Returns the original file as a single byte[].
        [string[]]$AllowedRepository,
        [switch]$ReadSnapshots,
        [switch]$IncludeContent
    )
    Assert-String $TargetRepository $script:RepositoryPattern 'target repository'
    if ($null -ne $Config) { Assert-GovernanceConfig $Config }
    $Adoption = if ($null -eq $Config -or -not $Config.scope.Count) { 'unconfigured' }
        elseif ($TargetRepository -notin $Config.scope -and (($TargetRepository -split '/')[0] + '/*') -notin $Config.scope) { 'out-of-scope' }
        else { 'configured' }
    $Revisions = [Collections.Generic.Dictionary[string, object]]::new([StringComparer]::Ordinal)
    $Reads = [Collections.Generic.Dictionary[string, object]]::new([StringComparer]::Ordinal)
    $Results = foreach ($Name in $Module | Select-Object -Unique) {
        $Name = $script:Modules.Where({ $_ -eq $Name })[0]
        $Details = [ordered]@{
            module = $Name; mode = $null; conflict = $null; overrides = $null; status = $Adoption
            sources = @(); fieldDecisions = @(); needsTextReview = $false; applied = $false
        }
        if ($Adoption -ne 'configured') { [pscustomobject]$Details; continue }
        $Rule = if ($Config.modules.Contains($Name)) { $Config.modules[$Name] } else { $Config.defaults }
        $Details.mode = $Rule.mode
        if ($Rule.mode -ceq 'disabled') { $Details.status = 'disabled'; [pscustomobject]$Details; continue }
        $Details.conflict = if ($Rule.Contains('conflict')) { $Rule.conflict } else { 'ask' }
        if ($Rule.Contains('overrides')) { $Details.overrides = $Rule.overrides }
        $Ids = if ($Rule.mode -ceq 'builtin') { 'forgottenlab' } else { $Rule.sources }
        $Seen = [Collections.Generic.Dictionary[string, object]]::new([StringComparer]::Ordinal)
        $ReadTexts = [Collections.Generic.HashSet[string]]::new([StringComparer]::Ordinal)
        $Details.sources = @(foreach ($Id in $Ids | Select-Object -Unique) {
            $Source = if ($Id -ceq 'forgottenlab') { $script:Builtin } else { $Config.sources[$Id] }
            $Repo = $Source.repository.ToLowerInvariant()
            $Strategy = $Source.ref.strategy
            $Ref = $Source.ref.value
            $Path = $Source.paths[$Name]
            $Item = [ordered]@{
                sourceIds = [Collections.Generic.List[string]]::new()
                references = [Collections.Generic.List[object]]::new()
                repository = $Repo; strategy = $Strategy; requestedRef = $Ref
                revision = $null; path = $Path; sections = $null; conditionalCheckSections = $null; status = 'configured'
                reason = $null; sha256 = $null; fields = $null
            }
            $Item.sourceIds.Add($Id)
            $Item.references.Add([pscustomobject]@{ id = $Id; strategy = $Strategy; ref = $Ref })
            if ($Id -ceq 'forgottenlab' -and $script:BuiltinSections.ContainsKey($Name)) {
                $Item.sections = $script:BuiltinSections[$Name]
                $Item.conditionalCheckSections = '7'
            }
            if (-not $Path) { $Item.status = 'unavailable'; $Item.reason = 'module-path-missing'; [pscustomobject]$Item; continue }
            if ($Strategy -ne 'snapshot' -and $PSBoundParameters.ContainsKey('AllowedRepository') -and $Repo -notin $AllowedRepository) {
                $Item.status = 'unavailable'; $Item.reason = 'source-not-authorized'; [pscustomobject]$Item; continue
            }

            if ($Strategy -eq 'snapshot') { $Item.revision = $Ref.ToLowerInvariant() }
            elseif ($ResolveRevision) {
                $Key = "$Repo|$Strategy|$Ref"
                if (-not $Revisions.ContainsKey($Key)) {
                    try {
                        $Revision = & $ResolveRevision $Repo $Strategy $Ref
                        Assert-String $Revision $script:ShaPattern 'resolved commit'
                        if ($Strategy -eq 'pin' -and $Revision -ne $Ref) { throw 'Pin mismatch.' }
                        $Revisions[$Key] = $Revision.ToLowerInvariant()
                    }
                    catch { $Revisions[$Key] = $null }
                }
                $Item.revision = $Revisions[$Key]
                if (-not $Item.revision) { $Item.status = 'unavailable'; $Item.reason = 'revision-unverified'; [pscustomobject]$Item; continue }
            }
            if (-not $Item.revision) { [pscustomobject]$Item; continue }
            $Item.status = 'resolved'
            $Identity = "$Repo|$($Item.revision)|$Path"
            $Snapshot = $null
            if ($Strategy -eq 'snapshot') {
                $Snapshot = $Source.snapshot.files[$Name]
                # A snapshot has independent approval and must verify its own bytes.
                $Identity += "|snapshot|$($Snapshot.path)|$($Snapshot.sha256.ToLowerInvariant())"
            }
            if ($Seen.ContainsKey($Identity)) {
                $Seen[$Identity].sourceIds.Add($Id)
                $Seen[$Identity].references.Add($Item.references[0])
                if ($Item.sections) {
                    $Seen[$Identity].sections = $Item.sections
                    $Seen[$Identity].conditionalCheckSections = $Item.conditionalCheckSections
                }
                continue
            }
            $Seen[$Identity] = $Item
            if (($Strategy -eq 'snapshot' -and $ReadSnapshots) -or ($Strategy -ne 'snapshot' -and $ReadSource)) {
                if (-not $Reads.ContainsKey($Identity)) {
                    try {
                        if ($Snapshot) {
                            if (-not $ConfigDirectory) { throw 'Snapshot base directory required.' }
                            $File = Get-GovernanceLocalPath -Path (Join-Path $ConfigDirectory $Snapshot.path)
                            if ((Get-Item -LiteralPath $File).Length -gt 1048576) { throw 'Snapshot exceeds size limit.' }
                            $Bytes = [IO.File]::ReadAllBytes($File)
                        }
                        else { $Bytes = & $ReadSource $Repo $Item.revision $Path }
                        if ($Bytes -isnot [byte[]] -or $Bytes.Length -gt 1048576) { throw 'Invalid source response.' }
                        $Digest = [Convert]::ToHexString([Security.Cryptography.SHA256]::HashData($Bytes)).ToLowerInvariant()
                        if ($Snapshot -and $Digest -ne $Snapshot.sha256) { throw 'Snapshot checksum mismatch.' }
                        $Body = $script:Utf8.GetString($Bytes).TrimStart([char]0xFEFF)
                        $Fields = if ($Path.EndsWith('.json', [StringComparison]::Ordinal)) { Get-RuleFields $Body } else { $null }
                        $Reads[$Identity] = @{ body = $Body; digest = $Digest; fields = $Fields }
                    }
                    catch { $Reads[$Identity] = $null }
                }
                $Content = $Reads[$Identity]
                if ($null -eq $Content) { $Item.status = 'unavailable'; $Item.reason = 'file-unavailable-or-invalid' }
                else {
                    $Item.status = 'read'
                    $Item.sha256 = $Content.digest
                    $Item.fields = $Content.fields
                    $null = $ReadTexts.Add($Content.body)
                    if ($IncludeContent) { $Item.content = $Content.body }
                }
            }
            [pscustomobject]$Item
        })
        $Read = @($Details.sources | Where-Object status -eq 'read')
        $Details.fieldDecisions = @(Resolve-RuleFields $Details.sources $Rule)
        $Details.needsTextReview = $Read.Count -gt 1 -and
            @($Read | Where-Object { $null -eq $_.fields }).Count -gt 0 -and $ReadTexts.Count -gt 1
        $Details.status = if ($Details.needsTextReview -or @($Details.fieldDecisions | Where-Object status -eq 'needs-review').Count) { 'needs-review' }
            elseif (@($Details.sources | Where-Object status -eq 'unavailable').Count) {
                if ($Read.Count) { 'partial' } else { 'unavailable' }
            }
            elseif ($Read.Count -eq $Details.sources.Count) { 'ready' }
            elseif (@($Details.sources | Where-Object status -eq 'configured').Count) { 'configured' }
            else { 'resolved' }
        [pscustomobject]$Details
    }
    [pscustomobject]@{ target = $TargetRepository; adoption = $Adoption; modules = @($Results); applied = $false }
}

function Resolve-GovernanceGitHubRevision {
    param([string]$Repository, [string]$Strategy, [string]$Ref)
    Assert-String $Repository $script:RepositoryPattern 'GitHub repository'
    if ($Strategy -ceq 'follow') {
        Assert-GovernanceRef $Strategy $Ref
        $Path = 'git/ref/heads/' + (($Ref -split '/' | ForEach-Object { [uri]::EscapeDataString($_) }) -join '/')
        $Result = Invoke-RestMethod -TimeoutSec 15 -MaximumRedirection 0 -Uri "https://api.github.com/repos/$Repository/$Path"
        if ($Result.ref -cne "refs/heads/$Ref" -or $Result.object.type -cne 'commit') { throw 'GitHub did not return the requested branch commit.' }
        $Result.object.sha
    }
    elseif ($Strategy -ceq 'pin') {
        Assert-String $Ref $script:ShaPattern 'immutable commit SHA'
        $Result = Invoke-RestMethod -TimeoutSec 15 -MaximumRedirection 0 -Uri "https://api.github.com/repos/$Repository/commits/$Ref"
        $Result.sha
    }
    else { throw 'The GitHub reader accepts Follow and Pin sources.' }
}

function Read-GovernanceGitHubFile {
    param([string]$Repository, [string]$Revision, [string]$Path)
    Assert-String $Repository $script:RepositoryPattern 'GitHub repository'
    Assert-String $Revision $script:ShaPattern 'immutable commit SHA'
    Assert-RelativePath $Path
    # Walk tree objects so a symlink or submodule cannot become a file read.
    $Tree = $Revision
    $Segments = $Path -split '/'
    for ($Index = 0; $Index -lt $Segments.Count; $Index++) {
        $Listing = Invoke-RestMethod -TimeoutSec 15 -MaximumRedirection 0 -Uri "https://api.github.com/repos/$Repository/git/trees/$Tree"
        $Entry = @($Listing.tree | Where-Object path -CEQ $Segments[$Index])
        if ($Listing.truncated -or $Entry.Count -ne 1) { throw 'Repository path could not be verified.' }
        Assert-String $Entry[0].sha $script:ShaPattern 'Git object SHA'
        $Tree = $Entry[0].sha
        if ($Index -lt $Segments.Count - 1) {
            if ($Entry[0].mode -cne '040000' -or $Entry[0].type -cne 'tree') { throw 'Expected a repository directory.' }
        }
        elseif ($Entry[0].mode -cnotin @('100644','100755') -or $Entry[0].type -cne 'blob' -or $Entry[0].size -gt 1048576) {
            throw 'Expected a regular rule file up to 1 MiB.'
        }
    }
    $Blob = Invoke-RestMethod -TimeoutSec 15 -MaximumRedirection 0 -Uri "https://api.github.com/repos/$Repository/git/blobs/$Tree"
    if ($Blob.sha -cne $Tree -or $Blob.encoding -cne 'base64' -or $Blob.size -gt 1048576) { throw 'Invalid GitHub rule file.' }
    $Bytes = [Convert]::FromBase64String($Blob.content)
    if ($Bytes.Length -ne $Blob.size) { throw 'GitHub blob size mismatch.' }
    return ,$Bytes
}

function Resolve-GovernanceTask {
    [CmdletBinding(DefaultParameterSetName = 'Default')]
    param(
        [string]$Repository,
        [string]$PullRequestBase,
        [ValidateSet('git','issue','pullRequest','documentation','release','licensing')][string[]]$Module = @(),
        [Parameter(Mandatory, ParameterSetName = 'Local')][string]$ConfigPath,
        [Parameter(Mandatory, ParameterSetName = 'GitHub')][string]$ConfigRepository,
        [Parameter(Mandatory, ParameterSetName = 'GitHub')][ValidateSet('follow','pin', IgnoreCase = $false)][string]$ConfigStrategy,
        [Parameter(Mandatory, ParameterSetName = 'GitHub')][string]$ConfigRef,
        [Parameter(Mandatory, ParameterSetName = 'GitHub')][string]$ConfigPathInRepository,
        [string[]]$AllowedGitHubRepository = @(),
        [scriptblock]$ResolveRevision = { Resolve-GovernanceGitHubRevision @args },
        [scriptblock]$ReadSource = { Read-GovernanceGitHubFile @args },
        [switch]$ReadSnapshots,
        [switch]$IncludeContent,
        [switch]$NoPrivateDefault
    )
    $Target = if ($PSBoundParameters.ContainsKey('PullRequestBase')) { $PullRequestBase } else { $Repository }
    $Evidence = [ordered]@{
        kind = $null; status = 'not-declared'; reason = $null; repository = $null; strategy = $null
        requestedRef = $null; revision = $null; path = $null; sha256 = $null; read = $false; validated = $false
    }
    $Result = [pscustomobject]@{ target = $Target; status = 'not-applicable'; configuration = [pscustomobject]$Evidence; rules = $null; applied = $false }
    if (-not $Module.Count) { return $Result }
    Assert-String $Target $script:RepositoryPattern 'verified target repository'
    foreach ($Repo in $AllowedGitHubRepository) { Assert-String $Repo $script:RepositoryPattern 'authorized GitHub repository' }

    # A GitHub configuration and selected rules may use the same branch. Resolve it once per task.
    $Revisions = [Collections.Generic.Dictionary[string, string]]::new([StringComparer]::Ordinal)
    $ResolveOnce = {
        param($Repo, $Strategy, $Ref)
        $Key = "$Repo|$Strategy|$Ref"
        if (-not $Revisions.ContainsKey($Key)) {
            $Revisions[$Key] = & $ResolveRevision $Repo $Strategy $Ref
        }
        $Revisions[$Key]
    }.GetNewClosure()
    $Config = $null
    $Directory = $null
    if ($PSCmdlet.ParameterSetName -eq 'Default') {
        if (-not $NoPrivateDefault -and $Target.StartsWith('forgottenlab/', [StringComparison]::OrdinalIgnoreCase)) {
            $Config = New-GovernanceConfig
            $Config.scope = @('forgottenlab/*')
            $Config.defaults.mode = 'builtin'
            $Evidence.kind = 'private-default'
        }
    }
    else {
        $Evidence.kind = $PSCmdlet.ParameterSetName.ToLowerInvariant()
        $Evidence.status = 'configured'
        $Bytes = $null
        try {
            if ($Evidence.kind -eq 'github') {
                $Evidence.repository = $ConfigRepository.ToLowerInvariant()
                $Evidence.strategy = $ConfigStrategy
                $Evidence.requestedRef = $ConfigRef
                $Evidence.path = $ConfigPathInRepository
                Assert-String $ConfigRepository $script:RepositoryPattern 'configuration repository'
                Assert-GovernanceRef $ConfigStrategy $ConfigRef
                Assert-RelativePath $ConfigPathInRepository
                if (-not $ConfigPathInRepository.EndsWith('.json', [StringComparison]::Ordinal)) { throw 'Expected a JSON configuration path.' }
            }
            else { $Evidence.path = $ConfigPath }
        }
        catch { $Evidence.status = 'invalid'; $Evidence.reason = 'invalid-config-location' }

        if ($Evidence.status -eq 'configured') {
            try {
                if ($Evidence.kind -eq 'local') {
                    $Path = Get-GovernanceLocalPath -Path $ConfigPath
                    if ((Get-Item -LiteralPath $Path).Length -gt 1048576) { throw 'Configuration exceeds the size limit.' }
                    $Bytes = [IO.File]::ReadAllBytes($Path)
                    $Directory = [IO.Path]::GetDirectoryName($Path)
                }
                elseif ($ConfigRepository -notin $AllowedGitHubRepository) { $Evidence.reason = 'config-source-not-authorized' }
                else {
                    $Sha = & $ResolveOnce $Evidence.repository $ConfigStrategy $ConfigRef
                    Assert-String $Sha $script:ShaPattern 'resolved commit'
                    if ($ConfigStrategy -ceq 'pin' -and $Sha -ne $ConfigRef) { throw 'Pin mismatch.' }
                    $Evidence.revision = $Sha.ToLowerInvariant()
                    $Bytes = & $ReadSource $Evidence.repository $Evidence.revision $ConfigPathInRepository
                }
            }
            catch { $Evidence.reason = 'config-source-unavailable' }
            if ($Bytes -isnot [byte[]] -or $Bytes.Length -gt 1048576) {
                $Evidence.status = 'unavailable'
                if (-not $Evidence.reason) { $Evidence.reason = 'config-source-unavailable' }
            }
            else {
                $Evidence.read = $true
                $Evidence.sha256 = [Convert]::ToHexString([Security.Cryptography.SHA256]::HashData($Bytes)).ToLowerInvariant()
                try {
                    $Config = ConvertFrom-GovernanceJson ($script:Utf8.GetString($Bytes).TrimStart([char]0xFEFF))
                    Assert-GovernanceConfig $Config
                    $Evidence.validated = $true
                    $Evidence.status = 'validated'
                }
                catch { $Evidence.status = 'invalid'; $Evidence.reason = 'invalid-config-content' }
            }
        }
        if (-not $Evidence.validated) {
            $Result.status = $Evidence.status
            $Result.configuration = [pscustomobject]$Evidence
            return $Result
        }
    }

    $Options = @{
        Config = $Config; TargetRepository = $Target; Module = $Module
        ConfigDirectory = $Directory; ReadSnapshots = ($ReadSnapshots -and $null -ne $Directory)
        IncludeContent = $IncludeContent
    }
    if ($PSBoundParameters.ContainsKey('AllowedGitHubRepository')) {
        $Options.AllowedRepository = $AllowedGitHubRepository
        if ($AllowedGitHubRepository.Count) {
            $Options.ResolveRevision = $ResolveOnce
            $ReadRule = $ReadSource
            if ($Evidence.kind -eq 'github') {
                $ConfigFile = "$($Evidence.repository)|$($Evidence.revision)|$($Evidence.path)"
                $ReadRule = {
                    param($Repo, $Sha, $Path)
                    if ("$Repo|$Sha|$Path" -ceq $ConfigFile) { return ,$Bytes }
                    & $ReadSource $Repo $Sha $Path
                }.GetNewClosure()
            }
            $Options.ReadSource = $ReadRule
        }
    }
    $Result.configuration = [pscustomobject]$Evidence
    $Result.rules = Resolve-GovernanceConfig @Options
    $Result.status = $Result.rules.adoption
    $Result
}

Export-ModuleMember -Function Get-GovernanceLocalPath, New-GovernanceConfig, Read-GovernanceConfig, Assert-GovernanceConfig,
    Resolve-GovernanceConfig, Resolve-GovernanceGitHubRevision, Read-GovernanceGitHubFile, Resolve-GovernanceTask
