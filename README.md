<div align="center">

# RSlice

**基于 P-Slice 3.4.2（Psych Engine × 新版 FNF/V-Slice 的交叉 fork）维护的 Friday Night Funkin' 引擎分支**

</div>

## 这是什么

RSlice 以 **P-Slice Engine 3.4.2** 为底座，保留 Psych Engine 的 Lua / HScript 脚本生态与 V-Slice 风格界面，并在本地分支中持续移植与整合 **NovaComet Engine（Meteoric）** 的玩法/设置/性能特性：

- V-Slice 风格 freeplay、结算页、角色选择、过场等界面
- Psych Lua / HScript 脚本支持（`hscript-meteoric`）
- 自定义打击音、MEC 谱面解码
- 判定 / 界面 / 效果 / 性能 / 编程等扩展设置页
- 判定模式、HUD 扩展、图标弹簧、弹窗样式、过场、GC 与音符优化等

## 构建

依赖：`git`、Haxe `4.3.6+`（Windows 另需 Visual Studio Community，Linux 另需 VLC）。

先运行 `setup` 目录中的依赖脚本：

- Windows：`setup/windows.bat`
- macOS / Linux：`setup/unix.sh`
- 移动端：`setup/mobile.sh`

然后运行：

```sh
lime test mac       # 或 windows / linux
```

## 目录结构

```
source/
├── backend/        引擎核心、存档、路径、谱面编解码、设置后端、崩溃处理
├── objects/        精灵、音符、UI 对象
├── states/         游戏状态（PlayState、Freeplay、Title、结果页、编辑器、stages 等）
├── substates/      暂停、Game Over 等子状态
├── options/        设置菜单
├── psychlua/       Lua / HScript 脚本层
├── shaders/        着色器
└── mobile/         移动端适配
```

## 模组与脚本

- Lua / HScript 脚本接口沿用 Psych / P-Slice 生态。
- 模组放入 `mods/`（或参考 `example_mods/` 模板）。

## 致谢与许可

- 上游：[P-Slice Engine](https://github.com/Psych-Slice/P-Slice)（Psych Engine 与 V-Slice 的交叉 fork）
- [Psych Engine](https://github.com/ShadowMario/FNF-Psych-Engine)、[Friday Night Funkin'](https://github.com/FunkinCrew/Funkin)
- 致谢名单见游戏内 Credits 页面（保留上游 P-Slice / Psych / FNF 团队署名）。
- 分发遵循 [Apache License 2.0](LICENSE)。
