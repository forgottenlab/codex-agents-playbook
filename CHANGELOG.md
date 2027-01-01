# Changelog

All notable changes to this project will be documented in this file.

## [Unreleased]

### Changed

- Slim the ChatGPT v0.3 Global Core and six standalone project presets; keep the legacy companion as an alternative, consolidate repeated rules, and move detailed Codex handoff guidance to an optional reference. Regenerate copy blocks, text metrics and checksums. Behavior remains unverified.

- Record the 2026-12-25 RouteQuay ChatGPT README review as `LIMITED_ADOPTION_PASS` for the observable behavior in that scenario, with the existing E04 limitations preserved.

- Route eligible governance tasks through an explicitly adopted v1 configuration before the private default. Update the `forgottenlab-governance` candidate to `0.2.0-phase.2` with shared on-demand references and a self-contained Codex resolver.
- Record ChatGPT E04-A through E04-D as `PASS_WITH_LIMITATIONS` for observed configuration handling, custom sources, pinned revisions, disabled modules, and invalid configuration rejection. A and B omitted some fixed bilingual PR headings, and B did not independently verify the target repository's contribution rules. Native evidence for implicit invocation, actual read traces, and zero rule reads was incomplete. The E04-E control without the plugin was not run. Codex model behavior and private GitHub access remain unverified.

- Check explicit governance overrides against the named source and calculate source SHA-256 from original file bytes. Document runtime checks for distinct hybrid source IDs.

- Documented the split between the exported Grok Bot pack `playbook-strict` and a personal single-file skill already in use. The exported entry still uses the ChatGPT planning sentence and `ALLOW_*` markers. The export was not rewritten.
- Extended the Grok Bot research record through 2026-12-15 with a closed governance experiment that ended in LIMITED ADOPTION. Formal standing behavior stayed BLOCKED; the public export pack was not rewritten in that experiment; open export-side follow-ups remain in issues #20 and #21.
- Recorded methods and limits from that experiment: S1-S7 scoring, P1-S evidence boundaries, P2 PARTIAL PASS counterexamples (dual Strict load, Subagent, duplicate reads, unnecessary bare clone), a P2-D integrity stop, FINAL negative and Squash regression results, and an explicit NOT RUN list. No token or latency savings claim.
- Corrected earlier wording in that record: `personal-playbook-strict` already tells an ordinary chat not to write a full `.ai` history pack. The exported entry and the shared history module still do not.

### Added

- Added experimental [external skill installation trust rules](docs/skill-trust-rules.zh-CN.md) in Chinese (verifiable source, no install-time auto-execution without human review, traceable installation records), with routing pointers in the Strict profile template and the copy-ready ChatGPT instructions.

- Added the experimental [Canonical Agent Memory Specification v0.2](docs/canonical-memory-spec.zh-CN.md) in Chinese, including an optional Steward role.

- Added experimental user-owned governance JSON and a local setup and preview command with per-module source selection, revision evidence and recoverable updates.

- Added experimental ForgottenLab engineering skill exports for ChatGPT and Codex. Both use the same maintained skill and produce a build manifest and SHA-256 checksums. The export command previews or writes a standalone bundle.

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
