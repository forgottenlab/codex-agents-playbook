# 定制指南

[English](CUSTOMIZATION.md) | [简体中文](CUSTOMIZATION.zh-CN.md)

## ChatGPT 项目说明

默认采用时选一份完整项目预设即可。调整模块或声明外部规范可查阅 [ChatGPT 自定义指南](../chatgpt/governance-v0.3/README.zh-CN.md#customization--自定义配置)。下面的 Codex 档位单独选择。

## 如何选择档位

- 临时实验或很小的任务使用 **minimal**；
- 大多数项目使用 **standard**；
- 当任务连续性、远程操作边界、详细 `.ai` 历史或界面历史恢复确实重要时使用 **strict**。

## 区分模板渲染、指令发现与权限边界

不要把模板渲染、指令发现和指令优先级简单写成一条“覆盖链”。

1. **渲染（安装前）：** 选择一种公开档位，使用被忽略的本机配置替换路径等私人值。这些值用于生成安装文件，本身不是更高优先级的指令。
2. **发现（Codex 启动时）：** Codex 读取适用的全局及项目级指令。需要检查实际 `CODEX_HOME`（或默认目录）、可能存在的 `AGENTS.override.md`，以及仓库根目录到当前工作目录路径上的 `AGENTS.md`。更具体的目录规则可以细化上级规则；应在新会话中核实实际加载的文件。
3. **权限（执行任务时）：** 项目规则和用户任务始终受平台指令及权限边界约束。较新的普通任务要求不意味着可以自动覆盖更高优先级指令、授权限制或安全措施。

Minimal、Standard、Strict 是**互斥选择的安装档位**，不是同时生效的三种模式；Direct Shell 与 Codex Task 是任务执行路由，而非安装档位。模块化 Strict 必须由入口按条件明确读取 `personal-rules/`；Markdown 链接本身不会导入文件。

不要把只适用于某个项目的例外长期写入全局规则；它应归属于对应仓库。

## Grok Strict 更新与恢复

安装器使用 `-Client Grok -Profile strict -SettingsPath <settings>`。`-TargetDirectory` 指定 Grok home，`-TargetPath` 指定 Codex 入口文件。Grok 暂不支持 Minimal、Standard 或项目级安装。Bootstrap 和初始化脚本仍针对 Codex。

安装器使用私有设置渲染公开 Strict 模块，并在写入前检查全部七条路由。每条路径相对于 `rules/playbook-entry.md`。定制工作流时可修改检出目录中的 Grok 入口模板或共享 Strict 模块源文件。修改共享模块也会影响以后渲染的 Codex Strict、Grok Build、Grok Bot 和 Cursor 产物。私人值保存在设置文件中。其他原生 Markdown 规则可以放在 `rules/`，Grok Build 的 Skills 单独使用 `skills/<name>/SKILL.md`。安装器只管理 playbook 入口及其配套模块，不管理 Grok Build 的 `skills/`。

用 `-WhatIf` 可预览。内容相同的文件保留时间戳。遇到同名用户文件、手工改动的安装文件或链接目标时，安装会在备份之前停止。请先另存冲突文件并核对差异。内容校验和用于检测改动，不提供签名认证。

有变更时，`playbook/backups/<batch>/manifest.json` 记录相对路径和变更前后的 SHA-256，同目录备份将被替换的旧文件。请将备份作为私有数据保存。备份准备阶段发生错误时，可能留下不完整的备份目录。准备成功后依次写入模块，最后替换入口。中断可能留下不同批次的文件。

使用安装器显示的 home 和批次 ID，从最近的批次开始恢复。先预览，确认后移除 `-WhatIf` 执行。

```powershell
.\scripts\Restore-GrokAgents.ps1 -TargetDirectory $grokDirectory -Batch $batchId -WhatIf
```

恢复会先检查整批文件。已处于原状态的路径会跳过。校验通过后，还原被替换的文件，并移除本批新建且内容仍匹配的文件。遇到后来人工修改的文件或损坏的必需备份时，先处理差异再重试。恢复可接续执行，备份和目录保留。

## Grok Bot 技能包

安装器使用 `-Client GrokBot -Profile strict -SettingsPath <settings>`。`-TargetDirectory` 指定技能库根目录，也就是应当包含 `playbook-strict/` 的目录，而不是技能文件夹本身；`-TargetPath` 指定 Codex 入口文件。Grok Bot 暂不支持 Minimal、Standard 或项目级安装。Bootstrap 和初始化脚本仍针对 Codex。

安装器使用私有设置渲染公开技能入口及七个共享 Strict 模块，并在写入前检查全部七条路由。每条路径相对于 `playbook-strict/SKILL.md`。七份详细模块位于 `modules/`，由入口提示按需读取。缺少必需模块时，停止依赖该模块的工作。定制工作流时可修改检出目录中的 Grok Bot 入口模板或共享 Strict 模块源文件。修改共享模块也会影响以后渲染的 Codex Strict、Grok Build 和 Cursor 产物。私人值保存在设置文件中。公开模板保留占位符。

Grok Build 把 `rules/playbook-entry.md` 和 `playbook/modules/` 写入 Grok home。Grok Bot 写入上述技能包，因为它没有 `~/.grok` 规则文件。共享模块仍沿用 Codex Strict 的表述。模块把工作交给 Codex 时，由 Grok Bot 完成。入口另说明模型选择：按任务选择模型，不要默认使用 Auto；已经使用 Auto 时，除非用户明确要求，不要使用 fast。助手不能锁定界面中的模型选择器。个人单文件技能可以与此技能包并存。详见[两套技能](#grok-bot-上的两套-strict-技能)。

```powershell
pwsh -NoProfile -File .\scripts\Install-CodexAgents.ps1 `
  -Client GrokBot -Profile strict -SettingsPath .\.local\user-settings.psd1 -WhatIf
```

移除 `-WhatIf` 后执行安装。省略 `-TargetDirectory` 时先读取 `GROK_BOT_SKILLS`，再回退到 `~/agent-data/workflows`。技能库位于其他位置时，请传入 `-TargetDirectory`。在将要读取该技能的计算机上运行安装器，会直接写入技能包。在其他机器上安装后，把渲染后的 `playbook-strict` 目录复制到该技能库。不要提交渲染后的技能包，也不要在运行时从本仓库拉取模块。本仓库只安装技能包：不添加计划任务，也不向正在运行的助手写入常驻指令。

用 `-WhatIf` 可预览。内容相同的文件保留时间戳。遇到同名用户文件、手工改动的安装文件或链接目标时，安装会在备份之前停止。请先另存冲突文件并核对差异。内容校验和用于检测改动，不提供签名认证。

有变更时，`playbook-recovery/<batch>/manifest.json` 记录相对路径和变更前后的 SHA-256，同目录备份将被替换的旧文件。这些备份的文件名不是 `SKILL.md`，因此该目录不会被当作另一项技能。请将备份作为私有数据保存。备份准备阶段发生错误时，可能留下不完整的备份目录。准备成功后依次写入模块，最后替换入口 `SKILL.md`。中断可能留下不同批次的文件。

使用安装器显示的技能库根目录和批次 ID，从最近的批次开始恢复。先预览，确认后移除 `-WhatIf` 执行。

```powershell
.\scripts\Restore-GrokAgents.ps1 -TargetDirectory $skillsRoot -Batch $batchId -Client GrokBot -WhatIf
```

恢复会先检查整批文件。已处于原状态的路径会跳过。校验通过后，还原被替换的文件，并移除本批新建且内容仍匹配的文件。遇到后来人工修改的文件或损坏的必需备份时，先处理差异再重试。恢复可接续执行，备份和目录保留。恢复这一批次必须带上 `-Client GrokBot`。

### Grok Bot 上的两套 Strict 技能

此安装器只写入导出包 `playbook-strict`：`SKILL.md` 加七个模块。本仓库里的入口仍写着 ChatGPT 负责规划与复查，并仍要求 `ALLOW_*` 任务标记。非平凡工作仍路由到共享历史模块，该模块要求写入完整的 `.ai` 历史包。模型选择已经写在该入口里，见上文。

导出包旁边可以另装一份个人单文件技能。已有一份安装使用的名称是 `personal-playbook-strict`。它没有 `modules/` 目录。本仓库不创建、不重命名、不删除它。2026-12-14，该安装的常驻行为改为：仓库类任务加载这份个人技能，除非用户明确要求导出包，否则不同时加载 `playbook-strict`。同一次更新把敏感远程操作改为先说明再等明确确认，不要求 `ALLOW_*` 标记。该行为下的交接最多给一个仍在范围内的短下一步，不以未经请求的二选一收尾。在这次修订之前，个人技能里已经有一句：普通聊天不要强制写完整的 `.ai` 历史包，以免浪费额度并写到错误的机器上。

这些确认和交接规则不是导出入口的正文。把导出入口改成与它们一致，是[尚未完成的工作](https://github.com/forgottenlab/codex-agents-playbook/issues/20)。普通聊天免写完整历史包已经在个人技能里。导出入口和共享历史模块仍把非平凡工作送进完整历史包。把同样的豁免写进导出包，仍是[尚未完成的工作](https://github.com/forgottenlab/codex-agents-playbook/issues/21)。个人技能里的这句话不能证明实机会话已经遵循它。日期、文件和证据档见 [Grok Bot 记录](research/grok-bot-2026-12/RESEARCH-RECORD.md)。2026-12-15 的封闭治理实验以 LIMITED ADOPTION 结项：普通仓库任务可继续使用已安装的个人技能；正式常驻行为未安装；公开导出包在该实验中未改。个人技能的实机表现不能证明公开导出包已验证。安装其中任一技能，仍然不能证明真实会话已经加载或遵循它。这一局限没有改变，见[使用方式与遵循局限](#grok-bot-使用方式与遵循局限)。

### Grok Bot 使用方式与遵循局限

安装技能、在会话中发现技能、实际调用技能、读取模块，以及遵循项目或中央规范，是**不同环节**。安装成功只表示文件已写入技能库。Grok Bot 仍需要加载 `playbook-strict`，按任务读取被触发的配套模块（例如在 Git 或 GitHub 操作前读取 `modules/git-safety.md`），再应用当前仓库自身的指导，以及你明确采用的中央工程规范。

**显式调用。** 在敏感的 Git 或 GitHub 操作前，请要求助手先加载该技能。可复制的简短提示词：

```text
请先加载 playbook-strict 技能。在任何 Git 或 GitHub 操作前读取 git-safety 模块。定位本仓库的贡献指南、Issue/PR 模板，以及项目采用的工程手册。起草提交、Issue 或 Pull Request 时遵循这些来源，并报告实际加载的技能与文件。
```

可按所用客户端调整措辞。若常驻行为已经指定一份个人单文件技能，就要求加载那份技能。需要这份仓库导出包时，再要求加载 `playbook-strict`。显式调用是高风险步骤的推荐做法，本身不能保证规范一定被遵循。

**定位规范。** 从正在修改的仓库开始：`AGENTS.md`、`CONTRIBUTING.md`、Issue / Pull Request 模板，以及项目指向的文档。若项目采用账户或组织级的默认社区健康文件（例如由公开 `.github` 仓库提供默认模板），且仓库本地没有对应副本，再读取那些默认文件。在草稿或交接中写明依据的来源。不要把某一组织的私人布局写成所有 playbook 使用者的必需条件。

**排查规范遗漏。** 当草稿缺少必填章节或未遵循模板时，核对会话中的实际工具记录：加载了哪个技能、读取了哪些模块文件、打开了哪些规范原文。没有这些读取记录的自我声明，证据较弱。若技能从未加载，或跳过了 `git-safety`，应先调整提示词或路由，而不是先改技能正文。

**评估说明。** 在一次近期的显式调用对照中，正式 `playbook-strict` 与一份候选规则包都在单次 PR 草稿任务上生成了基本符合所采用中央模板结构的草稿。候选版**尚未**体现明确的可靠性增益，因此本轮未予采用。共享助手记忆中已写明规范仓库位置，限制了把“找到规范来源”单独归因于候选发现规则。长任务、非显式的自动调用，以及其他若干场景仍未验证。

**安装检查不能代替行为证明。** `Test-Repository.ps1` 及相关静态检查验证的是打包、隐私、路由与恢复。它们**不能**证明模型在真实会话中总会加载技能、读取正确模块，或始终遵循规范。

## Cursor Strict 用户级安装

安装器使用 `-Client Cursor -Profile strict -SettingsPath <settings>`。`-TargetDirectory` 指定 Cursor home，也就是包含 `rules/` 和 `playbook-strict/` 的目录。`-TargetPath` 用于 Codex 入口文件，Cursor 会拒绝该参数。Cursor 不支持 Minimal、Standard 或仓库级安装。设置了 `USERPROFILE` 时，默认 home 是 `%USERPROFILE%\.cursor`，否则是当前用户的 home 目录（macOS 与 Linux：`~/.cursor`）。Bootstrap 和初始化脚本仍针对 Codex。

安装器渲染 `profiles/cursor/strict/playbook-strict.mdc` 和七个共享 Strict 模块。写入前会检查 `alwaysApply: true`、全部七条路由，以及是否还有未解析的占位符。每条路径相对于 `rules/playbook-strict.mdc`，并指向 `../playbook-strict/<module>.md`。Cursor 不会内联 `@file` 引用或 Markdown 链接。入口的第一步是用文件读取工具读取每个被触发的模块。始终生效的正文远小于 500 行，不会把模块拼进这一份规则。模块把工作交给 Codex 时，由 Cursor Agent 完成。

目标文件必须是 `.mdc`。`.cursor/rules` 中的普通 `.md` 会被忽略，因此安装器不写这种文件。文件名 `playbook-strict.mdc` 与其他用户规则区分开。如果该文件或任一兄弟模块已经存在且内容不同，安装会在任何写入之前停止，并保留现有文件。内容相同的文件不会重写。`-Force` 也不会替换。这个客户端不记录恢复批次。要安装有变化的渲染结果，先把现有文件移开，再重新运行安装器。

安装器不会写入 `~/.codex/AGENTS.md`、仓库 `AGENTS.md`、仓库 `.cursor/rules/`，也不会安装 Cursor Skill。不要把 Grok Bot 的 `playbook-strict` 技能包当作 Cursor skill。技能按需加载，不能代替这条始终生效的规则。

模型相关文字只提供建议：按任务选择模型，不要默认使用 Auto；已经使用 Auto 时，除非用户明确要求，不要使用 Fast。助手不能锁定模型选择器，也不能切换 Auto 或 Fast，规则也不会改变正在运行的模型。Auto 的 Cost、Balance 和 Intelligence 仍由选择器决定。

Cloud Agents 读不到本机 `~/.cursor/rules`，托管 VM 上也没有家目录模块。账户 User Rules 不是有文档记录的文件系统。安装包有效时，安装器会打印一段文本，供粘贴到 Cursor Customize → Rules。它还会打印一段更短的可选文本：Auto/fast 建议，以及当模块位于仓库中时遵循 Strict。只粘贴其中一段。粘贴模板只填充 `{{PREFERRED_LANGUAGE}}`，不嵌入工作区或 home 目录。本机规则不作用于 Tab 或 Bugbot。

```powershell
pwsh -NoProfile -File .\scripts\Install-CodexAgents.ps1 `
  -Client Cursor -Profile strict -SettingsPath .\.local\user-settings.psd1 -WhatIf
```

移除 `-WhatIf` 后，安装到解析出来的 Cursor home。夹具或其他 home 使用 `-TargetDirectory`。不要把该目录指到一个你并不打算写入的仓库。默认目标是用户 home，不是当前仓库。

## 至少检查这些内容

- 工作区路径；
- 面向用户解释时的语言；
- Git 推送与发布策略；
- 远程操作策略；
- `.ai` 结构与历史保留策略；
- 项目必须运行的测试命令；
- 中英文及其他文档同步规则；
- 项目特有的生成目录与敏感文件。

## 让规则能够验证

优先写“运行目标测试并报告具体命令”，而不是抽象地写“务必小心”。重要规则最好都能对应一个真实失败模式或行为验证场景。
