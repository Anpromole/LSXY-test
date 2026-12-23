# Cabbird PluginTemplate

从这个模板创建独立的 Cabbird 插件仓库，无需克隆或链接宿主源码

点击 **Use this template → Create a new repository**，然后修改
`plugins/MyPlugin/manifest.json` 中的 `id`、`name`、`description`、`author` 和 `version`，
以及 `locales/zh-CN.json` 的标题与简介
`id` 应改成自己的小写反向域名标识，例如 `io.github.your-name.my-plugin`
入口描述符和发布目录从 manifest 生成，版本只需维护这一处
示例窗口的英文标题回退在 `plugin.cpp`，改名时也要同步更新

示例展示 Game 域计数、Render 域读取原子快照、宿主管理的窗口和 SDK Localizer
计数只保留本次运行状态，窗口位置、尺寸与可见性由宿主持久化
扩展用户设置时，使用 `cabbird.config` 和 `ConfigSaveQueue`，在 Worker 保存并在 Stop 补存

## 构建

需要 Windows x64、Visual Studio 2022 C++ 工具链、CMake 3.22+、PowerShell 7 和 GitHub CLI
从 [Cabbird v1.2.1](https://github.com/CabbirdAP/Cabbird/releases/tag/v1.2.1) 下载 SDK 和 Tools
也可以在仓库根目录执行：

```powershell
New-Item -ItemType Directory -Force .temp/dependencies | Out-Null
gh release download v1.2.1 --repo CabbirdAP/Cabbird `
  --pattern Cabbird-1.2.1-sdk.zip --pattern Cabbird-1.2.1-tools.zip --dir .temp/dependencies
Expand-Archive .temp/dependencies/Cabbird-1.2.1-sdk.zip .temp/dependencies/sdk
Expand-Archive .temp/dependencies/Cabbird-1.2.1-tools.zip .temp/dependencies/tools
cmake --preset windows-vs2022 "-DCabbirdSDK_DIR=$PWD/.temp/dependencies/sdk/lib/cmake/CabbirdSDK"
cmake --build --preset windows-relwithdebinfo --target MyPlugin
./tools/package.ps1 -Repository OWNER/REPOSITORY
```

构建目录是 `.build/windows-vs2022`，可分发 ZIP 与 `pluginmaster.json` 在 `dist/`
根目录的 [`pluginmaster.json`](pluginmaster.json) 是可编辑的插件源模板，打包脚本读取它，
从 manifest 更新名称、ID、版本、作者、描述、游戏和 ABI，并按发布仓库生成实际下载地址
`Punchline`、`Tags`、`IconUrl` 和 `AcceptsFeedback` 保留模板中的配置
打包脚本通过 SDK 安装规则暂存 DLL 和数据，再运行官方 `cabbird-plugin validate`
ZIP 根目录直接包含 `plugin.dll`、`manifest.json` 与 `locales/`，不包含 `.lib`、`.exp` 或 `.pdb`
手动安装时，将 ZIP 内容解压到运行包的 `Cabbird/plugins/MyPlugin/`，然后在已安装列表启用

## 本地化检查

使用与 SDK 同版本的官方检查器；它会检查全部 key、占位符、中文字面量和 manifest 英文回退：

```powershell
New-Item -ItemType Directory -Force .temp | Out-Null
Invoke-WebRequest https://raw.githubusercontent.com/CabbirdAP/Cabbird/v1.2.1/tools/check_plugin_i18n.ps1 `
  -OutFile .temp/check_plugin_i18n.ps1
pwsh -NoProfile -File .temp/check_plugin_i18n.ps1 -Plugin MyPlugin
```

所有界面文本通过 Load 中初始化的同一个 Localizer 解析，C++ 字面量使用英文回退
中文仅放在 `locales/zh-CN.json`，不能使用中文句号，占位符必须与回退逐字对齐
示例只消费宿主服务，因此不携带空 Profile
新增固定兼容数据时，通过 SDK `profile.hpp` 加载唯一的 `profile/compatibility.profile.json`

## 发布与插件源

本仓库的在线示例源与 Anomaly 一样，直接托管在默认分支：

```text
https://raw.githubusercontent.com/CabbirdAP/CabbirdPluginTemplate/main/pluginmaster.json
```

其中的条目对应本仓库已发布的 `v1.0.0` 示例 ZIP，可在 Cabbird 的 **插件 → 第三方插件** 添加此地址
修改根目录索引时，先上传 ZIP，确认下载可用，再更新条目的版本与地址

GitHub Actions 会在 push、PR 和手动运行时构建，产出 `plugin-windows-x64` artifact
更新 manifest 版本后推送对应标签，例如：

```powershell
git tag v1.0.0
git push origin v1.0.0
```

标签必须与 manifest 版本完全一致，否则发布失败
工作流会创建 GitHub Release，上传 `com.example.my-plugin-1.0.0.zip` 和 `pluginmaster.json`
发布产物中的条目根据根目录模板、当前 manifest 与仓库名生成
复制模板后，`dist/pluginmaster.json` 的版本和下载地址会自动适配新仓库
升级 SDK 时同步更新工作流中的 `CABBIRD_SDK_TAG`

发布稳定版本后，用户在 Cabbird 的 **插件 → 第三方插件** 中添加：

```text
https://github.com/OWNER/REPOSITORY/releases/latest/download/pluginmaster.json
```

这是 JSON 目录直链，不能用仓库首页代替
目录中的 ZIP 链接固定到具体版本，源刷新后可以发现新版本
预发布版本不会成为 `latest`；测试源可使用该标签下的 `pluginmaster.json` 资产直链
如果使用默认分支的 raw 地址作为源，发布后将 `dist/pluginmaster.json` 的内容更新到根目录

如需收录到 Cabbird 预置目录，把 Release 中生成的条目提交到
[主仓库的 pluginmaster.json](https://github.com/CabbirdAP/Cabbird/blob/main/pluginmaster.json)
更新时替换相同 `InternalName` 的条目，保留其他作者的插件
Cabbird 预置目录已收录本仓库的示例；从模板创建的新插件需发布后自行提交收录

## 参考

- [插件开发](https://github.com/CabbirdAP/Cabbird/blob/main/docs/developer-guide/plugin-development.md)
- [公开 API](https://github.com/CabbirdAP/Cabbird/blob/main/docs/api-reference/README.md)
- [SDK 示例](https://github.com/CabbirdAP/Cabbird/tree/main/examples)

代码采用 [AGPL-3.0-only](LICENSE)
