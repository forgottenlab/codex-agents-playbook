<h1 align="center">Codex AGENTS Playbook</h1>

<p align="center">一套可复用的 Codex 规则档位及源自实际输入的 ChatGPT 配套指令，用于范围明确、有证据可审查的工程工作流。</p>

<p align="center">🌐 <a href="README.md">English</a> · <strong>简体中文</strong></p>

<p align="center">
  <a href="#-安装-codex-档位"><img src="https://img.shields.io/badge/PowerShell-7.2%2B%20required-396ab4?style=flat-square&amp;labelColor=555555" alt="安装 Codex 档位要求 PowerShell 7.2 或以上"></a>
  <a href="LICENSE"><img src="https://img.shields.io/badge/License-MIT-456e91?style=flat-square&amp;labelColor=555555" alt="MIT 许可证"></a>
</p>

> [!IMPORTANT]
> 本项目由社区维护，带有明确的个人工作流取舍，并非 OpenAI 官方项目。指令不提供安全沙箱，不能替代命令审查、平台权限和备份。

[快速开始](#快速开始) · [直接复制 ChatGPT 指令](chatgpt/governance-v0.3/COPY-READY.md) · [Agent 安装](#-安装-codex-档位) · [自定义配置](#-定制与占位符) · [Canonical 记忆规范](docs/canonical-memory-spec.zh-CN.md) · [研究](docs/research/issue-13/RESEARCH-REPORT.md)

## ✨ 为什么创建这个项目

ChatGPT 准备边界明确的任务；Codex 检查实际检出目录、执行任务，再返回证据供审查。职责分离可以区分方案和仓库事实，避免把简单命令扩展成智能体流程，并让后续工作更容易审查。

这些是工作流职责，不改变平台指令优先级。Codex 仍可规划完成已授权任务所需的本地执行步骤。

## 🤝 ChatGPT / Codex 配套工作流

| 系统 | 负责内容 |
|---|---|
| ChatGPT | 准确性、对话边界、Direct Shell / Codex 路由、架构讨论、模型与推理强度建议、Prompt 设计、跨会话规划和结果审查 |
| Codex | 仓库检查、有限修改、上下文相关命令、工作树保护、测试、项目事实隔离和简洁事实交接 |

少量确定性命令通常使用 Direct Shell Mode，提供可复制命令、用途和预期结果。依赖仓库的调查、修改、工作树保护及测试闭环使用 Codex Task Mode。若拆分会损害安全性或复现性，审计中的简单命令仍可由 Codex 一起执行。

模型和 Reasoning 建议必须放在**可复制执行 Prompt 之外**。它们由用户在界面选择，Prompt 不要求 Codex 自行切换模型。

详见[配套工作流与 12 项一致性检查](docs/PAIRED-WORKFLOW.zh-CN.md)。

跨助手共享记忆另见 [Canonical Agent Memory 规范](docs/canonical-memory-spec.zh-CN.md)（实验性）：私有 canonical 记忆仓库、仅经 PR 提议写入，以及可选的实验性 Steward 角色。记忆同步尚未实施或验证。

## 快速开始

- **ChatGPT** 普通聊天可复制 Global Core，项目按用途选一份完整预设。选择页列明场景和粘贴位置，复制页可直接展开正文。[配置选择入口](chatgpt/governance-v0.3/README.zh-CN.md) · [直接复制](chatgpt/governance-v0.3/COPY-READY.md)
- **Codex** 按执行端所需保障选择 Minimal、Standard 或 Strict，沿用现有安装步骤。[安装 Codex 档位](#-安装-codex-档位)
- **研究** 可查看配置背后的观察、反例与限制。[公开研究报告](docs/research/issue-13/RESEARCH-REPORT.md)。Grok Bot 到 2026-12-15 为止的已有结果另行记录。[Grok Bot 记录](docs/research/grok-bot-2026-12/RESEARCH-RECORD.md)

## 🚀 当前包含的内容

| 组件 | 用途 |
|---|---|
| `profiles/minimal` | 基本范围、隐私、Git、验证与交接保护 |
| `profiles/standard` | 推荐默认档，增加工作区、远程操作、文档及紧凑上下文规范 |
| `profiles/strict` | 模块化入口及 `personal-rules/`，覆盖路由、Git 审查、验证、上下文、历史、恢复和交接 |
| `profiles/cursor/strict` | Cursor 始终生效的 Strict 入口，以及账户 User Rule 粘贴文本 |
| `chatgpt/custom-instructions.zh-CN.txt` | 从用户提供的 ChatGPT 源文件生成，可直接复制的纯指令 |
| `scripts/Initialize-LocalWorkspace.ps1` | 创建被忽略的私有配置及渲染后的 Strict 源文件包 |
| `scripts/Install-CodexAgents.ps1` | 为 Codex、Grok、Grok Bot 或 Cursor 渲染档位。Codex 在替换前备份文件。Cursor 不覆盖已存在的目标 |
| `scripts/New-PublicSnapshot.ps1` | 对 Strict 或 ChatGPT 私有输入脱敏，先检查全部候选内容再写入 |
| `scripts/Test-Repository.ps1` | 运行语法、隐私、产物与隔离工作流检查 |
| `scripts/Bootstrap-CodexAgents.ps1` | 可见的克隆、更新及初始化流程，不使用下载后直接执行的管道 |
| `.local/` 与 `.ai/` | 被忽略的私有输入、测试夹具和本地执行记录 |

仓库根目录的 `AGENTS.md` 用于维护本仓库。供用户安装的规则位于 `profiles/`。

## 🌐 规则语言

可安装的 Codex 规则以英文为准，面向用户的解释使用配置语言。ChatGPT 配套指令保留实际源文件的简体中文。中英文文档说明相同的安装方法和边界；语言本身不保证模型可靠执行。

## 🧭 档位与个人取舍

| 档位 | 适合场景 | 主要代价 |
|---|---|---|
| Minimal | 小仓库、短任务 | 流程最少，连续性有限 |
| Standard | 大多数个人和开源项目 | 安全与上下文较平衡 |
| Strict | 持续、多阶段或依赖恢复的工作 | 文件更多，需明确按条件读取模块 |

Minimal、Standard、Strict 是**安装时选择的不同档位**，不会同时生效或自动切换；Direct Shell Mode 和 Codex Task Mode 则是**按任务判断的执行路由**，并非另外两种安装档位或界面模式。

Strict 安装一个入口及八份配套文件：**七个按任务触发的规则模块**和一个供人工维护的 `INDEX.md`。Markdown 链接**不会自动导入模块**：入口要求 Codex 在对应场景用文件读取工具加载。必需模块缺失时停止依赖它的工作。`INDEX.md` 不是执行前置步骤。

工作区布局、中文解释、ChatGPT/Codex 分工、授权标记、详细历史，以及 Strict 的两轮自动修复预算，都是个人工作流选择，采用前应审阅。Minimal / Standard 保留原有模板，不承诺提供 Strict 的详细路由和历史规则。

## 📦 安装 Codex 档位

要求 Git、PowerShell 7.2 或更高版本。本轮检查使用 PowerShell 7.6.3，未单独验证最低版本。

```powershell
git clone https://github.com/forgottenlab/codex-agents-playbook.git
Set-Location .\codex-agents-playbook
pwsh -NoProfile -File .\scripts\Initialize-LocalWorkspace.ps1
```

只需初始化一次。如果 `.local/user-settings.psd1` 已存在，应检查并保留，不要仅为照做指南而添加 `-Force`。初始化只创建私有输入，除非明确提供 `-InstallGlobal`，否则不安装全局规则。

检查配置中的路径、身份和语言，再预览并安装：

```powershell
pwsh -NoProfile -File .\scripts\Install-CodexAgents.ps1 `
  -Profile strict -SettingsPath .\.local\user-settings.psd1 -WhatIf

pwsh -NoProfile -File .\scripts\Install-CodexAgents.ps1 `
  -Profile strict -SettingsPath .\.local\user-settings.psd1
```

推荐较轻的默认档可选择 `standard`。默认目标是 `%USERPROFILE%\.codex\AGENTS.md`；通过 `-TargetPath` 指向其他 Codex home 或本地预览路径。Strict 的模块安装在目标文件旁的 `personal-rules/`。不要只复制 Strict 入口。

所有将被替换的已有文件使用同一个“时间戳加随机后缀”备份，其他文件保留。安装由连续写入组成，不具备事务性；若中断，先检查备份，将受影响入口与模块作为一组恢复，再重试。

检查已有 `AGENTS.override.md` 及自定义 `CODEX_HOME`，它们会影响实际读取哪个全局文件。安装后启动新的 Codex 会话，核验有效指令来源。参见[官方指令发现说明](https://learn.chatgpt.com/docs/agent-configuration/agents-md)。

## 安装 Grok Build 规则

省略 `-Client` 时沿用 Codex 和默认的 Standard 档。Grok Build 目前只支持全局 Strict 布局。提供私有设置后，可先预览实际目标目录。

```powershell
pwsh -NoProfile -File .\scripts\Install-CodexAgents.ps1 `
  -Client Grok -Profile strict -SettingsPath .\.local\user-settings.psd1 -WhatIf
```

移除 `-WhatIf` 后执行安装。可用 `-TargetDirectory` 指定夹具或其他 Grok home，省略时先读取 `GROK_HOME`，再回退到用户的 `.grok` 目录。Grok 原生发现 `rules/playbook-entry.md`，七份详细模块位于 `playbook/modules/`，由入口提示按需读取。Skills、信任设置及用户自己的规则单独管理。此安装器不管理 Grok Build 的 `skills/`。每次有变更的安装都会在规则目录外记录恢复批次。详见[冲突与批次恢复](docs/CUSTOMIZATION.zh-CN.md#grok-strict-更新与恢复)。

## 安装 Grok Bot 技能

Grok Bot 没有 `~/.grok` 规则文件。`-Client GrokBot` 目前只支持全局 Strict 布局，并使用与 Grok Build 相同的 Strict 模块和私有设置。安装产物是名为 `playbook-strict` 的技能包。Grok Bot 读取 `SKILL.md`，七份详细模块位于 `modules/`，由入口提示按需读取。公开模板保留 `{{WORKSPACE_ROOT}}`、`{{PROJECTS_DIR}}`、`{{PREFERRED_LANGUAGE}}` 等占位符。提供私有设置后，可先预览实际目标目录。

此安装器只写入上述导出包。本仓库里的入口仍使用共享 Strict 表述，包括 ChatGPT 规划句和 `ALLOW_*` 标记。旁边也可以安装一份个人单文件技能；常驻行为指定了它时，就加载那一份。详见[两套技能](docs/CUSTOMIZATION.zh-CN.md#grok-bot-上的两套-strict-技能)。

```powershell
pwsh -NoProfile -File .\scripts\Install-CodexAgents.ps1 `
  -Client GrokBot -Profile strict -SettingsPath .\.local\user-settings.psd1 -WhatIf
```

移除 `-WhatIf` 后执行安装。可用 `-TargetDirectory` 指定技能库根目录，也就是应当包含 `playbook-strict/` 的目录，而不是技能文件夹本身。省略时先读取 `GROK_BOT_SKILLS`，再回退到 `~/agent-data/workflows`。技能库位于其他位置时，请传入 `-TargetDirectory`。

在将要读取该技能的计算机上运行安装器，会直接写入技能包。在其他机器上安装后，把渲染后的 `playbook-strict` 目录复制到该技能库。不要提交渲染后的技能包，也不要在运行时从本仓库拉取模块。本仓库只安装技能包：不添加计划任务，也不向正在运行的助手写入常驻指令。恢复沿用 Grok 的批次命令，并加上 `-Client GrokBot`。详见[技能包说明](docs/CUSTOMIZATION.zh-CN.md#grok-bot-技能包)。

仅完成安装并不会自动加载技能、读取模块，也不能证明模型已遵循项目规范。在敏感的 Git 或 GitHub 操作前，请显式要求助手加载 `playbook-strict`。详见[使用方式与遵循局限](docs/CUSTOMIZATION.zh-CN.md#grok-bot-使用方式与遵循局限)。

## 安装 Cursor Strict

`-Client Cursor` 把共享的 Strict playbook 安装到 Cursor 自己的指令面。它只支持 `-Profile strict`。省略 `-Client` 时仍选择 Codex，不会写入 Cursor 文件。这是个人用户级安装：不写入仓库的 `AGENTS.md` 或仓库的 `.cursor/rules/`，不安装 Cursor Skill，也不使用 `~/.codex/AGENTS.md`。

本机始终生效的文件是 `%USERPROFILE%\.cursor\rules\playbook-strict.mdc`（macOS 与 Linux：`~/.cursor/rules/playbook-strict.mdc`），并带有 `alwaysApply: true`。`.cursor/rules` 里的普通 `.md` 会被忽略。七个共享 Strict 模块安装在旁边的 `%USERPROFILE%\.cursor\playbook-strict\`。Cursor 不会内联 `@file` 引用，因此这份短入口要求助手在对应工作开始前用工具读取这些模块。始终生效的正文远小于 500 行。公开模板在安装前保留 `{{WORKSPACE_ROOT}}`、`{{PREFERRED_LANGUAGE}}` 等占位符。

如果 `playbook-strict.mdc` 或某个兄弟模块已经存在且内容不同，安装器会停止并保留该文件。内容相同的文件保持原样。`-Force` 也不会替换它们。要安装一份有变化的副本，需要自己先把现有文件移开。

规则只能建议如何选择模型：按任务选择模型，不要默认使用 Auto；已经使用 Auto 时，除非你明确要求，不要使用 Fast。助手不能锁定模型选择器，也不能切换 Auto 或 Fast。规则不会改变正在运行的模型。

本机 `~/.cursor/rules` 不会到达 Cloud Agents，托管 VM 上也没有家目录里的模块。账户 User Rules 不是安装器可以写入的文件系统。预览或安装时会打印一段文本，供粘贴到 **Cursor → Customize → Rules**，并额外打印一段更短的可选 Cloud 文本（Auto/fast 建议，以及当模块位于仓库中时遵循 Strict）。只粘贴其中一段。这些规则不作用于 Tab 或 Bugbot。

```powershell
pwsh -NoProfile -File .\scripts\Install-CodexAgents.ps1 `
  -Client Cursor -Profile strict -SettingsPath .\.local\user-settings.psd1 -WhatIf
```

移除 `-WhatIf` 后执行安装。可用 `-TargetDirectory` 指定其他 Cursor home 或测试夹具。省略时，若设置了 `USERPROFILE` 则使用 `%USERPROFILE%\.cursor`，否则使用当前用户的 home 目录。详见 [Cursor Strict 用户级安装](docs/CUSTOMIZATION.zh-CN.md#cursor-strict-用户级安装)。

## 💬 复制 ChatGPT 指令

新配置默认选用 [治理 v0.3](chatgpt/governance-v0.3/COPY-READY.md) 的 Global Core 作为普通聊天全局配置。既有配套指令仅作旧版兼容入口，不同时安装两份。需要沿用或恢复原配套工作流时，打开 [custom-instructions.zh-CN.txt](chatgpt/custom-instructions.zh-CN.txt)，全选文件内容并粘贴到 ChatGPT 自定义指令字段。只复制文件正文；文件没有外围说明或代码围栏。

生成器按本次发布的 5,000 字符预算检查，使用包含空白的保守 UTF-16 计数。实际源文件留有余量。请核验自己账户提供的字段；本仓库不测试实时 ChatGPT 界面，也不修改账户设置。

保存前审阅语言、工作流及模型选择建议。配套指令使用能力类别，不固定某一时点的模型目录。

## 导出实验性 ForgottenLab 技能

[`SKILL.md`](skills/forgottenlab-engineering/SKILL.md) 是共用入口。两个目标都包含按需加载的[运行说明](skills/forgottenlab-engineering/references/runtime.md)和 v1 配置 Schema。ChatGPT 目标同时包含[插件清单及图标](plugins/forgottenlab-governance/)，允许隐式调用。Codex 独立技能同时包含 PowerShell 解析入口，关闭隐式调用。

私人候选 `0.2.0-phase.2` 提供 `forgottenlab-engineering`。显式采用的配置优先于可选默认项。未声明配置时，只有已核实的 ForgottenLab 目标才默认跟随[中央工程规范](https://github.com/forgottenlab/.github/tree/main/docs/standards)。贡献任务以 PR 的实际 base 仓库为准。ChatGPT 候选的场景验收及限制见下文。

在仓库根目录使用 PowerShell 7.2 或更新版本。为两种产物分别指定一个新目录，其父目录应已存在，且位于仓库和技能发现位置之外。保留示例中的路径变量，便于在同一终端验证产物。

```powershell
$plugin = Join-Path ([IO.Path]::GetTempPath()) ('forgottenlab-plugin-' + [guid]::NewGuid().ToString('N'))
$codexSkill = Join-Path ([IO.Path]::GetTempPath()) ('forgottenlab-skill-' + [guid]::NewGuid().ToString('N'))
pwsh -NoProfile -File ./scripts/Export-GovernanceSkill.ps1 -Target ChatGPTPlugin -OutputDirectory $plugin -WhatIf
pwsh -NoProfile -File ./scripts/Export-GovernanceSkill.ps1 -Target ChatGPTPlugin -OutputDirectory $plugin
pwsh -NoProfile -File ./scripts/Export-GovernanceSkill.ps1 -Target CodexSkill -OutputDirectory $codexSkill
```

两种产物都包含记录输入及输出哈希的 `build-manifest.json`，以及按产物目录记录相对路径的 `SHA256SUMS.txt`。用 `Get-FileHash -Algorithm SHA256` 核对清单中的文件。ZIP 摘要覆盖归档字节，技能目录摘要覆盖 `SHA256SUMS.txt` 的字节。验证覆盖同环境重复构建。同样的产物可原样复用，遇到冲突时另选输出路径。

这些命令只导出文件。请使用专用输出目录，检查内容后即可按普通目录清理。私人 ZIP 和云端生成的身份字段应留在源码控制之外。安装、云端上传、跨项目触发和公开分发需分别验证或取得授权。

[ForgottenLab 图标](plugins/forgottenlab-governance/assets/mark.svg)可随本项目分发。使用图标代表 ForgottenLab 需另行取得许可。

## 在本地配置治理规则

使用 PowerShell 7.2 或更新版本维护自己持有的 `governance.json`。配置命令可预览任务可能采用的规则。可以给候选技能明确指定配置位置，更新同一位置的文件后，后续任务按声明重新取得，无需重建插件。Follow 在相关任务中解析分支的当前提交，Pin 在改动引用前使用指定提交。

在仓库根目录创建私有目录后，运行初始化问答。也可以通过 `-InputPath` 提供一份完整配置，由命令校验后保存。

```powershell
New-Item -ItemType Directory -Path .local -Force | Out-Null
$config = './.local/governance.json'
$target = 'example-org/example-repo' # 替换为实际目标仓库或 PR 的 base。
pwsh -NoProfile -File ./scripts/Configure-Governance.ps1 Init -Path $config
pwsh -NoProfile -File ./scripts/Configure-Governance.ps1 Validate -Path $config
pwsh -NoProfile -File ./scripts/Configure-Governance.ps1 Preview -Path $config -TargetRepository $target
```

适用范围可指定 `owner/repo` 或 `owner/*`。为 Git、Issue、Pull Request、公开文档、Release 和 Licensing 设置默认模式，也可以按模块覆盖。

| 模式 | 用途 |
| --- | --- |
| `builtin` | 使用 ForgottenLab 中央工程规范。 |
| `custom` | 只使用用户选定的 GitHub 仓库与规则路径。 |
| `hybrid` | 组合明确选定的多个来源，可加入保留来源 `forgottenlab`。 |
| `disabled` | 关闭单个模块并跳过其来源读取。 |

[JSON 示例](examples/governance.example.json)采用虚构的组织和路径，默认使用自定义规范，Release 使用 ForgottenLab，Licensing 组合两个来源，文档模块关闭。请替换示例中的范围、仓库和路径。[v1 Schema](schemas/governance-config.schema.json)描述文件结构。Follow 在当前预览中将分支解析为提交，Pin 使用完整提交 SHA。Snapshot 需要显式批准、原始提交、相对本地路径和 SHA-256。来源失联时会报告缺口，并继续检查独立来源。

`Preview` 默认只列出配置，不发起网络请求。追加 `-ReadPublicRules` 可显式匿名读取公开 GitHub 仓库，`-ReadSnapshots` 用于读取已批准的本地副本。结果记录每个来源请求的 ref、已验证的提交、路径、文件摘要和状态。`ready` 表示所选资料已读取，可核对证据。`applied` 保持为 false，因为没有客户端运行时应用规则。此命令当前不访问 GitHub 私库。

冲突默认采用 `ask`。`{"rules":{"git.subject":"imperative"}}` 形式的结构化 JSON 规则可以使用 `prefer-custom`、`prefer-builtin` 或 `explicit-override` 裁决确定的字面字段。使用最后一种策略时，在 `overrides` 中为每个字段指定胜出来源 ID。混合或不同的 Markdown 证据需要人工确认。来源文件无法授予权限，也无法覆盖项目或宿主的必行要求。

用 `Show` 查看已保存的配置。`Update` 可通过问答选择要修改的默认项、模块或来源，也可用 `-InputPath` 提供完整替换。`Reset` 恢复未配置状态。更新和重置会预览差异，保存时将旧文件备份为同目录的 `.bak-*` 文件。

```powershell
pwsh -NoProfile -File ./scripts/Configure-Governance.ps1 Update -Path $config -WhatIf
pwsh -NoProfile -File ./scripts/Configure-Governance.ps1 Reset -Path $config -WhatIf
```

确认后移除 `-WhatIf` 即可保存。配置损坏时，可使用 `Update -InputPath <备份文件> -Recover`，从先前通过校验的备份恢复。用户配置、备份和私库信息应留在版本控制之外。命令不保存凭据。

`Validate` 执行完整配置校验。JSON Schema 检查结构，运行时还会检查重复键、来源引用、覆盖来源归属、Snapshot 文件映射，以及 `hybrid` 是否包含至少两个不同的来源 ID。重复 ID 可与另一个有效 ID 共存，不同 ID 也可以指向同一份物理文件。

`explicit-override` 要求指定来源提供对应的结构化字段。指定来源不可用，或读取后确认缺少字段时，返回 `needs-review` 并保留其他候选值。尚未读取的预览会标记该字段为 `not-read`。来源文件 SHA-256 覆盖原始字节，包括 BOM 和换行符。提交 SHA、Git Blob SHA 和导出包摘要各自标识不同对象。

### 为项目声明采用配置

把以下一行复制到项目说明或当前任务，替换示例仓库和位置。Codex 请显式调用技能。在 ChatGPT 采用项目文件时，提供或挂载明确且同名无歧义的文件。只要目标仓库都属于配置的 `scope`，多个项目就可以声明同一配置位置。

```text
对 example-org/example-app 的工程治理，采用本地文件 ./governance.json（相对目标仓库根目录）。
对 example-org/example-app 的工程治理，采用当前 ChatGPT 项目来源中我提供的 governance.json。
对 example-org/example-app 的工程治理，采用 GitHub example-org/team-rules，Follow main，文件 config/governance.json。
```

Codex 候选可在文件和 GitHub 只读访问获准时使用包内 PowerShell 解析器。ChatGPT 候选提供运行说明，使用实际可访问的项目文件或已有授权的 GitHub 只读渠道。若无法核实完整配置或必需修订，相关判断需等待。缺少确定性校验时，模型辅助阅读只提供暂定预览。显式配置找不到、无效或范围不匹配时，跳过私人默认项。

分别核对配置证据和规则证据。对于实际采用的规则，可查看仓库、提交、文件路径和相关条款。来源失联时继续处理独立事项。解析器和 `Preview` 都返回 `applied: false`。

ChatGPT `0.2.0-phase.2` 的 E04-A 至 E04-D 裁决为 `PASS_WITH_LIMITATIONS`。有效配置读取、自定义来源与 Pin 修订选择、模块禁用和无效配置拒绝的可观察行为符合预期。E04-A 和 E04-B 的 PR 正文未完整保留固定双语标题。E04-B 未独立核对目标仓库的贡献约定。隐式调用、实际读取轨迹和零规则读取缺少完整原生证据。E04-E 无插件对照未执行。结论限于这些 ChatGPT 场景，Codex 模型行为和 GitHub 私库访问仍待验证。

#### RouteQuay 有限采用

2026-12-25，ChatGPT `0.2.0-phase.2` 候选首次在真实项目中试用，裁决为 `LIMITED_ADOPTION_PASS`。现有 RouteQuay 项目保留全局指令和项目专属规则，以简短的技能采用声明和同源回退规则替换重复的中央规范。任务消息未显式调用插件，也未提供额外的治理 JSON 文件。

任务只读审查根目录 README 的顶部布局、语言导航和徽章。对输出的独立复核确认，它识别了目标仓库和 `documentation` 模块，核实了 Follow 的实际修订，结合仓库自身约定与中央文档规范，核对了双语 README、依赖清单、许可证及 CI 工作流。输出区分了必行要求与柔性导航建议，并遵守只读边界。另行核对确认，公共组件中的 TypeScript、Node.js、许可证与静态徽章配色和目标仓库一致。依据见 [RouteQuay 实验修订](https://github.com/forgottenlab/RouteQuay/tree/0bd66d35ce8a5cfa0f3967d61644323bfa3ebc90)和[中央文档规范的实际修订](https://github.com/forgottenlab/.github/blob/fede57a0958cf2540ab86089d3d2742389141b21/docs/standards/DOCUMENTATION.zh-CN.md)。

结论限于这个场景的可观察行为。插件隐式调用的原生轨迹、跨项目或模型的可靠性、徽章实际渲染和刷新、Codex 模型实际调用与遵循、私有 GitHub 规则来源仍待验证。未测量 Token、延迟或订阅用量节省。上文 E04 的全部限制仍适用。

## 🔐 私有源文件到公开快照

```text
已安装或本机 Codex 指令                    用户提供的 ChatGPT 指令
             ↓ 私下复制、核对                         ↓
.local/AGENTS.source.md + personal-rules/    .local/chatgpt-custom-instructions.source.txt
             ↓ 脱敏并审查                             ↓
profiles/strict/ 入口及模块                  chatgpt/custom-instructions.zh-CN.txt
             ↓ 渲染
用户自己的 Codex 本机安装
```

真实环境值放在 `.local/user-settings.psd1`。核对已有私有源文件前先备份。已安装入口和模块应**一起复制并审阅**；初始化只渲染公开模板，不会发现已安装文件中的改动。

```powershell
pwsh -NoProfile -File .\scripts\New-PublicSnapshot.ps1
pwsh -NoProfile -File .\scripts\New-PublicSnapshot.ps1 -Kind ChatGPT
pwsh -NoProfile -File .\scripts\Test-Repository.ps1
git diff --check
git status --short
git diff
git diff --cached
```

ChatGPT 输入缺失或为空时，生成失败并保留原公开输出。生成器只去除排版分隔线及 Markdown 标题标记、统一换行并替换已配置的私人值，不会编造当前指令。如果脱敏后可复制文本中仍有占位符，将停止并要求人工审阅。

转换边界及私有源流程见[隐私与脱敏说明](docs/PRIVACY-AND-SANITIZATION.zh-CN.md)。

## 🧩 定制与占位符

| 占位符 | 配置内容 |
|---|---|
| `{{WORKSPACE_ROOT}}` | 工作区根目录 |
| `{{PROJECTS_DIR}}` | 长期项目 |
| `{{AUTOMATIONS_DIR}}` | 持久自动化 |
| `{{SANDBOX_DIR}}` | 临时实验 |
| `{{ARCHIVED_DIR}}` | 归档 |
| `{{TEMPLATES_DIR}}` | 可复用模板 |
| `{{USER_PROFILE}}` | 安装器提供的当前操作系统用户目录 |
| `{{GITHUB_USERNAME}}` | 模板使用时的 GitHub 身份 |
| `{{PREFERRED_LANGUAGE}}` | 面向用户解释的语言 |

从[配置示例](examples/user-settings.example.psd1)开始，在私有配置中填写自己的值。公开 Codex 模板保留占位符，渲染到本机后不应残留。公开仓库地址有意保留本项目身份，下游 fork 应审阅。参见[定制指南](docs/CUSTOMIZATION.zh-CN.md)。

## 🛡️ 授权与隐私边界

Strict 的 `ALLOW_REMOTE_READONLY=true`、`ALLOW_REMOTE_VALIDATE=true`、`ALLOW_DEPLOY=true` 和 `ALLOW_SECRET_FILE_MOVE=true` 都是任务策略信号，不会授予系统权限、验证账户或覆盖平台控制。每个标记只适用于它声明的范围。导出的 Grok Bot 技能入口仍要求这些标记。已经在用的个人 Grok Bot 技能可以用明确确认来授权同样的远程读取、远程验证、部署和密钥文件移动。这条确认规则不在导出入口里。详见[两套技能](docs/CUSTOMIZATION.zh-CN.md#grok-bot-上的两套-strict-技能)。

不要公开 `.local/`、`.ai/`、渲染后的私人文件、凭据、会话文件或私有执行记录。正则扫描不能证明没有个人信息，仍需独立检查姓名、路径、主机、邮箱、项目引用和链接。

## 🧪 验证

```powershell
pwsh -NoProfile -File .\scripts\Test-Repository.ps1
```

验证套件解析 `.ps1` / `.psm1`，扫描公开文件，检查已记录占位符、配套模块、ChatGPT 长度和相对文件链接，然后在被忽略的 `.local/validation-*` 中验证安装与生成流程。测试夹具保留供审查。测试不会安装实际全局规则或访问远程服务。

一致性结论是记录在[配套工作流](docs/PAIRED-WORKFLOW.zh-CN.md)中的人工判断，自动检查不能证明模型遵守规则。Windows 夹具覆盖了 Grok 与 Grok Bot 的安装中断及批次恢复。同一夹具还会在各平台渲染 Grok Bot 技能包，并检查其路由、占位符、隐私和批次恢复。它也会把 Cursor Strict 安装到隔离目录，并检查路由、渲染后的占位符、拒绝覆盖已有文件，以及隐私。外部链接可用性、ChatGPT 界面行为、Grok Bot 界面行为、Cursor 界面行为、Codex 安装中断及其他文件系统故障仍在此项验证范围之外。

## 🧱 仓库结构

```text
codex-agents-playbook/
├─ AGENTS.md                     # 仓库维护规则
├─ README.md / README.zh-CN.md
├─ profiles/
│  ├─ grok/strict/playbook-entry.md  # Grok 原生入口
│  ├─ grok-bot/strict/SKILL.md       # Grok Bot 技能入口
│  ├─ cursor/strict/                 # Cursor 始终生效入口与 Cloud 粘贴文本
│  ├─ minimal/AGENTS.template.md
│  ├─ standard/AGENTS.template.md
│  └─ strict/
│     ├─ AGENTS.template.md
│     └─ personal-rules/
├─ chatgpt/custom-instructions.zh-CN.txt
├─ skills/forgottenlab-engineering/  # 共用技能维护源
├─ plugins/forgottenlab-governance/  # 插件清单与图标
├─ scripts/
├─ examples/
├─ docs/
├─ .local/                       # 忽略的私有源和测试夹具
└─ .ai/                          # 忽略的本地连续性记录
```

## 🗺️ 后续路线

基于场景的模型行为检查、macOS/Linux 安装器、版本化 Bootstrap 校验和及迁移工具，仍属于可能的后续工作。路线图不授权实现。

## 🤝 参与贡献

参见 [CONTRIBUTING.md](CONTRIBUTING.md)。规则修改应说明观察到的失败模式、成本及验证方式。保持范围聚焦，审查公开差异后只暂存明确文件。

## 📜 许可证

MIT License，详见 [LICENSE](LICENSE)。
