# ChatGPT governance v0.3

[简体中文](README.zh-CN.md)

## Quick Start

Open a configuration in the [copy-ready page](COPY-READY.md) and expand it, or open its TXT. Copy the entire body, including any project purpose line, paste it into the indicated setting and save. Reopen the setting and check the final paragraph. Preserve existing custom instructions before replacing or merging them. Each project preset includes the common rules. Global Core also works independently for standalone chats. All six project options require access to edit the target project instructions.

| Configuration | Use | Minimum prerequisite | Paste into |
|---|---|---|---|
| [Global Core](COPY-READY.md#global-core) · [TXT](GLOBAL-CORE-v0.3.txt) | Everyday standalone chats | Can edit personal settings | Personalization → Custom instructions |
| [01 General project](COPY-READY.md#01-general-project) · [TXT](presets/01-general.txt) | Discussion or study | Can edit project instructions | Project instructions |
| [02 Independent exploration and research](COPY-READY.md#02-independent-exploration-and-research) · [TXT](presets/02-exploration-research.txt) | Compare sources | A research question | Project instructions |
| [03 Independent software engineering](COPY-READY.md#03-independent-software-engineering) · [TXT](presets/03-engineering-independent.txt) | Discuss engineering design | An identifiable project | Project instructions |
| [04 Engineering with Codex](COPY-READY.md#04-engineering-with-codex) · [TXT](presets/04-engineering-codex.txt) | Delegate repository work | Confirm checkout, client and authority at handoff | Project instructions |
| [05 Multi-repository work with Codex](COPY-READY.md#05-multi-repository-work-with-codex) · [TXT](presets/05-multi-repository-codex.txt) | Coordinate components | Identify each participating repository | Project instructions |
| [06 Engineering research with Codex](COPY-READY.md#06-engineering-research-with-codex) · [TXT](presets/06-research-codex.txt) | Investigate engineering questions | Scope the question and authorize any execution | Project instructions |

Choose one preset by purpose. Default use requires no installer, uploaded source, manual assembly or research reading. Global Core is the global default; the [legacy companion](../custom-instructions.zh-CN.txt) remains a compatibility alternative, not an additional layer. Codex Minimal / Standard / Strict independently govern the execution client.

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

Native Action is optional. Keep the main task separate from client operations and submit it once. See the [on-demand selection and native operation reference (Chinese)](CODEX-HANDOFF-REFERENCE.zh-CN.md) for details that formerly occupied the persistent collaboration module. Copy only the task below.

> Read the module and consumer interfaces in the authorized checkout. Report compatibility conflicts with file references and identify missing evidence. Limit the review to reading the repository.

## Version and verification

Public derivative of the recovered v0.3 trial candidate. This revision removes turn-count reminders, consolidates overlapping persistent clauses and moves detailed model selection and native operations to the optional reference. Each preset retains its common safeguards independently of that reference or global instructions. Source templates retain their v0.2 heading. Seven exploratory cases ran on v0.2. This revision is a static change, not proof of behavior, on-demand retrieval, latency or token savings; revised behavior remains to be validated.

[Text metrics](TEXT-METRICS.json) · [SHA-256](SHA256SUMS.txt)
