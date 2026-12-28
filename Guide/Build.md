# 构建与验证

[项目首页](../README.md) · [真机自签](GettingStarted.md) · [检查记录](Checks.txt)

## 在 Mac 上构建

选择包含 iOS SDK 的完整 Xcode，在项目根目录执行以下命令。

```sh
xcodebuild -version
bash Scripts/check.sh
bash Scripts/unsigned-ipa.sh
```

第一段脚本解析应用源码，编译并运行 Swift 核心测试，然后在 macOS 上编译模型，用一帧空白图像核对 Core ML 输出。第二段脚本使用真机 Release 配置构建，核对可执行文件和编译后的模型，再输出 `.build/RoadLens-unsigned.ipa`。

IPA **没有签名**。导出成功也不能直接点开安装。个人测试可以跳过 IPA 打包，直接用 Xcode 的 Personal Team 签名运行。不要把证书、密码或描述文件提交到仓库。

## GitHub Actions

[构建工作流](../.github/workflows/build.yml)使用 GitHub 托管的 macOS 运行器，不需要 Apple 签名密钥。应用、测试或构建文件变更会触发构建。拉取请求只执行验证，不上传 IPA。

1. 打开 [iOS build](https://github.com/ZaxZhang/RoadLens/actions/workflows/build.yml) 并选择一次成功的主分支运行。若要自己触发，先 Fork 仓库，在自己的仓库启用 Actions，选择 **iOS build → Run workflow**。
2. 在运行页面的 Artifacts 下载 **RoadLens-unsigned**，解压得到 IPA。工作流设置的保存期限为 7 天。运行器额度和产物访问受 GitHub 账号及仓库设置影响。
3. 自己签名时仅使用可信来源的构建。不要把 Apple 登录信息交给第三方构建服务。

## 如何理解结果

| 检查 | 证明的范围 |
| --- | --- |
| Linux 的 `bash Scripts/check.sh` | Swift 语法、核心算法和文件策略。不会链接 iOS 框架。 |
| macOS 的 `bash Scripts/check.sh` | 额外检查 Apple Core ML 编译及输出张量。 |
| iPhone Release 构建 | Xcode 编译和打包通过。 |
| [真机验证清单](GettingStarted.md#真机验收) | 用来手动检查相机朝向、定位、写盘、温度等硬件行为。 |

项目没有公开道路安全验证结果。模型样本分数不能用来估计车距误差或道路识别率。

## 发布未签名预览包

维护者可将已核对的 IPA 附加到相同提交的预发布版本。先确认主分支 iOS 构建成功，从 Artifacts 下载并解压产物，检查架构、最低系统版本和模型，再用 `shasum -a 256 RoadLens-unsigned.ipa` 计算文件摘要。摘要对应 IPA 本身，不能使用外层 ZIP 的摘要。

为构建所对应的提交创建版本标签和 GitHub 预发布草稿。在主分支手动运行 [Attach a verified IPA to a prerelease](../.github/workflows/attach-ipa.yml)，填入版本标签、构建运行 ID 和已核对的 IPA 摘要。工作流核对版本和来源后只追加文件，已有同名文件时停止。发布前检查附件、版本说明和校验值。签名证书始终留在使用者手中。
