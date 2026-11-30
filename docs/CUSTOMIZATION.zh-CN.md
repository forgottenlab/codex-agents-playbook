# 定制指南

[English](CUSTOMIZATION.md) | [简体中文](CUSTOMIZATION.zh-CN.md)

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

安装器使用私有设置渲染公开 Strict 模块，并在写入前检查全部七条路由。每条路径相对于 `rules/playbook-entry.md`。定制工作流时可修改检出目录中的 Grok 入口模板或共享 Strict 模块源文件。修改共享模块也会影响以后渲染的 Codex Strict、Grok Build 和 Grok Bot 产物。私人值保存在设置文件中。其他原生 Markdown 规则可以放在 `rules/`，Grok Build 的 Skills 单独使用 `skills/<name>/SKILL.md`。安装器只管理 playbook 入口及其配套模块，不管理 Grok Build 的 `skills/`。

用 `-WhatIf` 可预览。内容相同的文件保留时间戳。遇到同名用户文件、手工改动的安装文件或链接目标时，安装会在备份之前停止。请先另存冲突文件并核对差异。内容校验和用于检测改动，不提供签名认证。

有变更时，`playbook/backups/<batch>/manifest.json` 记录相对路径和变更前后的 SHA-256，同目录备份将被替换的旧文件。请将备份作为私有数据保存。备份准备阶段发生错误时，可能留下不完整的备份目录。准备成功后依次写入模块，最后替换入口。中断可能留下不同批次的文件。

使用安装器显示的 home 和批次 ID，从最近的批次开始恢复。先预览，确认后移除 `-WhatIf` 执行。

```powershell
.\scripts\Restore-GrokAgents.ps1 -TargetDirectory $grokDirectory -Batch $batchId -WhatIf
```

恢复会先检查整批文件。已处于原状态的路径会跳过。校验通过后，还原被替换的文件，并移除本批新建且内容仍匹配的文件。遇到后来人工修改的文件或损坏的必需备份时，先处理差异再重试。恢复可接续执行，备份和目录保留。

## Grok Bot 技能包

使用同一个安装器，参数为 `-Client GrokBot -Profile strict -SettingsPath <settings>`。`-TargetDirectory` 是技能库根目录，也就是应当包含 `playbook-strict/` 的那一层。它不是 Codex 的 `-TargetPath`，也不是技能文件夹本身。Grok Bot 不支持 Minimal、Standard 或项目级安装。Bootstrap 和初始化脚本仍针对 Codex。

公开入口是 `profiles/grok-bot/strict/SKILL.md`。安装器用私有设置渲染该入口以及 `profiles/strict/personal-rules/` 中的七个共享文件，检查全部七条路由，然后写入 `playbook-strict/SKILL.md` 和 `playbook-strict/modules/`。每条路径相对于 `SKILL.md`。模块保持为独立文件，只在入口触发时读取。缺少必需模块时，停止依赖该模块的工作。修改共享模块会同时影响以后的 Codex Strict、Grok Build 和 Grok Bot 渲染结果。私人值保存在设置文件中。公开模板继续保留占位符。

Grok Build 把 `rules/playbook-entry.md` 和 `playbook/modules/` 写入 Grok home。Grok Bot 写入技能包，因为它没有 `~/.grok` 规则文件。入口说明如何把共享模块理解为 Grok Bot 的职责，并包含模型选择：按任务选择模型，不要默认使用 Auto；已经使用 Auto 时，除非用户明确要求，不要使用 fast；助手不能锁定界面上的模型选择器。

```powershell
pwsh -NoProfile -File .\scripts\Install-CodexAgents.ps1 `
  -Client GrokBot -Profile strict -SettingsPath .\.local\user-settings.psd1 -WhatIf
```

省略 `-TargetDirectory` 时先读取 `GROK_BOT_SKILLS`，再回退到 `~/agent-data/workflows`。在 Grok Bot 的计算机上，技能库通常就是该路径；主目录为 `/home/box` 时，对应 `/home/box/agent-data/workflows`。目录不同时请传入 `-TargetDirectory`。在该计算机上运行安装器会直接写入技能包。在其他机器上安装时，把渲染后的 `playbook-strict` 目录复制到技能库。不要提交这份副本，也不要在运行时从本仓库拉取模块。在产品界面中启用私人技能、创建例行任务，以及机器人内的常驻行为，都不属于此导出。

用 `-WhatIf` 可预览。内容相同的文件保留时间戳。遇到同名用户文件、手工改动的安装文件或链接目标时，安装会在备份之前停止。请先另存冲突文件并核对差异。内容校验和用于检测改动，不提供签名认证。

有变更时，`playbook-recovery/<batch>/manifest.json` 记录相对路径和变更前后的 SHA-256。同目录保存被替换文件的副本，文件名不是 `SKILL.md`，因此恢复目录本身不是另一个技能。请将备份作为私有数据保存。备份准备阶段发生错误时，可能留下不完整的备份目录。准备成功后依次写入模块，最后发布 `SKILL.md`。中断可能留下不同批次的文件。

使用安装器显示的技能库根目录和批次 ID，从最近的批次开始恢复。先预览，确认后移除 `-WhatIf` 执行。

```powershell
.\scripts\Restore-GrokAgents.ps1 -TargetDirectory $skillsRoot -Batch $batchId -Client GrokBot -WhatIf
```

恢复会先检查整批文件。已处于原状态的路径会跳过。校验通过后，还原被替换的文件，并移除本批新建且内容仍匹配的文件。遇到后来人工修改的文件或损坏的必需备份时，先处理差异再重试。恢复可接续执行，备份和目录保留。缺少 `-Client GrokBot` 时，Grok Build 的恢复规则会拒绝这一批次。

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
