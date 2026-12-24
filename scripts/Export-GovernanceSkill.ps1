#Requires -Version 7.2
[CmdletBinding(SupportsShouldProcess = $true)]
param(
    [Parameter(Mandatory)] [ValidateSet('ChatGPTPlugin', 'CodexSkill')] [string]$Target,
    [Parameter(Mandatory)] [ValidateNotNullOrEmpty()] [string]$OutputDirectory
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
$RepoRoot = Split-Path -Parent $PSScriptRoot
$SkillName = 'forgottenlab-engineering'
$PackageName = 'forgottenlab-governance'
$Utf8 = [Text.UTF8Encoding]::new($false, $true)

function Get-PlainPathItem([string]$Path) {
    # Inspect ancestors before reading entries so links are never traversed.
    $Parent = [IO.Path]::GetDirectoryName($Path)
    if ($Parent) {
        $ParentItem = Get-PlainPathItem $Parent
        if ($null -eq $ParentItem -or -not $ParentItem.PSIsContainer) { throw 'An output or source parent is missing or is not a directory.' }
    }
    $Item = Get-Item -LiteralPath $Path -Force -ErrorAction SilentlyContinue
    if ($null -ne $Item -and ($Item.Attributes -band [IO.FileAttributes]::ReparsePoint)) {
        throw 'Reparse points are forbidden in source and output paths.'
    }
    $Item
}

function Assert-Inventory([string]$Root, [string[]]$Paths) {
    $Item = Get-PlainPathItem $Root
    if ($null -eq $Item -or -not $Item.PSIsContainer) { throw 'Expected a source or output directory.' }
    $Groups = $Paths | Group-Object -CaseSensitive { ($_ -split '/', 2)[0] }
    $Entries = @(Get-ChildItem -LiteralPath $Root -Force)
    if ($Entries.Count -ne @($Groups).Count) { throw 'Unexpected or missing source or output entries.' }
    foreach ($Group in $Groups) {
        $Entry = $Entries | Where-Object Name -CEQ $Group.Name
        if ($null -eq $Entry -or ($Entry.Attributes -band [IO.FileAttributes]::ReparsePoint)) {
            throw 'Unexpected name or reparse point in source or output.'
        }
        $Children = @($Group.Group | Where-Object { $_.Contains('/') } | ForEach-Object { ($_ -split '/', 2)[1] })
        if ($Children.Count -gt 0) {
            Assert-Inventory $Entry.FullName $Children
        }
        elseif ($Entry.PSIsContainer) { throw 'Expected a regular file in source or output.' }
    }
}

function Assert-JsonFields([System.Text.Json.JsonElement]$Object, [string[]]$Fields) {
    if ($Object.ValueKind -ne 'Object') { throw 'Expected a plugin metadata object.' }
    $Names = @($Object.EnumerateObject() | ForEach-Object { $_.Name })
    if ($Names.Count -ne $Fields.Count -or @($Fields | Where-Object { $_ -cnotin $Names }).Count) {
        throw 'Unexpected, missing, or duplicate plugin metadata fields.'
    }
}

function Get-Sha256([byte[]]$Bytes) {
    [Convert]::ToHexString([Security.Cryptography.SHA256]::HashData($Bytes)).ToLowerInvariant()
}

function Assert-PublicText([string]$Text) {
    $Patterns = @(
        '(?i)[\w.+-]+@[\w.-]+\.[a-z]{2,}|https?://[^\s/@]+@',
        '(?i)\b[a-z]:[\\/]|(?<![\w:/])/(?:home|Users|root|mnt|tmp|etc)/',
        # Require a server and share so standalone escapes in the JSON Schema are not mistaken for UNC paths.
        '(?i)\\{2,}(?:\?\\+UNC\\+)?\w[\w.-]*\\+[\w$.-]',
        '(?i)\b[0-9a-f]{8}(?:-[0-9a-f]{4}){3}-[0-9a-f]{12}\b',
        '(?i)\b(?:user|acct|account|org|workspace)[_-][a-z0-9]{8,}\b',
        '(?im)\b(?:password|token|api[_-]?key|secret|cookie|account[_-]?id)\s*[:=]\s*\S+',
        '\{\{[^{}]+\}\}'
    )
    foreach ($Pattern in $Patterns) {
        if ($Text -match $Pattern) { throw 'Export contains a private value, credential, or unresolved placeholder.' }
    }
    & (Join-Path $PSScriptRoot 'Test-PublicSafety.ps1') -Content $Text 6>$null
}

# Accept a local filesystem path with an existing parent. The destination itself is a bundle.
if ($OutputDirectory -match '^[\\/]{2}|(^|[\\/])\.\.([\\/]|$)|[:].*[:]') {
    throw 'Use a local output directory without traversal or alternate streams.'
}
$Provider = $null
$Drive = $null
$Output = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath(
    $OutputDirectory, [ref]$Provider, [ref]$Drive
)
$Output = [IO.Path]::TrimEndingDirectorySeparator([IO.Path]::GetFullPath($Output))
$RelativeToRepo = [IO.Path]::GetRelativePath($RepoRoot, $Output)
if ($Provider.Name -ne 'FileSystem' -or -not [IO.Path]::GetDirectoryName($Output) -or
    ($RelativeToRepo -notmatch '^\.\.([\\/]|$)' -and -not [IO.Path]::IsPathRooted($RelativeToRepo)) -or
    $Output -match '(?i)[\\/](?:\.git|\.agents|skills|\.codex[\\/]plugins)(?:[\\/]|$)') {
    throw 'Choose an output directory outside the repository and skill or plugin discovery roots.'
}
if ($Output -match '^[\\/]{2}|[\\/][^\\/]*[. ](?:[\\/]|$)|[\\/]((?i:CON|PRN|AUX|NUL|COM[1-9]|LPT[1-9]))(?:[.]|[\\/]|$)') {
    throw 'Output path contains an unsafe filesystem name.'
}
$Existing = Get-PlainPathItem $Output

$Resources = [ordered]@{
    'references/governance-config.schema.json' = 'schemas/governance-config.schema.json'
    'references/runtime.md' = "skills/$SkillName/references/runtime.md"
}
if ($Target -eq 'CodexSkill') { $Resources['scripts/GovernanceConfig.psm1'] = 'scripts/GovernanceConfig.psm1' }
$SourcePaths = @(
    "plugins/$PackageName/assets/mark.svg",
    "plugins/$PackageName/plugin.json",
    "skills/$SkillName/SKILL.md",
    "skills/$SkillName/agents/openai.yaml"
) + @($Resources.Values)
Assert-Inventory (Join-Path $RepoRoot "plugins/$PackageName") @('assets/mark.svg', 'plugin.json')
Assert-Inventory (Join-Path $RepoRoot "skills/$SkillName") @('SKILL.md', 'agents/openai.yaml', 'references/runtime.md')
$InputHashes = [ordered]@{}
$Text = @{}
foreach ($Path in $SourcePaths) {
    $Item = Get-PlainPathItem (Join-Path $RepoRoot $Path)
    if ($null -eq $Item -or $Item.PSIsContainer) { throw 'Expected an allowlisted regular source file.' }
    $Bytes = [IO.File]::ReadAllBytes($Item.FullName)
    $InputHashes[$Path] = Get-Sha256 $Bytes
    $Text[$Path] = $Utf8.GetString($Bytes).TrimStart([char]0xFEFF) -replace '\r\n?', [string][char]10
    Assert-PublicText $Text[$Path]
}

$PluginJson = $Text["plugins/$PackageName/plugin.json"]
try { $Json = [System.Text.Json.JsonDocument]::Parse($PluginJson) }
catch { throw 'Invalid plugin JSON.' }
try {
    $Root = $Json.RootElement
    Assert-JsonFields $Root @('$schema', 'name', 'version', 'description', 'author', 'extensions')
    $Author = $Root.GetProperty('author')
    Assert-JsonFields $Author @('name')
    $Extensions = $Root.GetProperty('extensions')
    Assert-JsonFields $Extensions @('com.openai')
    $OpenAI = $Extensions.GetProperty('com.openai')
    Assert-JsonFields $OpenAI @('interface')
    $Interface = $OpenAI.GetProperty('interface')
    Assert-JsonFields $Interface @('displayName', 'shortDescription', 'longDescription', 'developerName',
        'category', 'capabilities', 'defaultPrompt', 'logo', 'composerIcon')
    foreach ($Object in @($Root, $Author, $Interface)) {
        foreach ($Field in $Object.EnumerateObject()) {
            if ($Field.Name -cin @('author', 'extensions', 'capabilities', 'defaultPrompt')) { continue }
            if ($Field.Value.ValueKind -ne 'String' -or [string]::IsNullOrWhiteSpace($Field.Value.GetString())) {
                throw 'Invalid plugin metadata string.'
            }
            Assert-PublicText $Field.Value.GetString()
        }
    }
    $Prompts = $Interface.GetProperty('defaultPrompt')
    $Capabilities = $Interface.GetProperty('capabilities')
    if ($Prompts.ValueKind -ne 'Array' -or $Prompts.GetArrayLength() -notin (1..3) -or
        $Capabilities.ValueKind -ne 'Array' -or $Capabilities.GetArrayLength() -ne 0) {
        throw 'Invalid prompt list or unexpected plugin capabilities.'
    }
    foreach ($Prompt in $Prompts.EnumerateArray()) {
        if ($Prompt.ValueKind -ne 'String' -or [string]::IsNullOrWhiteSpace($Prompt.GetString()) -or $Prompt.GetString().Length -gt 128) {
            throw 'Invalid plugin starter prompt.'
        }
        Assert-PublicText $Prompt.GetString()
    }
    $Version = $Root.GetProperty('version').GetString()
    if ($Root.GetProperty('$schema').GetString() -cne 'https://agent-plugins.org/schemas/1.0.0/plugin.schema.json' -or
        $Root.GetProperty('name').GetString() -cne $PackageName -or
        $Version -cnotmatch '^(?:0|[1-9][0-9]*)\.(?:0|[1-9][0-9]*)\.(?:0|[1-9][0-9]*)(?:-[a-z][a-z0-9]*(?:\.(?:0|[1-9][0-9]*))?)?$' -or
        $Interface.GetProperty('logo').GetString() -cne './assets/mark.svg' -or
        $Interface.GetProperty('composerIcon').GetString() -cne './assets/mark.svg') {
        throw 'Invalid plugin identity, version, schema, or icon reference.'
    }
}
finally { $Json.Dispose() }

$Mark = $Text["plugins/$PackageName/assets/mark.svg"]
# This package uses only a rectangle and paths. Validate parsed attributes as well as tags.
if ($Mark -match '<[!?]') { throw 'Unexpected SVG declaration or processing instruction.' }
try { [xml]$Svg = $Mark }
catch { throw 'Invalid SVG.' }
$SvgRoot = $Svg.DocumentElement
if ($SvgRoot.Name -cne 'svg' -or $SvgRoot.NamespaceURI -cne 'http://www.w3.org/2000/svg' -or
    $SvgRoot.width -cne '128' -or $SvgRoot.height -cne '128' -or $SvgRoot.viewBox -cne '0 0 128 128') {
    throw 'Expected a 128 by 128 SVG with a matching viewBox.'
}
$SvgFields = @{
    svg = @('xmlns', 'width', 'height', 'viewBox')
    rect = @('x', 'y', 'width', 'height', 'rx', 'fill')
    path = @('d', 'fill', 'stroke', 'stroke-width', 'stroke-linejoin', 'stroke-linecap')
}
foreach ($Element in $Svg.SelectNodes('//*')) {
    if ($Element.NamespaceURI -cne $SvgRoot.NamespaceURI -or $Element.Name -cnotin $SvgFields.Keys -or
        ($Element -ne $SvgRoot -and $Element.ParentNode -ne $SvgRoot)) { throw 'Unexpected SVG element.' }
    foreach ($Attribute in $Element.Attributes) {
        if ($Attribute.Name -cnotin $SvgFields[$Element.Name] -or $Attribute.Value -match '(?i)url\s*\(|[\x00-\x1f]') {
            throw 'Unexpected SVG attribute or external reference.'
        }
        if ($Attribute.Name -cin @('fill','stroke') -and $Attribute.Value -cnotmatch '^(?:none|#[0-9A-Fa-f]{6})$') {
            throw 'Unexpected SVG paint value.'
        }
        if ($Attribute.Name -ceq 'd' -and $Attribute.Value -cnotmatch '^[MLHVZmlhvz0-9. ,+-]+$') {
            throw 'Unexpected SVG path data.'
        }
    }
}

$Skill = $Text["skills/$SkillName/SKILL.md"]
$Agent = $Text["skills/$SkillName/agents/openai.yaml"]
# Validate the exact YAML subset maintained by this package, with no YAML runtime dependency.
$Header = '\A---\nname: forgottenlab-engineering\ndescription: ([^\n:#\[\]{},&*!|>''"@%][^\n#]*?)\n---\n'
$HeaderMatch = [regex]::Match($Skill, $Header)
if (-not $HeaderMatch.Success -or [string]::IsNullOrWhiteSpace($HeaderMatch.Groups[1].Value) -or
    $HeaderMatch.Groups[1].Length -gt 1024 -or $HeaderMatch.Groups[1].Value -match ':\s|^[-?]\s|^(?i:true|false|null|~|[\d.]+)$' -or
    [string]::IsNullOrWhiteSpace($Skill.Substring($HeaderMatch.Length))) {
    throw 'Invalid SKILL.md name or description frontmatter.'
}
if ($Agent -cnotmatch '\Ainterface:\n  display_name: "[^"\\\r\n]+"\n  short_description: "[^"\\\r\n]+"\npolicy:\n  allow_implicit_invocation: true\n\z') {
    throw 'Invalid agents/openai.yaml or unexpected tool or invocation policy.'
}

$Payload = [ordered]@{}
$AllowImplicit = $Target -eq 'ChatGPTPlugin'
if ($AllowImplicit) {
    $Target = 'ChatGPTPlugin'
    $Payload['assets/mark.svg'] = $Utf8.GetBytes($Mark)
    $Payload['plugin.json'] = $Utf8.GetBytes($PluginJson)
    $SkillPath = "skills/$SkillName"
}
else {
    $Target = 'CodexSkill'
    $SkillPath = $SkillName
    $Agent = $Agent.Replace('allow_implicit_invocation: true', 'allow_implicit_invocation: false')
}
$Payload["$SkillPath/SKILL.md"] = $Utf8.GetBytes($Skill)
$Payload["$SkillPath/agents/openai.yaml"] = $Utf8.GetBytes($Agent)
$GuidePath = $Resources['references/runtime.md']
$SchemaLink = '(../../../schemas/governance-config.schema.json)'
if (-not $Text[$GuidePath].Contains($SchemaLink)) { throw 'The runtime guide must link to the maintained schema.' }
$Text[$GuidePath] = $Text[$GuidePath].Replace($SchemaLink, '(governance-config.schema.json)')
foreach ($Resource in $Resources.Keys) {
    $Payload["$SkillPath/$Resource"] = $Utf8.GetBytes($Text[$Resources[$Resource]])
}
$Paths = [string[]]@($Payload.Keys)
[Array]::Sort($Paths, [StringComparer]::Ordinal)
$PayloadFiles = @(foreach ($Path in $Paths) {
    [ordered]@{ path = $Path; bytes = $Payload[$Path].Length; sha256 = Get-Sha256 $Payload[$Path] }
})

$Files = [ordered]@{}
if ($AllowImplicit) {
    $Artifact = "$PackageName-$Version.zip"
    $Memory = [IO.MemoryStream]::new()
    try {
        $Zip = [IO.Compression.ZipArchive]::new($Memory, 'Create', $true, $Utf8)
        try {
            foreach ($Path in $Paths) {
                $Entry = $Zip.CreateEntry($Path, 'NoCompression')
                $Entry.LastWriteTime = [DateTimeOffset]::new(1980, 1, 1, 0, 0, 0, [TimeSpan]::Zero)
                $Entry.ExternalAttributes = 0
                $Stream = $Entry.Open()
                try { $Stream.Write($Payload[$Path], 0, $Payload[$Path].Length) }
                finally { $Stream.Dispose() }
            }
        }
        finally { $Zip.Dispose() }
        $Files[$Artifact] = $Memory.ToArray()
        # Validate the bytes that will actually be published, not only the source text.
        $Memory.Position = 0
        $Zip = [IO.Compression.ZipArchive]::new($Memory, 'Read', $true, $Utf8)
        try {
            if ($Zip.Entries.Count -ne $Paths.Length) { throw 'Unexpected ZIP inventory.' }
            for ($Index = 0; $Index -lt $Paths.Length; $Index++) {
                $Entry = $Zip.Entries[$Index]
                if ($Entry.FullName -cne $Paths[$Index]) { throw 'Unexpected ZIP entry.' }
                $Reader = [IO.StreamReader]::new($Entry.Open(), $Utf8, $false)
                try { $Body = $Reader.ReadToEnd() }
                finally { $Reader.Dispose() }
                if ((Get-Sha256 ($Utf8.GetBytes($Body))) -cne $PayloadFiles[$Index].sha256) { throw 'ZIP entry content mismatch.' }
                Assert-PublicText $Body
            }
        }
        finally { $Zip.Dispose() }
    }
    finally { $Memory.Dispose() }
}
else {
    $Artifact = $SkillPath
    foreach ($Path in $Paths) { $Files[$Path] = $Payload[$Path] }
    Assert-PublicText $Agent
}

$ChecksumLines = foreach ($Path in $Files.Keys) { "$(Get-Sha256 $Files[$Path])  $Path" }
$Files['SHA256SUMS.txt'] = $Utf8.GetBytes(($ChecksumLines -join [char]10) + [char]10)
$Digest = if ($AllowImplicit) { Get-Sha256 $Files[$Artifact] } else { Get-Sha256 $Files['SHA256SUMS.txt'] }
$TotalBytes = if ($AllowImplicit) { $Files[$Artifact].Length } else { ($PayloadFiles.bytes | Measure-Object -Sum).Sum }
$Manifest = [ordered]@{
    manifestVersion = 1
    target = $Target
    package = $PackageName
    version = $Version
    prototypeVersion = '0.1.0'
    allowImplicitInvocation = $AllowImplicit
    build = [ordered]@{
        encoding = 'UTF-8 without BOM'
        lineEndings = 'LF'
        zip = if ($AllowImplicit) { 'Agent Plugins 1.0.0; ordinal paths; stored; 1980-01-01; external attributes 0' } else { $null }
    }
    sourceSha256 = $InputHashes
    artifact = [ordered]@{
        path = $Artifact
        bytes = $TotalBytes
        sha256 = $Digest
        digestOf = if ($AllowImplicit) { 'ZIP bytes' } else { 'SHA256SUMS.txt bytes' }
    }
    files = $PayloadFiles
}
$ManifestJson = (ConvertTo-Json -InputObject $Manifest -Depth 8) -replace '\r\n?', [string][char]10
$Files['build-manifest.json'] = $Utf8.GetBytes($ManifestJson + [char]10)

if ($null -ne $Existing) {
    Assert-Inventory $Output @($Files.Keys)
    foreach ($Path in $Files.Keys) {
        if ((Get-FileHash -LiteralPath (Join-Path $Output $Path) -Algorithm SHA256).Hash.ToLowerInvariant() -cne (Get-Sha256 $Files[$Path])) {
            throw 'Output content drifted or differs from this build. Choose a new bundle directory.'
        }
    }
    Write-Host 'Existing bundle matches this build. No files changed.'
}
else {
    if (-not $PSCmdlet.ShouldProcess($Output, "Export $Target bundle")) { return }
    $Stage = Join-Path ([IO.Path]::GetDirectoryName($Output)) ('.governance-' + [guid]::NewGuid().ToString('N'))
    $CreatedFiles = [Collections.Generic.List[string]]::new()
    $CreatedDirs = [Collections.Generic.List[string]]::new()
    New-Item -ItemType Directory -Path $Stage -Confirm:$false | Out-Null
    $CreatedDirs.Add($Stage)
    try {
        if (-not $AllowImplicit) {
            foreach ($Folder in @($SkillPath, "$SkillPath/agents", "$SkillPath/references", "$SkillPath/scripts")) {
                $Directory = Join-Path $Stage $Folder
                New-Item -ItemType Directory -Path $Directory -Confirm:$false | Out-Null
                $CreatedDirs.Add($Directory)
            }
        }
        foreach ($Path in $Files.Keys) {
            $Destination = Join-Path $Stage $Path
            $Stream = [IO.File]::Open($Destination, 'CreateNew', 'Write')
            $CreatedFiles.Add($Destination)
            try { $Stream.Write($Files[$Path], 0, $Files[$Path].Length) }
            finally { $Stream.Dispose() }
        }
        # Same parent, and Move fails if another process has already created the destination.
        $null = Get-PlainPathItem $Output
        [IO.Directory]::Move($Stage, $Output)
        $CreatedFiles.Clear()
        $CreatedDirs.Clear()
    }
    finally {
        foreach ($Path in $CreatedFiles) { [IO.File]::Delete($Path) }
        for ($Index = $CreatedDirs.Count - 1; $Index -ge 0; $Index--) {
            [IO.Directory]::Delete($CreatedDirs[$Index], $false)
        }
    }
}

Write-Host "Artifact: $(Join-Path $Output $Artifact)"
Write-Host "Bytes: $TotalBytes"
Write-Host "SHA-256 ($($Manifest.artifact.digestOf)): $Digest"
Write-Host "Build manifest: $(Join-Path $Output 'build-manifest.json')"
