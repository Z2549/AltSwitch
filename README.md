<p align="center">
  <img src="Resources/AppIcon-1024.png" width="160" alt="AltSwitch 图标">
</p>

<h1 align="center">AltSwitch</h1>

<p align="center">原生 macOS 窗口切换器 + 可自定义触控板手势</p>

AltSwitch 是一个常驻菜单栏的原生 macOS 应用，使用 Swift / AppKit / SwiftUI 编写。它提供类似 AltTab 的窗口切换器，并通过私有 `MultitouchSupport.framework` 监听触控板手势：默认支持**三指下滑最小化**、**三指上滑打开调度中心**、**三指左右滑动跟手切换窗口**，所有手势均可在设置界面中自定义。

## 功能特性

### 窗口切换器

- **全局快捷键**：默认 `⌥Tab`，可在设置中录制任意包含 `⌘` / `⌥` / `⌃` 的组合键。
- **交互方式**：
  - 按住 `⌥` 连按 `Tab` / `Shift+Tab` / 方向键循环选择，松开 `⌥` 时切换到高亮窗口；
  - `↵` 或鼠标点击立即切换，`Esc` 取消；
  - 支持鼠标悬停、滚轮切换。
- **MRU 排序**：按最近使用顺序排列窗口，包含最小化窗口（可关闭）。
- **两种显示内容**：
  - **应用图标**：经典网格 / 列表布局；
  - **实时窗口缩略图**：使用 ScreenCaptureKit 捕获每个窗口的真实画面，切换器打开期间约每 0.6 秒刷新一次；无法捕获的窗口（最小化、其他 Space 等）自动回退为应用图标。
- **高度自定义外观**：主题（跟随系统 / 浅色 / 深色）、网格或列表、每行最多列数（上限，实际列数取“上限”和“当前窗口数”的较小值，窗口较少时面板宽度自动收窄）、最大行数、图标大小、缩略图宽度、窗口标题、应用名称、面板位置（中央 / 顶部 / 底部）、背景不透明度、圆角、打开动画时长、底部操作提示。
- **三指左右滑动跟手切换**：横向滑动超过激活距离后切换器弹出，高亮随手指左右移动，每滑过一格距离选择移动一项，反向滑动可回退；全部手指抬起时打开当前高亮窗口，按 `Esc` 可取消。支持 3 / 4 / 5 指，激活距离、每格距离、最低速度、冷却均可调。

### 触控板手势

默认手势（均可在“设置 → 手势”中修改、禁用或删除）：

| 手势 | 默认动作 |
| --- | --- |
| 三指下滑 | 最小化当前窗口 |
| 三指上滑 | 打开调度中心 |
| 三指左右滑动 | 打开切换器并跟手左右切换，松手打开高亮窗口 |

可选动作包括：最小化当前窗口、打开切换器、打开调度中心、App Exposé、显示桌面、下一个窗口、上一个窗口，以及“跟手切换窗口”连续手势类型。每个手势支持手指数（3–5）、触发方向（或左右跟手模式）、触发距离 / 激活距离、每格距离、最低速度和冷却时间；重复或冲突的手势会在界面中提示，并标出实际生效顺序。

> 手势只在手指实际接触触控板时识别，触摸板上的轻触或悬停不会误触发；锁屏休眠后唤醒会自动重新连接触控板引擎。

> **不再让前台 App 先“抢”手势**：当已接管的多指手势进行中时，AltSwitch 会在会话事件层（`CGEventTap`）吞掉系统同步发给前台 App 的连续滚动 / 滑动事件（以及松手后的惯性滚动与收尾事件），因此不会先触发焦点应用的滑动/回弹，再触发 AltSwitch 的动作。1–2 指普通滚动和鼠标滚轮不受影响；该拦截依赖辅助功能权限，权限稍后授予时会自动启用。

> **休眠不再崩溃退出**：`willSleep` 阶段不调用 `MTDeviceStop`（MultitouchSupport 私有框架在该阶段反注册热插拔通知会触发 PAC / `CFRunLoopSourceInvalidate` 崩溃，导致进程退出、OmniFive 把模块同步为关闭），只清空进行中的识别状态并保持触控流；唤醒时重置状态并检查 / 重建事件 Tap。可用 `open -n dist/AltSwitch.app --args --test-sleep-wake` 做进程内诊断。

### 界面语言（i18n）

- 内置 **8 种完整界面语言**，每种语言均包含全部 198 条界面文案，使用标准 `.lproj/Localizable.strings` 本地化资源：
  - 简体中文（`zh-Hans`）、繁體中文（`zh-Hant`）、English（`en`）、日本語（`ja`）、한국어（`ko`）、Deutsch（`de`）、Français（`fr`）、Español（`es`）
- 默认**跟随系统**：自动识别系统首选语言，例如 `zh-Hans-CN` → 简体中文、`zh-Hant-TW` / `zh-HK` → 繁體中文、`ja-JP` → 日本語、`ko-KR` → 한국어、`de-AT` → Deutsch、`fr-CA` → Français、`es-MX` → Español；不支持的语言回退到英文。
- 也可以在“设置 → 通用 → 界面语言”中手动选择跟随系统或任意一种内置语言。
- 切换后设置界面立即生效，菜单栏、主菜单、状态栏提示和切换器提示会随之更新；配置损坏提示、最近识别手势等动态文本也会按当前语言显示。
- 系统权限提示文案通过 8 种语言的 `InfoPlist.strings` 本地化；命令行探针 `altswitch-probe` 使用英文输出。

### 其他

- 菜单栏入口可在「设置 → 通用」选择是否显示（配置项 `showMenuBarIcon`，默认开启）；关闭后会从系统菜单栏移除状态项，不留图标；需要设置时重新打开 AltSwitch 即可。菜单栏入口提供切换窗口、设置、重启手势引擎、状态查看与退出。
- 配置以可读 JSON 保存，支持手工编辑、重新加载、损坏文件自动备份与恢复默认。
- 旧版本配置自动迁移（`schemaVersion` 1 → 2 时自动追加三指左右跟手切换手势）。
- 稳定代码签名：构建脚本优先使用本机已有的代码签名证书，使重新编译后辅助功能授权得以保留。

## 系统要求

- macOS 14 Sonoma 及以上（实时窗口缩略图使用 macOS 14 引入的 ScreenCaptureKit `SCScreenshotManager`）。
- Swift 6 工具链；仅安装 Command Line Tools 即可构建，无需完整 Xcode。
- 触控板手势依赖私有框架 `MultitouchSupport.framework`，仅支持带触控板的 Mac。

## 构建与运行

仓库不包含预编译二进制，请在 macOS 上从源码构建：

```bash
# 开发构建（debug），组装 dist/AltSwitch.app 并启动
./script/build_and_run.sh --verify

# release 构建并启动
ALTSWITCH_CONFIGURATION=release ./script/build_and_run.sh --verify

# 构建 release 并安装到 /Applications（之后可在“访达 → 应用程序”中看到并启动）
ALTSWITCH_CONFIGURATION=release ./script/build_and_run.sh --install

# 其他模式：--logs / --telemetry 启动并实时查看日志，--debug 通过 lldb 启动
./script/build_and_run.sh --logs

# 运行单元测试
swift test

# 查看原始触控板触摸帧（排查手势问题）
swift run altswitch-probe --seconds 20 --verbose

# 重新生成应用图标（Resources/AppIcon.icns 与 AppIcon-1024.png）
swift script/generate_icon.swift
```

构建产物位于 `dist/AltSwitch.app`。使用 `--install` 模式会自动把应用复制到 `/Applications/AltSwitch.app` 并启动，之后可以直接在“访达 → 应用程序”中看到和打开它。普通构建模式只更新 `dist/AltSwitch.app`，不会自动覆盖 `/Applications` 中的已安装副本。

### 签名与稳定性

`script/build_and_run.sh` 会按以下顺序选择签名身份：

1. 环境变量 `ALTSWITCH_SIGN_IDENTITY` 指定的证书；
2. 钥匙串中第一个有效的 codesigning 身份（`security find-identity -v -p codesigning`）；
3. 都没有时回退到 ad-hoc 签名。

辅助功能（Accessibility）的 TCC 授权会绑定代码签名要求。使用稳定的本地证书时，重新编译后无需重新授权；如果回退到 ad-hoc 签名，每次重编译后 designated requirement 都会变化，需要移除旧授权条目并重新授权。可通过 `ALTSWITCH_SIGN_IDENTITY="证书名称" ./script/build_and_run.sh` 显式指定证书。

## 权限说明

| 权限 | 何时需要 | 说明 |
| --- | --- | --- |
| 辅助功能（Accessibility） | **必需** | 枚举窗口、聚焦指定窗口、最小化窗口等 AX 操作，发送系统快捷键动作，以及创建会话事件 Tap 以拦截已接管手势产生的系统滚动事件。 |
| 屏幕录制（Screen Recording） | 仅“实时窗口缩略图”模式需要 | 用于 ScreenCaptureKit 捕获窗口画面；未授权时自动回退为应用图标，其他功能不受影响。首次授权后如未生效，请退出并重新打开 AltSwitch。 |
| 输入监控（Input Monitoring） | 可选 | 正常情况下私有触摸监听无需额外授权；若“触控板手势引擎”显示未运行且重启无效，可在“系统设置 → 隐私与安全性 → 输入监控”中检查 AltSwitch。 |

首次启动若未授予辅助功能权限，应用会弹出系统授权提示并自动打开“设置 → 权限与关于”。

## 使用说明

1. 启动后应用常驻（默认在菜单栏显示层叠窗口图标，可在设置中关闭），不占用 Dock。
2. 按 `⌥Tab` 或三指左右滑动打开窗口切换器；在网格 / 列表中选择并确认。
3. 三指下滑最小化当前前台窗口，三指上滑打开 macOS 调度中心。
4. 点击菜单栏图标（若已隐藏菜单栏图标，重新打开 AltSwitch 即可）→ **设置…**：
   - **通用**：切换界面语言（跟随系统 / 简体中文 / 繁體中文 / English / 日本語 / 한국어 / Deutsch / Français / Español）、录制快捷键、选择切换行为、开关菜单栏图标、查看 / 恢复配置文件；
   - **外观**：选择“显示内容 → 实时窗口缩略图”，调整布局、每行最多列数、缩略图宽度、主题、不透明度、圆角与动画；
   - **手势**：启停、增删、修改每个手势；支持“触发动作”和“跟手切换窗口”两种类型；
   - **权限与关于**：授权状态、重新检测、请求授权、打开系统设置、重新加载配置。
5. 配置文件路径：`~/Library/Application Support/AltSwitch/config.json`（配置损坏时会备份为 `config.invalid-<时间戳>.json` 并回退默认）。

### 配置示例

```json
{
  "schemaVersion": 2,
  "language": "system",
  "showMenuBarIcon": true,
  "switcher": {
    "includeMinimizedWindows": true,
    "wrapSelection": true,
    "confirmOnModifierRelease": true
  },
  "appearance": {
    "theme": "system",
    "layout": "grid",
    "contentMode": "windowThumbnail",
    "thumbnailWidth": 160,
    "columns": 4,
    "maxRows": 3,
    "iconSize": 72
  },
  "hotkey": { "keyCode": 48, "keyLabel": "Tab", "modifiers": 2048 }
}
```

`contentMode` 取值 `appIcon`（应用图标）或 `windowThumbnail`（实时窗口缩略图）；`language` 取值 `system`（跟随系统）、`zh-Hans`、`zh-Hant`、`en`、`ja`、`ko`、`de`、`fr` 或 `es`。编辑配置后重启 AltSwitch 或在“权限与关于”中点击“重新加载配置”。

## 已知限制与后续计划

- 依赖私有 `MultitouchSupport.framework` 与辅助功能权限，**不适合提交 Mac App Store**，仅适合本机或可信渠道分发。
- 实时窗口缩略图依赖屏幕录制权限；最小化窗口、其他 Space 的窗口或受 DRM 保护的窗口可能无法捕获，此时显示应用图标。
- App Exposé 与“显示桌面”通过系统默认快捷键（`⌃↓` / `F11`）实现；若修改过系统快捷键，可能需要对应调整。
- 尚未实现：跨 Space 专项优化、多套配置预设、登录时自动启动、菜单栏自定义图标等。

## 开发与测试

- `Sources/CMultitouch`：C 语言 shim，通过 `dlopen` / `dlsym` 加载 `MultitouchSupport.framework`。
- `Sources/AltSwitchCore`：与界面无关的核心模块——配置模型与迁移、一次性手势状态机、跟手切换手势识别器、MRU 跟踪、多设备触控帧分发，以及 8 种语言的本地化资源（`Resources/*.lproj/Localizable.strings`）与 `L10n` 辅助工具（含系统语言映射和英文回退）。
- `Sources/AltSwitch`：AppKit / SwiftUI 应用层——切换器面板与控制器、手势服务、动作执行、快捷键、权限、实时缩略图采集、设置界面与菜单栏。
- `Sources/AltSwitchProbe`：命令行触摸帧探针。
- `Tests/AltSwitchCoreTests`：基于 Swift Testing 的 39 项测试，覆盖手势识别、跟手步骤与冷却、配置迁移与校验、冲突检测、MRU 与持久化、8 种语言键集合/占位符完整性、系统语言映射与格式化等。

`--self-test` 诊断模式会把窗口枚举、切换器弹出尺寸、缩略图捕获数量等写入 `~/Library/Application Support/AltSwitch/self-test.log`，便于排查权限或环境问题。

## 许可证与致谢

本项目基于 [MIT License](LICENSE) 开源。

`MTTouch` 结构体布局与私有 `MultitouchSupport` 使用方式参考了 MIT 许可的 [OpenMultitouchSupport](https://github.com/Kyome22/OpenMultitouchSupport) 项目，完整声明见 [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md)。
