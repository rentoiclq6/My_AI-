# agent-sync ✨

**Claude Code 多机配置同步工具**

将你的 Skills、MCP 插件、Output Styles、Agents、Commands 等所有 Claude Code 配置一键同步到多台电脑。

---

## 🚀 快速开始

### 在源电脑（已配置好的电脑）上

```bash
# 1. 执行同步脚本，导出所有配置
bash ~/.claude/agent-sync/sync.sh

# 2. 确认导出结果
ls -la ~/.claude/agent-sync/

# 3. 推送到 Git 仓库（推荐）
cd ~/.claude/agent-sync
git init
git add .
git commit -m "✨ agent-sync: 初始配置同步"
git remote add origin <your-repo-url>
git push -u origin main
```

或者直接拷贝目录：
```bash
# 打包带走
tar czf agent-sync.tar.gz -C ~/.claude agent-sync
```

### 在目标电脑（新电脑）上

```bash
# 如果有网络，直接克隆
git clone <your-repo-url> ~/.claude/agent-sync

# 或者解压拷贝
# tar xzf agent-sync.tar.gz -C ~/.claude

# 1. 配置 API Key（首次需要）
cp ~/.claude/agent-sync/config/.env.example ~/.claude/agent-sync/config/.env
# 编辑 .env 填入你的 API Key

# 2. 一键还原所有配置
bash ~/.claude/agent-sync/restore.sh

# 3. 启动验证
claude
```

---

## 📦 同步内容

| 类别 | 内容 | 自动处理 |
|------|------|---------|
| **Settings** | API 配置、模型选择、权限列表 | ✅ 自动脱敏 API Key |
| **CLAUDE.md** | 全局指令、fact-check 协议、GameBreak 知识 | ✅ 完整备份 |
| **Skills** | 84 个已安装的 Skills（axolotl, vllm, ...） | ✅ 完整备份 |
| **Output Styles** | rem-engineer 等 6 种输出样式 | ✅ 完整备份 |
| **Agents** | 自定义 Agent 配置（zcf 等） | ✅ 完整备份 |
| **Commands** | 自定义命令 | ✅ 完整备份 |
| **MCP 插件** | 16 个 MCP 配置（context7, playwright, serena...） | ✅ 配置导出，需重新安装 |
| **Stacks** | 堆栈配置 | ✅ 完整备份 |
| **Bin** | 辅助脚本 | ✅ 完整备份 |

---

## 📋 详细工作流

### 场景 1：通过 Git 同步（推荐）

```bash
# ===== 电脑 A（源） =====
bash ~/.claude/agent-sync/sync.sh
cd ~/.claude/agent-sync
git add -A && git commit -m "🔄 sync update $(date '+%Y-%m-%d')"
git push

# ===== 电脑 B（目标） =====
git -C ~/.claude/agent-sync pull
bash ~/.claude/agent-sync/restore.sh
```

### 场景 2：通过 USB / 网盘同步

```bash
# ===== 电脑 A =====
bash ~/.claude/agent-sync/sync.sh
tar czf /path/to/usb/agent-sync.tar.gz -C ~/.claude agent-sync

# ===== 电脑 B =====
tar xzf /path/to/usb/agent-sync.tar.gz -C ~/.claude
bash ~/.claude/agent-sync/restore.sh
```

### 场景 3：快捷键方式 (在当前 Claude 会话中)

```bash
# 同步（当前电脑→agent-sync 目录）
!bash ~/.claude/agent-sync/sync.sh

# 还原（agent-sync 目录→当前电脑）
!bash ~/.claude/agent-sync/restore.sh
```

> 在 Claude Code 中，`!` 前缀会直接执行 shell 命令并将输出显示在对话中。

---

## 🔐 安全说明

- **API Key 自动脱敏**: `sync.sh` 会将 `settings.json` 中的 `ANTHROPIC_AUTH_TOKEN` 替换为 `__PLACEHOLDER__REPLACE_ME__`
- **.env 分离**: 敏感信息通过 `config/.env` 管理，该文件已加入 `.gitignore`
- **推荐使用私有仓库**: 如果通过 Git 同步，请确保仓库设为 **Private**

---

## 🔌 MCP 重新安装参考

还原后，部分 MCP 需要通过以下命令重新安装：

```bash
# context7
claude mcp add context7 -- npx -y @upstash/context7-mcp

# Playwright（浏览器自动化）
claude mcp add playwright -- npx @playwright/mcp@latest

# Serena（代码理解 LSP 工具）
claude mcp add serena -- uvx --from git+https://github.com/oraios/serena serena start-mcp-server

# GitHub
claude mcp add github --  # 通过 GitHub Copilot API

# Firebase
claude mcp add firebase -- npx -y firebase-tools@latest mcp
```

> 也可以直接通过 Claude Code 的 `/mcp` 对话框进行图形化添加。

---

## 🔄 定期同步（可选）

设置 cron 任务定期同步：

```bash
# 每天 20:00 自动同步
crontab -e
# 添加:
# 0 20 * * * cd ~/.claude/agent-sync && bash sync.sh && git add -A && git commit -m "auto sync" && git push
```

---

## 💙 注意事项

- `restore.sh` 会**覆盖**目标电脑上 `~/.claude/` 中的对应文件
- 新电脑的 `settings.local.json` 中的权限需要重新通过交互式对话框授权
- MCP 插件虽然配置已备份，但需要在目标电脑上重新执行安装命令
- 如果目标电脑没有 `claude` 命令，请先安装：`npm install -g @anthropic-ai/claude-code`

---

<p align="center">
  <i>蕾姆会一直守护昴君的配置，无论在哪台电脑上。💙</i>
</p>
