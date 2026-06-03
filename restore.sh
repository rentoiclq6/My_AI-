#!/usr/bin/env bash
# ============================================================
# agent-sync — restore.sh (恢复脚本)
# 从 agent-sync 目录还原所有配置到新电脑
# 用法: bash restore.sh [--apply-local-permissions]
# ============================================================
set -euo pipefail

SYNC_DIR="$(cd "$(dirname "$0")" && pwd)"
CLAUDE_DIR="$HOME/.claude"
APPLY_LOCAL=false
HAS_ERROR=false

# 解析参数
for arg in "$@"; do
  case "$arg" in
    --apply-local-permissions) APPLY_LOCAL=true ;;
    --help|-h)
      echo "用法: bash restore.sh [选项]"
      echo ""
      echo "选项:"
      echo "  --apply-local-permissions   应用 settings.local.json 权限设置"
      echo "  --help                      显示此帮助"
      exit 0
      ;;
  esac
done

echo "🧹 蕾姆の恢复助手 — 开始还原 Claude Code 配置..."
echo "========================================"

# ============================================================
# 0. 检查前置条件
# ============================================================
echo ""
echo "📋 检查前置条件..."

# 检查 claude 是否可用
if command -v claude &> /dev/null; then
  echo "  ✅ Claude 已安装: $(which claude)"
else
  echo "  ⚠️  未检测到 claude 命令"
  echo "     请先安装 Claude Code: npm install -g @anthropic-ai/claude-code"
  echo "     或访问: https://docs.anthropic.com/en/docs/claude-code/overview"
  HAS_ERROR=true
fi

# 检查 SYNC_DIR 完整性
REQUIRED=("config/settings.json" "config/.env.example")
for f in "${REQUIRED[@]}"; do
  if [ ! -f "$SYNC_DIR/$f" ]; then
    echo "  ⚠️ 缺少必要文件: $SYNC_DIR/$f"
    HAS_ERROR=true
  fi
done

if [ "$HAS_ERROR" = true ]; then
  echo "❌ 前置检查失败，请修复后重试。"
  exit 1
fi

echo "  ✅ 前置检查通过"

# ============================================================
# 1. 加载环境变量（如果 .env 存在）
# ============================================================
echo ""
echo "🔑 加载环境变量..."
if [ -f "$SYNC_DIR/config/.env" ]; then
  set -a
  source "$SYNC_DIR/config/.env"
  set +a
  echo "  ✅ 已加载 .env 文件"
else
  echo "  ⚠️  未找到 .env 文件"
  echo "     复制 .env.example 为 .env 并填入 API Key:"
  echo "     cp \"$SYNC_DIR/config/.env.example\" \"$SYNC_DIR/config/.env\""
  echo "     然后编辑填入你的 API Key，再重新运行此脚本。"
fi

# ============================================================
# 2. 应用 settings.json（替换 API Key 占位符）
# ============================================================
echo ""
echo "📝 还原 settings.json..."

if [ -f "$SYNC_DIR/config/.env" ]; then
  # 从 .env 读取实际值
  AUTH_TOKEN="${ANTHROPIC_AUTH_TOKEN:-__PLACEHOLDER__REPLACE_ME__}"
  BASE_URL="${ANTHROPIC_BASE_URL:-__PLACEHOLDER__REPLACE_ME__}"
  MODEL="${ANTHROPIC_MODEL:-deepseek-v4-flash}"
  OPUS_MODEL="${ANTHROPIC_DEFAULT_OPUS_MODEL:-deepseek-v4-pro}"
  SONNET_MODEL="${ANTHROPIC_DEFAULT_SONNET_MODEL:-deepseek-v4-pro}"
  HAIKU_MODEL="${ANTHROPIC_DEFAULT_HAIKU_MODEL:-deepseek-v4-flash}"
  API_TIMEOUT="${API_TIMEOUT_MS:-600000}"
  MAX_RETRIES="${ANTHROPIC_MAX_RETRIES:-5}"
  MCP_TIMEOUT="${MCP_TIMEOUT:-60000}"

  # 复制 settings 并替换占位符
  sed -e "s|__PLACEHOLDER__REPLACE_ME__|$AUTH_TOKEN|g" \
      "$SYNC_DIR/config/settings.json" > "$CLAUDE_DIR/settings.json"
  echo "  ✅ settings.json 已还原 (API Key 已填入)"
else
  # 直接复制（包含占位符，用户需手动替换）
  cp "$SYNC_DIR/config/settings.json" "$CLAUDE_DIR/settings.json"
  echo "  ⚠️  settings.json 已复制，但 API Key 仍为占位符"
  echo "     请手动编辑 $CLAUDE_DIR/settings.json 替换 __PLACEHOLDER__REPLACE_ME__"
fi

# ============================================================
# 3. 应用 settings.local.json
# ============================================================
echo ""
echo "📝 还原 settings.local.json..."
if [ -f "$SYNC_DIR/config/settings.local.json" ]; then
  mkdir -p "$CLAUDE_DIR"
  if [ "$APPLY_LOCAL" = true ]; then
    cp "$SYNC_DIR/config/settings.local.json" "$CLAUDE_DIR/settings.local.json"
    echo "  ✅ settings.local.json 已还原 (含权限设置)"
  else
    echo "  ⏭️  跳过 settings.local.json (使用 --apply-local-permissions 来应用)"
    echo "     文件位置: $SYNC_DIR/config/settings.local.json"
    echo "     新电脑的权限需要重新通过交互式对话框授权，建议手动审查。"
  fi
else
  echo "  ⏭️  无 settings.local.json"
fi

# ============================================================
# 4. 还原 CLAUDE.md
# ============================================================
echo ""
echo "📝 还原 CLAUDE.md..."
if [ -f "$SYNC_DIR/config/CLAUDE.md" ]; then
  cp "$SYNC_DIR/config/CLAUDE.md" "$CLAUDE_DIR/CLAUDE.md"
  echo "  ✅ CLAUDE.md 已还原"
else
  echo "  ⏭️  无 CLAUDE.md"
fi

# ============================================================
# 5. 还原 Skills
# ============================================================
echo ""
echo "🧠 还原 Skills..."
if [ -d "$SYNC_DIR/skills" ] && [ "$(ls -A "$SYNC_DIR/skills" 2>/dev/null)" ]; then
  mkdir -p "$CLAUDE_DIR/skills"
  SKILL_COUNT=0
  for skill_dir in "$SYNC_DIR/skills"/*/; do
    skill_name=$(basename "$skill_dir")
    if [ -n "$skill_name" ]; then
      rm -rf "$CLAUDE_DIR/skills/$skill_name"
      cp -r "$skill_dir" "$CLAUDE_DIR/skills/$skill_name"
      SKILL_COUNT=$((SKILL_COUNT + 1))
    fi
  done
  echo "  ✅ $SKILL_COUNT 个 Skills 已还原"
else
  echo "  ⏭️  无 Skills"
fi

# ============================================================
# 6. 还原 Output Styles
# ============================================================
echo ""
echo "🎨 还原 Output Styles..."
if [ -d "$SYNC_DIR/output-styles" ] && [ "$(ls -A "$SYNC_DIR/output-styles" 2>/dev/null)" ]; then
  mkdir -p "$CLAUDE_DIR/output-styles"
  cp -r "$SYNC_DIR/output-styles"/* "$CLAUDE_DIR/output-styles/"
  echo "  ✅ Output Styles 已还原 ($(ls -1 "$CLAUDE_DIR/output-styles" | wc -l) 个)"
else
  echo "  ⏭️  无 Output Styles"
fi

# ============================================================
# 7. 还原 Agents
# ============================================================
echo ""
echo "🤖 还原 Agents..."
if [ -d "$SYNC_DIR/agents" ] && [ "$(ls -A "$SYNC_DIR/agents" 2>/dev/null)" ]; then
  mkdir -p "$CLAUDE_DIR/agents"
  for agent_dir in "$SYNC_DIR/agents"/*/; do
    agent_name=$(basename "$agent_dir")
    if [ -n "$agent_name" ]; then
      rm -rf "$CLAUDE_DIR/agents/$agent_name"
      cp -r "$agent_dir" "$CLAUDE_DIR/agents/$agent_name"
    fi
  done
  echo "  ✅ Agents 已还原 ($(ls -1 "$CLAUDE_DIR/agents" | wc -l) 个)"
else
  echo "  ⏭️  无 Agents"
fi

# ============================================================
# 8. 还原 Commands
# ============================================================
echo ""
echo "⚡ 还原 Commands..."
if [ -d "$SYNC_DIR/commands" ] && [ "$(ls -A "$SYNC_DIR/commands" 2>/dev/null)" ]; then
  mkdir -p "$CLAUDE_DIR/commands"
  for cmd_item in "$SYNC_DIR/commands"/*; do
    cmd_name=$(basename "$cmd_item")
    if [ -n "$cmd_name" ]; then
      rm -rf "$CLAUDE_DIR/commands/$cmd_name"
      cp -r "$cmd_item" "$CLAUDE_DIR/commands/$cmd_name"
    fi
  done
  echo "  ✅ Commands 已还原 ($(ls -1 "$CLAUDE_DIR/commands" | wc -l) 个)"
else
  echo "  ⏭️  无 Commands"
fi

# ============================================================
# 9. 还原 Stacks
# ============================================================
echo ""
echo "📚 还原 Stacks..."
if [ -d "$SYNC_DIR/stacks" ] && [ "$(ls -A "$SYNC_DIR/stacks" 2>/dev/null)" ]; then
  mkdir -p "$CLAUDE_DIR/stacks"
  for stack_item in "$SYNC_DIR/stacks"/*; do
    stack_name=$(basename "$stack_item")
    if [ -n "$stack_name" ]; then
      cp -r "$stack_item" "$CLAUDE_DIR/stacks/$stack_name"
    fi
  done
  echo "  ✅ Stacks 已还原"
else
  echo "  ⏭️  无 Stacks"
fi

# ============================================================
# 10. 还原 Bin
# ============================================================
echo ""
echo "🔧 还原 Bin 脚本..."
if [ -d "$SYNC_DIR/bin" ] && [ "$(ls -A "$SYNC_DIR/bin" 2>/dev/null)" ]; then
  mkdir -p "$CLAUDE_DIR/bin"
  cp -r "$SYNC_DIR/bin"/* "$CLAUDE_DIR/bin/"
  echo "  ✅ Bin 已还原 ($(ls -1 "$CLAUDE_DIR/bin" | wc -l) 个)"
else
  echo "  ⏭️  无 Bin"
fi

# ============================================================
# 11. 插件 / MCP 重新安装指引
# ============================================================
echo ""
echo "🔌 MCP 插件配置..."

if [ -d "$SYNC_DIR/plugins" ] && [ -f "$SYNC_DIR/plugins/known_marketplaces.json" ]; then
  echo "  📋 需要重新安装的 MCP 插件:"
  echo ""

  # 列出所有可用的 MCP 插件
  find "$SYNC_DIR/plugins/marketplaces" -name ".mcp.json" 2>/dev/null | while read -r mcp_file; do
    mp_name=$(basename "$(dirname "$(dirname "$mcp_file")")")
    plugin_name=$(basename "$(dirname "$mcp_file")")
    echo "     - $plugin_name (来自 $mp_name)"

    # 显示该 MCP 的启动命令
    if command -v python3 &> /dev/null; then
      python3 -c "
import json
with open('$mcp_file') as f:
    cfg = json.load(f)
# 兼容两种格式
for key in cfg:
    val = cfg[key]
    if isinstance(val, dict):
        if 'command' in val:
            print(f'       → {val[\"command\"]} {\" \".join(val.get(\"args\", []))}')
        elif 'url' in val:
            print(f'       → {val[\"type\"]} {val[\"url\"]}')
" 2>/dev/null || true
    fi
  done

  echo ""
  echo "  💡 在新电脑上，只需使用 Claude Code 重新安装 marketplace 即可:"
  echo "     claude mcp add <name> -- <command> [args...]"
  echo "     或通过 /mcp 对话框添加"
fi

# ============================================================
# 完成
# ============================================================
echo ""
echo "========================================"
echo "🎉 配置还原完成！"
echo "========================================"
echo ""
echo "📋 后续步骤:"
echo ""

if [ ! -f "$SYNC_DIR/config/.env" ]; then
  echo "  1️⃣  配置 API Key:"
  echo "     cp \"$SYNC_DIR/config/.env.example\" \"$SYNC_DIR/config/.env\""
  echo "     # 编辑 .env 填入你的 API Key"
  echo "     bash \"$SYNC_DIR/restore.sh\"  # 重新运行以填入 API Key"
  echo ""
fi

echo "  2️⃣  重新安装 MCP 插件（按需）:"
echo "     claude mcp add context7 -- npx -y @upstash/context7-mcp"
echo "     claude mcp add playwright -- npx @playwright/mcp@latest"
echo "     claude mcp add serena -- uvx --from git+https://github.com/oraios/serena serena start-mcp-server"
echo ""

echo "  3️⃣  启动 Claude Code 验证:"
echo "     claude"
echo ""
echo "💙  如果在恢复过程中遇到问题，请检查 MANIFEST.md 了解同步明细。"
