---
description: 论文检索 — 使用 Semantic Scholar MCP 搜索学术论文，遇错立刻停止，仅需一次权限
argument-hint: [搜索关键词]
allowed-tools: ["mcp__semantic-scholar__relevanceSearch"]
model: sonnet
---

# 论文检索命令 v2

## 工作流程

1. **接收参数**：`$ARGUMENTS` 为搜索关键词
2. **自动搜索**：调用 `mcp__semantic-scholar__relevanceSearch`（仅一次 MCP 工具调用）
3. **遇错即停**：任何错误立即终止，不重试

## 执行规则

- **唯一搜索源**（v2 升级）：
  - `mcp__semantic-scholar__relevanceSearch` — 专用学术语义搜索
  - 不再使用 WebSearch / arXiv API

- **Semantic Scholar 调用参数**：
  - `query`: $ARGUMENTS（用户关键词）
  - `limit`: 10（取 Top 10 本地筛选）
  - `year`: "2024-2026"（自动根据当前年份动态调整）
  - `fields_of_study`: 根据查询自动判断（Medicine / Computer Science / Biology 等）
  - `min_citation_count`: 高影响力论文时设 ≥5

- **输出格式**：每篇论文包含标题、作者、年份、引用数、链接、摘要截断
- **数量控制**：Top 5

- **错误处理（严格执行）**：
  - MCP 工具调用错误 → ❌ 立即停止，报告错误原因
  - 空结果 → ✅ 正常返回，提示"未找到匹配论文"
  - 不重试、不换源、不猜测

## 处理步骤

1. 解析查询：`$ARGUMENTS`
2. 若为空 → 提示 "请提供搜索关键词，例如：/paper-retrieval 肾脏单细胞组学"
3. 调用 `mcp__semantic-scholar__relevanceSearch`：
   - 失败 → 报错停止（不重试）
4. 本地筛选 Top 5
5. 结构化输出

## 读取技能详情

完整技能说明请参阅 `.claude/skills/paper-retrieval/SKILL.md` 和
`.claude/skills/paper-retrieval/references/error-handling.md`。
