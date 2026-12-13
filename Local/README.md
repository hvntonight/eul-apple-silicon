# 测试与发布

以下命令在仓库根目录执行。需要完整的 Xcode 和 Apple Silicon Mac。`EUL_BUILD_DIR` 和 `EUL_RELEASE_DIR` 可分别指定构建目录和发布输出目录。

## 验证

`bash Local/build.sh` 运行源码和网络回归测试，然后编译并验证本地签名和架构，不打开应用。使用图形登录会话、默认偏好设置且没有其他同版实例运行时，可进行菜单栏冒烟测试：

```bash
D="${EUL_BUILD_DIR:-$PWD/.build}"
python3 Local/verify.py "$D/DerivedData/Build/Products/Release/eul.app"
```

此命令启动一次诊断实例，约 7 秒后退出。它模拟应用内部的屏幕休眠与唤醒通知，不会让电脑休眠。传入 `--require-login` 仅验证已启用的登录项，不改变设置。用 `Local/Footprint.swift` 可测量指定 PID 的进程占用，单核满载按 100% 计算，物理占用与 RSS 分开统计。

## 制作发布包

版本号须与 eul 主目标的 `MARKETING_VERSION` 一致。以下以首次发布为例，后续请使用新版本号，并更新主目标的构建号和发布说明。

```bash
python3 Local/release.py v1.6.3
```

默认输出 `dist/v1.6.3/`。脚本构建应用，去除本地调试路径，对临时副本进行 ad hoc 签名，附加开源许可并校验 ZIP 和 SHA-256。不要将构建目录或诊断记录提交到仓库。

维护者提交 `Releases/<tag>.md` 与版本改动后，推送对应提交及版本标签。用已授权的 GitHub CLI 执行 `python3 Local/release.py <tag> --draft`，脚本会确认工作目录干净、远端标签与 HEAD 一致，再构建并上传 GitHub Release 草稿。发布前要再次下载草稿附件、验证 SHA-256、解压并检查签名和运行结果。最后在 GitHub 发布草稿并设为 Latest。默认打包命令不会发布，推送标签也不会自动运行云端任务。
