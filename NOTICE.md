# 来源说明 / Attribution Notice

SwipeSmith 是一个独立项目，**不是任何项目的 fork**。它借鉴了下列开源项目的部分实现思路，并按照 MIT 许可证保留了原始版权声明（完整条款见 `LICENSE`）。

## ThreeFingerMinimize

- 作者：vivogf
- 仓库：https://github.com/vivogf/ThreeFingerMinimize
- 参考版本：v1.0.1（2026-11）
- 许可证：MIT，Copyright (c) 2026 vivogf

以下部分改编自 ThreeFingerMinimize：

| SwipeSmith 文件 | 来源与改动 |
|---|---|
| `Sources/CMultitouch/CMultitouch.c`、`CMultitouch.h` | 基本沿用其 MultitouchSupport 动态加载方式与 `MTTouch` 内存布局 |
| `Sources/GestureCore/SwipeRecognizer.swift` | 在其 `SwipeDetector` 的逐指跟踪、触发窗口、丢指容忍、抬起宽限规则基础上，泛化为任意手指数 |
| `Sources/SwipeSmith/DockOverlay.swift` | 沿用「Dock 拥有铺满屏幕的窗口 = Mission Control / App Exposé 打开」的思路，并重写为 macOS 27 可用的版本 |
| `Sources/SwipeSmith/Actions.swift` | 通过 Accessibility API 最小化焦点窗口的做法（含全屏跳过、可设置性检查） |
| `Sources/SwipeSmith/TouchMonitor.swift`、`AppDelegate.swift` | 部分生命周期处理（防双实例、睡眠唤醒重注册、辅助功能轮询与授权提示）与多线程模型 |

## SwipeSmith 的原创部分

- 通用 N 指下滑识别（同时支持三指、四指两套独立识别器互不干扰）
- 单指画圈手势识别器（最小二乘圆拟合、半圈即可、容忍椭圆与抖动、顺时针/逆时针方向区分、时长与首尾距离检查、鼠标按下/多指/换指取消）
- ⌘Q 退出当前应用、⌘R 刷新（CGEvent 快捷键注入）
- 系统手势冲突检测（触控板垂直轻扫开关）与菜单内提示
- macOS 27 Dock 常驻空全屏窗口的规避：按窗口内存占用与数量区分真正的覆盖层
- 菜单栏界面、配置项、诊断命令、项目结构、文档与 29 个单元测试

## 商标与免责声明

SwipeSmith 与 Apple 无关。macOS、MacBook、Trackpad、Mission Control、App Exposé 是 Apple Inc. 的商标。本软件使用了 Apple 的私有 `MultitouchSupport` 框架，不能上架 Mac App Store，也可能随 macOS 更新失效。
