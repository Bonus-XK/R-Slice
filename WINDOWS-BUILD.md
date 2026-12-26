# 在 Windows 上编译 RSlice 用的 lime.ndll（已打补丁的完整源码）

这个分支 `lime-src` 是 RSlice 实际在用的 lime 8.3.2 + SDL3 后端源码，已经打好两个补丁：

- `project/src/backend/sdl/SDLApplication.cpp` / `.h`：纳秒精度帧循环（`SDL_GetTicksNS` + `SDL_WaitEventTimeoutNS`），去掉旧版整数截断导致的 ~700 帧卡死
- `project/src/backend/sdl/SDLWindow.cpp`：`ContextFlip()` 每 4 帧才 `SDL_GL_SwapWindow()` 一次（呈现节流）

所有子模块（包括 `project/lib/sdl`）的源码都已经作为普通文件包含在内，不需要再 `git submodule update`。

> 注：上游 `.gitignore` 忽略了 `ndll/*/lime*`，所以本分支**不包含预编译的 ndll**，需要按下面步骤在 Windows 上自己编一个。

## 一、准备

1. 安装 Visual Studio 2022，勾选「使用 C++ 的桌面开发」（MSVC v143 + Windows SDK）。
2. 安装 Haxe 4.3.x（自带 haxelib）。
3. 把本分支克隆到本地，例如 `D:/lime-nce-sdl3`：

```bat
git clone -b lime-src https://github.com/Bonus-XK/R-Slice.git D:/lime-nce-sdl3
```

4. 确认 RSlice 工程的依赖已经装好（在 RSlice 目录里跑过 `setup/windows.bat`，本地 `.haxelib/hxcpp/4,3,2` 存在）。

## 二、编译

打开「x64 Native Tools Command Prompt for VS 2022」（开始菜单搜索 `x64 Native`），执行：

```bat
cd /d D:/lime-nce-sdl3
haxelib dev lime D:/lime-nce-sdl3
haxelib path lime
haxelib run lime rebuild lime windows -64 -release
```

- `haxelib path lime` 应显示 `D:/lime-nce-sdl3/src` 和 `D:/lime-nce-sdl3/ndll/`；若不是，说明 `haxelib dev` 没生效。
- **不要加 `-clean`**，也不要加 `debug`。只编 64 位 release。
- 编译只在 `D:/lime-nce-sdl3/project` 里进行，不会碰 RSlice 工程。
- 如果 `haxelib dev` 之后 `haxelib run lime` 仍报 `Skipping rebuild. Path not found`，改用 `haxelib run lime rebuild D:/lime-nce-sdl3/project windows -64 -release` 直接把源码目录喂给 rebuild。

## 三、拿产物

编译完成后到 `D:/lime-nce-sdl3/ndll/Windows64/` 找新生成的 release 版 `lime*.ndll`（文件名可能带工具链后缀，例如 `lime-19.ndll`；挑不带 `debug` 的那个）。

## 四、装进游戏

```bat
cd /d D:/RSlice
copy export/release/windows/bin/lime.ndll export/release/windows/bin/lime.ndll.orig
copy /Y D:/lime-nce-sdl3/ndll/Windows64/lime.ndll export/release/windows/bin/lime.ndll
```

（把源文件名换成第三步实际生成的 release 文件名。）

启动 `export/release/windows/bin/PSliceEngine.exe`，进入 **Options -> Graphics**，勾选 **Uncap Framerate**。

## 五、收尾

```bat
haxelib dev lime
```

## 备注

- 如果 Windows 上画面撕裂明显，可把 `SDLWindow.cpp` 里的 `if ((++sFlipCounter & 3) == 0)` 改回每帧 `SDL_GL_SwapWindow(sdlWindow);`，只保留纳秒帧循环。
- macOS 用的已编译新版 ndll（8.89MB，md5 `32b629d9...`）在 `main` 分支的 `ndll/MacArm64/lime.ndll`，不在本分支。
