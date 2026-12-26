# Development & maintenance · 开发与维护

## Keep the desk quiet

- `Sources/Display.swift` resolves secondary displays by size and saved UUID. Reevaluate on display changes, never by polling or matching a brand. Window layout follows logical dimensions.
- `Sources/main.swift` owns the AppKit window, local WKWebView bridge, login item and weather requests. Navigation is restricted to the bundled page. New messages should validate inputs and keep URLs fixed in Swift.
- `Sources/Settings.swift` is the region and preference registry. Extend it and the selectors in `Web/desk.js` together. Use country codes from the chosen geocoding result. Keep the unknown-country fallback.
- `Sources/News.swift` parses RSS title, date and section. The parser rejects responses over 512 KiB after download, ignores external entities and limits items. Switching edition cancels previous tasks and discards late responses. Raw HTML never enters the page. Core Animation moves the rendered text. Check contrast in each theme.
- `Web/` contains the local dashboard. Keep the canvas at 224 × 102. Slow clouds redraw every 500 ms, precipitation every 150 ms. Display sleep suspends clock and scene timers. Weather and news share a 15-minute timer with tolerance. A wake may trigger a refresh. The 30-second dimming check skips unchanged hardware requests.
- `Sources/NightMode.swift` handles overnight windows and software fallback. The opt-in Apple silicon build includes source from [m1ddc 1.3.4](https://github.com/waydabber/m1ddc/tree/v1.3.4) under its [own MIT license](../Vendor/m1ddc/LICENSE). It uses hardware-specific APIs. Keep the standard build independent of them.

## Checks before a release

```sh
./test.sh
# With a logged-in macOS window server, run 48 offline WebKit layout checks
./test.sh --layout
./build.sh
codesign --verify --strict --deep build/GlanceIsle.app
# Optional, contacts all publishers
./test.sh --feeds
# Optional on Apple silicon
DDC=1 ./build.sh
```

Offline checks cover time windows, malformed or stale feed items, deduplication, region fallback, settings and theme persistence formats. Live checks print counts, with no threshold because editions can go quiet. Test English and Chinese, both temperature units, all date formats, all palettes, switching regions while loading, news off, network loss, Reduce Motion and a six-week month. Check sleep, wake, unplugging, login and backlight restoration on real hardware before claiming compatibility.

When profiling, sum the app and its own WebKit processes. Report the Mac, resolution, scene, sampling interval and duration. A short sample cannot establish long-term memory stability. Keep screenshots confined to the app window with demonstration data. Avoid uploading local preferences, diagnostic archives, device IDs or private city searches.

## 维护约定

运行 `./test.sh` 做离线检查，`./test.sh --feeds` 会额外访问所有媒体并打印解析数量。默认构建不需要下载第三方依赖。增加地区时，同步更新 Swift 地区映射、网页选项、两份手册和测试。优先采用稳定的 HTTPS RSS，核对发布时间、内容使用条件和实际可达性。避免引入常驻后台、网页抓取、自动翻译或持续定位。

报告资源占用时应合计主程序及其 WebKit 子进程，注明屏幕、天气场景、采样间隔和时长。跨日、睡眠唤醒、拔插、自启和背光恢复需分别验收。提交问题时请去掉私人地名、设备标识及无关窗口。欢迎附上最小复现步骤和测试结果。
