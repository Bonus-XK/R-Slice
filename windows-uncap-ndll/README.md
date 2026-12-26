# Windows 版 lime.ndll 编译与替换说明

本目录提供与 macOS 版相同的帧率补丁源码和编译步骤。全程不碰游戏工程的 `export/` 目录，绝不执行 `-clean`，不会触发游戏全量编译。

## 前置准备

1. 安装 Visual Studio 2022（工作负载勾选「使用 C++ 的桌面开发」，含 MSVC v143 和 Windows 10/11 SDK）。
2. 安装 Haxe（4.3.x）和 haxelib（`setup/windows.bat` 会把依赖装进 `.haxelib`）。
3. 准备与 RSlice lime 版本完全一致的源码树 `lime-nce-sdl3`（lime 8.3.2），必须带完整子模块（`project/lib/sdl` 等）。

## 第一步：覆盖补丁文件

把本目录 `patches/` 里的 3 个文件复制到 `lime-nce-sdl3` 源码目录，覆盖同名文件：`SDLApplication.h`、`SDLApplication.cpp`、`SDLWindow.cpp`。

## 第二步：用 lime rebuild 编译 Windows 版 ndll

打开「x64 Native Tools Command Prompt for VS 2022」，执行（路径里的正斜杠 `/` 可直接用）：

```bat
haxelib dev lime "C:/path/to/lime-nce-sdl3"
haxelib path lime
haxelib run lime rebuild lime windows -64
```

- 产物路径：`C:/path/to/lime-nce-sdl3/ndll/Windows64/lime-64.ndll`（若直接生成 `lime.ndll` 就用那个）。
- **绝对不要加 `-clean`**，也不要加 `debug`。

## 第三步：替换到游戏工程（只做本地替换）

```bat
cd /d "D:/RSlice"
if not exist ".haxelib/lime/8,3,2/ndll/Windows64/lime.ndll.orig" copy ".haxelib/lime/8,3,2/ndll/Windows64/lime.ndll" ".haxelib/lime/8,3,2/ndll/Windows64/lime.ndll.orig"
copy /Y "C:/path/to/lime-nce-sdl3/ndll/Windows64/lime-64.ndll" ".haxelib/lime/8,3,2/ndll/Windows64/lime.ndll"
powershell -Command "(Get-FileHash -Algorithm MD5 .haxelib/lime/8,3,2/ndll/Windows64/lime.ndll).Hash.ToLower() | Set-Content -NoNewline .haxelib/lime/8,3,2/ndll/Windows64/lime.ndll.hash"
haxelib dev lime
```

## 第四步：让游戏用上它

- **不编译直接测试（最快）**：把新 `lime.ndll` 直接覆盖到 `export/release/windows/bin/lime.ndll`，然后直接启动游戏。
- **正常增量编译打包**：运行 `haxelib run lime build windows`（**不要加 `-clean`**）。

## 游戏内设置与回滚

进游戏进入 Options -> Graphics，勾选 **Uncap Framerate**。左上角 FPS 面板容量已修到 16384，不会卡在 2048。

```bat
copy /Y ".haxelib/lime/8,3,2/ndll/Windows64/lime.ndll.orig" ".haxelib/lime/8,3,2/ndll/Windows64/lime.ndll"
```
