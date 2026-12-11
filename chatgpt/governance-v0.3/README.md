# ChatGPT governance v0.3

[简体中文](README.zh-CN.md)

## Quick Start

Open a TXT below, copy its entire body including the project purpose line, paste it into the indicated setting and save. Reopen the setting and check the final paragraph. Preserve existing custom instructions before replacing or merging them. Each project preset includes the common rules. Global Core also works independently for standalone chats. All six project options require access to edit the target project instructions.

| Configuration | Use | Minimum prerequisite | Paste into |
|---|---|---|---|
| [Global Core](GLOBAL-CORE-v0.3.txt) | Everyday standalone chats | Can edit personal settings | Personalization → Custom instructions |
| [01 General project](presets/01-general.txt) | Discussion or study | Can edit project instructions | Project instructions |
| [02 Independent exploration and research](presets/02-exploration-research.txt) | Compare sources | A research question | Project instructions |
| [03 Independent software engineering](presets/03-engineering-independent.txt) | Discuss engineering design | An identifiable project | Project instructions |
| [04 Engineering with Codex](presets/04-engineering-codex.txt) | Delegate repository work | Confirm checkout, client and authority at handoff | Project instructions |
| [05 Multi-repository work with Codex](presets/05-multi-repository-codex.txt) | Coordinate components | Identify each participating repository | Project instructions |
| [06 Engineering research with Codex](presets/06-research-codex.txt) | Investigate engineering questions | Scope the question and authorize any execution | Project instructions |

Choose one preset by purpose. Default use requires no installer, uploaded source, manual assembly or research reading. Codex Minimal / Standard / Strict independently govern the execution client.

## Customization

For a custom project, prepend a purpose line and copy the relevant section bodies from [POLICY-MODULES](POLICY-MODULES.md) in the order below. Paste the combined text into project instructions. When the project explicitly adopts an external policy, optionally append external-sources and specify owner, scope, version strategy and handling of outages or conflicts. [Source templates](SOURCE-TEMPLATES.md) support optional facts, decisions, evidence and handoffs. Upload only authorized, populated material. Change shared clauses in the maintenance source first, then rebuild and compare affected presets.

| Preset | Modules |
|---|---|
| 01 | project-core |
| 02 | project-core + research |
| 03 | project-core + engineering |
| 04 | project-core + engineering + agent-collaboration |
| 05 | project-core + engineering + agent-collaboration + multi-repository |
| 06 | project-core + engineering + agent-collaboration + research |

## Codex handoff example

Format example only. For a task requiring repository inspection, assume this model and High are available in the target client. Set them in the UI. For ordinary discussion or a simple command, answer directly.

- **Conversation**: New — independent module compatibility review
- **Model**: gpt-6.2-astra
- **Reasoning**: High
- **Reason**: Conflicting evidence across modules requires repository access and multi-file reasoning. A fresh chat can review the design independently.
- **Conversation Name**: Module compatibility review

Native Action is optional. For New or Fork, suggest a name. Keep the title for Continue or Resume by default. Use a confirmed rename menu or shortcut at a natural pause. If using the separate `/rename` command, allow for an assistant confirmation and check the main task before continuing. Submit the task once. A Tab suggestion fills the composer with a draft. Review its scope, evidence and authority directly. Confirm authorization for scope changes, release, deletion or other high-risk actions before sending. Copy only the task below.

> Read the module and consumer interfaces in the authorized checkout. Report compatibility conflicts with file references and identify missing evidence. Limit the review to reading the repository.

## Version and verification

Public derivative of the recovered personal v0.3 trial candidate. The public edition revises agent-collaboration and presets 04–06 for naming and suggested drafts. Global Core, the other modules, presets 01–03 and source templates retain the trial wording. The runtime rules retain the Chinese response preference. The template heading retains its source revision v0.2. The English guide describes adoption. Seven exploratory cases ran on v0.2. Verification of v0.3 is static. Revised model choice, output scope and native actions await targeted checks and use.

[Text metrics](TEXT-METRICS.json) · [SHA-256](SHA256SUMS.txt)
