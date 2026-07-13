# 安装 ShowMe Skill

`show-me` 是一个面向 macOS 的 Codex skill。它让 Agent 在屏幕上显示点击、滚动、拖动、快捷键等操作指引，但不会替用户执行操作。

## 环境要求

- macOS 13 或更高版本
- 已安装 Codex/Claude Code/OpenCode等可以使用skill的Agent
- Swift 6；可通过 Xcode Command Line Tools 获得

检查 Swift：

```bash
swift --version
```

如果命令不存在，请先运行：

```bash
xcode-select --install
```

## 让 Agent 安装（推荐）

在 Agent 中发送下面这段话：

```text
请从 GitHub 仓库 idhuohua/ShowMe 的 skills/show-me 路径安装 show-me skill。安装完成后构建 runtime，并运行 --version 验证。
```

Agent 应使用以下仓库和路径：

- 仓库：`idhuohua/ShowMe`
- skill 路径：`skills/show-me`
- 默认安装位置：`${CODEX_HOME:-$HOME/.codex}/skills/show-me`

安装完成后，`show-me` 会在下一轮对话中可用。

## 手动安装

Codex 自带 `skill-installer` 时，可以直接运行：

```bash
python3 "${CODEX_HOME:-$HOME/.codex}/skills/.system/skill-installer/scripts/install-skill-from-github.py" \
  --repo idhuohua/ShowMe \
  --path skills/show-me
```

如果目标目录已经存在，安装器会停止，不会覆盖现有 skill。

也可以克隆仓库后手动复制：

```bash
git clone --depth 1 https://github.com/idhuohua/ShowMe.git
mkdir -p "${CODEX_HOME:-$HOME/.codex}/skills"
cp -R ShowMe/skills/show-me "${CODEX_HOME:-$HOME/.codex}/skills/show-me"
```

复制前请确认目标目录不存在，避免把新旧文件混在一起。

## 构建并验证

安装完成后运行：

```bash
SHOW_ME_HOME="${CODEX_HOME:-$HOME/.codex}/skills/show-me"
"$SHOW_ME_HOME/scripts/showme" --build
"$SHOW_ME_HOME/scripts/showme" --version
```

成功时会输出类似：

```text
showme 0.5.0
```
