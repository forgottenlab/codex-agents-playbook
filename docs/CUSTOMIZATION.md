# Customization Guide

[English](CUSTOMIZATION.md) | [简体中文](CUSTOMIZATION.zh-CN.md)

## ChatGPT project instructions

Choose a complete project preset for direct use. To change the module combination or declare an external policy, see the [ChatGPT customization guide](../chatgpt/governance-v0.3/README.md#customization). The Codex profile below is selected independently.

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

The installer renders the public Strict companions with your settings and checks all seven routes before writing. Each route is relative to `rules/playbook-entry.md`. To customize workflow text, edit the Grok entry template or the shared Strict module source in your checkout. Shared module edits also affect future Codex Strict, Grok Build, Grok Bot and Cursor renders. Keep private values in the settings file. Extra native Markdown rules belong in `rules/` and Grok Build skills have their own `skills/<name>/SKILL.md` layout. The installer only manages the playbook entry and its companions. It does not manage Grok Build `skills/`.

Preview with `-WhatIf`. Identical files keep their timestamps. A same-name user file, a manually edited installed file or a linked destination stops installation before backup. Preserve a conflicting file separately and reconcile it yourself. The installer's content checksum detects edits. It is not a signature.

For each changed run, `playbook/backups/<batch>/manifest.json` records relative paths and SHA-256 hashes before and after the change. The same directory holds copies of replaced files. Keep it private. Backup preparation precedes all instruction writes. A preparation failure may leave an incomplete backup directory. Once prepared, the installer writes modules first and publishes the entry last. An interruption can leave a mix of versions.

Use the home and batch ID printed by the installer. Restore newer batches first. Preview the recovery, then run the same command without `-WhatIf` to apply it.

```powershell
.\scripts\Restore-GrokAgents.ps1 -TargetDirectory $grokDirectory -Batch $batchId -WhatIf
```

Recovery checks the batch before writing. It skips files already at their prior hash, restores replaced files and removes files created by the batch if their installed hashes still match. A later manual edit or damaged required backup stops recovery. Resolve the difference before retrying. Recovery can be resumed and leaves backups and directories in place.

## Grok Bot skill pack

Use `-Client GrokBot -Profile strict -SettingsPath <settings>` with the installer. `-TargetDirectory` selects the skills root, the directory that should contain `playbook-strict/`, not the skill folder itself, while `-TargetPath` selects a Codex entry file. Grok Bot Minimal, Standard and project installs are unsupported. Bootstrap and initialization still target Codex.

The installer renders the public skill entry and the seven shared Strict companions with your settings and checks all seven routes before writing. Each route is relative to `playbook-strict/SKILL.md`. The seven companion files live in `modules/` and are read on demand. A missing required module stops the work that depends on it. To customize workflow text, edit the Grok Bot entry template or the shared Strict module source in your checkout. Shared module edits also affect future Codex Strict, Grok Build and Cursor renders. Keep private values in the settings file. Public templates keep their placeholders.

Grok Build writes `rules/playbook-entry.md` and `playbook/modules/` under a Grok home. Grok Bot writes this skill pack because it has no `~/.grok` rules file. The shared modules keep the Codex Strict wording. Where a module assigns work to Codex, Grok Bot does that work. The entry also covers model choice: choose by the task, do not default to Auto, and do not use fast when Auto is selected unless the user explicitly asks. The assistant cannot lock the UI model picker. A personal single-file skill may sit beside this pack. See [two skills](#two-grok-bot-strict-skills).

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

### Two Grok Bot Strict skills

This installer writes only the exported pack `playbook-strict`: `SKILL.md` plus seven modules. The entry in this repository still says ChatGPT handles planning and review, and it still requires the `ALLOW_*` task markers. Non-trivial work still routes to the shared history module, which asks for a full `.ai` history pack. Model choice is already in that entry, as described above.

A personal single-file skill can be installed beside that pack. One installation uses the name `personal-playbook-strict`. It has no `modules/` directory. This repository does not create, rename, or delete it. On 2026-12-14 that installation's standing behavior was set to load the personal skill for repository work, and not to load `playbook-strict` as well unless the user asks for the exported pack. The same update authorizes sensitive remote actions by stating the action and waiting for explicit confirmation. It does not require `ALLOW_*` markers. A handoff from that behavior gives at most one short next step when it is still in scope, and it does not end with an unsolicited either-or menu. Before that edit, the personal skill already said not to force a full `.ai` history pack on an ordinary chat: “普通聊天不要强制写完整的 `.ai` 历史包，以免浪费额度并写到错误的机器上。”

Those confirmation and handoff rules are not the text of the exported entry. Rewriting the export to match them is [open work](https://github.com/forgottenlab/codex-agents-playbook/issues/20). The ordinary-chat history exemption is already in the personal skill. The exported entry and the shared history module still route non-trivial work into a full history pack. Putting that exemption in the export remains [open](https://github.com/forgottenlab/codex-agents-playbook/issues/21). The sentence in the personal skill is not proof a live chat followed it. Dates, files, and evidence grades are in [the Grok Bot record](research/grok-bot-2026-12/RESEARCH-RECORD.md). A closed 2026-12-15 governance experiment ended in LIMITED ADOPTION: keep the installed personal skill for ordinary repository work, leave formal standing behavior uninstalled, and leave the public export pack unchanged in that experiment. Personal-skill live results are not proof that the public export pack was verified. Installing either skill still does not prove a live session loaded or followed it. That limit is unchanged: [usage and compliance limits](#grok-bot-usage-and-compliance-limits).

### Grok Bot usage and compliance limits

Installing the skill, discovering it in a session, calling it, reading its modules, and following project or central standards are **different steps**. A successful install only places files in the skills library. Grok Bot still has to load `playbook-strict`, read the companions the task triggers (for example `modules/git-safety.md` before Git or GitHub work), and then apply the repository's own guidance plus any central engineering standards you intentionally adopt.

**Explicit load.** Before sensitive Git or GitHub operations, ask the assistant to load the skill. A short prompt you can copy:

```text
Load the playbook-strict skill first. Read the git-safety module before any Git or GitHub work. Locate this repository's contribution guide, issue/PR templates, and any engineering handbook the project adopts. Follow those sources when drafting commits, issues, or pull requests. Report which skill and files you actually loaded.
```

Adjust the wording for your client. If standing behavior already names a personal single-file skill, ask for that skill. Ask for `playbook-strict` when you want this exported pack. An explicit load is recommended for high-risk steps; it does not by itself guarantee compliance.

**Locating standards.** Start with the repository you are changing: `AGENTS.md`, `CONTRIBUTING.md`, issue and pull request templates, and docs the project points to. If the project adopts an owner- or organization-level default community health set (for example a public `.github` repository that supplies default templates), read those files when the project itself has no local copies. Name the sources you relied on in the draft or handoff. Do not treat one organization's private layout as required for every user of this playbook.

**Diagnosing missed standards.** When a draft omits required sections or ignores a template, inspect the session's actual tool record: which skill was loaded, which module files were read, and which standard documents were opened. Self-reported compliance without those reads is weak evidence. If the skill was never loaded, or `git-safety` was skipped, fix the prompt or routing before changing the skill text.

**Evaluation note.** In a recent explicit-load comparison, both the shipped `playbook-strict` pack and a candidate rule pack produced pull request drafts that broadly matched the adopted central template structure on a single PR-draft task. The candidate did **not** show a clear reliability gain, so it was not adopted. Shared assistant memory that already named the standards repository limited how much "source discovery" could be attributed to the candidate. Longer tasks, automatic (non-explicit) skill use, and several other scenarios remain unverified.

**Install checks are not behavioral proof.** `Test-Repository.ps1` and related static checks verify packaging, privacy, routes, and recovery. They do **not** prove that a model will always load the skill, read the right modules, or follow standards in live sessions.

## Cursor Strict

Use `-Client Cursor -Profile strict -SettingsPath <settings>`. `-TargetDirectory` selects the Cursor home, the directory that contains `rules/` and `playbook-strict/`. `-TargetPath` selects a Codex entry file and is rejected for Cursor. Minimal, Standard and repository installs are unsupported. The default home is `%USERPROFILE%\.cursor` when `USERPROFILE` is set, and otherwise the current home directory (macOS and Linux: `~/.cursor`). Bootstrap and initialization still target Codex.

The installer renders `profiles/cursor/strict/playbook-strict.mdc` and the seven shared Strict modules. It checks `alwaysApply: true`, the seven routes and unresolved placeholders before it writes. Each route is relative to `rules/playbook-strict.mdc` and points at `../playbook-strict/<module>.md`. Cursor does not inline `@file` references or Markdown links. The entry's first step is to read every triggered module with a file-reading tool. The always-on body stays well under 500 lines. Modules are not concatenated into it. Where a module assigns a duty to Codex, Cursor Agent performs that duty.

The destination file must be `.mdc`. A plain `.md` file in `.cursor/rules` is ignored, so the installer does not write one. The filename `playbook-strict.mdc` is distinct from other user rules. If that file or any sibling module already exists with different content, installation stops before any write and leaves the existing file unchanged. Identical content is not rewritten. `-Force` does not replace it. This client does not keep a recovery batch. To install a changed render, move the existing files aside and run the installer again.

The installer does not write `~/.codex/AGENTS.md`, a repository `AGENTS.md`, a repository `.cursor/rules/` directory, or a Cursor Skill. Do not reuse the Grok Bot `playbook-strict` skill pack as a Cursor skill. A skill is loaded on demand and does not replace this always-on rule.

Model wording only advises. Choose a model by the task. Do not default to Auto. If Auto is in use, do not use Fast unless the user explicitly asks. The assistant cannot lock the model picker and cannot switch Auto or Fast. The rule does not change the running model. Auto's Cost, Balance and Intelligence choices stay in the picker.

Cloud Agents do not read local `~/.cursor/rules`, and a hosted VM does not have the home-folder modules. Account User Rules are not a documented filesystem. When the package is valid, the installer prints a block to paste into Cursor Customize → Rules. It also prints a shorter optional paste: Auto/fast advice, and follow Strict when the modules are in the repository. Paste one of those blocks. The paste templates fill `{{PREFERRED_LANGUAGE}}` only. They do not embed the workspace or the home directory. Local rules do not apply to Tab or Bugbot.

```powershell
pwsh -NoProfile -File .\scripts\Install-CodexAgents.ps1 `
  -Client Cursor -Profile strict -SettingsPath .\.local\user-settings.psd1 -WhatIf
```

Remove `-WhatIf` to install into the resolved Cursor home. Pass `-TargetDirectory` for a fixture or another home. Do not point that directory at a repository unless you intend to write there. The default is the user home, not the current repository.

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
