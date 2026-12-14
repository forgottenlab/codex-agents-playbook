# Grok Bot Strict：2026-11-16 至 2026-12-14 已有结果

本记录只收录已经有结果的事项，供以后对照。结果来自已合并的变更、仓库里能打开的文件、已经写进文档的局限，以及 2026-12-14 已经应用的决定。没有实施的事项不写成本记录的结论。

证据分三档：

| 档 | 含义 |
|---|---|
| 仓库 | 本会话读过的文件，或 GitHub 上已合并的 PR / 已关闭的 Issue |
| 维护者检查 | 2026-12-14 治理记录中的只读检查。本会话没有重做。机器路径不公开 |
| 已应用决定 | 2026-12-14 写进 Grok Bot 常驻行为和个人技能的内容。本会话没有打开那份技能文件 |

## 仓库里已经合并的结果

[PR #8](https://github.com/forgottenlab/codex-agents-playbook/pull/8) 于 2026-11-30 合并（`4d03e9a`）。它增加 Grok Bot Strict 技能导出 `playbook-strict`。`-Client GrokBot` 用现有安装器和私有设置渲染技能包。七个模块仍在 `profiles/strict/personal-rules/`，安装时复制为 `playbook-strict/modules/`，不并入 `SKILL.md`。该 PR 写明：安装器只写入技能包，不创建定时任务，也不向正在运行的助手写入始终生效的指令。

[PR #9](https://github.com/forgottenlab/codex-agents-playbook/pull/9) 于 2026-11-30 合并（`e8356d4`）。它把中英文安装说明对齐，并从公开文档去掉机器专用的技能库路径。文档中的默认位置仍是 `GROK_BOT_SKILLS`，否则为 `~/agent-data/workflows`。

2026-12-14 读取 [`profiles/grok-bot/strict/SKILL.md`](../../../profiles/grok-bot/strict/SKILL.md)，导出入口仍是 PR #8 的那套表述：

- 第 12 行：ChatGPT 负责规划与复查。
- 第 14 行：远程读取、验证、部署和密钥文件移动仍要求 `ALLOW_REMOTE_READONLY=true`、`ALLOW_REMOTE_VALIDATE=true`、`ALLOW_DEPLOY=true`、`ALLOW_SECRET_FILE_MOVE=true`。
- 第 30 行：非平凡、分阶段或持续工作路由到 `modules/history.md`。
- 第 38 行：按任务选择模型；不要默认 Auto；已经使用 Auto 时，除非用户明确要求，不要使用 fast。助手不能锁定界面中的模型选择器。`git log -S` 显示这段模型文字随 PR #8 的提交 `95a51ba` 进入该文件。

共享 [`profiles/strict/personal-rules/history.md`](../../../profiles/strict/personal-rules/history.md) 第 45–55 行仍要求完整的 `.ai/history/` 目录，包括 `prompt.md`、`plan.md`、`conversation.md`、`result.md`、`summary.md`、`metadata.md` 和 `logs/commands.md`。Codex、Grok Build 和 Cursor 使用同一份模块。导出入口因此仍把非平凡工作送进完整历史包。个人技能里的普通聊天豁免不在这两份仓库文件中。

## 已经写进文档的局限

2026-12-11 的提交 `8508b9e`（`docs: document Grok Bot skill usage and compliance limits`）只改了四份文档，没有改技能或安装器。对应 Issue [#18](https://github.com/forgottenlab/codex-agents-playbook/issues/18) 已于同日关闭。

[`docs/CUSTOMIZATION.md`](../../CUSTOMIZATION.md) 的 “Grok Bot usage and compliance limits” 写明：安装、发现、调用、读取模块和遵循规范是不同环节。同一节记录了一次显式加载对照：正式 `playbook-strict` 与一份候选规则包都在单次 PR 草稿任务上大致符合所采用的模板结构；候选版没有表现出明确的可靠性增益，因此未采用。该节同时写明，`Test-Repository.ps1` 不能证明模型在真实会话中总会加载技能或遵循规范。

[`README.md`](../../../README.md) 的验证一节写明：自动检查不能证明模型遵守规则，Grok Bot 界面行为不在这项检查之内。

## 2026-12-14 检查过的安装布局

下列布局来自维护者当日的只读记录。本会话没有重做磁盘检查，因此不公开路径，也不把这些记录升级成新的实测。

| 布局 | 记录到的结果 |
|---|---|
| Grok Bot | 没有 `~/.grok` 规则文件。这与仓库 README 的设计说明一致：Grok Bot 的安装形态是技能包加常驻行为，不是 Grok CLI 的规则目录 |
| Grok Bot 技能库 | `personal-playbook-strict` 与导出包 `playbook-strict` 同时存在。个人技能是单文件，没有独立 modules 目录 |
| Grok CLI | 2026-11-16 的旧入口还在。`personal-rules` 目录不存在，也不是正式的 `rules/playbook-entry.md` 加 `playbook/modules/`。规则目录里仍是较早的模块，INDEX 日期为 2026-10-21 |
| Cursor 用户级 | 2026-12-01 已有 `rules/playbook-strict.mdc` 和旁边的七个模块，与当时的定制文档一致。本机 `~/.cursor/rules` 到不了 Cloud Agents，这一点文档里已经写过 |
| Cursor 账户 User Rules | 不在磁盘上。本次检查没有确认是否已经粘贴。这不是一条已安装结果 |

仓库侧的 Cursor Strict 档位由 [PR #12](https://github.com/forgottenlab/codex-agents-playbook/pull/12) 于 2026-12-01 合并。上表里的用户级文件是维护者机器上的安装记录，不是本会话重新安装的结果。

## 2026-12-14 已经应用的决定

维护者在同一天把下列内容写进 Grok Bot 的常驻行为，并改了个人技能 `personal-playbook-strict`。导出包 `playbook-strict` 没有删除。本会话没有读到那份个人技能的正文，下面只记录当时写下的决定：

- 远程读取、远程验证、部署、移动密钥文件、push、生产重启、破坏性清理、凭据轮换和系统配置变更：先说明将做什么、涉及哪些文件或系统，再等待明确确认。不再要求 `ALLOW_*` 标记。
- 仓库类任务以 `personal-playbook-strict` 为准。除非用户明确要求仓库导出包，否则不同时加载 `playbook-strict`。
- 交接最多一个仍在范围内的短下一步，不用未经请求的二选一收尾。
- 个人技能标明自己是单文件、没有独立 modules；“Direct Shell”改为“轻量直答 / 少量确定命令”。

这些决定没有写进 `profiles/grok-bot/strict/SKILL.md`。导出入口因此仍与个人技能不一致。这是 2026-12-14 的文件事实，不是待办已经完成。

普通聊天的历史包豁免早于这次修订。维护者确认，`personal-playbook-strict` 在 2026-12-14 的编辑之前已经有这句：「普通聊天不要强制写完整的 `.ai` 历史包，以免浪费额度并写到错误的机器上。」本会话没有打开该文件，也没有用实机会话证明这句被遵循。导出入口和共享 history 模块仍把非平凡工作送进完整历史包。

## 本记录不包含的事项

下列事项没有结果，不记成研究结论。它们若继续做，分别由已开的 Issue 跟踪，而不是由本文宣布完成：

- 把导出入口改成与上述确认式授权、单次会话和短交接一致：[Issue #20](https://github.com/forgottenlab/codex-agents-playbook/issues/20)。
- 把同样的普通聊天豁免写进导出包 `playbook-strict` 和 `profiles/grok-bot/strict/SKILL.md`：[Issue #21](https://github.com/forgottenlab/codex-agents-playbook/issues/21)。个人技能里已经有这句。共享 history 模块仍要求完整历史包。
- 本会话没有跑 Grok Bot 实机会话，所以不能证明常驻行为或任一技能在新对话里被加载并遵循。
- Grok CLI 升到 2026-11-29 正式布局、以及 Cursor User Rules 是否已粘贴，都没有新的完成记录。

## English Summary

This record keeps only Grok Bot results that already exist between 2026-11-16 and 2026-12-14.

Merged PR #8 (`4d03e9a`, 2026-11-30) added the `playbook-strict` skill export. PR #9 (`e8356d4`, the same day) aligned the bilingual install docs and removed machine-specific skill-library paths. On 2026-12-14, `profiles/grok-bot/strict/SKILL.md` still assigns planning to ChatGPT, still requires `ALLOW_*` markers, still routes non-trivial work to the shared history module, and already contains the Auto/fast model paragraph from commit `95a51ba`. Commit `8508b9e` (2026-12-11, issue #18) documents that installing a skill does not prove it is loaded or followed. `Test-Repository.ps1` does not prove live compliance.

A same-day owner check, not repeated in this repository session and cited without machine paths, found no `~/.grok` rules file for Grok Bot, both a personal single-file skill and the exported pack present, an old Grok CLI layout from 2026-11-16 rather than `rules/playbook-entry.md` plus `playbook/modules/`, and a Cursor user-level Strict install dated 2026-12-01. Whether account User Rules were pasted was not visible on disk.

Decisions applied the same day in Grok Bot standing behavior and `personal-playbook-strict`, and not re-read here, use explicit confirmation instead of `ALLOW_*`, treat the personal skill as authoritative unless the exported pack is requested, and limit a handoff to one short in-scope next step without an unsolicited either-or menu. The owner states that, before that edit, the personal skill already contained: “普通聊天不要强制写完整的 `.ai` 历史包，以免浪费额度并写到错误的机器上。” This session did not open that file and did not run a live chat, so the sentence is not proof the exemption is followed. The exported entry and the shared history module still route non-trivial work into a full history pack. Issue #20 tracks export alignment for confirmation and handoff. Issue #21 tracks copying the history exemption into the export. Neither of those export changes is a completed result.
