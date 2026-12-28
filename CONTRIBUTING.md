# 参与 RoadLens 开发

欢迎用中文或英文提出建议、报告问题和提交改动。参与前请阅读[社区行为准则](CODE_OF_CONDUCT.md)。为保护隐私，请使用合成图、模拟器或停车状态下的脱敏记录。请勿为复现问题而在公共道路测试、手持手机驾驶或制造危险场景。

## 适合首次参与的任务

- 给 [Tests/main.swift](Tests/main.swift) 增加合成场景，例如两盏灯颜色冲突、车道线被遮挡或 GPS 样本刚好过期。
- 在 iPhone 模拟器检查小屏横屏布局，记录设备型号、字号、系统版本和出现遮挡的控件。
- 改善 VoiceOver 标签，或为常见的签名与校准问题补充解决步骤。

## 提交改动

1. Fork 仓库，使用较新版本的 Git 克隆自己的副本，从 `main` 建立分支。
2. 每次集中解决一个问题。修改算法时请提供能复现原行为的测试和期望结果，明确单位、适用条件及潜在误报。
3. 在仓库根目录执行 `bash Scripts/check.sh` 和 `git diff --check`。涉及界面、相机或录像时，说明是否已完成 Xcode 构建和真机检查。
4. 检查 `git status`。删除个人 Team ID、签名证书、录像和精确坐标。提交第三方素材时说明来源、授权与修改。
5. 提交 Pull Request，描述改动、验证方法以及仍未验证的部分。贡献将按项目的 [Apache 2.0 许可证](LICENSE) 发布。

安全漏洞请遵循 [SECURITY.md](SECURITY.md)。普通体验问题可通过 [Issues](https://github.com/ZaxZhang/RoadLens/issues/new/choose) 报告。

## English

Fork the project, branch from `main`, make a focused change and run `bash Scripts/check.sh` and `git diff --check`. Include synthetic regression cases for algorithm changes. Describe your device, test conditions and any untested behavior. Avoid personal recordings, locations, signing credentials and unsafe road testing. Contributions are released under Apache 2.0.
