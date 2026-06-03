#!/usr/bin/env bash
# ============================================================
# agent-sync — sync.sh (导出脚本)
# 将本机 Claude Code 配置、Skills、MCP 等所有资产导出到
# agent-sync 目录，准备同步到其他电脑
# ============================================================
set -euo pipefail

CLAUDE_DIR="$HOME/.claude"
SYNC_DIR="$CLAUDE_DIR/agent-sync"
TIMESTAMP=$(date '+%Y-%m-%d %H:%M:%S')

echo "🧹 清理旧的同步数据..."
rm -rf "$SYNC_DIR"/skills/* "$SYNC_DIR"/config/* "$SYNC_DIR"/plugins/* \
       "$SYNC_DIR"/output-styles/* "$SYNC_DIR"/agents/* "$SYNC_DIR"/commands/* \
       "$SYNC_DIR"/bin/* "$SYNC_DIR"/stacks/* 2>/dev/null || true

mkdir -p "$SYNC_DIR"/{config,skills,output-styles,agents,plugins,commands,bin,stacks}

echo "📦 开始导出 Claude Code 配置..."

# ============================================================
# 1. 导出设置文件 (API Key 自动脱敏)
# ============================================================
echo "  ├─ 导出 settings.json（已脱敏）..."
if [ -f "$CLAUDE_DIR/settings.json" ]; then
  # 保留原始 settings 的结构，但将敏感字段替换为占位符
  cat "$CLAUDE_DIR/settings.json" \
    | sed 's|"ANTHROPIC_AUTH_TOKEN": "[^"]*"|"ANTHROPIC_AUTH_TOKEN": "__PLACEHOLDER__REPLACE_ME__"|g' \
    | sed 's|"ANTHROPIC_BASE_URL": "[^"]*"|"ANTHROPIC_BASE_URL": "__PLACEHOLDER__REPLACE_ME__"|g' \
    | sed 's|"sk-[^"]*"|"__PLACEHOLDER__REPLACE_ME__"|g' \
    > "$SYNC_DIR/config/settings.json"
  echo "     ✅ settings.json 已导出（API Key 已脱敏）"
else
  echo "     ⚠️  settings.json 不存在，跳过"
fi

echo "  ├─ 导出 settings.local.json..."
if [ -f "$CLAUDE_DIR/settings.local.json" ]; then
  cp "$CLAUDE_DIR/settings.local.json" "$SYNC_DIR/config/settings.local.json"
  echo "     ✅ settings.local.json 已导出"
else
  echo "     ⚠️  settings.local.json 不存在，跳过"
fi

echo "  ├─ 导出 CLAUDE.md..."
if [ -f "$CLAUDE_DIR/CLAUDE.md" ]; then
  cp "$CLAUDE_DIR/CLAUDE.md" "$SYNC_DIR/config/CLAUDE.md"
  echo "     ✅ CLAUDE.md 已导出"
else
  echo "     ⚠️  CLAUDE.md 不存在，跳过"
fi

# ============================================================
# 2. 创建 .env.example 模板
# ============================================================
echo "  ├─ 创建 .env.example 模板..."
cat > "$SYNC_DIR/config/.env.example" << 'ENVEOF'
# ============================================================
# agent-sync 环境变量模板
# 复制为 .env 并填入你的实际值
# ============================================================

# DeepSeek API (或其他 Anthropic 兼容 API)
ANTHROPIC_AUTH_TOKEN=sk-your-api-key-here
ANTHROPIC_BASE_URL=https://api.deepseek.com/anthropic

# 模型配置（可选，默认值见 settings.json）
ANTHROPIC_MODEL=deepseek-v4-flash
ANTHROPIC_DEFAULT_OPUS_MODEL=deepseek-v4-pro
ANTHROPIC_DEFAULT_SONNET_MODEL=deepseek-v4-pro
ANTHROPIC_DEFAULT_HAIKU_MODEL=deepseek-v4-flash

# GitHub 个人访问令牌（用于 GitHub MCP）
GITHUB_PERSONAL_ACCESS_TOKEN=ghp_your-token-here

# 超时配置
API_TIMEOUT_MS=600000
ANTHROPIC_MAX_RETRIES=5
MCP_TIMEOUT=60000
ENVEOF
echo "     ✅ .env.example 已创建"

# ============================================================
# 3. 导出 Skills
# ============================================================
SKILL_COUNT=0
if [ -d "$CLAUDE_DIR/skills" ]; then
  echo "  ├─ 导出 Skills..."
  for skill_dir in "$CLAUDE_DIR/skills"/*/; do
    skill_name=$(basename "$skill_dir")
    if [ -n "$skill_name" ]; then
      cp -r "$skill_dir" "$SYNC_DIR/skills/$skill_name"
      SKILL_COUNT=$((SKILL_COUNT + 1))
    fi
  done
  echo "     ✅ $SKILL_COUNT 个 Skills 已导出"
else
  echo "     ⚠️  skills 目录不存在，跳过"
fi

# ============================================================
# 4. 导出 Output Styles
# ============================================================
if [ -d "$CLAUDE_DIR/output-styles" ]; then
  echo "  ├─ 导出 Output Styles..."
  cp -r "$CLAUDE_DIR/output-styles"/* "$SYNC_DIR/output-styles/" 2>/dev/null || true
  echo "     ✅ Output Styles 已导出 ($(ls -1 "$SYNC_DIR/output-styles" | wc -l) 个)"
fi

# ============================================================
# 5. 导出 Agents
# ============================================================
if [ -d "$CLAUDE_DIR/agents" ]; then
  echo "  ├─ 导出 Agents..."
  for agent_dir in "$CLAUDE_DIR/agents"/*/; do
    agent_name=$(basename "$agent_dir")
    if [ -n "$agent_name" ]; then
      cp -r "$agent_dir" "$SYNC_DIR/agents/$agent_name"
    fi
  done
  echo "     ✅ Agents 已导出 ($(ls -1 "$SYNC_DIR/agents" | wc -l) 个)"
fi

# ============================================================
# 6. 导出 Commands
# ============================================================
if [ -d "$CLAUDE_DIR/commands" ]; then
  echo "  ├─ 导出 Commands..."
  for cmd_file in "$CLAUDE_DIR/commands"/*; do
    cmd_name=$(basename "$cmd_file")
    if [ -f "$cmd_file" ] || [ -d "$cmd_file" ]; then
      cp -r "$cmd_file" "$SYNC_DIR/commands/$cmd_name"
    fi
  done
  echo "     ✅ Commands 已导出 ($(ls -1 "$SYNC_DIR/commands" | wc -l) 个)"
fi

# ============================================================
# 7. 导出 Plugins/MCP 配置（只取 .mcp.json 和关键元数据）
# ============================================================
if [ -d "$CLAUDE_DIR/plugins" ]; then
  echo "  ├─ 导出 MCP 插件配置..."
  mkdir -p "$SYNC_DIR/plugins/marketplaces"

  # 导出 marketplace 元数据
  if [ -f "$CLAUDE_DIR/plugins/known_marketplaces.json" ]; then
    cp "$CLAUDE_DIR/plugins/known_marketplaces.json" "$SYNC_DIR/plugins/"
  fi

  # 导出所有 .mcp.json 配置
  if [ -d "$CLAUDE_DIR/plugins/marketplaces" ]; then
    for marketplace in "$CLAUDE_DIR/plugins/marketplaces"/*/; do
      mp_name=$(basename "$marketplace")
      if [ -n "$mp_name" ]; then
        mkdir -p "$SYNC_DIR/plugins/marketplaces/$mp_name"
        # 只备份 .mcp.json 和 plugin.json，不备份大文件
        find "$marketplace" -name ".mcp.json" -o -name "plugin.json" | while read -r f; do
          rel_path="${f#$marketplace}"
          mkdir -p "$(dirname "$SYNC_DIR/plugins/marketplaces/$mp_name/$rel_path")"
          cp "$f" "$SYNC_DIR/plugins/marketplaces/$mp_name/$rel_path"
        done
      fi
    done
  fi

  # 导出安装计数和已知 marketplace 信息（轻量）
  [ -f "$CLAUDE_DIR/plugins/install-counts-cache.json" ] && \
    cp "$CLAUDE_DIR/plugins/install-counts-cache.json" "$SYNC_DIR/plugins/"

  echo "     ✅ MCP 插件配置已导出 ($(find "$SYNC_DIR/plugins" -name ".mcp.json" | wc -l) 个 .mcp.json)"
fi

# ============================================================
# 8. 导出 Stacks
# ============================================================
if [ -d "$CLAUDE_DIR/stacks" ]; then
  echo "  ├─ 导出 Stacks..."
  for stack_file in "$CLAUDE_DIR/stacks"/*; do
    stack_name=$(basename "$stack_file")
    if [ -f "$stack_file" ] || [ -d "$stack_file" ]; then
      cp -r "$stack_file" "$SYNC_DIR/stacks/$stack_name"
    fi
  done
  echo "     ✅ Stacks 已导出"
fi

# ============================================================
# 9. 导出 Bin 脚本
# ============================================================
if [ -d "$CLAUDE_DIR/bin" ]; then
  echo "  ├─ 导出 Bin 脚本..."
  cp -r "$CLAUDE_DIR/bin"/* "$SYNC_DIR/bin/" 2>/dev/null || true
  echo "     ✅ Bin 已导出 ($(ls -1 "$SYNC_DIR/bin" | wc -l) 个)"
fi

# ============================================================
# 10. 生成同步清单
# ============================================================
echo "  └─ 生成同步清单..."
cat > "$SYNC_DIR/MANIFEST.md" << MANEOF
# agent-sync 同步清单

**导出时间：** $TIMESTAMP
**主机：** $(hostname)
**用户：** ${USER:-$(whoami)}

## 同步内容概览

| 类别 | 数量 | 大小 |
|------|------|------|
| Skills | $SKILL_COUNT 个 | $(du -sh "$SYNC_DIR/skills" 2>/dev/null | cut -f1 || echo "N/A") |
| MCP 插件配置 | $(find "$SYNC_DIR/plugins" -name ".mcp.json" 2>/dev/null | wc -l) 个 | $(du -sh "$SYNC_DIR/plugins" 2>/dev/null | cut -f1 || echo "N/A") |
| Output Styles | $(ls -1 "$SYNC_DIR/output-styles" 2>/dev/null | wc -l) 个 | $(du -sh "$SYNC_DIR/output-styles" 2>/dev/null | cut -f1 || echo "N/A") |
| Agents | $(ls -1 "$SYNC_DIR/agents" 2>/dev/null | wc -l) 个 | $(du -sh "$SYNC_DIR/agents" 2>/dev/null | cut -f1 || echo "N/A") |
| Commands | $(ls -1 "$SYNC_DIR/commands" 2>/dev/null | wc -l) 个 | $(du -sh "$SYNC_DIR/commands" 2>/dev/null | cut -f1 || echo "N/A") |
| Stacks | $(ls -1 "$SYNC_DIR/stacks" 2>/dev/null | wc -l) 个 | $(du -sh "$SYNC_DIR/stacks" 2>/dev/null | cut -f1 || echo "N/A") |

## 需手动配置

1. \`config/.env\` — API Key 及环境变量（参考 \`config/.env.example\`）
2. \`config/settings.json\` — 填入 \`ANTHROPIC_AUTH_TOKEN\`
3. \`config/settings.local.json\` — 按需调整本地权限

## 同步方式推荐

- **GitHub（推荐）：** 将本目录推送至私有 Git 仓库
- **直接拷贝：** 用 USB / scp / rsync 复制到目标电脑
MANEOF
echo "     ✅ MANIFEST.md 已生成"

echo ""
echo "========================================"
echo "🎉 同步完成！"
echo "========================================"
echo ""
echo "📁 同步目录: $SYNC_DIR"
echo "📦 总大小:   $(du -sh "$SYNC_DIR" | cut -f1)"
echo ""
echo "接下来："
echo "  1. 将 agent-sync 目录推送到 Git 仓库或拷贝到目标电脑"
echo "  2. 在目标电脑上运行: bash \$HOME/.claude/agent-sync/restore.sh"
echo "  3. 编辑 config/.env 并填入 API Key"
echo ""
