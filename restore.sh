#!/usr/bin/env bash
# ============================================================
# agent-sync — restore.sh (恢复脚本)
# 从 agent-sync 目录还原配置到新电脑
#
# 用法:
#   bash restore.sh                          # 交互主菜单
#   bash restore.sh --all                    # 全部还原（先备份）
#   bash restore.sh --apply-local-permissions
#   bash restore.sh --undo                   # 撤回最近一次还原
#   bash restore.sh --undo-latest            # 撤回最近一次还原
#   bash restore.sh --undo <备份目录名>       # 撤回指定备份
#   bash restore.sh --list-backups           # 列出可撤回备份
# ============================================================
set -euo pipefail

SYNC_DIR="$(cd "$(dirname "$0")" && pwd)"
CLAUDE_DIR="$HOME/.claude"
BACKUP_ROOT="$SYNC_DIR/.restore-backups"
APPLY_LOCAL=false
HAS_ERROR=false
RESTORE_ALL=false
SKIP_MENU=false
ACTION="menu"   # menu | restore | undo | list-backups
UNDO_TARGET=""

# 解析参数
for arg in "$@"; do
  case "$arg" in
    --apply-local-permissions) APPLY_LOCAL=true ;;
    --all|-a) RESTORE_ALL=true; SKIP_MENU=true; ACTION="restore" ;;
    --undo|-u)
      ACTION="undo"
      SKIP_MENU=true
      ;;
    --undo-latest)
      ACTION="undo"
      SKIP_MENU=true
      UNDO_TARGET="latest"
      ;;
    --list-backups) ACTION="list-backups"; SKIP_MENU=true ;;
    --help|-h)
      cat <<'HELPEOF'
用法: bash restore.sh [选项]

交互模式（无参数）:
  主菜单 — 逐项还原 / 全部还原 / 撤回还原 / 查看备份 / 退出

选项:
  --all, -a                   全部还原（还原前自动备份，不逐项询问）
  --apply-local-permissions   还原 settings.local.json 时直接应用权限
  --undo, -u [备份名]         从 .restore-backups 撤回至还原前状态
  --undo-latest               撤回最近一次还原
  --list-backups              列出所有可撤回备份
  --help, -h                  显示此帮助

逐项还原时的快捷键:
  y / 回车 = 是    n = 否    a = 此后全部还原    q = 退出（不写入新备份）

说明:
  每次执行「还原」前，会将 ~/.claude 中相关配置备份到
  agent-sync/.restore-backups/<时间戳>/，可用 --undo 随时撤回。
  若要撤回最近一次还原，可直接使用 --undo 或 --undo-latest。
HELPEOF
      exit 0
      ;;
    --undo=*)
      ACTION="undo"
      SKIP_MENU=true
      UNDO_TARGET="${arg#--undo=}"
      ;;
    *)
      if [ "$ACTION" = "undo" ] && [ -z "$UNDO_TARGET" ]; then
        UNDO_TARGET="$arg"
      fi
      ;;
  esac
done

# 若 --undo 后紧跟目录名（第二个参数场景在 for 中已处理）
if [ "$ACTION" = "undo" ] && [ $# -ge 2 ] && [ -z "$UNDO_TARGET" ]; then
  case "$1" in
    --undo|-u) UNDO_TARGET="${2:-}" ;;
  esac
fi

echo "🧹 蕾姆の恢复助手 — Claude Code 配置还原"
echo "========================================"

# ============================================================
# 工具函数
# ============================================================

ask_restore() {
  local prompt="$1"
  if [ "$RESTORE_ALL" = true ]; then
    return 0
  fi
  while true; do
    printf "\n%s — 是否还原？ [y=是 / n=否 / a=全部 / q=退出] : " "$prompt"
    if ! read -r ans; then
      echo ""
      echo "读取输入失败，退出。"
      exit 1
    fi
    case "$ans" in
      y|Y|yes|YES|"") return 0 ;;
      n|N|no|NO) return 1 ;;
      a|A) RESTORE_ALL=true; return 0 ;;
      q|Q)
        echo "已取消还原（本次未修改配置；若已创建备份目录可手动删除）。"
        exit 0
        ;;
      *) echo "请输入 y / n / a / q，或直接回车 (=是)。" ;;
    esac
  done
}

ask_yes_no() {
  local prompt="$1"
  local default_yes="${2:-false}"
  while true; do
    if [ "$default_yes" = true ]; then
      printf "%s [Y/n]: " "$prompt"
    else
      printf "%s [y/N]: " "$prompt"
    fi
    if ! read -r ans; then
      return 1
    fi
    case "$ans" in
      y|Y|yes|YES) return 0 ;;
      n|N|no|NO) return 1 ;;
      "")
        if [ "$default_yes" = true ]; then return 0; else return 1; fi
        ;;
      *) echo "请输入 y 或 n。" ;;
    esac
  done
}

# 备份单文件（存在才复制）
_backup_file() {
  local src="$1"
  local dest_dir="$2"
  if [ -f "$src" ]; then
    mkdir -p "$dest_dir"
    cp -a "$src" "$dest_dir/"
    echo "    ✓ $(basename "$src")"
    return 0
  fi
  return 1
}

# 备份目录（存在且有内容才复制）
_backup_dir() {
  local src="$1"
  local dest="$2"
  local label="$3"
  if [ -d "$src" ] && [ "$(ls -A "$src" 2>/dev/null)" ]; then
    mkdir -p "$(dirname "$dest")"
    rm -rf "$dest"
    cp -a "$src" "$dest"
    local count
    count=$(find "$dest" -mindepth 1 2>/dev/null | wc -l | tr -d ' ')
    echo "    ✓ $label ($count 项)"
    return 0
  fi
  return 1
}

# 还原前：备份 ~/.claude 中将被覆盖的内容
backup_all_configs() {
  local ts
  ts=$(date +%Y%m%d-%H%M%S)
  BACKUP_DIR="$BACKUP_ROOT/$ts"
  mkdir -p "$BACKUP_DIR/config"

  echo ""
  echo "💾 正在备份当前配置 → $BACKUP_DIR"
  echo "----------------------------------------"

  _backup_file "$CLAUDE_DIR/settings.json" "$BACKUP_DIR/config" || true
  _backup_file "$CLAUDE_DIR/settings.local.json" "$BACKUP_DIR/config" || true
  _backup_file "$CLAUDE_DIR/CLAUDE.md" "$BACKUP_DIR/config" || true
  _backup_dir "$CLAUDE_DIR/skills" "$BACKUP_DIR/skills" "skills" || true
  _backup_dir "$CLAUDE_DIR/output-styles" "$BACKUP_DIR/output-styles" "output-styles" || true
  _backup_dir "$CLAUDE_DIR/agents" "$BACKUP_DIR/agents" "agents" || true
  _backup_dir "$CLAUDE_DIR/commands" "$BACKUP_DIR/commands" "commands" || true
  _backup_dir "$CLAUDE_DIR/stacks" "$BACKUP_DIR/stacks" "stacks" || true
  _backup_dir "$CLAUDE_DIR/bin" "$BACKUP_DIR/bin" "bin" || true

  cat > "$BACKUP_DIR/manifest.json" <<MANEOF
{
  "created_at": "$(date -Iseconds 2>/dev/null || date '+%Y-%m-%dT%H:%M:%S%z')",
  "backup_dir": "$BACKUP_DIR",
  "claude_dir": "$CLAUDE_DIR",
  "sync_dir": "$SYNC_DIR",
  "restored_items": []
}
MANEOF

  # 记录 latest 指针（兼容无 symlink 环境）
  mkdir -p "$BACKUP_ROOT"
  echo "$ts" > "$BACKUP_ROOT/latest.txt"
  if ln -sfn "$BACKUP_DIR" "$BACKUP_ROOT/latest" 2>/dev/null; then
    :
  fi

  echo "----------------------------------------"
  echo "  ✅ 备份完成: $BACKUP_DIR"
  export BACKUP_DIR
}

# 记录本次实际还原的项到 manifest
record_restored_item() {
  local item="$1"
  [ -n "${BACKUP_DIR:-}" ] || return 0
  [ -f "$BACKUP_DIR/manifest.json" ] || return 0
  if command -v python3 &>/dev/null; then
    python3 -c "
import json, sys
path, item = sys.argv[1], sys.argv[2]
with open(path) as f:
    m = json.load(f)
items = m.get('restored_items', [])
if item not in items:
    items.append(item)
m['restored_items'] = items
with open(path, 'w') as f:
    json.dump(m, f, indent=2, ensure_ascii=False)
" "$BACKUP_DIR/manifest.json" "$item" 2>/dev/null || true
  else
    echo "\"$item\"" >> "$BACKUP_DIR/restored_items.log" 2>/dev/null || true
  fi
}

list_backups() {
  echo ""
  echo "📂 可撤回的备份列表 ($BACKUP_ROOT):"
  echo "----------------------------------------"
  if [ ! -d "$BACKUP_ROOT" ] || [ -z "$(ls -A "$BACKUP_ROOT" 2>/dev/null)" ]; then
    echo "  （暂无备份）"
    return 0
  fi
  local latest=""
  [ -f "$BACKUP_ROOT/latest.txt" ] && latest=$(cat "$BACKUP_ROOT/latest.txt")

  local found=0
  for dir in $(ls -1d "$BACKUP_ROOT"/*/ 2>/dev/null | sort -r); do
    dir="${dir%/}"
    local name
    name=$(basename "$dir")
    [ "$name" = "latest" ] && continue
    [ -f "$dir/manifest.json" ] || continue
    found=$((found + 1))
    local marker=""
    [ "$name" = "$latest" ] && marker=" ← 最近一次"
    echo "  [$found] $name$marker"
    if command -v python3 &>/dev/null; then
      python3 -c "
import json
with open('$dir/manifest.json') as f:
    m=json.load(f)
items=m.get('restored_items',[])
print('      创建:', m.get('created_at','?'))
print('      已还原项:', ', '.join(items) if items else '（未记录 / 仅备份）')
" 2>/dev/null || true
    fi
  done
  [ "$found" -eq 0 ] && echo "  （暂无有效备份）"
  echo "----------------------------------------"
}

resolve_undo_dir() {
  local target="${1:-}"
  if [ -n "$target" ]; then
    if [ -d "$target" ]; then
      echo "$target"
      return 0
    fi
    if [ -d "$BACKUP_ROOT/$target" ]; then
      echo "$BACKUP_ROOT/$target"
      return 0
    fi
    echo "  ❌ 找不到备份: $target" >&2
    return 1
  fi
  if [ -L "$BACKUP_ROOT/latest" ]; then
    readlink -f "$BACKUP_ROOT/latest" 2>/dev/null || readlink "$BACKUP_ROOT/latest"
    return 0
  fi
  if [ -f "$BACKUP_ROOT/latest.txt" ]; then
    local ts
    ts=$(cat "$BACKUP_ROOT/latest.txt")
    if [ -d "$BACKUP_ROOT/$ts" ]; then
      echo "$BACKUP_ROOT/$ts"
      return 0
    fi
  fi
  local newest
  newest=$(ls -1d "$BACKUP_ROOT"/*/ 2>/dev/null | sort -r | head -1)
  if [ -n "$newest" ] && [ -f "${newest%/}/manifest.json" ]; then
    echo "${newest%/}"
    return 0
  fi
  echo "  ❌ 没有可撤回的备份。请先执行一次还原以生成备份。" >&2
  return 1
}

# 从备份目录恢复 ~/.claude
perform_undo() {
  local undo_dir
  undo_dir=$(resolve_undo_dir "$UNDO_TARGET") || exit 1

  echo ""
  echo "↩️  撤回还原"
  echo "  来源备份: $undo_dir"
  echo "  目标目录: $CLAUDE_DIR"
  echo ""

  if ! ask_yes_no "确认将上述备份写回 ~/.claude？（会覆盖当前对应文件）" false; then
    echo "已取消撤回。"
    exit 0
  fi

  mkdir -p "$CLAUDE_DIR"

  echo ""
  echo "正在恢复..."

  if [ -f "$undo_dir/config/settings.json" ]; then
    cp -a "$undo_dir/config/settings.json" "$CLAUDE_DIR/settings.json"
    echo "  ✅ settings.json"
  fi
  if [ -f "$undo_dir/config/settings.local.json" ]; then
    cp -a "$undo_dir/config/settings.local.json" "$CLAUDE_DIR/settings.local.json"
    echo "  ✅ settings.local.json"
  fi
  if [ -f "$undo_dir/config/CLAUDE.md" ]; then
    cp -a "$undo_dir/config/CLAUDE.md" "$CLAUDE_DIR/CLAUDE.md"
    echo "  ✅ CLAUDE.md"
  fi

  for name in skills output-styles agents commands stacks bin; do
    if [ -d "$undo_dir/$name" ]; then
      mkdir -p "$CLAUDE_DIR"
      rm -rf "$CLAUDE_DIR/$name"
      cp -a "$undo_dir/$name" "$CLAUDE_DIR/$name"
      echo "  ✅ $name/"
    fi
  done

  echo ""
  echo "========================================"
  echo "✅ 已撤回至备份状态: $(basename "$undo_dir")"
  echo "   备份目录仍保留，可再次执行 --undo $(
    basename "$undo_dir"
  )"
  echo "========================================"
}

show_main_menu() {
  echo ""
  echo "请选择操作:"
  echo "  1) 逐项选择还原（还原前自动备份）"
  echo "  2) 全部还原（还原前自动备份）"
  echo "  3) 撤回最近一次还原（从备份恢复 ~/.claude）"
  echo "  4) 查看可撤回的备份列表"
  echo "  5) 退出"
  echo ""
  printf "请输入 [1-5]: "
  if ! read -r choice; then
    echo "退出。"
    exit 0
  fi
  case "$choice" in
    1) ACTION="restore"; RESTORE_ALL=false ;;
    2) ACTION="restore"; RESTORE_ALL=true ;;
    3) ACTION="undo" ;;
    4) ACTION="list-backups"; show_main_menu_wrapper ;;
    5|q|Q) echo "已退出。"; exit 0 ;;
    *) echo "无效选项，请重新选择。"; show_main_menu_wrapper ;;
  esac
}

show_main_menu_wrapper() {
  if [ "$ACTION" = "list-backups" ]; then
    list_backups
    echo ""
    if ask_yes_no "返回主菜单？" true; then
      ACTION="menu"
      show_main_menu
    fi
    exit 0
  fi
}

# ============================================================
# 0. 检查前置条件（还原流程需要；撤回可放宽）
# ============================================================
check_prerequisites() {
  local strict="${1:-true}"
  echo ""
  echo "📋 检查前置条件..."
  HAS_ERROR=false

  if [ "$strict" = true ]; then
    if command -v claude &>/dev/null; then
      echo "  ✅ Claude 已安装: $(which claude)"
    else
      echo "  ⚠️  未检测到 claude 命令"
      echo "     请先安装: npm install -g @anthropic-ai/claude-code"
      HAS_ERROR=true
    fi

    local f
    for f in "config/settings.json" "config/.env.example"; do
      if [ ! -f "$SYNC_DIR/$f" ]; then
        echo "  ⚠️  缺少必要文件: $SYNC_DIR/$f"
        HAS_ERROR=true
      fi
    done
  fi

  if [ "$HAS_ERROR" = true ]; then
    echo "❌ 前置检查失败，请修复后重试。"
    exit 1
  fi
  echo "  ✅ 检查通过"
}

# ============================================================
# 各还原步骤
# ============================================================

load_env_if_present() {
  echo ""
  echo "🔑 加载环境变量..."
  if [ -f "$SYNC_DIR/config/.env" ]; then
    set -a
    # shellcheck source=/dev/null
    source "$SYNC_DIR/config/.env"
    set +a
    echo "  ✅ 已加载 .env"
  else
    echo "  ⚠️  未找到 .env（settings 中的 API Key 可能仍为占位符）"
    echo "     cp \"$SYNC_DIR/config/.env.example\" \"$SYNC_DIR/config/.env\""
  fi
}

restore_settings() {
  if ! ask_restore "① settings.json（API 与模型配置）"; then
    return 0
  fi
  echo ""
  echo "📝 还原 settings.json..."
  mkdir -p "$CLAUDE_DIR"

  if [ -f "$SYNC_DIR/config/.env" ]; then
    AUTH_TOKEN="${ANTHROPIC_AUTH_TOKEN:-__PLACEHOLDER__REPLACE_ME__}"
    sed -e "s|__PLACEHOLDER__REPLACE_ME__|$AUTH_TOKEN|g" \
      "$SYNC_DIR/config/settings.json" > "$CLAUDE_DIR/settings.json"
    echo "  ✅ 已还原（API Key 已从 .env 填入）"
  else
    cp "$SYNC_DIR/config/settings.json" "$CLAUDE_DIR/settings.json"
    echo "  ⚠️  已复制，API Key 仍为占位符，请编辑 $CLAUDE_DIR/settings.json"
  fi
  record_restored_item "settings"
}

restore_settings_local() {
  if ! ask_restore "② settings.local.json（本地权限）"; then
    return 0
  fi
  echo ""
  echo "📝 还原 settings.local.json..."
  if [ ! -f "$SYNC_DIR/config/settings.local.json" ]; then
    echo "  ⏭️  agent-sync 中无此文件"
    return 0
  fi
  mkdir -p "$CLAUDE_DIR"
  cp "$SYNC_DIR/config/settings.local.json" "$CLAUDE_DIR/settings.local.json"
  if [ "$APPLY_LOCAL" = true ]; then
    echo "  ✅ 已还原（--apply-local-permissions：含权限列表）"
  else
    echo "  ✅ 已还原；新电脑上部分权限可能仍需在对话框中重新确认"
  fi
  record_restored_item "settings_local"
}

restore_claude_md() {
  if ! ask_restore "③ CLAUDE.md（全局指令）"; then
    return 0
  fi
  echo ""
  echo "📝 还原 CLAUDE.md..."
  if [ -f "$SYNC_DIR/config/CLAUDE.md" ]; then
    mkdir -p "$CLAUDE_DIR"
    cp "$SYNC_DIR/config/CLAUDE.md" "$CLAUDE_DIR/CLAUDE.md"
    echo "  ✅ 已还原"
    record_restored_item "claude_md"
  else
    echo "  ⏭️  无 CLAUDE.md"
  fi
}

restore_skills() {
  if ! ask_restore "④ Skills"; then
    return 0
  fi
  echo ""
  echo "🧠 还原 Skills..."
  if [ -d "$SYNC_DIR/skills" ] && [ "$(ls -A "$SYNC_DIR/skills" 2>/dev/null)" ]; then
    mkdir -p "$CLAUDE_DIR/skills"
    local count=0
    for skill_dir in "$SYNC_DIR/skills"/*/; do
      [ -d "$skill_dir" ] || continue
      skill_name=$(basename "$skill_dir")
      rm -rf "$CLAUDE_DIR/skills/$skill_name"
      cp -r "$skill_dir" "$CLAUDE_DIR/skills/$skill_name"
      count=$((count + 1))
    done
    echo "  ✅ $count 个 Skills"
    record_restored_item "skills"
  else
    echo "  ⏭️  无 Skills"
  fi
}

restore_output_styles() {
  if ! ask_restore "⑤ Output Styles"; then
    return 0
  fi
  echo ""
  echo "🎨 还原 Output Styles..."
  if [ -d "$SYNC_DIR/output-styles" ] && [ "$(ls -A "$SYNC_DIR/output-styles" 2>/dev/null)" ]; then
    mkdir -p "$CLAUDE_DIR/output-styles"
    cp -r "$SYNC_DIR/output-styles"/* "$CLAUDE_DIR/output-styles/"
    echo "  ✅ $(ls -1 "$CLAUDE_DIR/output-styles" 2>/dev/null | wc -l | tr -d ' ') 个"
    record_restored_item "output_styles"
  else
    echo "  ⏭️  无 Output Styles"
  fi
}

restore_agents() {
  if ! ask_restore "⑥ Agents"; then
    return 0
  fi
  echo ""
  echo "🤖 还原 Agents..."
  if [ -d "$SYNC_DIR/agents" ] && [ "$(ls -A "$SYNC_DIR/agents" 2>/dev/null)" ]; then
    mkdir -p "$CLAUDE_DIR/agents"
    for agent_dir in "$SYNC_DIR/agents"/*/; do
      [ -d "$agent_dir" ] || continue
      agent_name=$(basename "$agent_dir")
      rm -rf "$CLAUDE_DIR/agents/$agent_name"
      cp -r "$agent_dir" "$CLAUDE_DIR/agents/$agent_name"
    done
    echo "  ✅ $(ls -1 "$CLAUDE_DIR/agents" 2>/dev/null | wc -l | tr -d ' ') 个"
    record_restored_item "agents"
  else
    echo "  ⏭️  无 Agents"
  fi
}

restore_commands() {
  if ! ask_restore "⑦ Commands"; then
    return 0
  fi
  echo ""
  echo "⚡ 还原 Commands..."
  if [ -d "$SYNC_DIR/commands" ] && [ "$(ls -A "$SYNC_DIR/commands" 2>/dev/null)" ]; then
    mkdir -p "$CLAUDE_DIR/commands"
    for cmd_item in "$SYNC_DIR/commands"/*; do
      [ -e "$cmd_item" ] || continue
      cmd_name=$(basename "$cmd_item")
      rm -rf "$CLAUDE_DIR/commands/$cmd_name"
      cp -r "$cmd_item" "$CLAUDE_DIR/commands/$cmd_name"
    done
    echo "  ✅ $(ls -1 "$CLAUDE_DIR/commands" 2>/dev/null | wc -l | tr -d ' ') 个"
    record_restored_item "commands"
  else
    echo "  ⏭️  无 Commands"
  fi
}

restore_stacks() {
  if ! ask_restore "⑧ Stacks"; then
    return 0
  fi
  echo ""
  echo "📚 还原 Stacks..."
  if [ -d "$SYNC_DIR/stacks" ] && [ "$(ls -A "$SYNC_DIR/stacks" 2>/dev/null)" ]; then
    mkdir -p "$CLAUDE_DIR/stacks"
    for stack_item in "$SYNC_DIR/stacks"/*; do
      [ -e "$stack_item" ] || continue
      stack_name=$(basename "$stack_item")
      cp -r "$stack_item" "$CLAUDE_DIR/stacks/$stack_name"
    done
    echo "  ✅ Stacks 已还原"
    record_restored_item "stacks"
  else
    echo "  ⏭️  无 Stacks"
  fi
}

restore_bin() {
  if ! ask_restore "⑨ Bin 脚本"; then
    return 0
  fi
  echo ""
  echo "🔧 还原 Bin..."
  if [ -d "$SYNC_DIR/bin" ] && [ "$(ls -A "$SYNC_DIR/bin" 2>/dev/null)" ]; then
    mkdir -p "$CLAUDE_DIR/bin"
    cp -r "$SYNC_DIR/bin"/* "$CLAUDE_DIR/bin/"
    echo "  ✅ $(ls -1 "$CLAUDE_DIR/bin" 2>/dev/null | wc -l | tr -d ' ') 个"
    record_restored_item "bin"
  else
    echo "  ⏭️  无 Bin"
  fi
}

show_mcp_guide() {
  if ! ask_restore "⑩ 显示 MCP 插件重装指引（仅提示，不修改文件）"; then
    return 0
  fi
  echo ""
  echo "🔌 MCP 插件配置..."
  if [ -d "$SYNC_DIR/plugins" ] && [ -f "$SYNC_DIR/plugins/known_marketplaces.json" ]; then
    local mcp_files
    mapfile -d '' -t mcp_files < <(find "$SYNC_DIR/plugins/marketplaces" -name ".mcp.json" -print0 2>/dev/null || true)
    if [ "${#mcp_files[@]}" -eq 0 ]; then
      echo "  ⏭️  未发现 MCP 插件配置文件"
      return 0
    fi

    echo "  📋 需要重新安装的 MCP 插件:"
    for mcp_file in "${mcp_files[@]}"; do
      mp_name=$(basename "$(dirname "$(dirname "$mcp_file")")")
      plugin_name=$(basename "$(dirname "$mcp_file")")
      echo "     - $plugin_name (来自 $mp_name)"
      if command -v python3 >/dev/null 2>&1; then
        python3 - "$mcp_file" <<'PYCODE' 2>/dev/null || true
import json
import sys

path = sys.argv[1]
with open(path, encoding='utf-8') as f:
    cfg = json.load(f)
for key, val in cfg.items():
    if isinstance(val, dict):
        if 'command' in val:
            args = val.get('args', [])
            print('       → {} {}'.format(val['command'], ' '.join(args)))
        elif 'url' in val:
            print('       → {} {}'.format(val.get('type', ''), val['url']))
PYCODE
      fi
    done
    echo ""
    echo "  💡 安装示例:"
    echo "     claude mcp add context7 -- npx -y @upstash/context7-mcp"
    echo "     或通过 /mcp 对话框添加"
    record_restored_item "mcp_guide"
  else
    echo "  ⏭️  无 plugins 配置"
  fi
}

run_restore_flow() {
  check_prerequisites true
  load_env_if_present
  backup_all_configs

  echo ""
  echo "========================================"
  echo "开始还原（每项可单独选择；输入 a=全部，q=退出）"
  echo "备份位置: $BACKUP_DIR"
  echo "撤回命令: bash \"$SYNC_DIR/restore.sh\" --undo"
  echo "========================================"

  restore_settings
  restore_settings_local
  restore_claude_md
  restore_skills
  restore_output_styles
  restore_agents
  restore_commands
  restore_stacks
  restore_bin
  show_mcp_guide

  print_finish_message
}

print_finish_message() {
  echo ""
  echo "========================================"
  echo "🎉 配置还原流程结束"
  echo "========================================"
  if [ -n "${BACKUP_DIR:-}" ]; then
    echo ""
    echo "💾 本次备份: $BACKUP_DIR"
    echo "↩️  撤回还原: bash \"$SYNC_DIR/restore.sh\" --undo"
    echo "   或最近一次: bash \"$SYNC_DIR/restore.sh\" --undo-latest"
    echo "   或指定备份: bash \"$SYNC_DIR/restore.sh\" --undo $(basename \"$BACKUP_DIR\")"
  fi
  echo ""
  if [ ! -f "$SYNC_DIR/config/.env" ]; then
    echo "  1️⃣  配置 API Key 后重新运行 restore.sh 以填入 settings"
    echo ""
  fi
  echo "  2️⃣  按需重装 MCP（见上方指引或 README）"
  echo "  3️⃣  运行 claude 验证"
  echo ""
}

# ============================================================
# 主流程
# ============================================================

if [ "$SKIP_MENU" = false ]; then
  show_main_menu
  show_main_menu_wrapper
fi

case "$ACTION" in
  list-backups)
    list_backups
    exit 0
    ;;
  undo)
    list_backups
    if [ -z "$UNDO_TARGET" ] && [ "$SKIP_MENU" = false ]; then
      echo ""
      printf "输入要撤回的备份目录名（直接回车=最近一次）: "
      read -r UNDO_TARGET || true
    fi
    perform_undo
    exit 0
    ;;
  restore)
    run_restore_flow
    exit 0
    ;;
  *)
    echo "未知操作: $ACTION"
    exit 1
    ;;
esac
