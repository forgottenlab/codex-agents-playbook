# Customization Guide

[English](CUSTOMIZATION.md) | [简体中文](CUSTOMIZATION.zh-CN.md)

## Choose a profile

- Use **minimal** for disposable or small tasks.
- Use **standard** for most projects.
- Use **strict** when task continuity, remote-operation boundaries, detailed `.ai` history, or UI-history recovery materially matters.

## Rendering, discovery, and authority are different mechanisms

Do not treat template rendering, instruction discovery, and instruction priority as one override chain.

1. **Rendering (before installation):** Select one public profile and substitute private machine values from ignored local settings. Those values configure the generated file; they are not a higher-priority instruction layer.
2. **Discovery (when Codex starts):** Codex reads applicable global and project instructions. Check the effective `CODEX_HOME` (or its default), any `AGENTS.override.md`, and the `AGENTS.md` files along the repository-to-working-directory path. More specific directory guidance can refine broader guidance; verify the files actually selected in a new session.
3. **Authority (while executing):** Project instructions and user tasks operate within platform instruction and permission boundaries. A later task request does not automatically override higher-priority instructions, authorization limits, or safeguards.

These profiles are **alternative installation choices**, not three simultaneously active modes. Direct Shell and Codex Task are task-routing decisions, not installation profiles. Under modular Strict, the entry must explicitly load relevant `personal-rules/` files; Markdown links alone do not import them.

Do not use a global rule for a project-specific exception that belongs in the repository.

## Grok Strict updates and recovery

Use `-Client Grok -Profile strict -SettingsPath <settings>` with the installer. `-TargetDirectory` selects the Grok home, while `-TargetPath` selects a Codex entry file. Grok Minimal, Standard and project installs are unsupported. Bootstrap and initialization still target Codex.

The installer renders the public Strict companions with your settings and checks all seven routes before writing. Each route is relative to `rules/playbook-entry.md`. To customize workflow text, edit the Grok entry template or the shared Strict module source in your checkout. Shared module edits also affect future Codex Strict, Grok Build and Grok Bot renders. Keep private values in the settings file. Extra native Markdown rules belong in `rules/` and Grok Build skills have their own `skills/<name>/SKILL.md` layout. The installer only manages the playbook entry and its companions. It does not manage Grok Build `skills/`.

Preview with `-WhatIf`. Identical files keep their timestamps. A same-name user file, a manually edited installed file or a linked destination stops installation before backup. Preserve a conflicting file separately and reconcile it yourself. The installer's content checksum detects edits. It is not a signature.

For each changed run, `playbook/backups/<batch>/manifest.json` records relative paths and SHA-256 hashes before and after the change. The same directory holds copies of replaced files. Keep it private. Backup preparation precedes all instruction writes. A preparation failure may leave an incomplete backup directory. Once prepared, the installer writes modules first and publishes the entry last. An interruption can leave a mix of versions.

Use the home and batch ID printed by the installer. Restore newer batches first. Preview the recovery, then run the same command without `-WhatIf` to apply it.

```powershell
.\scripts\Restore-GrokAgents.ps1 -TargetDirectory $grokDirectory -Batch $batchId -WhatIf
```

Recovery checks the batch before writing. It skips files already at their prior hash, restores replaced files and removes files created by the batch if their installed hashes still match. A later manual edit or damaged required backup stops recovery. Resolve the difference before retrying. Recovery can be resumed and leaves backups and directories in place.

## Grok Bot skill pack

Use `-Client GrokBot -Profile strict -SettingsPath <settings>` with the installer. `-TargetDirectory` selects the skills root, the directory that should contain `playbook-strict/`, not the skill folder itself, while `-TargetPath` selects a Codex entry file. Grok Bot Minimal, Standard and project installs are unsupported. Bootstrap and initialization still target Codex.

The installer renders the public skill entry and the seven shared Strict companions with your settings and checks all seven routes before writing. Each route is relative to `playbook-strict/SKILL.md`. The seven companion files live in `modules/` and are read on demand. A missing required module stops the work that depends on it. To customize workflow text, edit the Grok Bot entry template or the shared Strict module source in your checkout. Shared module edits also affect future Codex Strict and Grok Build renders. Keep private values in the settings file. Public templates keep their placeholders.

Grok Build writes `rules/playbook-entry.md` and `playbook/modules/` under a Grok home. Grok Bot writes this skill pack because it has no `~/.grok` rules file. The shared modules keep the Codex Strict wording. Where a module assigns work to Codex, Grok Bot does that work. The entry also covers model choice: choose by the task, do not default to Auto, and do not use fast when Auto is selected unless the user explicitly asks. The assistant cannot lock the UI model picker.

```powershell
pwsh -NoProfile -File .\scripts\Install-CodexAgents.ps1 `
  -Client GrokBot -Profile strict -SettingsPath .\.local\user-settings.psd1 -WhatIf
```

Remove `-WhatIf` to install. Omit `-TargetDirectory` and the installer reads `GROK_BOT_SKILLS`, then falls back to `~/agent-data/workflows`. Pass `-TargetDirectory` when the skill library is elsewhere. Running the installer on the computer that should read the skill writes the pack in place. From another machine, copy the rendered `playbook-strict` directory into that library. Do not commit the rendered pack, and do not fetch this repository at runtime to load the modules. This repository only installs the skill pack: it does not add scheduled jobs, and it does not write always-on instructions into a running assistant.

Preview with `-WhatIf`. Identical files keep their timestamps. A same-name user file, a manually edited installed file or a linked destination stops installation before backup. Preserve a conflicting file separately and reconcile it yourself. The installer's content checksum detects edits. It is not a signature.

For each changed run, `playbook-recovery/<batch>/manifest.json` records relative paths and SHA-256 hashes before and after the change. The same directory holds copies of replaced files. Those backup names are not `SKILL.md`, so the recovery directory is not another skill. Keep it private. Backup preparation precedes all skill writes. A preparation failure may leave an incomplete backup directory. Once prepared, the installer writes modules first and publishes `SKILL.md` last. An interruption can leave a mix of versions.

Use the skills root and batch ID printed by the installer. Restore newer batches first. Preview the recovery, then run the same command without `-WhatIf` to apply it.

```powershell
.\scripts\Restore-GrokAgents.ps1 -TargetDirectory $skillsRoot -Batch $batchId -Client GrokBot -WhatIf
```

Recovery checks the batch before writing. It skips files already at their prior hash, restores replaced files and removes files created by the batch if their installed hashes still match. A later manual edit or damaged required backup stops recovery. Resolve the difference before retrying. Recovery can be resumed and leaves backups and directories in place. Restoring this batch requires `-Client GrokBot`.

## Values to review

- Workspace paths
- Preferred explanation language
- Git push and release policy
- Remote-operation policy
- `.ai` layout and history retention
- Required test commands
- Documentation synchronization rules
- Project-specific generated folders and sensitive files

## Keep rules testable

Prefer an observable rule such as “run the targeted test and report the command” over an abstract rule such as “be careful.” Every major rule should correspond to a failure mode or validation scenario.
