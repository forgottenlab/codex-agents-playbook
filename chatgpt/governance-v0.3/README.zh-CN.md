# ChatGPT 治理配置 v0.3

[English](README.md)

## Quick Start · 开箱即用

打开下表对应的[复制页配置](COPY-READY.md)并展开，或打开对应 TXT。复制全部正文（含项目用途行），粘贴到指定位置并保存。重新打开核对末段是否完整。已有定制内容时先保留原文，再决定替换或合并。每份项目预设都含必要通用规则。Global Core 可单独用于普通聊天。六份项目预设均需能编辑目标项目的说明。

| 配置 | 适用场景 | 最少前提 | 粘贴位置 |
|---|---|---|---|
| [Global Core](COPY-READY.md#global-core) · [TXT](GLOBAL-CORE-v0.3.txt) | 普通独立聊天 | 可编辑个人设置 | 个性化 → 自定义指令 |
| [01 普通项目](COPY-READY.md#01-general-project) · [TXT](presets/01-general.txt) | 日常项目讨论或学习 | 可编辑项目说明 | 目标项目 → 项目说明 |
| [02 独立探索与研究](COPY-READY.md#02-independent-exploration-and-research) · [TXT](presets/02-exploration-research.txt) | 比对证据、探索问题 | 有待解问题 | 目标项目 → 项目说明 |
| [03 独立软件工程](COPY-READY.md#03-independent-software-engineering) · [TXT](presets/03-engineering-independent.txt) | 在 ChatGPT 内讨论设计与工程事实 | 能指出相关工程 | 目标项目 → 项目说明 |
| [04 Codex 工程协作](COPY-READY.md#04-engineering-with-codex) · [TXT](presets/04-engineering-codex.txt) | 工程讨论需要交接给 Codex | 执行时确认仓库、客户端和授权 | 目标项目 → 项目说明 |
| [05 多仓库 Codex 协作](COPY-READY.md#05-multi-repository-work-with-codex) · [TXT](presets/05-multi-repository-codex.txt) | 协调多个仓库与组件决策 | 能区分各仓库 | 目标项目 → 项目说明 |
| [06 Codex 工程研究](COPY-READY.md#06-engineering-research-with-codex) · [TXT](presets/06-research-codex.txt) | 研究问题需要仓库核验或受限实验 | 能界定问题，执行前确认权限 | 目标项目 → 项目说明 |

默认使用只需按用途选一份，无需安装、上传来源、手动拼接或先读报告。Global Core 是全局默认，保留[旧版配套指令](../custom-instructions.zh-CN.txt)作兼容入口，不叠加两份。Codex Minimal / Standard / Strict 单独控制执行客户端的规则强度。

## Customization · 自定义配置

要改变组合，从 [POLICY-MODULES](POLICY-MODULES.md) 按下列顺序复制模块正文，首行写项目用途，整份粘贴到项目说明。明确采用外部规范时，可追加 external-sources 并声明所有者、范围、版本策略、失联与冲突处理。[来源模板](SOURCE-TEMPLATES.md) 可按需记录事实、决定、证据及交接。只上传已填写且获准提供的内容。共用条款先在维护源修改，再重组受影响的预设并逐段对照。

| Preset | Modules |
|---|---|
| 01 | project-core |
| 02 | project-core + research |
| 03 | project-core + engineering |
| 04 | project-core + engineering + agent-collaboration |
| 05 | project-core + engineering + agent-collaboration + multi-repository |
| 06 | project-core + engineering + agent-collaboration + research |

## Codex 执行建议示例

以下仅演示格式。这个任务需要实际仓库证据，假定客户端已确认提供示例型号与 High 档。模型和推理档在客户端选择。普通讨论或简单命令直接回答。

- **Conversation**: New — 独立复核模块兼容性
- **Model**: gpt-6.2-astra
- **Reasoning**: High
- **Reason**: 跨模块证据有冲突，需要读取仓库并追踪接口，适合 Astra 与 High。独立聊天可避免沿用设计者的预判。
- **Conversation Name**: 模块兼容性 · 独立审查

Native Action 按需采用，与任务正文分开，主任务只提交一次。原常驻模块中的具体步骤已移到[按需选型与原生操作参考](CODEX-HANDOFF-REFERENCE.zh-CN.md)。仅复制下面的任务正文。

> 只读检查已获准仓库中的模块接口与消费者接口。列出兼容性冲突、对应文件和仍缺的证据。

## 版本与验证

本包派生自恢复后的 v0.3 试用候选。本次修订移除轮次提醒、合并重复常驻条款，将详细选型与原生操作移到可选参考。每份预设独立保留通用约束，不依赖该参考或全局指令被自动加载。来源模板标题保留 v0.2。v0.2 曾完成七例探索性测试。本次为静态修改，不证明行为、按需读取、时延或 Token 节省；调整后的实际行为仍待验证。

[Text metrics](TEXT-METRICS.json) · [SHA-256](SHA256SUMS.txt)
