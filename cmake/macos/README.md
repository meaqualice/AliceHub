# macOS 原生构建

> 状态：**PoC 已验证**（2026-12，macOS 27.2.1 / Apple M5 arm64）。
> 可编译、可启动、可拉起引擎；真实游戏兼容性仍待回归。

本目录是 macOS 的构建入口，以 `cmake/linux/` 为蓝本，产出 `AliceHub.app`。

## 依赖

- Xcode Command Line Tools（clang、`sips`、`iconutil`）
- CMake >= 3.18、Ninja
- Homebrew：

  ```bash
  brew install cmake ninja glew libsndfile sdl2_mixer bison
  ```

- Python 3 + Pillow（生成游戏封面，`python3 -m pip install pillow`）
- SDL2 2.32.10 / SDL2_mixer 2.8.1 由 CMake FetchContent 自动下载并编译

## 构建

```bash
./cmake/macos/build-app.sh            # 默认构建到 build-macos/
./cmake/macos/build-app.sh /tmp/b     # 自定义构建目录
open build-macos/AliceHub.app
```

可选环境变量：

```bash
ALICEHUB_PYTHON=$(which python3) ./cmake/macos/build-app.sh   # 指定带 Pillow 的 Python
ALICEHUB_BISON=/opt/homebrew/opt/bison/bin/bison ./cmake/macos/build-app.sh
ALICEHUB_ARCHS="arm64;x86_64" ./cmake/macos/build-app.sh      # 未验证
```

首次全量构建约 3–4 分钟（含 SDL2 源码编译），增量构建秒级。

## 产物布局

```text
AliceHub.app/Contents/
├── Info.plist
├── MacOS/            AliceHub, xsystem4, xsystem35, system3
├── Resources/        icon.icns
└── share/alicehub/   字体、着色器、封面、版权文本
```

数据目录：`~/Library/Application Support/AliceHub/{system3,xsystem35,xsystem4}/games/<游戏名>/`。

## 与 Linux 构建的差异

| 方面 | 处理 |
| :--- | :--- |
| OpenGL | macOS 没有 GLES，走桌面 GL 3.2 core + GLSL `#version 150`（GLEW + `OpenGL.framework`） |
| libffi | 使用 macOS SDK 自带的 `ffi/ffi.h` + `libffi.tbd` |
| ucontext | Darwin 的 `mcontext_t` ABI 不同，崩溃报告跳过寄存器转储（保留 backtrace） |
| 可执行路径 | `_NSGetExecutablePath` 替代 `/proc/self/exe` |
| 链接参数 | `-Wl,-dead_strip` 替代 `-Wl,--gc-sections` |

## 验证记录

| 项目 | 结果 |
| :--- | :--- |
| 编译 | 4 个 arm64 可执行文件全部成功（xsystem4 / xsystem35 / system3 / AliceHub） |
| 启动 | 双击 `AliceHub.app` 正常启动，窗口 1280×720，Retina 2x |
| OpenGL | GL 3.2 core 上下文创建成功（实际 GL 4.1 / Metal） |
| 着色器 | 全部 54 个着色器（31 片元 + 7 顶点 + 16 特效）编译通过 |
| 引擎拉起 | Hub 通过 `fork/exec` 启动 `xsystem4`，游戏/存档目录与错误回传正确 |
| 干净环境复现 | 干净 clone + 打补丁 + `build-app.sh` 全量构建成功 |

## 已知限制

- 依赖 Homebrew 动态库的绝对路径（未静态化/未打包），换机器需重新构建。
- 未签名、未公证；首次运行需右键「打开」或在「隐私与安全性」中允许。
- 真实游戏（尤其 System 4 的 3D / ReignEngine、视频、存档互通）尚未回归。
- OpenGL 在 macOS 已标记 deprecated（4.1 仍可用），长期可考虑 ANGLE/Metal。
- UI 底部仍显示手柄键位提示；菜单栏、`NSOpenPanel`、macOS 快捷键待适配。
