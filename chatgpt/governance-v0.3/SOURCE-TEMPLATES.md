# 项目来源：最小可用模板（v0.2）

以下是可选的文件正文，不是必须同时创建的文件集。复制单个区块、填入真实信息后再保存和上传。没有证据的字段写 Unknown 或省略，不使用示例当事实。空模板不上传。项目指令中的关键行为约束不依赖这些文件被自动读取。

## A. PROJECT-CONTEXT.md（稳定事实入口，可选）

```markdown
# Project Context
Project: [名称]
Revision: [修订]
As of: [日期]
Scope: [任务和项目边界]

## Objective
[长期目标，不是执行授权]

## Components / environment
[真实组件、仓库链接、目标客户端及已核实版本；无则略]

## Current references
[有效 GOV、ADR、Roadmap、证据的标识、路径或链接]

## Known facts and limitations
[已确认事实、来源及未知项；可变事实注明时间]
```

## B. GOV 或 ADR（需要正式决策时使用）

```markdown
# [GOV/ADR]-[ID] — [标题]
Revision: [版本]
Status: Draft | Accepted | Superseded | Withdrawn
Scope: [适用范围]
Decision date: [日期]
Approved by: [批准者；未批准写未批准]
Supersedes: [明确替代的 ID + revision 或 None]
Implementation status: [Pending Verification / 真实状态]

## Background and evidence
[证据及来源]

## Decision (or proposal)
[规则或决策及影响]

## Trade-offs / open questions
[候选及未决事项]

## Authorization boundary
[此记录不自动授权实施；如有另行授权，引用]
```

草案拟替代旧版时写 Proposed Supersedes，Supersedes 保持 None，直到批准确立替代关系。两个 Accepted 冲突时不能仅按版本号确定。旧版留在本地历史；在来源区保留必要旧版时清楚标注已被替代，避免出现两个貌似生效副本。不要删除历史证据以模拟成功。

## C. EVIDENCE / CHECKPOINT（阶段证据，研究或工程按需）

```markdown
# Evidence / Research Checkpoint
Record: [ID]
As of: [日期]
Scope: [对应项目、任务及基线]

## Verified / observed
[实际证据、版本、测试/事件、可复核引用；区分原生轨迹、自述与人工观察]

## Findings and limitations
[支持什么、不支持什么，失败及恢复分别记录]

## Current decision / next candidate
[有效决策引用、建议下一步、未决项]

## Stop condition / authorization
[完成或停止条件；未获批准的事项]
```

## D. HANDOFF.md（必要时使用，非强制）

```markdown
# Task Handoff
Task / scope: [当前任务]
Current intent and applicable decisions: [已批准目标/版本]
Evidence: [关键可定位证据及实际结果]
Superseded requirements: [被替代要求；无则略]
Authorization / exclusions: [当前授权及禁止项]
Open issues and next action: [未决事项及下一目标]
```

短任务可直接在对话中续接，无需生成文件。新会话需要恢复时只保留必要信息，经人核对重要修订和授权；不重复整段历史。真实代码和测试以仓库证据为准。

## E. 外部治理来源声明（添加到项目说明，不是必须上传文件）

```text
Source: [来源名称/所有者]
Adoption: Explicitly adopted | Reference only
Scope: [适用事项及章节]
Revision Policy: Follow | Pin | Snapshot
Locator: [明确链接或实际可获取位置]
Conflict / fallback: [已批准的优先关系与回退策略；没有则写待裁决、不允许替代]
```

Follow 填维护者指定的分支及路径，Pin 填经批准的实际固定修订及路径；需要引用时记录实际取得的部分与版本缺口。Snapshot 仅在获准时保存来源、版本、日期与许可。本包仅有 Follow、Pin、失联及冲突的回答样本。项目私有标识与链接按访问边界使用。
