# 论文检索错误处理参考 (v2)

## 核心哲学：Fail Fast

本技能包的**第一原则**：任何不可预期的错误立刻终止，不重试、不降级、不猜测。

```
错误发生 → 判断类型 → 致命？→ 立即退出并报告
                     → 非致命？→ 正常返回空结果
```

## 错误分类与处理

### 🔴 致命错误（立即终止）

| 错误场景 | 判断依据 | 处理方式 |
|---------|---------|---------|
| MCP 工具调用失败 | `mcp__semantic-scholar__relevanceSearch` 返回错误 | `❌ Semantic Scholar MCP 调用失败: {detail}` |
| MCP 服务器未连接 | 工具不存在或返回连接错误 | `❌ Semantic Scholar MCP 未连接，请运行 /mcp 检查` |
| 参数无效 | 空查询、非法参数 | `❌ 参数错误: {detail}` |

**行为**：输出错误 → 终止工作流。调用者（Claude）看到错误后不再继续。

### 🟢 正常边界

| 场景 | 行为 |
|------|------|
| 找到 ≥1 篇论文 | 结构化输出 Top 5 |
| 搜索成功但无匹配 | 输出 "未找到匹配论文" |
| 搜索结果被全部过滤 | 输出 "筛选后无匹配论文" |

## 与新 MCP 架构的集成

**v1 → v2 变化：**
- 旧：WebSearch（多次）+ arXiv API（可能失败）+ WebFetch（串行）→ N 次权限弹窗
- 新：**一次** `mcp__semantic-scholar__relevanceSearch` 调用 → 1 次权限弹窗

**执行流程：**

```
1. 调用 mcp__semantic-scholar__relevanceSearch
2. 检查返回值
   - 错误 → 立即停止，报告错误
   - 空列表 → 报告"未找到匹配论文"
   - 有结果 → 本地筛选 Top 5
3. 输出结构化结果
```

## 调试建议

如果 `mcp__semantic-scholar__relevanceSearch` 调用失败：

1. **检查 MCP 服务器状态**：`/mcp` — 查看 semantic-scholar 是否已连接
2. **重启 Claude Code**：`exit` 后重新启动
3. **检查配置**：确认 `~/.claude.json` 中有 `semantic-scholar` 条目
4. **测试独立运行**：在终端运行 `npx -y @yogsoth-ai/semantic-scholar-mcp` 查看是否报错
