# agent-sync 同步清单

**导出时间：** 2026-06-04 00:41:04
**主机：** DESKTOP-RIABGGN
**用户：** da

## 同步内容概览

| 类别 | 数量 | 大小 |
|------|------|------|
| Skills | 84 个 | 9.0M |
| MCP 插件配置 | 16 个 | 114K |
| Output Styles | 6 个 | 56K |
| Agents | 1 个 | 28K |
| Commands | 1 个 | 76K |
| Stacks | 1 个 | 76K |

## 需手动配置

1. `config/.env` — API Key 及环境变量（参考 `config/.env.example`）
2. `config/settings.json` — 填入 `ANTHROPIC_AUTH_TOKEN`
3. `config/settings.local.json` — 按需调整本地权限

## 同步方式推荐

- **GitHub（推荐）：** 将本目录推送至私有 Git 仓库
- **直接拷贝：** 用 USB / scp / rsync 复制到目标电脑
