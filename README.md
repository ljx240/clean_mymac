# CleanMac

<p align="center">
  <img src="https://img.shields.io/badge/macOS-14%2B-blue?style=flat-square&logo=apple" alt="macOS 14+">
  <img src="https://img.shields.io/badge/Swift-5.9-orange?style=flat-square&logo=swift" alt="Swift 5.9">
  <img src="https://img.shields.io/badge/Architecture-ARM64-green?style=flat-square" alt="ARM64">
  <img src="https://img.shields.io/badge/License-MIT-yellow?style=flat-square" alt="License">
</p>

<p align="center">
  <strong>Apple Silicon 专属 Mac 清理工具</strong>
  <br>
  高效扫描、智能清理、可视化磁盘空间
</p>

---

## ✨ 功能特性

### 🧹 系统垃圾清理
- **缓存文件** - 清理应用缓存和系统缓存
- **日志文件** - 清理用户日志和系统日志
- **临时文件** - 清理 /tmp 和私有临时目录
- **语言文件** - 移除未使用的本地化文件
- **通用二进制** - 检测并清理 Intel 架构切片
- **损坏偏好设置** - 清理孤立的 plist 文件
- **旧 iOS 备份** - 清理过期的设备备份

### 🗑️ 应用卸载
- **完整卸载** - 删除应用及其所有关联文件
- **缓存清理** - 仅清理应用缓存，保留应用
- **关联文件发现** - 自动查找偏好设置、缓存、容器、日志等
- **权限提升** - 系统目录应用自动请求管理员权限

### 📄 重复文件查找
- **三阶段哈希算法** - 大小分组 → 部分哈希 → 完整 SHA256
- **智能推荐** - 自动推荐保留最新版本
- **批量操作** - 支持全选、按组选择
- **有界并发** - 控制哈希计算并发度，避免资源耗尽

### 📊 磁盘可视化
- **Treemap 矩形树图** - Squarified 算法，直观展示空间占用
- **Sunburst 旭日图** - 极坐标系展示目录层次
- **交互式钻取** - 点击进入子目录，面包屑导航
- **文件类型着色** - 按扩展名自动着色

### 🔒 安全机制
- **路径保护黑名单** - 50+ 条系统关键路径保护
- **安全四级分类** - 安全/谨慎/需确认/危险
- **符号链接防护** - 防止符号链接攻击
- **废纸篓策略** - 所有删除操作可恢复

---

## 🚀 性能优化

| 优化项 | 技术方案 | 预期提升 |
|--------|----------|----------|
| 并发目录遍历 | TaskGroup + 工作窃取 | 5-6x |
| 元数据批量读取 | URL.resourceValues 一次性获取 | 减少 66% 系统调用 |
| 哈希计算 | 有界并发 + 256KB 缓冲区 | 30-50% |
| 磁盘分析 | 并发递归计算 | 5-6x |

### 性能基准（Apple Silicon M1，500GB SSD）

| 功能 | 耗时 |
|------|------|
| 系统垃圾扫描 | 10-20 秒 |
| 重复文件检测 | 30-120 秒 |
| 磁盘可视化 | 15-25 秒 |
| 应用列表加载 | 2-5 秒 |

---

## 📦 安装

### 方式一：DMG 安装包

1. 下载 `CleanMac-Installer-v1.0.0.dmg`
2. 双击打开 DMG 文件
3. 将 `CleanMac.app` 拖入 `Applications` 文件夹
4. 在启动台中打开 CleanMac

### 方式二：从源码编译

```bash
# 克隆项目
git clone https://github.com/yourusername/CleanMac.git
cd CleanMac

# 编译并运行
./build.sh run

# 或只编译
./build.sh build

# 打包 DMG
./build.sh dmg
```

---

## 🛠️ 开发环境

### 系统要求
- macOS 14.0 Sonoma 或更高版本
- Xcode 15.0 或更高版本
- Apple Silicon Mac (M1/M2/M3/M4)

### 项目结构

```
CleanMac/
├── App/                          # 应用入口
│   └── CleanMacApp.swift
├── Architecture/
│   ├── Protocols/                # 核心协议
│   │   ├── ScannerProtocol.swift
│   │   ├── CleanerProtocol.swift
│   │   └── SafetyLevelExtension.swift
│   └── ViewModels/               # ViewModel 层
│       ├── JunkCleanerViewModel.swift
│       ├── AppUninstallerViewModel.swift
│       ├── DuplicateFinderViewModel.swift
│       └── DiskVisualizerViewModel.swift
├── Engine/
│   ├── Core/                     # 核心引擎
│   │   ├── FileEnumerator.swift
│   │   ├── SafetyGuard.swift
│   │   └── DiskSpaceMonitor.swift
│   ├── JunkScanner/              # 垃圾扫描器
│   │   ├── JunkScannerEngine.swift
│   │   ├── LanguageFileScanner.swift
│   │   └── UniversalBinaryScanner.swift
│   ├── AppUninstaller/           # 应用卸载
│   │   └── AppDiscoveryEngine.swift
│   └── DuplicateFinder/          # 重复文件检测
│       └── DuplicateGroup.swift
├── Models/                       # 数据模型
│   ├── ScannableItem.swift
│   ├── AppInfo.swift
│   ├── DiskUsage.swift
│   └── ScanProgress.swift
├── Views/                        # SwiftUI 视图
│   ├── Main/
│   │   ├── ContentView.swift
│   │   ├── SidebarView.swift
│   │   └── DashboardView.swift
│   ├── JunkCleaner/
│   ├── AppUninstaller/
│   ├── DuplicateFinder/
│   ├── DiskVisualizer/
│   ├── Shared/
│   └── Components/
│       └── DesignSystem.swift
├── Utilities/                    # 工具类
│   ├── FileSizeFormatter.swift
│   ├── URLExtensions.swift
│   └── DateExtensions.swift
└── Resources/                    # 资源文件
```

### 编译脚本

```bash
# 查看帮助
./build.sh help

# 编译项目
./build.sh build

# 清理缓存
./build.sh clean

# 编译并运行
./build.sh run

# Release 编译
./build.sh release

# 打包 DMG 安装包
./build.sh dmg
```

---

## 🏗️ 技术架构

### 设计模式
- **MVVM** - Model-View-ViewModel 分层架构
- **@Observable** - SwiftUI 响应式状态管理
- **依赖注入** - 协议抽象 + 默认实现

### 核心技术
- **Swift Concurrency** - async/await + TaskGroup 并发
- **CryptoKit** - SHA256 硬件加速哈希
- **SwiftUI Canvas** - 高性能图表渲染
- **FileManager** - 原生文件系统 API

### 并发模型
```
┌─────────────────────────────────────────────┐
│              @MainActor ViewModel           │
│  ┌─────────────────────────────────────┐   │
│  │     TaskGroup 并发扫描/计算         │   │
│  │  ┌─────┐ ┌─────┐ ┌─────┐ ┌─────┐  │   │
│  │  │Task1│ │Task2│ │Task3│ │TaskN│  │   │
│  │  └─────┘ └─────┘ └─────┘ └─────┘  │   │
│  └─────────────────────────────────────┘   │
│                    ↓                        │
│           AsyncStream 结果回传              │
│                    ↓                        │
│           @Published 状态更新               │
└─────────────────────────────────────────────┘
```

---

## 🎨 设计系统

### 色彩规范
```swift
// 品牌色
DS.primary      // #5E6AD2 靛蓝
DS.primaryLight  // #8B92E8 浅靛蓝
DS.primaryDark   // #424BA0 深靛蓝

// 功能色
DS.success      // #4CAF50 成功绿
DS.warning      // #FF9800 警告橙
DS.danger       // #F44336 危险红
DS.info         // #2196F3 信息蓝

// 中性色（支持暗色模式）
DS.textPrimary   // 主要文字
DS.textSecondary // 次要文字
DS.textTertiary  // 辅助文字
DS.bgPrimary     // 主背景
DS.bgSecondary   // 次背景
```

### 间距系统
```swift
DS.spaceXS   // 4pt
DS.spaceS    // 8pt
DS.spaceM    // 12pt
DS.spaceL    // 16pt
DS.spaceXL   // 24pt
DS.spaceXXL  // 32pt
DS.spaceXXXL // 48pt
```

### 圆角系统
```swift
DS.radiusS   // 8pt
DS.radiusM   // 12pt
DS.radiusL   // 16pt
DS.radiusXL  // 20pt
```

---

## 📋 待办事项

### 功能增强
- [ ] 浏览器缓存清理（Safari/Chrome/Firefox）
- [ ] 邮件附件清理
- [ ] 照片库优化
- [ ] 启动项管理
- [ ] 定时清理任务

### 性能优化
- [ ] 底层遍历替换（fts_open/getdirentries）
- [ ] 增量扫描（FSEvents）
- [ ] 内存池化
- [ ] 扫描结果缓存

### UI/UX
- [ ] 快捷键支持完善
- [ ] 无障碍支持
- [ ] 多语言国际化
- [ ] 菜单栏集成

---

## 🤝 贡献

欢迎提交 Issue 和 Pull Request！

### 开发流程
1. Fork 项目
2. 创建功能分支 (`git checkout -b feature/amazing-feature`)
3. 提交更改 (`git commit -m 'Add amazing feature'`)
4. 推送分支 (`git push origin feature/amazing-feature`)
5. 创建 Pull Request

### 代码规范
- 遵循 Swift API Design Guidelines
- 使用中文注释
- 使用 DS 设计系统 token
- 每个 ViewModel 使用 @MainActor

---

## 📄 许可证

本项目采用 MIT 许可证 - 查看 [LICENSE](LICENSE) 文件了解详情

```
MIT License

Copyright (c) 2024 CleanMac

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.
```

---

## 🙏 致谢

- [Apple Human Interface Guidelines](https://developer.apple.com/design/human-interface-guidelines/)
- [SwiftUI](https://developer.apple.com/xcode/swiftui/)
- [Swift Concurrency](https://docs.swift.org/swift-book/LanguageGuide/Concurrency.html)

---

<p align="center">
  Made with ❤️ for Apple Silicon Macs
</p>
