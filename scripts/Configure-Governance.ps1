#Requires -Version 7.2
[CmdletBinding(SupportsShouldProcess)]
param(
    [Parameter(Mandatory)][ValidateSet('Init','Show','Validate','Preview','Update','Reset')][string]$Action,
    [Parameter(Mandatory)][ValidateNotNullOrEmpty()][string]$Path,
    [string]$InputPath,
    [string]$TargetRepository,
    [ValidateSet('git','issue','pullRequest','documentation','release','licensing')][string[]]$Module,
    [switch]$ReadPublicRules,
    [switch]$ReadSnapshots,
    [switch]$Recover
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
Import-Module (Join-Path $PSScriptRoot 'GovernanceConfig.psm1')
$Modules = @('git','issue','pullRequest','documentation','release','licensing')
$Path = Get-GovernanceLocalPath -Path $Path -AllowMissing
if (-not $Path.EndsWith('.json', [StringComparison]::OrdinalIgnoreCase)) { throw 'Choose an explicit .json configuration path.' }
$Exists = Test-Path -LiteralPath $Path -PathType Leaf

function Write-Json($Value) {
    ConvertTo-Json -InputObject $Value -Depth 32
}

function Read-Choice([string]$Prompt, [string[]]$Choices, [string]$Default) {
    $Answer = (Read-Host "$Prompt [$($Choices -join '/'), default $Default]").Trim()
    if (-not $Answer) { return $Default }
    $Selected = @($Choices | Where-Object { $_ -eq $Answer })
    if ($Selected.Count -ne 1) { throw 'Unknown choice. No configuration was written.' }
    $Selected[0]
}

function Read-List([string]$Prompt) {
    (Read-Host $Prompt) -split ',' | ForEach-Object { $_.Trim() } | Where-Object { $_ }
}

function Add-Source($Config, [string]$Id) {
    $Repository = (Read-Host "GitHub owner/repository for $Id").Trim()
    $Strategy = Read-Choice 'Revision strategy' @('follow','pin','snapshot') 'follow'
    $Ref = if ($Strategy -eq 'follow') { (Read-Host 'Branch name').Trim() } else { (Read-Host 'Full commit SHA').Trim() }
    $Source = [ordered]@{ repository = $Repository; ref = [ordered]@{ strategy = $Strategy; value = $Ref }; paths = [ordered]@{} }
    if ($Strategy -eq 'snapshot') {
        $Approved = (Read-Choice 'Approve this hash-verified local snapshot' @('yes','no') 'no') -eq 'yes'
        if (-not $Approved) { throw 'Snapshot requires explicit approval.' }
        $Source.snapshot = [ordered]@{ approved = $true; files = [ordered]@{} }
    }
    foreach ($Name in $Modules) {
        $RulePath = (Read-Host "Repository-relative rule path for $Name (Enter to skip)").Trim()
        if (-not $RulePath) { continue }
        $Source.paths[$Name] = $RulePath
        if ($Strategy -eq 'snapshot') {
            $Source.snapshot.files[$Name] = [ordered]@{
                path = (Read-Host "Local snapshot path for $Name, relative to governance.json").Trim()
                sha256 = (Read-Host "Approved snapshot SHA-256 for $Name").Trim()
            }
        }
    }
    $Config.sources[$Id] = $Source
}

function Read-ModuleSelection($Config, [string]$PreviousMode) {
    $Mode = Read-Choice 'Mode' @('builtin','custom','hybrid','disabled') $PreviousMode
    $Rule = [ordered]@{ mode = $Mode }
    if ($Mode -in @('custom','hybrid')) {
        $Rule.sources = @(Read-List 'Comma-separated source IDs (reserved ID: forgottenlab)')
        foreach ($Id in $Rule.sources | Select-Object -Unique) {
            if ($Id -cne 'forgottenlab' -and -not $Config.sources.Contains($Id)) { Add-Source $Config $Id }
        }
        $Rule.conflict = Read-Choice 'Conflict policy' @('ask','prefer-custom','prefer-builtin','explicit-override') 'ask'
        if ($Rule.conflict -eq 'explicit-override') {
            $Rule.overrides = [ordered]@{}
            foreach ($Field in @(Read-List 'Comma-separated structured field IDs to override')) {
                if ($Rule.overrides.Contains($Field)) { throw 'Duplicate override field.' }
                $Rule.overrides[$Field] = (Read-Host "Winning source ID for $Field").Trim()
            }
        }
    }
    $Rule
}

switch ($Action) {
    'Show' { Write-Json (Read-GovernanceConfig -Path $Path); return }
    'Validate' { $null = Read-GovernanceConfig -Path $Path; Write-Output 'Valid governance.json (schemaVersion 1).'; return }
    'Preview' {
        if (-not $TargetRepository) { throw 'Preview requires -TargetRepository (the actual target or PR base repository).' }
        $Config = if ($Exists) { Read-GovernanceConfig -Path $Path } else { $null }
        $Arguments = @{ Config = $Config; TargetRepository = $TargetRepository; ConfigDirectory = (Split-Path -Parent $Path); ReadSnapshots = $ReadSnapshots }
        if ($Module) { $Arguments.Module = $Module }
        if ($ReadPublicRules) {
            $Arguments.ResolveRevision = { param($Repo,$Strategy,$Ref) Resolve-GovernanceGitHubRevision $Repo $Strategy $Ref }
            $Arguments.ReadSource = { param($Repo,$Revision,$File) Read-GovernanceGitHubFile $Repo $Revision $File }
        }
        Write-Json (Resolve-GovernanceConfig @Arguments)
        return
    }
}

if ($Action -eq 'Init' -and $Exists) { throw 'Configuration already exists. Use Update or choose a new path.' }
if ($Action -ne 'Init' -and -not $Exists) { throw 'Configuration does not exist. Use Init.' }
if ($InputPath -and $Action -eq 'Reset') { throw 'Reset does not accept -InputPath.' }
if ($Recover -and $Action -ne 'Reset' -and ($Action -ne 'Update' -or -not $InputPath)) {
    throw 'Recover requires Reset or Update with a validated -InputPath.'
}
$BeforeHash = if ($Exists) { (Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash } else { $null }
$Original = $null
$Unreadable = $false
if ($Exists) {
    try { $Original = Read-GovernanceConfig -Path $Path }
    catch {
        if (-not $Recover) { throw }
        $Unreadable = $true
    }
}
$Candidate = if ($Action -eq 'Reset') { New-GovernanceConfig }
    elseif ($InputPath) { Read-GovernanceConfig -Path $InputPath }
    elseif ($Exists) { Read-GovernanceConfig -Path $Path }
    else { New-GovernanceConfig }

if ($Action -ne 'Reset' -and -not $InputPath) {
    if ($Action -eq 'Init' -or -not $Candidate.scope.Count -or
        (Read-Choice 'Change the repository scope' @('yes','no') 'no') -eq 'yes') {
        $Candidate.scope = if ($TargetRepository) { ,@($TargetRepository) } else { ,@(Read-List 'Comma-separated owner/repo or owner/* scope') }
    }
    $Choices = @('defaults') + $Modules
    if ($Action -eq 'Update') { $Choices += @('source','inherit') }
    $Section = Read-Choice 'Section to configure' $Choices 'defaults'
    if ($Section -eq 'source') {
        $Id = (Read-Host 'Custom source ID to add or replace').Trim()
        Add-Source $Candidate $Id
    }
    elseif ($Section -eq 'inherit') {
        $Name = Read-Choice 'Module to return to the defaults' $Modules 'documentation'
        $null = $Candidate.modules.Remove($Name)
    }
    elseif ($Section -eq 'defaults') { $Candidate.defaults = Read-ModuleSelection $Candidate $Candidate.defaults.mode }
    else {
        $Previous = if ($Candidate.modules.Contains($Section)) { $Candidate.modules[$Section].mode } else { $Candidate.defaults.mode }
        $Candidate.modules[$Section] = Read-ModuleSelection $Candidate $Previous
    }
}

Assert-GovernanceConfig $Candidate
$Json = (Write-Json $Candidate) -replace '\r\n', [string][char]10
if ($Exists -and (Write-Json $Original) -ceq (Write-Json $Candidate)) {
    Write-Output 'Configuration already matches the requested values.'
    return
}
Write-Json ([ordered]@{ action = $Action; path = $Path; beforeUnreadable = $Unreadable; before = $Original; after = $Candidate })
if (-not $PSCmdlet.ShouldProcess($Path, "$Action governance configuration")) { return }

$Token = [guid]::NewGuid().ToString('N')
$Stage = "$Path.tmp-$Token"
$Backup = "$Path.bak-$Token"
$LockPath = "$Path.lock"
$Lock = $null
$CreatedStage = $false
try {
    # Serialize cooperating writers and re-check the input after the user has seen the preview.
    $Lock = [IO.File]::Open($LockPath, 'CreateNew', 'Write', 'None')
    $null = Get-GovernanceLocalPath -Path $Path -AllowMissing
    $CurrentHash = if (Test-Path -LiteralPath $Path -PathType Leaf) { (Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash } else { $null }
    if ($CurrentHash -cne $BeforeHash) { throw 'The destination changed during preview. Review it and retry.' }
    $Stream = [IO.File]::Open($Stage, 'CreateNew', 'Write')
    $CreatedStage = $true
    try {
        $Bytes = [Text.UTF8Encoding]::new($false, $true).GetBytes($Json + [char]10)
        $Stream.Write($Bytes, 0, $Bytes.Length)
        $Stream.Flush($true)
    }
    finally { $Stream.Dispose() }

    if ($Exists) {
        try { [IO.File]::Replace($Stage, $Path, $Backup) }
        catch {
            # Some filesystems can move the previous file to the backup before
            # reporting a failed replacement. Restore only those verified bytes.
            if (-not (Test-Path -LiteralPath $Path) -and (Test-Path -LiteralPath $Backup -PathType Leaf) -and
                (Get-FileHash -LiteralPath $Backup -Algorithm SHA256).Hash -ceq $BeforeHash) {
                [IO.File]::Move($Backup, $Path, $false)
            }
            throw
        }
        Write-Output "Backup: $Backup"
    }
    else { [IO.File]::Move($Stage, $Path, $false) }
    $CreatedStage = $false
    Write-Output "Saved: $Path"
}
finally {
    try { if ($CreatedStage) { [IO.File]::Delete($Stage) } }
    finally {
        if ($null -ne $Lock) {
            $Lock.Dispose()
            [IO.File]::Delete($LockPath)
        }
    }
}
