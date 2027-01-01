<h1 align="center">Codex AGENTS Playbook</h1>

<p align="center">Reusable Codex instruction profiles and a source-derived ChatGPT companion for a scoped, evidence-based engineering workflow.</p>

<p align="center">🌐 <strong>English</strong> · <a href="README.zh-CN.md">简体中文</a></p>

<p align="center">
  <a href="#-install-the-codex-profile"><img src="https://img.shields.io/badge/PowerShell-7.2%2B%20required-396ab4?style=flat-square&amp;labelColor=555555" alt="PowerShell 7.2 minimum for Codex profile installation"></a>
  <a href="LICENSE"><img src="https://img.shields.io/badge/License-MIT-456e91?style=flat-square&amp;labelColor=555555" alt="MIT license"></a>
</p>

> [!IMPORTANT]
> Community-maintained and opinionated; not an official OpenAI project. Instructions do not provide a security sandbox or replace command review, platform permissions and backups.

[Quick Start](#quick-start) · [Copy-ready ChatGPT Instructions](chatgpt/governance-v0.3/COPY-READY.md) · [Agent Installation](#-install-the-codex-profile) · [Customization](#-customization-and-placeholders) · [Canonical Memory Spec](docs/canonical-memory-spec.zh-CN.md) · [Research](docs/research/issue-13/RESEARCH-REPORT.md)

## ✨ Why this project exists

ChatGPT prepares a bounded task; Codex inspects the actual checkout, executes that task and returns evidence for review. Separating these responsibilities helps keep proposals distinct from repository facts, avoids turning simple commands into agent workflows, and makes continued work easier to review.

These are workflow responsibilities, not changes to platform instruction priority. Codex can still plan the local steps needed to execute an authorized task.

## 🤝 Paired ChatGPT / Codex workflow

| System | Owns |
|---|---|
| ChatGPT | Accuracy, conversation scope, Direct Shell / Codex routing, architecture discussion, model/reasoning recommendations, prompt design, cross-session planning and result review |
| Codex | Repository inspection, scoped changes, context-dependent commands, worktree protection, tests, project fact isolation and concise factual handoff |

Small deterministic commands normally stay in Direct Shell Mode: give the user a copyable command, purpose and expected result. Repository-dependent investigation, edits, worktree protection and test/fix/retest belong in Codex Task Mode. Keep simple commands inside a larger audit when splitting would harm safety or reproducibility.

Model and reasoning recommendations stay **outside** the copyable execution prompt. They are choices for the user's UI; the prompt must not tell Codex to switch models.

See the [paired workflow and 12-point consistency review](docs/PAIRED-WORKFLOW.md).

Cross-assistant shared memory is specified separately in the [Canonical Agent Memory Specification](docs/canonical-memory-spec.zh-CN.md) (in Chinese; experimental). It defines a private canonical memory repository, proposal-only writes via pull requests, and an optional experimental Steward role. No memory synchronization is implemented or verified yet.

External skill installation trust rules are specified in [docs/skill-trust-rules.zh-CN.md](docs/skill-trust-rules.zh-CN.md) (in Chinese; experimental): verifiable source only, leaderboard rank is not trust, install-time execution requires human review, and every installation is recorded for traceability.

## Quick Start

- **ChatGPT.** For standalone chats, copy Global Core. For projects, choose one of six complete presets by purpose. Use the picker for scenarios and paste locations, or open the copy-ready page. [Configuration picker](chatgpt/governance-v0.3/README.md) · [Copy-ready page](chatgpt/governance-v0.3/COPY-READY.md)
- **Codex.** Choose Minimal, Standard or Strict for the execution client and follow the existing installation steps. [Install the Codex profile](#-install-the-codex-profile)
- **Research.** Inspect the observations, counterexamples and limits behind the configuration. [Research report in Chinese](docs/research/issue-13/RESEARCH-REPORT.md). Grok Bot results through 2026-12-15 are recorded separately. [Grok Bot record](docs/research/grok-bot-2026-12/RESEARCH-RECORD.md)

## 🚀 What is included

| Component | Purpose |
|---|---|
| `profiles/minimal` | Essential scope, privacy, Git, validation and handoff safeguards |
| `profiles/standard` | Recommended default with workspace, remote-operation, documentation and compact context guidance |
| `profiles/strict` | Modular entry plus `personal-rules/` for routing, Git review, verification, context, history, recovery and handoff |
| `profiles/cursor/strict` | Cursor always-on Strict entry and the account User Rule pastes |
| `chatgpt/custom-instructions.zh-CN.txt` | Plain, directly copyable instructions generated from the supplied ChatGPT source |
| `scripts/Initialize-LocalWorkspace.ps1` | Creates ignored private settings and a rendered Strict source package |
| `scripts/Install-CodexAgents.ps1` | Renders a profile for Codex, Grok, Grok Bot or Cursor. Codex backs up files it replaces. Cursor does not overwrite an existing destination |
| `scripts/New-PublicSnapshot.ps1` | Sanitizes private Strict or ChatGPT inputs, checking all candidates before writing |
| `scripts/Test-Repository.ps1` | Runs syntax, privacy, artifact and isolated workflow checks |
| `scripts/Bootstrap-CodexAgents.ps1` | Visible clone/update and initialization flow; no pipe-to-shell execution |
| `.local/` and `.ai/` | Ignored private inputs, test fixtures and local operational records |

The repository root `AGENTS.md` governs maintenance of this repository. Installable instructions live under `profiles/`.

## 🌐 Rule language

English is canonical for the installable Codex rules. User-facing explanations use the configured language. The ChatGPT companion preserves its supplied Simplified Chinese language. English and Chinese documentation explain the same setup and boundaries; language alone does not ensure reliable behavior.

## 🧭 Profiles and personal choices

| Profile | Best for | Main trade-off |
|---|---|---|
| Minimal | Small repositories and short tasks | Least process, limited continuity |
| Standard | Most personal and open-source projects | Balanced safety and context |
| Strict | Continuing, staged or recovery-sensitive work | More files and explicit module-reading duties |

Minimal, Standard, and Strict are **alternative profiles selected at installation**, not concurrent or automatically switching modes. Direct Shell Mode and Codex Task Mode are **task-routing choices**, not profile names or UI modes.

Strict installs an entry plus eight supporting files: **seven task-triggered rule modules** and a human-maintained `INDEX.md`. Modules are **not automatically imported by Markdown links**: the entry tells Codex when to read them with a file-reading tool. Missing required modules stop dependent work. `INDEX.md` is not a mandatory execution step.

Workspace layout, Chinese explanations, the ChatGPT/Codex split, authorization markers, detailed history and the two-cycle repair budget in Strict are personal workflow choices. Review them before adopting them. Minimal and Standard retain their existing templates; they do not promise Strict's detailed routing and history rules.

## 📦 Install the Codex profile

Requirements: Git and PowerShell 7.2 or newer. Checks were executed with PowerShell 7.6.3; the minimum version was not separately tested.

```powershell
git clone https://github.com/forgottenlab/codex-agents-playbook.git
Set-Location .\codex-agents-playbook
pwsh -NoProfile -File .\scripts\Initialize-LocalWorkspace.ps1
```

Initialize once. If `.local/user-settings.psd1` already exists, review and preserve it rather than rerunning with `-Force`. Initialization creates private inputs; it does not install global rules unless `-InstallGlobal` is explicitly supplied.

Review paths, identity and language in the settings, then preview and install:

```powershell
pwsh -NoProfile -File .\scripts\Install-CodexAgents.ps1 `
  -Profile strict -SettingsPath .\.local\user-settings.psd1 -WhatIf

pwsh -NoProfile -File .\scripts\Install-CodexAgents.ps1 `
  -Profile strict -SettingsPath .\.local\user-settings.psd1
```

Choose `standard` for the recommended lighter default. The default target is `%USERPROFILE%\.codex\AGENTS.md`; use `-TargetPath` for another Codex home or a local preview. Strict's modules go into `personal-rules/` beside that target. Do not copy only the Strict entry.

Existing files being replaced receive a shared timestamp-and-random-suffix backup. Unrelated files remain in place. Installation is a sequence of writes, not a transactional update; if interrupted, inspect the backups and restore the affected entry and modules as a set before retrying.

Review any existing `AGENTS.override.md` and custom `CODEX_HOME`: they can change which global file is read. Start a new Codex session and verify the active instruction sources after installing. See [official instruction discovery](https://learn.chatgpt.com/docs/agent-configuration/agents-md).

## Install for Grok Build

Omitting `-Client` selects Codex and its existing Standard default. Grok Build supports only the global Strict layout. Supply private settings and preview the resolved home before installing.

```powershell
pwsh -NoProfile -File .\scripts\Install-CodexAgents.ps1 `
  -Client Grok -Profile strict -SettingsPath .\.local\user-settings.psd1 -WhatIf
```

Remove `-WhatIf` to install. Set `-TargetDirectory` to select a fixture or another Grok home. Otherwise the installer reads `GROK_HOME`, then falls back to the user's `.grok` directory. Grok loads `rules/playbook-entry.md` at discovery. Its seven companion files live in `playbook/modules/` and are read on demand. Skills, trust settings and existing user rules have independent lifecycles. This installer does not manage Grok Build `skills/`. Each changed installation records a recovery batch outside the rules directory. See [conflicts and batch recovery](docs/CUSTOMIZATION.md#grok-strict-updates-and-recovery).

## Install the Grok Bot skill

Grok Bot has no `~/.grok` rules file. `-Client GrokBot` supports only the global Strict layout and uses the same Strict modules and private settings as Grok Build. The installed result is a skill pack named `playbook-strict`. Grok Bot loads `SKILL.md`. Its seven companion files live in `modules/` and are read on demand. Public templates keep placeholders such as `{{WORKSPACE_ROOT}}`, `{{PROJECTS_DIR}}` and `{{PREFERRED_LANGUAGE}}`. Supply private settings and preview the resolved directory before installing.

This installer writes only that exported pack. The entry in this repository still uses the shared Strict wording, including a ChatGPT planning sentence and `ALLOW_*` markers. A personal single-file skill can also be installed; when standing behavior names it, that skill is the one to load. See [two skills](docs/CUSTOMIZATION.md#two-grok-bot-strict-skills).

```powershell
pwsh -NoProfile -File .\scripts\Install-CodexAgents.ps1 `
  -Client GrokBot -Profile strict -SettingsPath .\.local\user-settings.psd1 -WhatIf
```

Remove `-WhatIf` to install. Set `-TargetDirectory` to the skills root, the directory that should contain `playbook-strict/`, not the skill folder itself. Otherwise the installer reads `GROK_BOT_SKILLS`, then falls back to `~/agent-data/workflows`. Pass `-TargetDirectory` when the skill library is elsewhere.

Running the installer on the computer that should read the skill writes the pack in place. From another machine, copy the rendered `playbook-strict` directory into that library. Do not commit the rendered pack, and do not fetch this repository at runtime to load the modules. This repository only installs the skill pack: it does not add scheduled jobs, and it does not write always-on instructions into a running assistant. Recovery uses the Grok batch command with `-Client GrokBot`. See [the skill pack](docs/CUSTOMIZATION.md#grok-bot-skill-pack).

Installation alone does not load the skill, read its modules, or prove that the model followed project standards. Before sensitive Git or GitHub work, explicitly ask the assistant to load `playbook-strict`. Details: [usage and compliance limits](docs/CUSTOMIZATION.md#grok-bot-usage-and-compliance-limits).

## Install for Cursor

`-Client Cursor` installs the shared Strict playbook onto Cursor's own instruction surfaces. It supports only `-Profile strict`. Omitting `-Client` still selects Codex and does not write a Cursor file. This is a personal user-level install. It does not write a repository `AGENTS.md` or a repository `.cursor/rules/` directory, it does not install a Cursor Skill, and it does not use `~/.codex/AGENTS.md`.

The local always-on file is `%USERPROFILE%\.cursor\rules\playbook-strict.mdc` (macOS and Linux: `~/.cursor/rules/playbook-strict.mdc`), with `alwaysApply: true`. A plain `.md` file in `.cursor/rules` is ignored. Seven shared Strict modules are installed beside it under `%USERPROFILE%\.cursor\playbook-strict\`. Cursor does not inline `@file` references, so the short entry tells the agent to read those module files with tools before the work they govern. The always-on body stays well under 500 lines. Public templates keep placeholders such as `{{WORKSPACE_ROOT}}` and `{{PREFERRED_LANGUAGE}}` until install time.

If `playbook-strict.mdc` or a sibling module already exists with different content, the installer stops and leaves that file unchanged. Matching files are left in place. `-Force` does not replace them. Move the existing files aside yourself before installing a changed copy.

The rule can only advise on model choice: choose a model by the task, do not default to Auto, and if Auto is in use do not use Fast unless you explicitly ask. The assistant cannot lock the model picker and cannot switch Auto or Fast. The rule does not change the running model.

Local `~/.cursor/rules` does not reach Cloud Agents, and the hosted VM does not have the home-folder modules. Account User Rules are not a filesystem the installer can write. Preview or install prints a block to paste into **Cursor → Customize → Rules**, plus a shorter optional Cloud paste (Auto/fast advice, and follow Strict when the modules are in the repository). Paste one block, not both. These rules do not apply to Tab or Bugbot.

```powershell
pwsh -NoProfile -File .\scripts\Install-CodexAgents.ps1 `
  -Client Cursor -Profile strict -SettingsPath .\.local\user-settings.psd1 -WhatIf
```

Remove `-WhatIf` to install. Set `-TargetDirectory` to another Cursor home or a fixture. Otherwise the installer uses `%USERPROFILE%\.cursor` when `USERPROFILE` is set, and otherwise the current home directory. See [Cursor Strict](docs/CUSTOMIZATION.md#cursor-strict).

## 💬 Copy the ChatGPT instructions

For a new setup, use [governance v0.3](chatgpt/governance-v0.3/COPY-READY.md) Global Core as the standalone global default. The existing companion is a legacy compatibility alternative; do not install both. If you want to keep or restore the original paired workflow, open [custom-instructions.zh-CN.txt](chatgpt/custom-instructions.zh-CN.txt), select its entire contents and paste them into the ChatGPT custom-instructions field. Copy only the file contents. The file contains instructions without a surrounding explanation or code fence.

The generator enforces this release's 5,000-character budget using conservative UTF-16 counting, including whitespace. The supplied source leaves room below that budget. Verify the field offered by your account; this repository does not test a live ChatGPT UI or change your account settings.

Review the language, workflow and model-selection guidance before saving. The companion uses model capability categories rather than freezing a model catalog.

## Export the experimental ForgottenLab skill

[`SKILL.md`](skills/forgottenlab-engineering/SKILL.md) is the shared entry point. Both targets include the on-demand [runtime guide](skills/forgottenlab-engineering/references/runtime.md) and v1 configuration schema. The ChatGPT target also includes [the plugin manifest and icon](plugins/forgottenlab-governance/) and enables implicit invocation. The standalone Codex target bundles the PowerShell resolver and disables implicit invocation.

The private `0.2.0-phase.2` candidate ships `forgottenlab-engineering`. An explicitly adopted configuration takes precedence over the optional default. Without a declared configuration, the candidate follows the [central engineering standards](https://github.com/forgottenlab/.github/tree/main/docs/standards) only for verified ForgottenLab targets. For contributions, the actual PR base determines the target. The ChatGPT candidate has limited scenario-based acceptance, described below.

From the repository root, use PowerShell 7.2 or later. Choose two new bundle paths under an existing directory outside the repository and skill discovery locations. Keep the paths from this example to verify the outputs in the same shell.

```powershell
$plugin = Join-Path ([IO.Path]::GetTempPath()) ('forgottenlab-plugin-' + [guid]::NewGuid().ToString('N'))
$codexSkill = Join-Path ([IO.Path]::GetTempPath()) ('forgottenlab-skill-' + [guid]::NewGuid().ToString('N'))
pwsh -NoProfile -File ./scripts/Export-GovernanceSkill.ps1 -Target ChatGPTPlugin -OutputDirectory $plugin -WhatIf
pwsh -NoProfile -File ./scripts/Export-GovernanceSkill.ps1 -Target ChatGPTPlugin -OutputDirectory $plugin
pwsh -NoProfile -File ./scripts/Export-GovernanceSkill.ps1 -Target CodexSkill -OutputDirectory $codexSkill
```

Both bundles include `build-manifest.json` with source and payload hashes, and `SHA256SUMS.txt` with paths relative to the bundle. Verify those paths with `Get-FileHash -Algorithm SHA256`. The ZIP digest covers the archive bytes. The skill directory digest covers the bytes of `SHA256SUMS.txt`. Repeated builds in the same environment are tested. Identical bundles are reused, and conflicts require a new output path.

These commands only export files. Use dedicated output bundles so you can remove them as ordinary directories after inspecting their contents. Keep private ZIPs and cloud-generated identity fields out of source control. Installation, cloud upload, cross-project triggering and public distribution require separate validation or authorization.

The [ForgottenLab mark](plugins/forgottenlab-governance/assets/mark.svg) may be distributed with this project. Use of the mark to represent ForgottenLab requires separate permission.

## Configure governance rules locally

Use PowerShell 7.2 or later to maintain a user-owned `governance.json`. The setup command previews the rules a task could use. Give the candidate skill a specific configuration location. Save updates to the same location to change what later tasks read, with no plugin rebuild. Follow reads the current branch revision for each relevant task. Pin uses the supplied commit until you change the reference.

From the repository root, create the private directory and run the setup questions. You can also pass `-InputPath` to load a complete, validated configuration.

```powershell
New-Item -ItemType Directory -Path .local -Force | Out-Null
$config = './.local/governance.json'
$target = 'example-org/example-repo' # Replace with the target repository or PR base.
pwsh -NoProfile -File ./scripts/Configure-Governance.ps1 Init -Path $config
pwsh -NoProfile -File ./scripts/Configure-Governance.ps1 Validate -Path $config
pwsh -NoProfile -File ./scripts/Configure-Governance.ps1 Preview -Path $config -TargetRepository $target
```

Set the scope to an exact `owner/repo` or `owner/*`. Choose a default for Git, Issue, Pull Request, public documentation, Release and Licensing, then override individual modules as needed.

| Mode | Use it to |
| --- | --- |
| `builtin` | Use ForgottenLab's central engineering standards. |
| `custom` | Use only the user-selected GitHub repositories and rule paths. |
| `hybrid` | Combine explicitly selected sources, including the reserved `forgottenlab` source when desired. |
| `disabled` | Skip a module and its source reads. |

The [JSON example](examples/governance.example.json) uses fictitious names and paths. It uses custom rules by default, adopts ForgottenLab for Release, combines sources for Licensing and disables documentation. Replace the example scope, repository and paths. The [v1 schema](schemas/governance-config.schema.json) describes the file shape. Follow resolves a branch to a commit for the current preview. Pin uses a full commit SHA. A Snapshot requires explicit approval, its original commit, relative local paths and SHA-256 hashes. Missing sources are reported and independent sources are still checked.

`Preview` lists configured sources without making network requests. Add `-ReadPublicRules` for an explicit anonymous read from public GitHub repositories and `-ReadSnapshots` for approved local copies. The report gives the requested ref, verified revision, path, file digest and status for each source. `ready` means the selected files were read and evidence is ready to inspect. `applied` remains false because no client runtime applied the rules. Private GitHub access is outside this command's current scope.

Conflict handling defaults to `ask`. Rule files in the structured JSON form `{"rules":{"git.subject":"imperative"}}` allow literal-field decisions with `prefer-custom`, `prefer-builtin` or `explicit-override`. For the last policy, map each field to its winning source ID under `overrides`. Mixed or differing Markdown evidence requires review. Source documents cannot grant permissions or override mandatory project or host rules.

Use `Show` to view your saved configuration. `Update` asks which default, module or source to change, or accepts `-InputPath` for a complete replacement. `Reset` returns the file to the unconfigured state. Updates and resets preview the changes and retain the previous bytes as a sibling `.bak-*` file when saved.

```powershell
pwsh -NoProfile -File ./scripts/Configure-Governance.ps1 Update -Path $config -WhatIf
pwsh -NoProfile -File ./scripts/Configure-Governance.ps1 Reset -Path $config -WhatIf
```

Remove `-WhatIf` to save. To recover an unreadable configuration, use `Update -InputPath <backup> -Recover` with a previously validated backup. Keep user files, backups and private repository details outside source control. The command stores no credentials.

`Validate` is the full configuration check. JSON Schema checks structure. Runtime validation also rejects duplicate keys and checks references, override membership, Snapshot file mappings, and that `hybrid` has at least two distinct source IDs. Repeated IDs are allowed alongside another valid ID, and different IDs can point to the same physical file.

An `explicit-override` requires the named source to supply the structured field. If that source is unavailable or the field is missing after reading, the decision is `needs-review` and retains the other candidates. A preview without a read reports the field as `not-read`. Source SHA-256 covers the original file bytes, including BOM and line endings. Commit SHA, Git Blob SHA, and export bundle hashes identify different objects.

### Adopt a configuration for a project

Copy one line into the project instructions or task and replace the example repository and location. In Codex, use an explicit skill invocation. For the project-file option in ChatGPT, attach or mount the exact file and make the name unambiguous. Several projects can declare the same configuration location if their repositories are in its `scope`.

```text
For governance tasks in example-org/example-app, adopt the local file ./governance.json relative to the target repository root.
For governance tasks in example-org/example-app, adopt the governance.json file I supplied in this ChatGPT project's sources.
For governance tasks in example-org/example-app, adopt GitHub example-org/team-rules, Follow main, file config/governance.json.
```

The Codex candidate can use the bundled PowerShell resolver with approved filesystem and GitHub access. The ChatGPT candidate provides a guide for an accessible project file or an already authorized read-only GitHub channel, subject to the host's actual capabilities. If the complete configuration or a required revision cannot be verified, the affected decision waits. Model-assisted review gives a tentative preview when deterministic validation is unavailable. A declared configuration that is missing, invalid, or out of scope suppresses the private default.

Check the configuration and rule evidence separately. For a rule actually used, ask for its repository, commit, path and relevant clause. If a source is unavailable, independent work can continue. The resolver and `Preview` report `applied: false`.

For ChatGPT `0.2.0-phase.2`, E04-A through E04-D received `PASS_WITH_LIMITATIONS`. Observable behavior matched expectations for reading valid configurations, selecting custom sources and pinned revisions, disabling modules, and rejecting invalid configurations. E04-A and E04-B omitted some fixed bilingual PR headings. E04-B did not independently verify the target repository's contribution rules. Native evidence for implicit invocation, actual read traces, and zero rule reads was incomplete. The E04-E control without the plugin was not run. These observations cover those ChatGPT scenarios. Codex model behavior and private GitHub access remain unverified.

#### Limited adoption in RouteQuay

On 2026-12-25, the first real-project trial of the ChatGPT `0.2.0-phase.2` candidate received `LIMITED_ADOPTION_PASS`. The existing RouteQuay project retained its global instructions and project-specific rules. A short skill adoption statement with a fallback to the same source replaced the duplicated central standards. The task message did not explicitly invoke the plugin or supply an additional governance JSON file.

The read-only task reviewed the root README layout, language navigation, and badges. Independent review of the output confirmed that it identified the target and the `documentation` module, resolved the actual Follow revision, considered both repository requirements and the central documentation standard, and checked both READMEs, the dependency manifest, license, and CI workflows. It distinguished required rules from flexible navigation guidance and respected the read-only boundary. A separate check found that the shared component guidance for TypeScript, Node.js, the license, and static badge colors matched the repository. References: [RouteQuay at the reviewed commit](https://github.com/forgottenlab/RouteQuay/tree/0bd66d35ce8a5cfa0f3967d61644323bfa3ebc90) and [the central documentation standard at the resolved commit](https://github.com/forgottenlab/.github/blob/fede57a0958cf2540ab86089d3d2742389141b21/docs/standards/DOCUMENTATION.zh-CN.md).

The result covers the observable behavior in this scenario. Native evidence of implicit plugin invocation, reliability across projects or models, live badge rendering and refresh, actual Codex model invocation and compliance, and private GitHub rule sources remain unverified. Token use, latency, and subscription usage savings were not measured. All E04 limitations above still apply.

## 🔐 Private source to public snapshot

```text
Installed/local Codex instructions       User-supplied ChatGPT instructions
             ↓ copy/reconcile privately              ↓
.local/AGENTS.source.md + personal-rules/    .local/chatgpt-custom-instructions.source.txt
             ↓ sanitize and review                   ↓
profiles/strict/ entry + modules           chatgpt/custom-instructions.zh-CN.txt
             ↓ render
User's local Codex installation
```

Keep machine values in `.local/user-settings.psd1`. Before reconciling an existing private source, back it up. Copy and review the installed entry **and its modules**; initialization alone renders the public template and does not discover installed changes.

```powershell
pwsh -NoProfile -File .\scripts\New-PublicSnapshot.ps1
pwsh -NoProfile -File .\scripts\New-PublicSnapshot.ps1 -Kind ChatGPT
pwsh -NoProfile -File .\scripts\Test-Repository.ps1
git diff --check
git status --short
git diff
git diff --cached
```

Missing or empty ChatGPT input fails without replacing its public output. Generation removes presentation separators and Markdown heading syntax, normalizes line endings and sanitizes configured values; it does not invent active instructions. If privacy replacement leaves a placeholder in the copyable ChatGPT text, generation stops for manual review.

See [privacy and sanitization](docs/PRIVACY-AND-SANITIZATION.md) for the transformation boundary and private-source workflow.

## 🧩 Customization and placeholders

| Placeholder | Setting |
|---|---|
| `{{WORKSPACE_ROOT}}` | Workspace root |
| `{{PROJECTS_DIR}}` | Long-term projects |
| `{{AUTOMATIONS_DIR}}` | Persistent automation |
| `{{SANDBOX_DIR}}` | Temporary experiments |
| `{{ARCHIVED_DIR}}` | Archives |
| `{{TEMPLATES_DIR}}` | Reusable templates |
| `{{USER_PROFILE}}` | Current OS user profile, supplied by the installer |
| `{{GITHUB_USERNAME}}` | GitHub identity, when used in a template |
| `{{PREFERRED_LANGUAGE}}` | Language for user-facing explanations |

Use your own values in private settings, starting from [the example](examples/user-settings.example.psd1). Public Codex templates retain placeholders; rendered local files must contain none. The public repository URL identifies this project intentionally; downstream forks should review it. See [customization](docs/CUSTOMIZATION.md).

## 🛡️ Authorization and privacy boundaries

Strict's `ALLOW_REMOTE_READONLY=true`, `ALLOW_REMOTE_VALIDATE=true`, `ALLOW_DEPLOY=true` and `ALLOW_SECRET_FILE_MOVE=true` are task-policy signals. They do not grant OS permissions, authenticate an account or override platform controls. A marker authorizes only its stated scope. The exported Grok Bot skill entry still requires those markers. A personal Grok Bot skill already in use can authorize the same remote reads, remote validation, deployment, and secret-file moves by explicit confirmation instead. That confirmation rule is not in the exported entry. See [two skills](docs/CUSTOMIZATION.md#two-grok-bot-strict-skills).

Never publish `.local/`, `.ai/`, rendered private files, credentials, session files or private operational records. Regex scans cannot prove absence of personal data: independently review names, paths, hosts, email addresses, project references and links.

## 🧪 Validation

```powershell
pwsh -NoProfile -File .\scripts\Test-Repository.ps1
```

The suite parses `.ps1` and `.psm1`, scans public files, checks documented placeholders, supporting modules, ChatGPT length and relative file links, then exercises installation and generation under ignored `.local/validation-*` fixtures. Fixtures are retained for review. Tests never install global rules or contact remote services.

The consistency review is a human assessment recorded in [the paired workflow](docs/PAIRED-WORKFLOW.md); automated checks do not establish model compliance. The Windows fixture exercises interrupted Grok and Grok Bot installation and batch recovery. The same fixture renders the Grok Bot skill pack and checks its routes, placeholders, privacy and batch recovery on every platform. It also installs Cursor Strict into an isolated directory and checks routing, rendered placeholders, the refusal to overwrite an existing file, and privacy. External link availability, ChatGPT UI behavior, Grok Bot UI behavior, Cursor UI behavior, interrupted Codex installation and other filesystem failures remain outside this check.

## 🧱 Repository layout

```text
codex-agents-playbook/
├─ AGENTS.md                     # repository maintenance rules
├─ README.md / README.zh-CN.md
├─ profiles/
│  ├─ grok/strict/playbook-entry.md  # Grok native entry
│  ├─ grok-bot/strict/SKILL.md       # Grok Bot skill entry
│  ├─ cursor/strict/                 # Cursor always-on entry and Cloud pastes
│  ├─ minimal/AGENTS.template.md
│  ├─ standard/AGENTS.template.md
│  └─ strict/
│     ├─ AGENTS.template.md
│     └─ personal-rules/
├─ chatgpt/custom-instructions.zh-CN.txt
├─ skills/forgottenlab-engineering/  # shared skill source
├─ plugins/forgottenlab-governance/  # manifest and icon
├─ scripts/
├─ examples/
├─ docs/
├─ .local/                       # ignored private source and fixtures
└─ .ai/                          # ignored local continuity
```

## 🗺️ Roadmap

Scenario-based model behavior checks, macOS/Linux installers, tagged bootstrap checksums and versioned migration tooling remain possible future work. A roadmap does not authorize implementation.

## 🤝 Contributing

Read [CONTRIBUTING.md](CONTRIBUTING.md). Rule changes should identify an observed failure mode, cost and validation method. Keep changes focused and review public diffs before staging explicit files.

## 📜 License

MIT License. See [LICENSE](LICENSE).
