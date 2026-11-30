Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
Import-Module (Join-Path $PSScriptRoot 'InstructionTools.psm1')

$Modules = @('execution','git-safety','verification','context','history','recovery','handoff')

function Get-GrokLayout {
    param([ValidateSet('Grok','GrokBot')] [string]$Client = 'Grok')
    $Bot = $Client -eq 'GrokBot'
    $Entry = if ($Bot) { 'playbook-strict/SKILL.md' } else { 'rules/playbook-entry.md' }
    $Prefix = if ($Bot) { 'playbook-strict/modules' } else { 'playbook/modules' }
    [pscustomobject]@{
        Client = $Client
        EntryPath = $Entry
        EntrySource = if ($Bot) { 'grok-bot/strict/SKILL.md' } else { 'grok/strict/playbook-entry.md' }
        RoutePattern = if ($Bot) { '`modules/([^`]+\.md)`' } else { '`\.\./playbook/modules/([^`]+\.md)`' }
        Stamp = if ($Bot) { '<!-- codex-agents-playbook/grok-bot-strict v1 sha256:' } else { '<!-- codex-agents-playbook/grok-strict v1 sha256:' }
        BackupRoot = if ($Bot) { 'playbook-recovery' } else { 'playbook/backups' }
        MutexPrefix = if ($Bot) { 'playbook-grok-bot-' } else { 'playbook-grok-' }
        Label = if ($Bot) { 'Grok Bot Strict' } else { 'Grok Strict' }
        Managed = @($Modules | ForEach-Object { "$Prefix/$_.md" }) + $Entry
    }
}

function Get-TextHash([string]$Text) {
    [Convert]::ToHexString([Security.Cryptography.SHA256]::HashData([Text.Encoding]::UTF8.GetBytes($Text)))
}

function Resolve-GrokHome([string]$Path) {
    if ([string]::IsNullOrWhiteSpace($Path)) { throw 'Empty Grok target directory.' }
    $Provider = $null
    $Drive = $null
    $FullPath = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($Path, [ref]$Provider, [ref]$Drive)
    if ($Provider.Name -ne 'FileSystem') { throw 'Grok requires a filesystem directory.' }
    [IO.Path]::TrimEndingDirectorySeparator([IO.Path]::GetFullPath($FullPath))
}

# Inspect ancestors too, including a home reached through a junction. A dangling
# reparse point must be treated as a conflict even when its target is absent.
function Assert-GrokPath([string]$Path, [bool]$Directory) {
    $Parent = [IO.Path]::GetDirectoryName($Path)
    if ($Parent) { Assert-GrokPath $Parent $true }
    try { $Attributes = [IO.File]::GetAttributes($Path) }
    catch [IO.FileNotFoundException] { return }
    catch [IO.DirectoryNotFoundException] { return }
    if (($Attributes -band [IO.FileAttributes]::ReparsePoint) -or
        ([bool]($Attributes -band [IO.FileAttributes]::Directory) -ne $Directory)) {
        throw "Conflicting file type or link: $Path"
    }
    if (-not $Directory -and (Get-Item -Force -LiteralPath $Path).LinkType -eq 'HardLink') {
        throw "Conflicting hard link: $Path"
    }
}

function Get-CurrentHash([string]$Path) {
    Assert-GrokPath $Path $false
    if ([IO.File]::Exists($Path)) { (Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash }
}

# Recovery copies must not be named SKILL.md. A skills root that discovers every
# SKILL.md would otherwise treat a backup batch as another skill.
function Get-GrokBackupName([string]$Client, [string]$Relative) {
    if ($Client -eq 'Grok') { return [IO.Path]::GetFileName($Relative) }
    return ($Relative -replace '[\\/]', '__')
}

function Get-GrokPackage($ProfileRoot, $Replacements, $Layout) {
    $Package = [ordered]@{}
    foreach ($Relative in $Layout.Managed) {
        $Name = [IO.Path]::GetFileName($Relative)
        $Source = if ($Relative -eq $Layout.EntryPath) { $Layout.EntrySource } else { "strict/personal-rules/$Name" }
        $Template = Get-Content -LiteralPath (Join-Path $ProfileRoot $Source) -Raw
        if ([string]::IsNullOrWhiteSpace($Template)) { throw "Empty Grok package source: $Source" }
        $Body = Convert-InstructionContent -Content $Template -Replacements $Replacements
        if ($Body -match '\{\{[^{}]+\}\}') { throw "Unresolved placeholder in $Name" }
        if ($Relative -eq $Layout.EntryPath) {
            $Routes = @([regex]::Matches($Body, $Layout.RoutePattern) | ForEach-Object { $_.Groups[1].Value })
            if (Compare-Object @($Modules | ForEach-Object { "$_.md" }) $Routes -CaseSensitive) {
                if ($Layout.Client -eq 'Grok') { throw 'Invalid Grok routing table.' }
                throw 'Invalid Grok Bot routing table.'
            }
            if ($Layout.Client -eq 'GrokBot') {
                if ($Body -notmatch '(?m)^name:\s*playbook-strict\s*$') { throw 'Grok Bot skill name must be playbook-strict.' }
                if ($Body -match 'personal-rules/|\.\./playbook/modules/') { throw 'Grok Bot entry must route inside the skill directory.' }
            }
        }
        $Package[$Relative] = "$Body$($Layout.Stamp)$(Get-TextHash $Body) -->`n"
    }
    $Package
}

function Assert-ManagedContent([string]$Path, [string]$Hash, [string]$Stamp) {
    $Text = [IO.File]::ReadAllText($Path)
    $Offset = $Text.LastIndexOf($Stamp, [StringComparison]::Ordinal)
    if ($Offset -ge 0) {
        $Body = $Text.Substring(0, $Offset)
        $Expected = "$Body$Stamp$(Get-TextHash $Body) -->`n"
        if ((Get-TextHash $Expected) -eq $Hash) { return }
    }
    throw "Conflict at $Path (unmanaged or locally edited). Preserve and reconcile it before retrying."
}

# Publish a complete file via a same-directory rename. Never truncate existing
# content in place. Only a batch of files can be partially installed.
function Set-GrokFile([string]$Path, [byte[]]$Bytes, $Before) {
    $Parent = [IO.Path]::GetDirectoryName($Path)
    Assert-GrokPath $Parent $true
    [IO.Directory]::CreateDirectory($Parent) | Out-Null
    $Temp = Join-Path $Parent ([guid]::NewGuid().ToString('N') + '.tmp')
    try {
        [IO.File]::WriteAllBytes($Temp, $Bytes)
        if ((Get-CurrentHash $Path) -ne $Before) { throw "Destination changed: $Path" }
        [IO.File]::Move($Temp, $Path, ($null -ne $Before))
    }
    finally { [IO.File]::Delete($Temp) }
}

function Enter-GrokMutex([string]$Root, [string]$Prefix) {
    $Key = if ($IsWindows) { $Root.ToUpperInvariant() } else { $Root }
    $Mutex = [Threading.Mutex]::new($false, "$Prefix$(Get-TextHash $Key)")
    try { $Acquired = $Mutex.WaitOne(0) }
    catch [Threading.AbandonedMutexException] { $Acquired = $true }
    if (-not $Acquired) { $Mutex.Dispose(); throw "Another playbook operation is active at $Root" }
    $Mutex
}

function Install-GrokStrict {
    [CmdletBinding(SupportsShouldProcess)]
    param(
        [string]$TargetDirectory,
        [string]$ProfileRoot,
        [System.Collections.IDictionary]$Replacements,
        [ValidateSet('Grok','GrokBot')] [string]$Client = 'Grok'
    )
    $Layout = Get-GrokLayout $Client
    $Root = Resolve-GrokHome $TargetDirectory
    $Package = Get-GrokPackage $ProfileRoot $Replacements $Layout
    $Mutex = Enter-GrokMutex $Root $Layout.MutexPrefix
    try {
        $Changes = @(foreach ($Relative in $Package.Keys) {
            $Path = Join-Path $Root $Relative
            $Before = Get-CurrentHash $Path
            $After = Get-TextHash $Package[$Relative]
            if ($Before -eq $After) { Write-Host "Unchanged $Path"; continue }
            if ($Before) { Assert-ManagedContent $Path $Before $Layout.Stamp; Write-Host "Update $Path" }
            else { Write-Host "Create $Path" }
            [ordered]@{ Path = $Relative; Before = $Before; After = $After }
        })
        if ($Changes.Count -eq 0) { return }
        $Batch = [guid]::NewGuid().ToString('N')
        $Directory = Join-Path $Root "$($Layout.BackupRoot)/$Batch"
        Assert-GrokPath $Directory $true
        if (-not $PSCmdlet.ShouldProcess($Root, "Install $($Layout.Label) ($($Changes.Count) changed files)")) { return }
        # Prepare every backup and the complete journal before changing an instruction.
        [IO.Directory]::CreateDirectory($Directory) | Out-Null
        foreach ($Change in $Changes) {
            if ($Change.Before) {
                $Backup = Join-Path $Directory (Get-GrokBackupName $Client $Change.Path)
                [IO.File]::Copy((Join-Path $Root $Change.Path), $Backup)
                if ((Get-CurrentHash $Backup) -ne $Change.Before) { throw "Backup verification failed: $Backup" }
            }
        }
        [IO.File]::WriteAllText((Join-Path $Directory 'manifest.json'), (ConvertTo-Json -InputObject $Changes))
        Write-Host "Recovery batch: $Directory"
        foreach ($Change in $Changes) {
            $Path = Join-Path $Root $Change.Path
            try { Set-GrokFile $Path ([Text.Encoding]::UTF8.GetBytes($Package[$Change.Path])) $Change.Before }
            catch {
                $Hint = "Restore-GrokAgents.ps1 -TargetDirectory `"$Root`" -Batch $Batch"
                if ($Client -eq 'GrokBot') { $Hint += ' -Client GrokBot' }
                throw "Install stopped at $Path. Run $Hint -WhatIf. $_"
            }
        }
    }
    finally { $Mutex.ReleaseMutex(); $Mutex.Dispose() }
}

function Restore-GrokStrict {
    [CmdletBinding(SupportsShouldProcess)]
    param(
        [string]$TargetDirectory,
        [ValidatePattern('^[0-9a-f]{32}$')] [string]$Batch,
        [ValidateSet('Grok','GrokBot')] [string]$Client = 'Grok'
    )
    $Layout = Get-GrokLayout $Client
    $Root = Resolve-GrokHome $TargetDirectory
    $Directory = Join-Path $Root "$($Layout.BackupRoot)/$Batch"
    $Manifest = Join-Path $Directory 'manifest.json'
    $Mutex = Enter-GrokMutex $Root $Layout.MutexPrefix
    try {
        Assert-GrokPath $Manifest $false
        $Changes = @(Get-Content -LiteralPath $Manifest -Raw | ConvertFrom-Json)
        $Seen = @{}
        $Pending = @(foreach ($Change in $Changes) {
            if ($Change.Path -cnotin $Layout.Managed -or $Seen.ContainsKey($Change.Path) -or
                $Change.After -notmatch '^[a-f0-9]{64}$' -or
                ($null -ne $Change.Before -and $Change.Before -notmatch '^[a-f0-9]{64}$')) { throw 'Invalid Grok backup manifest.' }
            $Seen[$Change.Path] = $true
            $Path = Join-Path $Root $Change.Path
            $Current = Get-CurrentHash $Path
            if ($Current -eq $Change.Before) { continue }
            if ($Current -ne $Change.After) { throw "Recovery conflict: $Path has changed since installation." }
            if ($Change.Before) {
                $Backup = Join-Path $Directory (Get-GrokBackupName $Client $Change.Path)
                if ((Get-CurrentHash $Backup) -ne $Change.Before) { throw "Invalid backup: $Backup" }
            }
            Write-Host "Restore $Path"
            $Change
        })
        $Action = if ($Client -eq 'GrokBot') { "Restore Grok Bot batch $Batch" } else { "Restore Grok batch $Batch" }
        if (-not $Pending.Count -or -not $PSCmdlet.ShouldProcess($Root, $Action)) { return }
        foreach ($Change in $Pending) {
            $Path = Join-Path $Root $Change.Path
            if ($Change.Before) {
                $Backup = Join-Path $Directory (Get-GrokBackupName $Client $Change.Path)
                Set-GrokFile $Path ([IO.File]::ReadAllBytes($Backup)) $Change.After
            } else {
                if ((Get-CurrentHash $Path) -ne $Change.After) { throw "Recovery conflict: $Path" }
                [IO.File]::Delete($Path)
            }
        }
    }
    finally { $Mutex.ReleaseMutex(); $Mutex.Dispose() }
}

Export-ModuleMember -Function Install-GrokStrict, Restore-GrokStrict
