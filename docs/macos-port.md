# AliceHub 构筑为 macOS 应用：可行性评估（附可运行 PoC）

> 评估对象：<https://github.com/TomorrowX6/AliceHub>（System 1–4 多平台原生启动器）
> 评估环境：macOS 27.2.1（Apple M5 / arm64）、Xcode 27.2、CMake 4.3.2、Homebrew
> 评估时间：2026-12-09
> 结论先行：**可行，而且已经在你的机器上编译、打包、启动成功**；距离“对外分发的正式版”还差打包/签名/兼容性回归等工程工作，预估 2–4 周。

---

## 一、结论

| 问题 | 答案 |
| :--- | :--- |
| 能不能在 macOS 上编译？ | **能**。4 个原生 arm64 可执行文件全部编译通过 |
| 能不能打包成 `.app`？ | **能**。已生成 53 MB 的 `AliceHub.app`，双击可启动 |
| UI 能不能正常显示？ | **能**。1280×720 窗口、中文字体、封面图、Retina 2x 全部正常（见截图） |
| 能不能启动游戏引擎？ | **链路能**。Hub 用 `fork/exec` 拉起 `xsystem4` 子进程，游戏目录/存档目录/错误回传均正确 |
| 真实游戏能不能玩？ | **未实测**（无版权游戏数据）。这是唯一没有闭环的环节，风险中等 |
| 对外发布还差什么？ | 静态化依赖、代码签名+公证、真实游戏回归、Universal 二进制、macOS 交互细节 |
| 工作量 | PoC ≈ 1 天；自用版 3–5 天；可对外发布 2–4 周 |

---

## 二、为什么这个项目“天生好移植”

AliceHub 不是 Electron/Wine 套壳，而是 **C/C++ + SDL2 的原生多平台项目**，并且已经有 Linux 桌面版作为现成蓝本：

**四个可执行文件**（macOS 版已全部编译出来）：

| 程序 | 作用 | 渲染方式 | 移植难度 |
| :--- | :--- | :--- | :--- |
| `AliceHub` | 游戏库/导入/存档/在线下载 UI | **纯软件光栅化** RGB565 画布 → `SDL_Renderer`（macOS 上走 Metal 后端） | 低 |
| `system3` | System 1–3 引擎 | SDL2 2D | 低 |
| `xsystem35` | System 3.5–3.9 引擎 | SDL2 2D | 低 |
| `xsystem4` | System 4.x 引擎 | **OpenGL** | 中（唯一有图形 API 差异的部分） |

关键点：

1. **Hub UI 完全自绘**（`cmake/switch/picker_renderer.h` 把软件画布上传成 SDL 纹理），不依赖 OpenGL/Metal 细节，天然可移植。
2. **平台层是 POSIX 的**（`cmake/switch/hub/platform_linux.c`：路径、`fork/exec`、信号、SHA-256、语言），只做了少量 Linux 专属假设（`/proc/self/exe`、`XDG_DATA_HOME`、`LD_PRELOAD`）。
3. **xsystem4 本来就有两条图形路径**：GLES3（Android/Switch/Linux）与桌面 OpenGL 3.1 core（上游 meson 默认）。macOS 只需切到桌面 GL 3.2 core（macOS 最低要求）+ `#version 150`，引擎代码几乎不用动。
4. 依赖全部是跨平台库：SDL2、SDL2_mixer、FreeType、libpng、libjpeg-turbo、libwebp、libarchive、curl、libsndfile、libffi、cglm、zlib。macOS 上都有（SDK 自带 libffi 与 curl，其余 Homebrew 可解决）。

---

## 三、我实际做了什么（可复现的 PoC）

### 3.1 新增构建系统

新增 `cmake/macos/`（以 `cmake/linux/` 为蓝本）：

- `CMakeLists.txt`：SDL2 2.32.10 与 SDL2_mixer 2.8.1 用 FetchContent 源码内建（避免 Homebrew 的 sdl2-compat 混链），其余用 Homebrew/SDK。
- `Info.plist.in`、`make-icns.sh`、`build-app.sh`：生成标准 `.app` 结构与图标。
- 复用现有 hub/引擎子工程，产出 `AliceHub.app`（4 个二进制 + 字体/着色器/资源/版权文本）。

### 3.2 源码改动（共 5 个文件，+102 / −8 行）

| 文件 | 改动 | 原因 |
| :--- | :--- | :--- |
| `xsystem4/CMakeLists.txt` | 新增 macOS 依赖分支；桌面 GL 链接 GLEW+OpenGL；`USE_GLES` 条件化 | macOS 没有 GLESv2，也不能用 Linux 的 pkg-config 假设 |
| `xsystem4/src/video.c` | macOS 请求 **GL 3.2 core**，GLSL 头改 `#version 150` | macOS 最低 core 版本是 3.2；`#version 140` 会被拒 |
| `xsystem4/src/system4.c` | macOS 上跳过 `ucontext` 寄存器转储（保留 backtrace） | Darwin 的 `mcontext_t` 是另一种 ABI，且默认需要 `_XOPEN_SOURCE` |
| `cmake/switch/hub/platform_linux.c` | `_NSGetExecutablePath` 取路径；数据目录改 `~/Library/Application Support/AliceHub`；平台标识 `MACOS HUB` | macOS 没有 `/proc/self/exe`，也不该用 XDG 路径 |
| `cmake/switch/hub/CMakeLists.txt` | `-Wl,--gc-sections` → macOS 的 `-Wl,-dead_strip` | ld64 不认 GNU 链接参数 |

以上改动均已包含在本分支中；构建入口见 `cmake/macos/`。

### 3.3 实测结果

| 项目 | 结果 |
| :--- | :--- |
| 编译 | ✅ 943 个构建边、4 个 arm64 二进制全部成功（`xsystem4` 4.8 MB、`xsystem35` 2.5 MB、`system3` 2.1 MB、`AliceHub` 2.3 MB） |
| 打包 | ✅ `AliceHub.app` 53 MB，Info.plist、icns、资源、字体、着色器齐全 |
| 启动 | ✅ 双击/`open` 均可启动，进程稳定，窗口 1280×752（Retina 2x 截图 2784×1728） |
| UI 渲染 | ✅ 中文、封面占位、滚动/焦点、Retina 清晰（见 `screenshot-hub.png`） |
| OpenGL | ✅ 创建 GL 3.2 core 上下文成功（实际拿到 GL 4.1 / Metal 91.7 / GLSL 4.10） |
| 着色器 | ✅ 全部 **54 个着色器编译通过**（31 片元 + 7 顶点 + 16 特效，含 3D 的 reign/dungeon 系列） |
| 游戏库扫描 | ✅ 放入测试目录后正确出现在库中（System 4 / 封面占位） |
| 引擎拉起 | ✅ Hub 通过 `fork/exec` 启动 `Contents/MacOS/xsystem4`，传入 `ALICEHUB_GAME_DIR`、存档目录、字体/着色器目录；引擎正确读到游戏目录并给出错误（见 `evidence-engine-launch.log`） |
| 真实游戏 | ⚠️ 未测（无游戏数据） |
| 可复现性 | ✅ 在**干净 clone** 上 `git apply` 补丁 + `./cmake/macos/build-app.sh` 全量构建成功（约 3–4 分钟），产物启动正常 |

![AliceHub 在 macOS 上运行](../cmake/macos/screenshot.png)

---

## 四、距离“正式可用的 macOS 版”还差什么

### 阶段 1：自用可用（约 3–5 天）

1. **依赖静态化/可重定位**
   现状：链接了 Homebrew 的绝对路径（freetype、libpng、libjpeg-turbo、libwebp、libarchive、libsndfile、GLEW），换台 Mac 就跑不起来。
   方案：像 Linux AppImage 那样，把 SDL2/FreeType/libarchive/curl/GLEW 等改成 FetchContent 静态构建，或拷贝进 `Contents/Frameworks` + `install_name_tool -change` 重写。
2. **资源放到规范位置**：`Contents/Resources/share/alicehub`，并让 `hub_asset_base_dir()` 在 `__APPLE__` 下优先查该路径（现在用的是非标准的 `Contents/share`）。
3. **macOS 交互细节**
   - 菜单栏（About/Preferences/Quit，Cmd+Q）、Dock 图标与名称。
   - 键盘提示：底部现在还是手柄 `A/B/X/Y`，需要 macOS 键位（Enter/Esc/方向键）。
   - “浏览目录”建议换成 `NSOpenPanel`（现在复用 SDL 自绘目录浏览器，能用但不是 macOS 习惯）。
   - 首次启动的目录权限说明（`NSDocumentsFolderUsageDescription` 已加）。
4. **存档与在线功能回归**：Windows 兼容存档（rsm）、在线下载的 CA/代理、自动更新（macOS 需要 Sparkle 或自研 + 签名）。
5. **真实游戏回归**：至少覆盖 System 1/3.5/4 各一款 + 一款 3D（ReignEngine）+ 视频/OPUS 音频场景。

### 阶段 2：可对外分发（再 1–2 周）

1. **Universal binary**（arm64 + x86_64）或明确只支持 Apple Silicon。
2. **Developer ID 签名 + 公证（notarization）+ Hardened Runtime**；否则用户会被 Gatekeeper 拦（当前构建未签名，本机可直接运行，拷给别人需右键打开或 `xattr -d com.apple.quarantine`）。
3. **GPL-2.0 合规**：仓库已有完整 third-party 版权文本，`support` 页面已收集；发布包需保留，并附源码获取方式。
4. **CI**：GitHub Actions `macos-14` runner 构建 + 产物签名（需要 Apple 证书 secrets）。
5. **崩溃上报/日志**：macOS 的 crash report 格式与路径和 Linux 不同（当前已能写 backtrace，未接 `~/Library/Logs`）。

---

## 五、风险与坑

| 风险 | 说明 | 缓解 |
| :--- | :--- | :--- |
| **OpenGL 已废弃** | macOS 10.14 起 OpenGL 标记 deprecated，但 4.1 仍通过 Metal 兼容层提供（本机实测 GL 4.1 / Metal 91.7） | 短期可用；长期可考虑 ANGLE（GLES→Metal）或让 SDL_Renderer 承担 2D、3D 走 Metal 后端（工程量大） |
| **3D 游戏兼容性** | 着色器全部可编译，但 FBO/纹理格式/精度/VAO 状态在 Metal GL 驱动上可能与 Linux 有差异 | 用 ReignEngine 游戏实测，必要时按 `__APPLE__` 微调 |
| **未签名包** | 用户侧 Gatekeeper 拦截 | 阶段 2 做签名+公证；自用可 `右键→打开` |
| **音频/手柄/输入法** | CoreAudio 延迟、GCController 权限弹窗、IME 候选框位置 | 实测 + `SDL_HINT_IME_SHOW_UI` 等调整 |
| **Homebrew 依赖** | PoC 依赖本机 `/opt/homebrew` | 阶段 1 静态化/打包 |
| **上游维护** | `platform_linux.c` 名字与 `ALICEHUB_LINUX` 宏被 macOS 复用，语义混乱 | 建议上游重命名为 `platform_posix.c` / `ALICEHUB_DESKTOP`，或单独 `platform_macos.c` |
| **GPL 分发** | 修改版分发需提供源码 | 仓库已按 GPL-2.0；发布页附源码链接即可 |

---

## 六、复现步骤

```bash
# 1. 依赖（一次性）
brew install cmake ninja glew libsndfile sdl2_mixer bison
python3 -m pip install --user pillow   # 用于生成游戏封面

# 2. 构建
./cmake/macos/build-app.sh
open build-macos/AliceHub.app
```

- 干净环境实测：**约 3–4 分钟**完成全量构建（含 SDL2/SDL2_mixer 源码编译与资源打包），增量构建秒级。
- 游戏目录：`~/Library/Application Support/AliceHub/{system3,xsystem35,xsystem4}/games/<游戏名>/`。

---

## 七、建议

1. **如果只是自己/小圈子在 Mac 上玩**：PoC 已经够用。花 3–5 天补齐“依赖打包 + 资源规范位置 + 菜单/键位 + 真实游戏回归”，就能日常使用。
2. **如果要做成对外发布的 macOS 版**：按阶段 2 走，并且**建议向上游提 PR**——本次改动只有 102 行 + 一个 `cmake/macos/`，非常容易维护；顺带把 `platform_linux.c` 抽象成 `platform_posix.c`。
3. **优先级最高的三件事**：① 静态化依赖（决定能不能分发）；② 真实游戏回归（决定能不能玩）；③ 签名+公证（决定用户能不能装）。

---

## 附：相关文件

| 文件 | 说明 |
| :--- | :--- |
| `cmake/macos/CMakeLists.txt` | macOS 构建入口（产物 `AliceHub.app`） |
| `cmake/macos/build-app.sh` | 一键构建脚本 |
| `cmake/macos/Info.plist.in` | app 元数据模板 |
| `cmake/macos/make-icns.sh` | 从 PNG 生成 `.icns` |
| `cmake/macos/screenshot.png` | 运行截图 |
| `cmake/switch/hub/platform_linux.c` 等 | 5 个文件的移植改动（+102/−8 行） |
