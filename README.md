# eul for Apple Silicon

面向 Apple 芯片 Mac 的轻量菜单栏监控工具。基于 [gao-sun/eul](https://github.com/gao-sun/eul) 的独立分支，保留原有 SwiftUI 界面，专注于本机监控。

[下载最新版本](https://github.com/hvntonight/eul-apple-silicon/releases/latest) · [发布记录](https://github.com/hvntonight/eul-apple-silicon/releases) · [反馈问题](https://github.com/hvntonight/eul-apple-silicon/issues) · [MIT 许可证](LICENSE)

**Apple Silicon · macOS 13+ · arm64 only**

## 使用

1. 从 Releases 下载文件名以 `-macos-arm64.zip` 结尾的安装包，而不是自动生成的 Source code。可同时下载 `SHA256SUMS.txt`，在同一目录运行 `shasum -a 256 -c SHA256SUMS.txt` 核对文件。
2. 解压，将 `eul.app` 放进「应用程序」后打开。建议先退出其他版本的 eul，避免同时显示多组监控数字。
3. 点击菜单栏中的监控数字查看详情。需要自动启动时，在 **偏好设置 → 通用 → 登录时启动** 中开启。默认不注册登录项。

预编译版本使用本地临时签名（ad hoc），没有 Developer ID 签名，也没有经过 Apple 公证。macOS 可能阻止直接打开。若不信任下载的二进制文件，建议检查源码后自行编译，不需要关闭系统安全保护。

## 与上游版本的区别

- 默认显示 CPU 占用率和温度、内存占用率、实时上下行速度。展开菜单可查看 GPU 和可用的风扇数据。
- 默认每 5 秒采样。显示器休眠时暂停，唤醒后恢复。系统和网络采样间隔可分别调整，最长 15 秒。
- 用系统接口读取 64 位网络计数器；常规采样不再反复启动命令行程序。进程排行默认关闭，按需启用会增加开销。
- 主程序不包含桌面小组件、联网更新器或远程监控服务。使用系统登录项，不需要独立启动助手。

在 M4 Mac mini 上进行了运行验证。温度为可读取的相关传感器的均值，不是最高核心温度。不同机型及系统版本提供的传感器可能不同；无风扇机型没有转速数据。不支持 Intel Mac。

## 从源码构建

需要 Apple Silicon Mac、完整的 Xcode 及 Python 3。首次构建会下载锁定版本的 Swift 包。

```bash
git clone https://github.com/hvntonight/eul-apple-silicon.git
cd eul-apple-silicon
bash Local/build.sh
open .build/DerivedData/Build/Products/Release/eul.app
```

脚本运行回归检查和网络计数器测试，验证 arm64 架构及签名。不会自动安装、替换应用或更改登录项。可用 `EUL_BUILD_DIR` 指定构建目录。运行测试和打包见 [维护说明](Local/README.md)。

## 来源与许可

本项目基于 [gao-sun/eul 的提交 b5c3bd0](https://github.com/gao-sun/eul/commit/b5c3bd0a5be2679ca7e22da676be5ac73e300f4a)，是社区维护的衍生版本，并非上游官方发行版。感谢 Gao Sun、原项目贡献者和依赖库作者。保留上游 [MIT 许可证](LICENSE) 与 [SMCKit 许可](Notices/SMCKit.txt)，分发包中的 `Notices/` 包含第三方许可。

---

**English** · A lightweight, local-only macOS menu bar monitor for Apple Silicon. Download the arm64 ZIP from [Releases](https://github.com/hvntonight/eul-apple-silicon/releases/latest) or build with `bash Local/build.sh`. Requires macOS 13 or later. Binaries are ad hoc signed, not notarized. Sensor availability varies by model. This is an independent fork of gao-sun/eul.
