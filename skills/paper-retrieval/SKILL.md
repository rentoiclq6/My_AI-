---
name: paper-retrieval
description: 论文检索技能包——根据研究方向自动检索学术论文，使用 Semantic Scholar MCP 查找最新文献，遇到任何错误立刻停止，绝不无限重试。当用户说"找论文"、"检索文献"、"查一下 XXX 方向的最新论文"、"paper search" 时触发。
version: 2.0.0
tags: [学术检索, Paper Search, Semantic Scholar, 论文搜索, MCP]
---

# 论文检索技能包 v2 (Paper Retrieval Skill Pack)

## 核心原则

1. **一次检索，失败即停** — 任何步骤出错（网络错误、API 拒绝、解析失败）立刻终止，不重试、不兜底、不猜答案。
2. **学术 MCP 优先** — 只使用 Semantic Scholar MCP（`mcp__semantic-scholar__*`），禁用了 WebSearch/arXiv API 等通用搜索。一次 `relevanceSearch` 调用即返回完整元数据。
3. **最小权限** — 整个任务只需一次权限确认（允许使用 `mcp__semantic-scholar__relevanceSearch`），之后不再弹权限窗。

## 工作流程

```
用户提供查询
    ↓
步骤 1: Semantic Scholar MCP 搜索（relevanceSearch）
    ↓ [失败 → 立即停止并报错]
步骤 2: 筛选最相关的 Top 5 论文
步骤 3: 结构化输出（中英双语）
    ↓
输出结果 / 报告错误
```

### 步骤 1: 学术 MCP 搜索（自动执行，仅一次工具调用）

收到查询后，**自动调用** `mcp__semantic-scholar__relevanceSearch`：

```
工具: mcp__semantic-scholar__relevanceSearch
参数:
  query:          用户提供的搜索词
  limit:          10（取 Top 10 再本地筛选）
  year:           "2024-2026"（最近 2-3 年）
  fields_of_study: "Medicine" 或 "Computer Science"（根据查询自动判断）
  min_citation_count: 可选，高影响力论文可设 ≥10
```

> **为什么这一步就够？** Semantic Scholar `relevanceSearch` 一次返回每篇论文的完整元数据（标题、作者列表、摘要、年份、引用数、PDF 链接、领域分类等）。**不需要额外的详情获取步骤**——数据在一次调用中全部到手。

> **失败处理**：如果工具调用返回错误 → **立即停止**，向用户报告错误原因。不重试，不换源。

### 步骤 2: 筛选 Top 5

从搜索结果中本地筛选最相关的 5 篇：
1. 标题关键词匹配度
2. 摘要内容相关度
3. 引用数（影响力指标）
4. 发表时间（优先近期）

### 步骤 3: 结构化输出

每篇论文输出格式：

```markdown
## [N] 论文标题

**基本信息**
- 📅 时间：{year}
- 👤 作者：{authors}（{first_author} 等）
- 📊 引用数：{citationCount}
- 🔗 链接：[Semantic Scholar]({url}) | [PDF]({openAccessPdf})
- 🏷️ 领域：{fieldsOfStudy}

**摘要**
{摘要前 250 字}...

**中文简评**
{如果用户是中文用户，写 1-2 句中文简评}
```

## 唯一使用的学术 MCP 工具

| 工具 | 作用 | 一次调用得到的数据 |
|------|------|-------------------|
| `mcp__semantic-scholar__relevanceSearch` | 关键词搜索 | 标题、作者、摘要、年份、引用数、PDF 链接、领域 |

**不再使用**（v1 中的方案已被禁用）：
- ❌ WebSearch（非专用学术搜索）
- ❌ arXiv API 脚本（需额外解析步骤）
- ❌ WebFetch 获取详情（数据已包含在搜索结果中）

## 错误处理规则（严格执行）

| 错误类型 | 行为 | 说明 |
|---------|------|------|
| `relevanceSearch` 调用失败 | ❌ 立即停止 | 报告 "Semantic Scholar MCP 调用失败: {错误详情}" |
| 搜索成功但无匹配论文 | ⚠️ 正常结束 | 报告 "未找到匹配论文" |
| MCP 服务器未连接 | ❌ 立即停止 | 报告 "Semantic Scholar MCP 未连接，请运行 /mcp 检查" |

**关键**：任何非预期的异常 → 立即打印错误信息并终止。**不重试、不换源、不猜测。**

## 使用示例

**用户说：** "找一下关于肾脏单细胞组学分析的论文"

**自动执行：**
```
调用: mcp__semantic-scholar__relevanceSearch
  query: "kidney single-cell omics"
  limit: 10
  year: "2024-2026"
  fields_of_study: "Medicine"
```

**遇错时：**
> ❌ 错误：Semantic Scholar MCP 调用失败 — HTTP 429 Too Many Requests
> 已停止，无结果返回。

## 所需权限

本 skill 需要以下权限（仅需同意一次）：

1. `mcp__semantic-scholar__relevanceSearch` — 论文搜索

建议在 `~/.claude/settings.local.json` 中预授权：
```json
{
  "permissions": {
    "allow": ["mcp__semantic-scholar__relevanceSearch"]
  }
}
```

## 附加资源

- `references/error-handling.md` — 错误处理详细参考
