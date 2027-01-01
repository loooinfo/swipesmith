# SwipeSmith

<img src="Resources/AppIcon-1024.png" width="128" alt="SwipeSmith icon">

**macOS 触控板手势工作台** —— 不靠功能键、不记快捷键，直接在触控板上滑动、拐角完成常用操作。

**A trackpad gesture workbench for macOS** — skip the function keys and shortcut mnemonics; swipe or turn a corner right on the trackpad to do the everyday stuff.

[简体中文](#简体中文) · [English](#english)

---

## 简体中文

> 名字里的 *Swipe* 是手势，*Smith* 是工匠。
>
> **SwipeSmith 是基于 [ThreeFingerMinimize](https://github.com/vivogf/ThreeFingerMinimize)（MIT，作者 vivogf）改编的衍生作品（二开）。** 它不是从零写起的独立实现，也不是 GitHub 上的 fork：上游的 git 提交历史没有保留，但约一半的应用层代码改编自上游。SwipeSmith 在此基础上新增了通用 N 指上下滑、单指 L 形拐角手势（右滑后下滑 → ⌘R）、⌘Q / ⌘R / ⌘W 动作与 macOS 27 适配。逐文件对照与原始版权声明见 [NOTICE.md](NOTICE.md)。

### 手势

| 手势 | 动作 | 说明 |
|---|---|---|
| 三指下滑 | 最小化当前窗口 | 通过辅助功能接口直接最小化，**不发送 ⌘M**；不切换前台 App；全屏窗口跳过 |
| 三指上滑 | 关闭当前标签页/窗口（发送 ⌘W） | 浏览器里关闭当前标签页，普通 App 里关闭当前窗口，不退出应用；与三指下滑共用触点但方向互斥 |
| 四指下滑 | 退出当前应用（发送 ⌘Q） | 完全退出，不只是关窗口；未保存的文档会弹出应用自带的保存提示 |
| 单指 **右滑后下滑**（L 形，连续单指） | 刷新（发送 ⌘R） | 先向右滑一段，再折向下滑一段，抬指时触发 |

所有手势都可以在菜单栏里单独开关，下滑灵敏度可调（低 / 中 / 高）。

**动作是怎么执行的**

- 三指最小化：通过辅助功能接口（Accessibility）把焦点窗口的 `AXMinimized` 设为 `true`，**不模拟 ⌘M 按键**；优先取焦点窗口（`kAXFocusedWindow`），没有则取主窗口（`kAXMainWindow`）；全屏窗口直接跳过，也不切换前台 App。
- 三指上滑关闭 / 四指退出 / 拐角刷新：用 `CGEvent` 向前台 App 发送 ⌘W（虚拟键码 13）/ ⌘Q（虚拟键码 12）/ ⌘R（虚拟键码 15）。安全输入（密码框）生效时、或前台就是 SwipeSmith 自己时会跳过，不会误发。

### 下载与安装

从 [Releases](https://github.com/loooinfo/swipesmith/releases/latest) 下载 `SwipeSmith.zip`，解压后把 `SwipeSmith.app` 拖入 `/Applications`。

应用是 **ad-hoc 签名**（没有 Apple 开发者证书），从网络下载后首次打开可能被 Gatekeeper 拦截，任选其一：

- 在「应用程序」里**右键 → 打开**，再点「打开」；
- 或到「系统设置 → 隐私与安全性」底部点「仍要打开」；
- 或在终端执行：`xattr -dr com.apple.quarantine /Applications/SwipeSmith.app`。

首次运行会请求「辅助功能」权限（系统设置 → 隐私与安全性 → 辅助功能），打开 **SwipeSmith** 的开关即可；应用没有 Dock 图标，常驻菜单栏。

> 由于是 ad-hoc 签名，**重新编译/更新应用后 macOS 可能会重置辅助功能授权**，需要再到设置里打开一次。

### 环境要求

- macOS 13 及以上（已在 macOS 27.3.1 上实测适配）
- 内建触控板或 Magic Trackpad
- 从源码构建需要 Swift 6 工具链（Command Line Tools 即可；`--release` 通用二进制需要完整 Xcode）

### 构建与运行

```sh
# 编译并打包 build/SwipeSmith.app
./build.sh

# 编译并复制到 /Applications（不可写时回退到 ~/Applications）
./build.sh --install

# 编译 Apple Silicon + Intel 通用二进制，并生成 build/SwipeSmith.zip
./build.sh --release

# 运行测试（44 个手势识别与路由用例）
swift test

# 直接运行编译产物
.build/release/SwipeSmith
```

若构建环境限制了 SwiftPM 自带的沙箱，可加 `SWIPESMITH_NO_SWIFTPM_SANDBOX=1`。

### ⚠️ 先看：系统手势冲突

macOS 默认也把垂直滑动留给了 Mission Control / App Exposé，这和本应用的三指 / 四指下滑处在同一方向，系统可能先抢占。请到：

**系统设置 → 触控板 → 更多手势**

- **App Exposé**：改为「关闭」
- **Mission Control**：可保留，但请选「四指向上轻扫」（本应用只监听向下滑，方向不冲突）
- **在页面之间轻扫**（左右横向）不用动

菜单栏里会实时检测冲突并给出提示（「系统手势冲突检查…」）。若冲突存在，表现可能是手势不生效，或系统界面和应用动作同时触发。

### 关于 macOS 27 的适配

macOS 27 的 Dock 会常驻一个铺满屏幕的空窗口（layer 20、名字 `Dock`、内存约 2.4 KB）。原版 ThreeFingerMinimize 用「Dock 拥有全屏窗口」判断 Mission Control / App Exposé 是否打开，在 macOS 27 上这个条件永远为真，导致所有手势被拦截。

SwipeSmith 的判断改为：

- 忽略内存占用低于 64 KB 的全屏 Dock 窗口（即那个空容器）；
- 出现多个全屏 Dock 窗口，或某个全屏 Dock 窗口真正带内容（≥ 64 KB）时，才认为有覆盖层打开。

`--diagnose` 可看到 `dock overlay open: false [1710x1107@0,0/mem2448]`。细节见 [docs/feasibility.md](docs/feasibility.md)。

### 手势识别原理（防误触）

**下滑（`SwipeRecognizer`，通用任意手指数）**

- 从第一根手指落下到全部抬起算一次手势；恰好 N 指且在 0.3 秒内落齐才开始跟踪，否则整次手势作废；
- 过程中逐指跟踪，允许快速滑动时偶尔丢 1 指，但不允许出现第 N+1 指（所以四指滑完逐根抬起不会误触发三指手势）；
- 每根手指都要贡献足够的位移（防止旁边搭着一根不动的手指）；
- 垂直位移需超过水平位移 1.5 倍，且达到阈值（默认触控板高度的 12%）才触发；一次手势只触发一次。

**拐角 / L 形（`CornerRecognizer`）**

- 单指轨迹在抬指时判定：把它拟合成「第一段 → 拐点 → 第二段」的两段折线，在全部采样点里搜索拐点；
- 采样先做去抖（移动不足 1% 触控板的帧不记入），总路程再做轻度平滑，让手抖和触控板噪声不会把一条直线误当成乱划；
- 两段都必须足够长（每段 ≥ 触控板 6%），且各自贴近目标轴（偏差 ≤ 42°、两段合计 ≤ 70°）：先右后下；
- 两段夹角在 70°–140° 之间：容忍圆角和不完全标准的直角，但把斜向移动指针（44°–59° 的浅折角）排除在外；
- 轨迹到两段折线的最大偏离 ≤ 较短一段的 45%（容忍手画圆角，但排除画圈）；平滑后总路程 ≤ 两段长度之和的 2.0 倍（排除绕圈、乱划）；
- 额外检查「平滑圆弧」：整段轨迹若始终匀速转向（半圈及以上），即使几何上凑出拐点也不触发；
- 时长 0.10–2.0 秒，至少 6 个采样点；
- 中途短暂碰到第二指（掌缘或邻指 ≤ 0.12 秒）会被忽略；持续第二指、三指及以上、按下鼠标/触控板点击拖动、换手指、超过 2.0 秒都会取消本次手势，直到所有手指抬起；
- **方向**：只识别「先右滑后下滑」→ 刷新（⌘R）；先下后右、镜像、反向等其它方向一律不触发（单指滑动同时是指针移动，曾导致误关窗口）；
- 在手指抬起时触发动作；开启 `debug` 后，未识别的单指轨迹会在日志里写明具体失败原因与轨迹摘要，便于调参。

> 0.4.0 起 ⌘W 从「单指下滑后右拐」迁到「三指上滑」：单指滑动本身就是鼠标指针移动，即使把拐角门槛收紧，移动指针时仍会误关窗口。三指手势与指针移动天然互斥，也不需要起手停顿。0.4.1 起识别器只保留右→下的几何匹配，下→右分支已从代码中删除。

### 配置

通过 `defaults` 读写（域 `com.cuizhe.swipesmith`），修改后无需重启，最多 3 秒内自动生效（打开菜单时也会立即同步）：

| 键 | 默认 | 含义 |
|---|---|---|
| `enabled` | `true` | 总开关 |
| `minimize3` | `true` | 三指下滑最小化 |
| `closeUp3` | `true` | 三指上滑关闭标签页/窗口（⌘W） |
| `quit4` | `true` | 四指下滑退出应用 |
| `reloadCorner` | `true` | 单指右滑后下滑刷新（⌘R） |
| `sensitivity` | `medium` | 下滑灵敏度：`low` / `medium` / `high` |
| `debug` | `false` | 写调试日志到 `~/Library/Logs/SwipeSmith.log`（超过 1 MB 自动轮转为 `.log.1`；修改后需重启 App 生效） |

> 升级说明：0.4.0 起 `closeCorner` / `closeCircle` 已停用（⌘W 改由 `closeUp3` 控制）；`refreshCircle` 仍作为 `reloadCorner` 的回退读取。

```sh
defaults write com.cuizhe.swipesmith debug -bool true
defaults write com.cuizhe.swipesmith sensitivity -string high
```

### 诊断与调试

```sh
/Applications/SwipeSmith.app/Contents/MacOS/SwipeSmith --diagnose
```

会打印辅助功能授权状态、识别到的触控板数量、Dock 覆盖层状态、系统手势开关和当前配置。

### 项目结构

```
Sources/
  CMultitouch/      MultitouchSupport 私有框架的 C 桥接（MTTouch 布局 + 动态加载）
  GestureCore/      纯 Swift 手势识别（无 AppKit 依赖，可单测）
    SwipeRecognizer.swift   通用 N 指下滑识别
    CornerRecognizer.swift  单指右→下 L 形拐角识别（刷新）
    GestureRouting.swift    手势 → 动作路由与设置
    Sensitivity.swift       灵敏度
    TouchPoint.swift        触点模型
  SwipeSmith/       菜单栏应用
    main.swift              入口与 --diagnose
    AppDelegate.swift       菜单栏界面、偏好、权限
    Preferences.swift       偏好读取（含旧键回退）
    TouchMonitor.swift      触点线程、识别器调度、覆盖层门控
    DockOverlay.swift       Dock 全屏覆盖层判断（含 macOS 27 修复）
    SystemGestures.swift    系统手势冲突检测
    Actions.swift           最小化 / ⌘Q / ⌘R / ⌘W
    Log.swift               调试日志（1 MB 轮转）
Tests/GestureCoreTests/     44 个单元测试
Resources/
  Info.plist
  AppIcon.icns              应用图标（由 scripts/make_icon.swift 生成）
  AppIcon-1024.png          图标源图
scripts/make_icon.swift     用 CoreGraphics 绘制图标
build.sh
docs/feasibility.md         可行性与设计取舍分析
```

### 已知限制

- 使用私有 `MultitouchSupport` 框架与辅助功能权限，**不能上架 Mac App Store**，未来 macOS 更新可能改 ABI。
- ad-hoc 签名：每次重新安装/更新后，macOS 可能清掉辅助功能授权，需要重新勾选。
- 画 L 形时鼠标指针会跟着走（因为用的是真实单指轨迹）；动作在抬指时生效。
- 单指「右→下」刷新与「点击拖动」已隔离；若移动指针时偶尔误触刷新，可在菜单里关掉该手势。
- ⌘Q 会直接退出应用：浏览器、聊天软件会立刻退，文档类应用通常会先弹保存提示。不想要就在菜单里关掉四指手势。
- ⌘W 会关闭当前标签页或窗口（浏览器关标签页，普通 App 关窗口，不会退出应用）；三指上滑不与单指指针移动冲突，若不需要可在菜单里关掉；系统三指左右滑（全屏切换桌面）不受影响。
- macOS 27 的 Dock 覆盖层判断依赖「常驻空窗口内存约 2.4 KB、真实覆盖层 ≥ 64 KB」这一经验值，尚未在真实 Mission Control / App Exposé 打开时实测；若未来系统改变窗口内存特征，需要调整阈值。

### 路线图

- [ ] 手势与动作可自定义（不局限于内置三组）
- [ ] 拐角长度 / 转角阈值在菜单里可调
- [ ] 四指退出增加可选的短暂延迟 / 白名单
- [ ] 实机验证 Mission Control 打开时覆盖层判断
- [ ] 设置窗口（替代纯菜单）
- [ ] Developer ID 签名与公证

### 来源与致谢

SwipeSmith 的代码是在 ThreeFingerMinimize v1.0.1（MIT，Copyright (c) 2026 vivogf）基础上改编的**衍生作品**。上游的版权与许可声明原样保留在 [LICENSE](LICENSE) 中，具体到文件的来源对照见 [NOTICE.md](NOTICE.md)：

| 上游文件 | SwipeSmith 对应 | 关系 |
|---|---|---|
| `Sources/CMultitouch/CMultitouch.c`、`include/CMultitouch.h` | 同名文件 | **近乎原样沿用**：上游有效代码行全部保留，仅调整注释与少量补充 |
| `Sources/ThreeFingerMinimize/SwipeDetector.swift` | `Sources/GestureCore/SwipeRecognizer.swift` | **改编**：逐指跟踪、启动窗口、丢指容忍、抬起宽限等规则沿用，泛化为任意手指数 |
| `Sources/GestureCore/Sensitivity.swift` | 同名文件 | 基本沿用（约八成一致） |
| `Sources/ThreeFingerMinimize/DockOverlay.swift` | `Sources/SwipeSmith/DockOverlay.swift` | **改编并重写**：保留「Dock 全屏窗口 = 覆盖层」思路，改为 macOS 27 可用的判定，并把屏幕尺寸缓存到主线程读取 |
| `Sources/ThreeFingerMinimize/Minimizer.swift` | `Sources/SwipeSmith/Actions.swift` | **改编**：最小化焦点窗口的逻辑沿用，新增 ⌘Q / ⌘R / ⌘W、安全输入保护与 AX 超时 |
| `Sources/ThreeFingerMinimize/TouchMonitor.swift`、`AppDelegate.swift`、`main.swift`、`Log.swift` | `Sources/SwipeSmith/` 下对应文件 | **改编**：触点线程模型、防双实例、睡眠唤醒重注册、辅助功能轮询、菜单栏与日志 |
| `Package.swift`、`build.sh`、`Resources/Info.plist` | 同名文件 | 在上游工程配置基础上改编 |

完全由 SwipeSmith 新增的部分：单指拐角识别器（`CornerRecognizer.swift`）、手势路由（`GestureRouting.swift`）、偏好层（`Preferences.swift`）、对四指下滑的支持、⌘Q / ⌘R / ⌘W 动作、系统手势冲突检测、44 个单元测试、图标绘制脚本、双语文档。

### 许可

[MIT License](LICENSE)。版权与来源见 [NOTICE.md](NOTICE.md)。

SwipeSmith 与 Apple 无关；macOS、MacBook、Trackpad、Mission Control、App Exposé 为 Apple Inc. 商标。

---

## English

> *Swipe* is the gesture, *Smith* is the craftsperson.
>
> **SwipeSmith is a derivative work (a "second development") based on [ThreeFingerMinimize](https://github.com/vivogf/ThreeFingerMinimize) (MIT, by vivogf).** It is not a from-scratch implementation, nor a GitHub fork: the upstream git history was not carried over, but roughly half of the app-layer code is adapted from upstream. On top of that, SwipeSmith adds generic N-finger vertical swipes, one-finger L-shaped corner gestures (right-then-down → ⌘R), ⌘Q / ⌘R / ⌘W actions, and macOS 27 compatibility. See [NOTICE.md](NOTICE.md) for a file-by-file breakdown and the original copyright notice.

### Gestures

| Gesture | Action | Notes |
|---|---|---|
| Three-finger swipe down | Minimize the focused window | Minimizes directly through the Accessibility API — **no ⌘M keystroke**; does not switch the frontmost app; full-screen windows are skipped |
| Three-finger swipe up | Close the current tab / window (sends ⌘W) | Closes the current tab in browsers or the current window in regular apps, without quitting; shares fingers with the down swipe but has the opposite direction |
| Four-finger swipe down | Quit the frontmost app (sends ⌘Q) | Fully quits rather than closing the window; unsaved documents trigger the app's own save prompt |
| One-finger **right-then-down** (L shape, continuous touch) | Reload (sends ⌘R) | Slide right, turn, then slide down; fires when you lift your finger |

Every gesture can be toggled individually from the menu bar, and swipe sensitivity can be set to low / medium / high.

**How actions are performed**

- Three-finger minimize: sets the focused window's `AXMinimized` to `true` through the Accessibility API — **no ⌘M keystroke is synthesized**. It uses `kAXFocusedWindow`, falling back to `kAXMainWindow`; full-screen windows are skipped, and the frontmost app is not switched.
- Three-finger up / four-finger quit / corner reload: posts ⌘W (key code 13) / ⌘Q (key code 12) / ⌘R (key code 15) to the frontmost app via `CGEvent`. Shortcuts are skipped while secure keyboard input (password prompts) is active or when SwipeSmith itself is frontmost.

### Download and install

Download `SwipeSmith.zip` from [Releases](https://github.com/loooinfo/swipesmith/releases/latest), unzip it, and drag `SwipeSmith.app` into `/Applications`.

The app is **ad-hoc signed** (no Apple Developer certificate), so Gatekeeper may block the first launch after downloading. Pick any of these:

- Right-click `SwipeSmith` in Applications, choose **Open**, then confirm **Open**;
- Or go to **System Settings → Privacy & Security** and click **Open Anyway** at the bottom;
- Or run in Terminal: `xattr -dr com.apple.quarantine /Applications/SwipeSmith.app`.

On first launch it asks for **Accessibility** permission (**System Settings → Privacy & Security → Accessibility**); switch **SwipeSmith** on. The app has no Dock icon and lives in the menu bar.

> Because of ad-hoc signing, **macOS may reset Accessibility permission after rebuilding/updating the app**; you will need to re-enable it in Settings.

### Requirements

- macOS 13 or later (tested and adapted on macOS 27.3.1)
- Built-in trackpad or Magic Trackpad
- Building from source needs a Swift 6 toolchain (Command Line Tools is enough; `--release` universal builds need full Xcode)

### Build and run

```sh
# Build and assemble build/SwipeSmith.app
./build.sh

# Build and copy to /Applications (falls back to ~/Applications if not writable)
./build.sh --install

# Build a universal Apple Silicon + Intel binary and create build/SwipeSmith.zip
./build.sh --release

# Run the tests (44 gesture-recognition and routing cases)
swift test

# Run the built binary directly
.build/release/SwipeSmith
```

If SwiftPM's own sandbox is restricted in your build environment, set `SWIPESMITH_NO_SWIFTPM_SANDBOX=1`.

### ⚠️ Read this first: system gesture conflicts

By default macOS also assigns vertical swipes to Mission Control / App Exposé, which overlaps the three- and four-finger downward swipes used here, so the system may win. Go to:

**System Settings → Trackpad → More Gestures**

- **App Exposé**: set to **Off**
- **Mission Control**: may stay on, but choose **Swipe Up with Four Fingers** (the app only listens for downward swipes, so the directions no longer clash)
- **Swipe between pages** (horizontal): leave as is

The menu bar checks for conflicts in real time and shows a warning ("系统手势冲突检查…"). With a conflict present, gestures may either not fire or trigger alongside the system UI.

### macOS 27 compatibility

On macOS 27, Dock keeps a permanent full-screen empty window (layer 20, named `Dock`, using roughly 2.4 KB of memory). The original ThreeFingerMinimize treated "Dock owns a full-screen window" as "Mission Control / App Exposé is open"; on macOS 27 that is always true, so every gesture was blocked.

SwipeSmith's check is now:

- Ignore full-screen Dock windows whose memory footprint is below 64 KB (that empty container);
- Only treat an overlay as open when multiple full-screen Dock windows exist, or one of them actually carries content (≥ 64 KB).

`--diagnose` reports `dock overlay open: false [1710x1107@0,0/mem2448]`. See [docs/feasibility.md](docs/feasibility.md) (Chinese) for details.

### How recognition avoids false positives

**Swipes (`SwipeRecognizer`, any finger count)**

- A gesture spans from the first finger down to the last finger up; tracking starts only with exactly N fingers landing within 0.3 s, otherwise the whole gesture is discarded;
- Fingers are tracked individually; a single dropped finger during a fast swipe is tolerated, but an (N+1)th finger invalidates the gesture (so lifting a four-finger swipe one finger at a time never triggers the three-finger gesture);
- Every finger must contribute enough travel (a resting thumb alongside does not count);
- Vertical travel must exceed horizontal travel by 1.5× and reach the threshold (default 12% of trackpad height); each gesture fires once.

**Corners / L shapes (`CornerRecognizer`)**

- The one-finger trace is evaluated on finger lift: it is fitted with a two-segment polyline (first leg → corner → second leg), searching every sample for the corner point;
- Samples are de-noised (movements under 1% of the trackpad are ignored) and the path length is lightly smoothed, so hand tremor and trackpad jitter do not make a straight leg look like a scribble;
- Each leg must be long enough (≥ 6% of the trackpad) and stay close to its target axis (≤ 42° off, ≤ 70° combined): right then down;
- The turn between the legs must be between 70° and 140°: tolerates rounded and slightly slanted corners, while rejecting shallow 44°–59° bends produced by casual diagonal pointer travel;
- Every sample must stay within 45% of the shorter leg from that polyline (tolerates a rounded hand-drawn corner, rejects loops), and the smoothed path length must not exceed 2.0× the sum of the legs (rejects scribbles);
- A smooth-arc check rejects half circles and loops that turn steadily throughout the stroke, even if a single corner index fits the loose geometry;
- Duration between 0.10 s and 2.0 s, at least 6 samples;
- A brief stray extra contact (a palm edge or neighbouring fingertip, ≤ 0.12 s) is ignored; a sustained second finger, three or more fingers, a mouse/trackpad click-drag, a finger swap, or exceeding 2.0 s cancels the gesture until all fingers lift;
- **Direction**: only a right-then-down stroke is recognized and fires reload (⌘R); down-then-right, mirrored and reversed strokes are all rejected (a single-finger stroke is also pointer movement and caused accidental closes);
- The action fires when the finger lifts. With `debug` enabled, rejected single-finger traces log the exact reason and a geometry summary for tuning.

> Since 0.4.0 ⌘W has moved from the one-finger down-then-right corner to a three-finger upward swipe: a one-finger swipe is also pointer movement, so even tight corner thresholds kept closing tabs by mistake. Three-finger gestures never overlap with pointer movement and need no hold-to-arm delay. Since 0.4.1 the recognizer keeps only the right-then-down geometry; the down-then-right branch has been deleted.

### Configuration

Read and written via `defaults` (domain `com.cuizhe.swipesmith`). Changes take effect without restarting — within 3 seconds at most, and immediately when the menu is opened:

| Key | Default | Meaning |
|---|---|---|
| `enabled` | `true` | Master switch |
| `minimize3` | `true` | Three-finger swipe down minimizes |
| `closeUp3` | `true` | Three-finger swipe up closes the tab / window (⌘W) |
| `quit4` | `true` | Four-finger swipe down quits the app |
| `reloadCorner` | `true` | One-finger right-then-down corner reloads (⌘R) |
| `sensitivity` | `medium` | Swipe sensitivity: `low` / `medium` / `high` |
| `debug` | `false` | Write debug log to `~/Library/Logs/SwipeSmith.log` (rotates to `.log.1` past 1 MB; takes effect after an app restart) |

> Upgrade note: since 0.4.0 `closeCorner` / `closeCircle` are retired (⌘W is controlled by `closeUp3`); `refreshCircle` is still read as a fallback for `reloadCorner`.

```sh
defaults write com.cuizhe.swipesmith debug -bool true
defaults write com.cuizhe.swipesmith sensitivity -string high
```

### Diagnostics and debugging

```sh
/Applications/SwipeSmith.app/Contents/MacOS/SwipeSmith --diagnose
```

Prints Accessibility trust status, detected trackpads, Dock overlay state, system gesture switches, and the current configuration.

### Project layout

```
Sources/
  CMultitouch/      C bridge to the private MultitouchSupport framework (MTTouch layout + dynamic loading)
  GestureCore/      Pure Swift gesture recognition (no AppKit, unit-testable)
    SwipeRecognizer.swift   Generic N-finger swipe down
    CornerRecognizer.swift  One-finger right-then-down L-shaped corner (reload)
    GestureRouting.swift    Gesture → action routing and settings
    Sensitivity.swift       Sensitivity levels
    TouchPoint.swift        Touch model
  SwipeSmith/       Menu bar app
    main.swift              Entry point and --diagnose
    AppDelegate.swift       Menu bar UI, preferences, permissions
    Preferences.swift       Preference reading (with legacy-key fallback)
    TouchMonitor.swift      Touch thread, recognizer dispatch, overlay gating
    DockOverlay.swift       Dock full-screen overlay detection (with the macOS 27 fix)
    SystemGestures.swift    System gesture conflict detection
    Actions.swift           Minimize / ⌘Q / ⌘R / ⌘W
    Log.swift               Debug logging (1 MB rotation)
Tests/GestureCoreTests/     44 unit tests
Resources/
  Info.plist
  AppIcon.icns              App icon (generated by scripts/make_icon.swift)
  AppIcon-1024.png          Icon source
scripts/make_icon.swift     Draws the icon with CoreGraphics
build.sh
docs/feasibility.md         Feasibility and design trade-offs (Chinese)
```

### Known limitations

- Relies on the private `MultitouchSupport` framework and Accessibility permission, so it **cannot ship on the Mac App Store**, and future macOS updates may change the ABI.
- Ad-hoc signing: after reinstalling/updating, macOS may clear the Accessibility grant and you must re-enable it.
- While drawing an L the pointer follows your finger (the app uses the real one-finger trace); the action fires on lift.
- The right-then-down reload corner is isolated from click-drags; if moving the pointer occasionally triggers a reload, turn that gesture off in the menu.
- ⌘Q quits the app immediately: browsers and chat apps exit at once, while document apps usually show their save prompt first. Disable the four-finger gesture in the menu if you don't want that.
- ⌘W closes the current tab or window (a tab in browsers, a window in regular apps) without quitting the app; the three-finger up swipe does not overlap with pointer movement, but can be disabled in the menu. System three-finger horizontal swipes (switching full-screen spaces) are untouched.
- The macOS 27 Dock overlay check relies on an empirical threshold (idle container ≈ 2.4 KB, real overlay ≥ 64 KB) and has not been verified with Mission Control / App Exposé actually open; thresholds may need adjustment if a future macOS changes window memory behaviour.

### Roadmap

- [ ] Customizable gestures and actions (beyond the three built-ins)
- [ ] Expose corner leg length / turn angle thresholds in the menu
- [ ] Optional short delay / allow-list for the four-finger quit
- [ ] Verify overlay gating with Mission Control actually open
- [ ] Settings window (replacing the menu-only UI)
- [ ] Developer ID signing and notarization

### Attribution

SwipeSmith's code is a **derivative work** adapted from ThreeFingerMinimize v1.0.1 (MIT, Copyright (c) 2026 vivogf). The upstream copyright and permission notice are retained verbatim in [LICENSE](LICENSE); see [NOTICE.md](NOTICE.md) for the file-by-file mapping:

| Upstream file | SwipeSmith counterpart | Relationship |
|---|---|---|
| `Sources/CMultitouch/CMultitouch.c`, `include/CMultitouch.h` | same names | **Carried over almost verbatim**: every upstream code line is preserved; only comments and small additions differ |
| `Sources/ThreeFingerMinimize/SwipeDetector.swift` | `Sources/GestureCore/SwipeRecognizer.swift` | **Adapted**: per-finger tracking, start window, dropped-finger tolerance and lift grace follow upstream, generalized to any finger count |
| `Sources/GestureCore/Sensitivity.swift` | same name | Basically carried over (~80% identical) |
| `Sources/ThreeFingerMinimize/DockOverlay.swift` | `Sources/SwipeSmith/DockOverlay.swift` | **Adapted and rewritten**: keeps the "full-screen Dock window = overlay" idea, with a macOS 27-safe test and screen sizes cached on the main thread |
| `Sources/ThreeFingerMinimize/Minimizer.swift` | `Sources/SwipeSmith/Actions.swift` | **Adapted**: focused-window minimize logic kept, ⌘Q / ⌘R / ⌘W, secure-input guard and AX timeout added |
| `Sources/ThreeFingerMinimize/TouchMonitor.swift`, `AppDelegate.swift`, `main.swift`, `Log.swift` | matching files in `Sources/SwipeSmith/` | **Adapted**: touch thread model, single-instance guard, re-registration after sleep, Accessibility polling, menu bar and logging |
| `Package.swift`, `build.sh`, `Resources/Info.plist` | same names | Adapted from the upstream project setup |

Entirely new in SwipeSmith: the one-finger corner recognizer (`CornerRecognizer.swift`), gesture routing (`GestureRouting.swift`), the preferences layer (`Preferences.swift`), four-finger swipe support, ⌘Q / ⌘R / ⌘W actions, system gesture conflict detection, 44 unit tests, the icon generator script, and the bilingual docs.

### License

[MIT License](LICENSE). See [NOTICE.md](NOTICE.md) for copyright and attribution.

SwipeSmith is not affiliated with Apple; macOS, MacBook, Trackpad, Mission Control, and App Exposé are trademarks of Apple Inc.
