# Presence

[English](./README.md)

![阶段](https://img.shields.io/badge/stage-active%20prototype-22C55E)
![平台](https://img.shields.io/badge/platform-iOS-0A84FF)
![Swift](https://img.shields.io/badge/Swift-6.0-F05138)
![UI](https://img.shields.io/badge/UI-SwiftUI-111827)

> 一款安静、隐私优先的 iOS 自动考勤应用，把“到公司了”变成本地自动记录。

Presence 是一个原生 SwiftUI 应用，适合希望考勤记录尽量无感发生的用户。设置一次公司位置后，应用通过 Core Location 感知到岗和离岗，再用克制的月度看板展示真实工作日进度。

## ✨ 预览

下方截图来自 iOS 模拟器，并使用调试示例数据生成。

| 月度记录 | 主看板 | 公司位置设置 |
| --- | --- | --- |
| ![Presence 月度记录示例](./screenshots/records-demo.jpg) | ![Presence 看板示例](./screenshots/dashboard-demo.jpg) | ![Presence 公司位置设置示例](./screenshots/setup-demo.jpg) |

## 为什么做 Presence？

- **一次设置，持续记录**：基于地理围栏记录进出公司候选事件。
- **本地优先**：公司位置、定位事件和考勤日数据都通过 SwiftData 存储在本机。
- **理解工作日**：看板结合节假日缓存区分工作日、假期和调休。
- **原生 iOS 质感**：SwiftUI、触感反馈、MapKit 设置页、深色模式和 Live Activity 目标。
- **方便调试展示**：通过启动参数灌入示例数据，不需要真的等定位事件发生就能查看完整界面。

## 当前状态

Presence 当前是 **active prototype（活跃原型）**，不是可直接上架 App Store 的生产版本。仓库已经包含原生应用、Widget 目标、共享领域逻辑、持久化层和单元测试；定位与考勤链路仍在模拟器和真机上持续验证。

## 功能特性

- 📍 使用 MapKit 完成公司位置设置和当前位置确认
- 🧭 通过 `CLCircularRegion` 进行地理围栏监听
- 🕒 到岗/离岗事件具备去抖校验规则
- 📆 月度看板支持出勤、待完成、未来日期、节假日、调休工作日等状态
- 📋 横向滑动的月度记录页，展示每日到岗/离岗时间
- 🌗 支持系统、浅色、深色外观
- 🧩 包含用于展示在岗时长的 Live Activity Widget 目标
- 🧪 覆盖规则、跟踪协调、看板加载、节假日和持久化的单元测试

## 快速开始

环境要求：

- Xcode 16 或更新版本
- iOS 17.0+ 模拟器或真机
- Swift 6.0 工具链

在 Xcode 中运行：

1. 打开 `Presence.xcodeproj`。
2. 选择 `Presence` scheme。
3. 选择一个 iOS 模拟器。
4. Build and Run。

命令行运行测试：

```bash
xcodebuild test \
  -project Presence.xcodeproj \
  -scheme Presence \
  -destination 'platform=iOS Simulator,name=iPhone 17 Pro'
```

## 调试示例数据

开发时如果想直接进入真实看板效果，可以添加这个仅 Debug 生效的启动参数：

```text
--presence-demo-data
```

它会写入：

- 上海附近的一份已完成公司位置设置，
- 当前月份的示例考勤记录，包含不同到岗和离岗时间，
- 一份轻量节假日缓存，让工作日统计能立即展示。

示例数据入口只在 `DEBUG` 构建中编译，不会进入 Release 构建。

## 架构概览

```text
Presence/
  App/          根路由、应用状态、定位事件桥接、调试数据种子
  Dashboard/    月度日历、记录页、看板加载协调器
  Setup/        MapKit 公司位置设置和当前位置流程
  Tracking/     Core Location 监听与考勤协调
  LiveActivity/ ActivityKit 控制器

Shared/
  Domain/       考勤规则、日期标识、月度汇总、时钟抽象
  Persistence/  SwiftData 模型和考勤存储
  Holidays/     节假日日历解析、缓存和 API 加载
  LiveActivity/ 共享 ActivityKit attributes

PresenceTests/  覆盖领域、持久化、看板、设置和跟踪逻辑的单元测试
```

## 仓库说明

- `requirement.md` 保存最初的产品需求。
- `docs/superpowers/specs/` 保存设计和实现规格。
- `docs/superpowers/plans/` 保存已批准工作的执行计划。
- `scripts/install-to-device.sh` 用于把本地构建安装到连接的真机。

## 路线图

- [x] 原生 SwiftUI 应用基础
- [x] 看板、月度记录和设置界面
- [x] 本地 SwiftData 持久化
- [x] 用于视觉检查的调试示例数据
- [ ] 真机验证后台定位行为
- [ ] 更完整的中国节假日数据处理和离线兜底
- [ ] 通知与 Live Activity 打磨
- [ ] 公开发布清单、隐私说明和 License 决策

## 参与贡献

欢迎提交 issue、设计建议、测试用例和聚焦的 pull request。代码改动建议保持范围清晰，说明对应的用户可见行为，并在提交前运行单元测试。

## License

仓库暂未发布 License。在正式添加 License 之前，默认由仓库所有者保留全部权利。
