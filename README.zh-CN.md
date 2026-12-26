# 晴屿 GlanceIsle · Mac 副屏时钟、天气与新闻看板

[English](README.md) · [使用手册](docs/guide.zh-CN.md) · [开发说明](docs/development.md)

小屏放在手边，抬眼就能看见几点了、今天几号、出门要不要带伞。底部留一行给新闻，也可以只留天气和今天的进度。

![晴屿松林主题，月历、时间与像素夜景](docs/images/zh.png)

**macOS 13 及以上** · Swift、AppKit、WebKit 与 Core Animation · MIT 开源 · 简体中文和英文

晴屿支持不同品牌的副屏。只有一块符合条件的小横屏时自动铺满，多块候选屏或没有匹配时打开可缩放窗口。点击看板后，从 Mac 菜单栏的「显示器」选择任意副屏，晴屿会记住选择。

重点适配 **800×480、1024×600、1280×720、1280×800、1920×1080** 五种尺寸，按 macOS 逻辑点排版。[查看选屏方法和实机窗口截图](docs/guide.zh-CN.md#选择显示器)

- **时间和月历**　按 Mac 本地时间显示时分秒，高亮今天，日期格式可选。
- **像素山谷**　跟随天气城市切换昼夜、晴雨和飘雪，显示体感、最低和最高温、日出和日落。
- **地区新闻**　跟随天气城市，或固定一个地区。关闭新闻后仍有天气和当天进度。
- **夜间调暗**　支持跨午夜时段、亮度预览和系统“减弱动态效果”。

## 在 Mac 上运行

首次使用开发工具可在终端执行 `xcode-select --install`。安装完成后，使用较新的 macOS SDK 构建。

```sh
git clone https://github.com/Mike-Liberty/GlanceIsle.git
cd GlanceIsle
./build.sh
open build/GlanceIsle.app
```

当前提供源码，构建时在本机临时签名。要登录自启，先退出应用，移到「应用程序」目录后重新打开。默认调暗画面，Apple 芯片用户可按[使用手册](docs/guide.zh-CN.md)选配硬件背光控制。

## 点一次换一种风格

点击城市旁的配色按钮，依次切换 **松林 → 晨雾 → 午夜**。下次打开会记住上次的选择。

| 晨雾 · 浅色，天气在左 | 午夜 · 深蓝，细字时钟 |
| --- | --- |
| ![晨雾](docs/images/mist.png) | ![午夜](docs/images/midnight.png) |

图片来自 macOS 实际应用窗口。城市和天气使用示例数据，新闻为演示文案。[查看设置截图](docs/images/zh--settings.png)

## 数据和许可

天气与地名查询来自 [Open-Meteo](https://open-meteo.com/)，数据遵循 [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/)，温度经过取整和可选单位换算。应用直接向服务商查询地名、城市坐标对应的天气和所选新闻源，无开发者后台、统计埋点或定位权限。

代码按 [MIT](LICENSE) 发布。第三方服务、数据和新闻内容的使用条件请看[手册](docs/guide.zh-CN.md)。本项目独立开发，与硬件厂商及内容提供方无隶属关系。

如果这块小看板在你的桌面上留了下来，欢迎点一颗 Star。遇到问题请在 [Issues](https://github.com/Mike-Liberty/GlanceIsle/issues) 附上 macOS 版本和显示器逻辑分辨率。
