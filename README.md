# claude-editorial-illustration

> **先说一句**：这份 README 都是我让 AI 写的，我一眼都没看，直接把整个仓库丢给你自己的 AI 让它用就行。个人建议用 **6.3 Astra**（思考程度随便，反正别用 Sol。或者Neon也行，不过我感觉效果没有Astra好。这几天我会再尝试一下看看怎么优化）。

一个面向 AI 编程与设计助手的 **Skill**，用于创作 Anthropic / Claude 风格的极简人文手绘编辑插画（剪纸感实色块 + 零描边变宽闭合轮廓墨线 + 单动词视觉双关），并附带 macOS 原生 Swift 位图转双层 SVG 脚本与笔宽诊断工具。

> **为什么没放官方原图**：怕被 Anthropic 发律师函 / DMCA 搞我（懂的都懂），所以不直接打包分发任何官方 SVG/PNG 原图，只放了我自己画的原创示例，并把 **562 份官方 SVG 对应的公开网页来源链接**全部整理在了 [`references/official-sources-index.md`](references/official-sources-index.md) 和 [`references/composition-examples.md`](references/composition-examples.md) 里，让你的 AI 顺着公开链接自己看、自己学就行。

## 原创示例（帖子同款）

以下全部为本人项目中的原创插画（不含任何 Anthropic / Claude 官方原图），10 枚 Obsidian 原始 SVG 均收录在 `examples/svg/` 目录：

![Obsidian Study & Reading Room Icons](examples/workspace-icons-preview.png)

![T3 Code Paper & Ink Icons — Light & Dark](examples/t3-icons-preview.png)

| Paper Garden — Daylight | Paper Garden — Midnight |
| :---: | :---: |
| ![Paper Garden Light](examples/paper-garden-light.png) | ![Paper Garden Dark](examples/paper-garden-dark.png) |

## 目录结构

```text
.
├── SKILL.md                          # 核心设计语法、构思规则、配色表与主笔验收流程
├── examples/                         # 帖子同款原创插画预览与 10 枚原始 SVG
├── references/
│   ├── composition-examples.md       # 核心构图案例笔记、原创推演、中英文生图提示词与工具命令
│   └── official-sources-index.md     # 完整官方公开来源总索引（覆盖 562 份官方 SVG 来源页与目视归类）
└── scripts/
    ├── vectorize_anthropic.swift     # macOS Swift：纯色底手绘稿 → 1000×1000 双层闭合轮廓 SVG
    └── edt_audit.swift               # macOS Swift：2D 欧氏距离变换（EDT）笔宽与面积比诊断
```

## 安装方式

将本仓库克隆或复制到你所用助手的 Skills 目录即可自动发现：

- **Codex / Claude Code / 通用 Agent Skills**：复制到 `~/.claude/skills/claude-editorial-illustration/` 或项目 `.claude/skills/claude-editorial-illustration/`
- **Antigravity**：复制到 `~/.gemini/config/skills/claude-editorial-illustration/`
- **Cursor**：将 `SKILL.md` 作为项目 Rule / Skill 引入

## 配合工作区主题包使用

如果你同时在使用配套的 Obsidian / T3 Code / Antigravity 暖纸主题包（[`paper-and-ink-workspace`](https://github.com/linyushuo0818/paper-and-ink-workspace)），安装本 Skill 后可以直接让你的 AI 助手按照你自己的书单和课程主题，生成风格统一的书架封面 SVG 或页面头图。

## 依赖说明（可选工具脚本）

- 仅使用 `SKILL.md` 做构思与纯代码 SVG 绘制：**零依赖，跨平台可用**。
- 使用 `scripts/` 下的矢量化与笔宽检测脚本：需 **macOS**（Swift / AppKit / Quick Look `qlmanage`）与 Python 3。
