# 来源说明 / Attribution Notice

SwipeSmith 是基于 [ThreeFingerMinimize](https://github.com/vivogf/ThreeFingerMinimize)（作者 vivogf，MIT License）**改编的衍生作品（二开）**。

它不是从零写起的独立实现，也不是 GitHub 上的 fork：本仓库没有保留上游的 git 提交历史，但从上游 v1.0.1 拷贝并修改了相当一部分实现——按有效代码行统计，约一半的应用层代码与上游一致。上游的版权声明与 MIT 许可条款已保留在 [`LICENSE`](LICENSE) 和各源文件头部，符合 MIT 对衍生作品的要求。

## ThreeFingerMinimize

- 作者：vivogf
- 仓库：https://github.com/vivogf/ThreeFingerMinimize
- 参考版本：v1.0.1（2026-11-22 创建，2026-11 发布）
- 许可证：MIT，Copyright (c) 2026 vivogf
- 上游 LICENSE：https://github.com/vivogf/ThreeFingerMinimize/blob/main/LICENSE

## 逐文件对照

| SwipeSmith 文件 | 来源与改动 | 关系 |
|---|---|---|
| `Sources/CMultitouch/CMultitouch.c`、`Sources/CMultitouch/include/CMultitouch.h` | 基本沿用上游同名文件：MultitouchSupport 动态加载方式、`MTTouch` 内存布局与回调签名不变；仅调整注释 | 近乎原样沿用（上游全部有效代码行保留，约 94% 行一致） |
| `Sources/GestureCore/SwipeRecognizer.swift` | 在上游 `SwipeDetector.swift` 的逐指跟踪、启动窗口、丢指容忍、抬起宽限规则基础上，泛化为任意手指数（`fingerCount`） | 改编（约 53% 行一致） |
| `Sources/GestureCore/Sensitivity.swift` | 沿用上游灵敏度档位与阈值含义 | 基本沿用（约 82% 行一致） |
| `Sources/SwipeSmith/DockOverlay.swift` | 沿用「Dock 拥有铺满屏幕的窗口 = Mission Control / App Exposé 打开」的思路，重写判定逻辑以适配 macOS 27 的常驻空窗口 | 改编并重写（约 57% 行一致） |
| `Sources/SwipeSmith/Actions.swift` | 沿用通过 Accessibility API 最小化焦点窗口的做法（含全屏跳过、可设置性检查），新增 ⌘Q 退出、⌘R 刷新与 ⌘W 关闭（CGEvent 注入） | 改编（上游 `Minimizer.swift` 约 83% 行进入本文件） |
| `Sources/SwipeSmith/TouchMonitor.swift` | 沿用触点回调线程模型与识别器调度骨架，新增覆盖层门控对接、四指识别器、拐角识别器（0.3.0 起）、时钟与启动快照 | 改编（约 23% 行一致） |
| `Sources/SwipeSmith/AppDelegate.swift` | 沿用防双实例、睡眠唤醒后重新注册触点、辅助功能权限轮询与菜单栏提示、登录时启动等生命周期处理；新增独立手势开关与冲突检查菜单 | 改编（约 54% 行一致） |
| `Sources/SwipeSmith/main.swift` | 沿用入口与 `--diagnose` 诊断结构，扩展诊断项 | 改编（约 50% 行一致） |
| `Sources/SwipeSmith/Log.swift` | 沿用文件调试日志开关与写入方式，日志路径改为 `SwipeSmith.log` | 基本沿用（约 84% 行一致） |
| `Package.swift`、`build.sh`、`Resources/Info.plist` | 在上游工程配置基础上调整：新增 `GestureCore` 目标、通用二进制打包、图标与安装路径逻辑 | 改编（约 56%–63% 行一致） |

百分比为对非空、非括号的代码行做序列比对得到的近似值，仅用于说明改编程度；数字可能随代码更新略有变化。

## SwipeSmith 新增的部分

以下内容在上游中不存在，由 SwipeSmith 原创实现：

- **单指 L 形拐角识别器**（`Sources/GestureCore/CornerRecognizer.swift`）：采样去抖与平滑、两段折线拟合、拐点搜索、每段 ≥ 6% 且贴近目标轴（≤ 42°，合计 ≤ 70°）、转角 70°–140°、路径偏离与路程效率检查、平滑圆弧检测、时长检查、短暂第二指容错、鼠标按下 / 持续多指 / 换指 / 超时取消。0.2.0 及以前为单指画圈识别器（`CircleRecognizer.swift`），0.3.0 因误触风险替换为拐角手势；0.4.0 起 ⌘W 改由三指上滑触发，0.4.1 起识别器删除下→右分支，只识别右→下刷新
- **手势路由与设置**（`Sources/GestureCore/GestureRouting.swift`）、**偏好读取层**（`Sources/SwipeSmith/Preferences.swift`）：手势 → 动作的纯函数映射与旧配置键回退；0.4.0 起 `SwipeRecognizer` 支持上滑方向，⌘W 绑定到三指上滑
- **四指下滑识别**（通用 N 指识别器与四指实例）
- **⌘Q 退出当前应用、⌘R 刷新、⌘W 关闭当前标签页/窗口**（`Actions.swift`）
- **系统手势冲突检测**（`SystemGestures.swift`）与菜单内提示、按手势独立开关
- **macOS 27 Dock 常驻空全屏窗口适配**：按窗口内存占用与数量区分真正的覆盖层
- **菜单栏界面、配置项、诊断命令、项目结构、双语文档、图标绘制脚本（`scripts/make_icon.swift`）与 44 个单元测试**

## 上游没有、本仓库也没有做的

- 没有修改上游仓库，也没有把本仓库的改动提交回上游
- 没有使用上游的名称、图标或徽标作为 SwipeSmith 的品牌
- 不暗示 vivogf 或 ThreeFingerMinimize 对 SwipeSmith 的认可或背书

## MIT 合规说明

MIT License 允许使用、复制、修改、合并、发布、分发、再许可及销售，条件是在软件的所有副本或重要部分中保留版权声明与许可声明。SwipeSmith 的做法是：

1. `LICENSE` 同时保留 `Copyright (c) 2026 cuizhe` 与上游 `Copyright (c) 2026 vivogf (ThreeFingerMinimize)`，并完整保留 MIT 条款；
2. 改编自上游的源文件在文件头标注来源、版权与许可证；
3. 本文件逐文件说明改编关系，README 顶部明确写出「基于 ThreeFingerMinimize 改编」。

## 商标与免责声明

SwipeSmith 与 Apple 无关。macOS、MacBook、Trackpad、Mission Control、App Exposé 是 Apple Inc. 的商标。本软件使用了 Apple 的私有 `MultitouchSupport` 框架，不能上架 Mac App Store，也可能随 macOS 更新失效。
