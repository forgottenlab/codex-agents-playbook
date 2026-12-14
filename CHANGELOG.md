# Changelog

All notable changes to this project will be documented in this file.

## [Unreleased]

### Changed

- Documented the split between the exported Grok Bot pack `playbook-strict` and a personal single-file skill already in use. The exported entry still uses the ChatGPT planning sentence and `ALLOW_*` markers. The export was not rewritten.
- Added a Grok Bot research record for results already on file through 2026-12-14. Open follow-up work stays in issues and is not written up as completed.
- Corrected that record: `personal-playbook-strict` already tells an ordinary chat not to write a full `.ai` history pack. The exported entry and the shared history module still do not.

### Added

- Added the ChatGPT governance v0.3 configuration picker, six complete project presets and Issue #13 research evidence. The public collaboration rules cover optional chat naming and review of predicted task drafts.

- Added a Cursor Strict profile and `-Client Cursor`. The installer writes a user-level `rules/playbook-strict.mdc` with `alwaysApply: true` and seven sibling Strict modules, refuses to overwrite an existing destination, and prints a User Rule paste for Cloud Agents. Codex, Grok and Grok Bot behavior is unchanged.

## [1.0.0] - 2026-12-01

### Changed

- Clarified the Grok Bot install wording in English and Simplified Chinese, and removed machine-specific skill-library paths from the public docs.
- Strict routes GitHub operations to the Git review module and development network diagnostics to the execution module in both Codex and Grok. The shared rules cover tool choice, authorization, remote write verification and private network settings.

- The ChatGPT companion now checks current product support and account-visible choices when recommending a specific Codex model, and qualifies recommendations when evidence is unavailable.
- Clarified template rendering, Codex instruction discovery, and instruction authority in both customization guides.
- Distinguished installation profiles from task routing in both READMEs and recorded limited owner-observed runtime smoke checks in paired-workflow documentation.
- Strict is now an entry plus explicitly loaded supporting modules, synchronized from installed rules.
- Install and sanitize the full package; validate candidates before publishing and back up all replaced files.
- Initialize with a no-write WhatIf path; retain unrelated local modules.

### Added

- Added a Grok Bot Strict skill export named `playbook-strict`. `-Client GrokBot` renders the shared Strict modules and a skill entry from private settings. Public templates keep placeholders. Codex remains the default client.
- Added explicit Grok Build Strict installation, with one native rule, seven on-demand companions, conflict checks and batch recovery. Codex remains the default client.

- Source-derived, directly copyable ChatGPT companion with a 5000-character budget.
- Bilingual paired-workflow guidance and a 12-point consistency review.
- Artifact, link and isolated workflow validation; private local continuity is ignored.
- Minimal, standard, and strict `AGENTS.md` templates.
- Private local source and sanitized public snapshot workflow.
- Interactive PowerShell initialization and installation.
- Public-safety scanning for configured private values and common credentials.
- Bilingual onboarding, customization, and privacy documentation.

### Security

- `.local/` is ignored and reserved for machine-specific configuration.
- Authorization markers are explicitly documented as prompt-level policy signals, not sandbox permissions.
