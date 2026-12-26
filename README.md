# GlanceIsle · Clock, weather & news for Mac displays

[简体中文](README.zh-CN.md) · [User guide](docs/guide.md) · [使用手册](docs/guide.zh-CN.md) · [Build notes](docs/development.md)

Give a small second screen one job. Show the time, today’s date, the weather and a few headlines without taking focus away from your work.

![GlanceIsle on macOS in Pine with a pixel-art landscape, local clock and monthly calendar](docs/images/en.png)

**macOS 13+** · Swift, AppKit, WebKit and Core Animation · MIT · English & 简体中文

GlanceIsle automatically fills a single compact landscape side display, regardless of brand. With multiple candidates or no clear match, it opens a resizable window. Click the dashboard, then use **Display** in the Mac menu bar to choose another secondary screen. Your choice is saved.

The layout adapts to **800 × 480, 1024 × 600, 1280 × 720, 1280 × 800 and 1920 × 1080**. These are reference sizes in macOS points. [Display setup and screenshots](docs/guide.md#choose-a-display)

- **Time at a glance.** A 24-hour clock with seconds, a Monday-first calendar and a highlight for today.
- **Weather you can see.** A pixel-art valley changes with the selected city’s weather and daylight. Switch between °C and °F locally.
- **One quiet ticker.** Follow the weather city’s region, pin another edition or turn news off. No account, API key or location permission.
- **After dark.** Schedule dimming, preview it for eight seconds and respect the Mac’s Reduce Motion setting.

## Build and run

Install Apple’s Command Line Tools with `xcode-select --install` if needed. In Terminal, run the following with a current macOS SDK.

```sh
git clone https://github.com/Mike-Liberty/GlanceIsle.git
cd GlanceIsle
./build.sh
open build/GlanceIsle.app
```

This is a source release. The build uses local ad hoc signing. For login launch, quit and move the app to Applications first. The default build dims the picture in software. See the [guide](docs/guide.md) for the optional Apple silicon backlight helper.

## One click, three looks

Click the palette next to the city to cycle **Pine → Mist → Midnight**. Your choice persists. Mist puts the weather first. Midnight uses thin numerals and a darker canvas.

| Mist · daytime | Midnight · low light |
| --- | --- |
| ![Mist in English](docs/images/mist.png) | ![Midnight in Chinese](docs/images/midnight.png) |

Screenshots show real macOS app windows with sample cities, weather and fictional headlines. See [settings](docs/images/en--settings.png).

## Data and privacy

Weather and geocoding by [Open-Meteo](https://open-meteo.com/) · [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/). Temperatures are rounded and optionally converted. Search text and selected city coordinates go directly to the corresponding service. Regional feeds are requested directly from publishers. No analytics or developer backend.

The [MIT license](LICENSE) covers the app. Weather service conditions, publishers’ rights and feed terms apply separately. Read the [sources and usage notes](docs/guide.md#sources-and-privacy) before reuse. GlanceIsle is independent of display manufacturers and data providers.

If GlanceIsle earns a place on your desk, a star helps other small-screen owners find it. [Report an issue](https://github.com/Mike-Liberty/GlanceIsle/issues) with your display’s logical resolution and macOS version.
