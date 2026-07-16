# 🔋 MacWake 简体中文本机版

> 基于 [Jarvis322/MacWake](https://github.com/Jarvis322/MacWake) 制作的个人本机修改版。
> 新增完整简体中文界面并跟随 macOS 系统语言自动切换，同时修复本机高级控制后台助手和 Apple Silicon 风扇控制。

## 本版本修改内容

- 🇨🇳 **简体中文本地化**：补充完整中文界面、动态文字和系统提示，并跟随 macOS 系统语言自动切换。
- 🔋 **本机高级控制**：修复充电上限、能耗模式等功能无法启用的问题。
- 🌀 **Apple Silicon 风扇控制**：兼容 `flt ` 转速数据和大小写不同的风扇模式键，修复转速读取及手动设置无效的问题。
- 🧰 **本机后台助手**：使用独立 LaunchDaemon、严格代码签名校验和管理员授权完成安装，不保存管理员密码。
- 🖥️ **状态显示修复**：顶部显示 MacWake 当前设置的充电上限，并区分“正在充电”与“已连接电源但电池未充电”。
- ✅ **验证脚本**：增加汉化、本机构建、风扇兼容和充电状态显示的回归检查。

## 本机版使用说明

本版本不是通用安装包，需要在使用者自己的 Mac 上生成本地签名并构建：

```bash
git clone https://github.com/yjjc1/TT.git
cd TT
./Scripts/build_local.sh
```

构建脚本会将应用安装为 `/Applications/MacWake-Local.app`，安装后台助手时 macOS 会要求一次管理员授权。本地签名证书及私钥只保存在当前 Mac 的登录钥匙串中，不会提交到仓库。

注意：

- 普通充电上限会阻止电池继续充电，并优先让电脑使用电源适配器；电量已经高于设定值时，不会自动强制放电到目标值。
- 菜单栏显示的瓦数是整机从适配器获取的功率，不等同于电池充电功率；是否正在给电池充电以应用内状态文字为准。
- 风扇手动控制属于实验功能，不同 Mac 型号的 SMC 实现可能不同，请勿长时间使用不合理的固定转速。
- 本机版不提供 Apple 公证，不保证能在其他 Mac 上直接运行。

## 版权与合规声明

- 本仓库是非官方的个人汉化和本机兼容修改，与原作者及 Apple Inc. 没有隶属、授权或合作关系。
- MacWake 原始代码、名称、界面设计及其他知识产权归原作者所有；本仓库不主张对原项目拥有所有权。
- 上游项目 README 声明为 **All Rights Reserved**，禁止未经授权复制、修改或重新分发。本仓库中的说明文字不能替代原作者授权，也不会赋予使用者额外权利。
- 本仓库仅用于个人学习、研究和本机测试，不得用于商业销售、付费分发或冒充原作者发布。
- 使用者应自行确认其使用方式符合上游许可及所在地法律法规，并自行承担使用修改版软件的风险。
- 如原作者或相关权利人认为本仓库内容构成侵权，请通过 [GitHub Issues](https://github.com/yjjc1/TT/issues) 联系，仓库维护者将及时核实并删除或调整相关内容。

本仓库保留原作者署名和上游项目链接；以下为原项目介绍。

---

## 原项目：MacWake

**MacWake** is an elegant menu bar and desktop widget application designed for macOS to track detailed battery health, usage analytics, and charging habits. Built with Swift and SwiftUI, it faithfully embraces modern macOS design guidelines (glassmorphism, vibrant effects).

<p align="center">
  <img src="Screenshots/menubar-popover.png" alt="MacWake menu bar panel" width="380">
</p>

---

## 🖥️ Dynamic Island & Menu Bar

A **Dynamic Island** lives in the notch: it stays
collapsed and blends with the hardware, expands on hover or click with a bouncy
spring, and gives haptic feedback. It surfaces live power, battery health, and
battery temperature, alongside quick toggles for the widget, session reset,
animations, and notifications.

<p align="center">
  <img src="Screenshots/dynamic-island.png" alt="MacWake Dynamic Island" width="760">
</p>

The **menu bar** shows real-time power draw at a glance (shown above), and
clicking it opens the full panel — Session, History, Hardware, and Settings.

<p align="center">
  <img src="Screenshots/menubar-item.png" alt="MacWake menu bar item" height="26">
</p>

---

## ✨ Features

*   **🔋 Charge Limit (full Apple Silicon M-series):**
    *   Cap charging at any level from 50% to 95% to reduce long-term battery wear.
    *   Picks the best method per chip: clean charge-inhibit (CHTE/CH0C) on M1/M2/M3, adapter control (CHIE) on M4 — via a small notarized background helper (one-time approval, no password prompts).
    *   **⛵ Sailing Mode:** let the battery drift down to a lower bound before topping back up, instead of micro-charging at the ceiling — fewer cycles, less heat.
    *   **🧪 Deep Battery Calibration:** a full cycle — discharge to ~15%, charge to 100%, hold for one hour — to recalibrate the fuel gauge, on a schedule or via "Calibrate Now" (with live phase status and a Cancel button).
*   **⌨️ Command-line tool:**
    *   Install the `macwake` CLI from Settings and control charging from Terminal: `macwake status`, `charging on|off`, `adapter on|off`, `energy auto|low|high`, `fan auto|<rpm>`.
*   **⚡️ Energy Mode:**
    *   Switch the macOS Energy Mode (Automatic / Low Power / High Power) right from the menu — High Power shown only on Macs that support it.
*   **🌀 Monitor tab — Fan + Top Apps:**
    *   Fan status, 1-hour speed history, and manual target RPM (experimental — auto-reverts to system control above 92°C) live in their own tab.
    *   Top running apps ranked by CPU or RAM, sampled on demand like Activity Monitor / iStat Menus.
*   **🎯 Smart Charging Extras:**
    *   One-tap limit presets (60/70/80/90%), a one-shot "Charge to 100% Once" override for travel days, and Full Charge by Schedule — 100% ready at the time you pick, every day.
    *   Heat Guard pauses charging above 40°C and resumes when the battery cools.
    *   Custom Low Battery alert at the level you choose, ahead of macOS's own.
*   **⚡️ Shortcuts & Widget:**
    *   Shortcuts app actions: Set Charge Limit, Charge to 100% Once, Start Cleaning Mode, Get Battery Status.
    *   Native macOS widget (small & medium) with battery ring, health, temperature, and limit status.
    *   Export your health/cycle history, sessions, and adapter log as CSV.
*   **🎛️ Customizable Menu Bar:**
    *   Choose exactly what the menu-bar item shows — icon, battery %, power/time, estimated time remaining, and temperature — with a live preview.
*   **🏝️ Dynamic Island (Notch UI):**
    *   Panel that hugs the physical notch and blends with the hardware when collapsed.
    *   Hover or click to expand with a bouncy spring animation and haptic feedback.
    *   A **JARVIS-style arc-reactor HUD** with rotating tick rings and a glowing core that pulses with charging power.
    *   At-a-glance power, battery health, and temperature, plus quick toggles (widget, reset, animations, notifications).
*   **🌍 Localization:**
    *   Full English, Turkish, and Simplified Chinese UI, automatically following the macOS system language.
*   **📊 Detailed Session Tracking (Current Session):** 
    *   Tracks screen-on time and sleep duration.
    *   Seamless data integrity with restart/shutdown detection.
    *   Efficiency calculation showing average screen time per 1% battery drop.
*   **🖱️ Translucent Desktop Widget:**
    *   Floating widget that can be locked and positioned anywhere on the desktop.
    *   Apple-style circular battery level indicator.
    *   Real-time battery temperature and cycle count monitoring.
*   **🔌 Smart Power Adapter Analysis & Hybrid Algorithm:**
    *   **⚡️ Hybrid Power Draw:** Seamlessly combines total system power draw (`SystemPowerIn`) when plugged in and discharge rate (`InstantAmperage`) when on battery to accurately display real-time (dynamic) Watt consumption in the menu bar, without requiring root (`sudo`) privileges.
    *   Monitors the nominal wattage (e.g., 30W) and actual charging status of the connected adapter.
    *   Apple Genuine adapter verification (MFI Check).
    *   Identifies the port in use (MagSafe, USB-C, or Thunderbolt).
    *   **Slow Charging Alert** for low-efficiency charging scenarios.
    *   Adapter History logging to track the usage count of all past chargers.
*   **⏰ Fast Battery Drain Notifications:**
    *   Detects sudden battery drops (e.g., 5% or more) within the last 10 minutes while on battery and sends an immediate local notification.
*   **💫 iPhone-Style Charging Animation:**
    *   An elegant, fullscreen transition animation that appears in the center of the screen when the charging cable is plugged in, displaying the current percentage (can be toggled in settings).
*   **🛡️ Smart Battery Protection & Temperature Alerts:**
    *   Immediate visual warning card and local notification when battery temperature exceeds the 38°C threshold.
    *   Discharge warning to protect battery health if the device remains plugged in at 99%+ charge for more than 24 consecutive hours.
*   **📈 Battery Health Decay Log:**
    *   Automated historical log that records the date and cycle count every time the maximum battery capacity changes.
    *   Displays a stylish timeline of retroactive capacity degradation in the Hardware tab.
*   **🚀 Easy Access & Auto-Start:**
    *   Option to automatically Launch at Login.
    *   Advanced dynamic color palette compatible with dark/light modes.

---

## 🛠️ Installation

### Option 1 — Homebrew (Recommended)

```bash
brew tap Jarvis322/tap
brew install --cask macwake
```

### Option 2 — Direct Download

Download the latest `Wake-1.0.dmg` from [GitHub Releases](https://github.com/Jarvis322/MacWake/releases), open the DMG, and drag **MacWake.app** to your Applications folder.

### Requirements
*   **macOS 14.0 (Sonoma)** or later
*   Apple Silicon or Intel

### Manual Terminal Commands
If you wish to manage the app via the terminal:

*   **To Launch the App:**
    ```bash
    open /Applications/MacWake.app
    ```
*   **To Quit the App:**
    ```bash
    killall MacWake
    ```

---

## 📂 Project Structure

*   `Sources/MacWakeApp.swift`: Application lifecycle, menu bar integration, and single-instance management.
*   `Sources/BatteryTracker.swift`: Power state tracking (IOKit & IOPS), session data storage, and notification logic.
*   `Sources/MacWakeMenuView.swift`: Main UI components and timeline graphs revealed upon clicking the menu bar icon.
*   `Sources/WidgetWindow.swift`: Floating desktop widget window, drag logic, and circular indicator.
*   `Sources/ChargingAnimation.swift`: Fullscreen animation layer triggered when the charging cable is connected.
*   `Sources/LaunchAgentManager.swift`: Login item configuration using the macOS `SMAppService` API.

---

## ❤️ Support

MacWake is free and developed in my spare time. If it helps your battery, consider [sponsoring on GitHub](https://github.com/sponsors/Jarvis322) — it directly supports continued development.

---

## 🔒 Security & Permissions

Monitoring does not require administrator privileges. This local modified build does require one-time administrator authorization to install its machine-local background helper for charge, fan, and energy controls.
*   **Notifications:** To receive fast discharge alerts, it is recommended to grant notification permissions when the app first launches (this can be managed via the "Enable/Settings" button under the Menu).

---

## 📄 License
This project is licensed under **All Rights Reserved**. All intellectual property rights, including source code, designs, and compiled builds, are reserved by the author. Unauthorized copying, modification, or redistribution of the source is prohibited. The author retains the exclusive right to publish and distribute MacWake, including on the Mac App Store.
