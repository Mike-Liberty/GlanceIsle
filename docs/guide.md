# GlanceIsle user guide

[Home](../README.md) · [中文手册](guide.zh-CN.md)

## First launch

Follow the [build instructions](../README.md#build-and-run). No display driver or monitor-specific profile is needed by GlanceIsle.

## Choose a display

Click the dashboard to activate the app, then open **Display** in the Mac menu bar.

- **Auto-detect small display** is the default. Exactly one qualifying secondary display gets an always-on-top dashboard. With no match or several candidates, the app opens a movable window.
- **Windowed** keeps the dashboard movable. Drag a corner to change its size freely. To start in a window once, quit and run `open build/GlanceIsle.app --args --windowed` from the repository.
- **Choose a monitor** by its name and logical size. GlanceIsle stores the display ID locally. If it disappears or becomes the primary display, you get a window. Reconnecting the same ID as a secondary display restores the selection. If a dock changes the ID, select the monitor again.

Automatic detection considers landscape screens with a width-to-height ratio of 1.55–1.81 and either a logical size up to 1366 × 900 or a reported diagonal of 100–445 mm. The primary screen is excluded. A desktop monitor set to a low resolution can qualify. Choose Windowed if you prefer to keep it free. For a 1080p monitor that reports no physical size, select it from the menu.

### Layout sizes

| Reference size in macOS points | Layout |
| --- | --- |
| 800 × 480 | Larger labels and compact controls |
| 1024 × 600 | Compact controls with a wider news strip |
| 1280 × 720 | Balanced two-column dashboard |
| 1280 × 800 | More room for the calendar and landscape |
| 1920 × 1080 | Proportional full HD layout |

| 800 × 480 · Pine | 1280 × 800 · Mist |
| --- | --- |
| ![Compact layout](images/800x480.png) | ![16:10 layout](images/1280x800.png) |

Screenshots use sample data. Resizing and macOS scaling trigger layout updates automatically. macOS may report a smaller logical size than the panel’s native pixels. Portrait and ultrawide layouts can leave margins. For mirrored displays, switch macOS to extended desktop to use a separate dashboard.

The clock and month use the Mac’s local date and time, even if you follow a city in another time zone. Sunrise, sunset and weather observation times belong to that city.

## Three controls

1. **City** opens search. The initial city is Shanghai. Enter at least two characters, submit and select the correct region. Try a Latin spelling if results are empty. The app remembers one city.
2. **Palette** immediately cycles Pine, Mist and Midnight. The small landscape and news text change with it.
3. **Moon** or **⌘,** opens settings. Choose options and click **Save**. The login switch changes immediately.

![English settings in a real app window](images/en--settings.png)

| Option | What it changes |
| --- | --- |
| Language | Follow macOS, Simplified Chinese or English. Headlines retain their original language. Existing city names may keep the spelling you selected. |
| Temperature | System, °C or °F. Current, apparent, daily range and ticker update together without fetching weather again. |
| Date format | Language default, YYYY-MM-DD, MM/DD/YYYY or DD/MM/YYYY. Calendar weeks start Monday. |
| News region | Match the selected weather city, choose an edition below or turn news off. |
| Open at login | Use a stable app location. If prompted, approve in System Settings → General → Login Items. |
| Night schedule | Disabled initially. Default interval 23:00–07:00 in Mac time. Choose distinct times and brightness from 5–60%. Preview lasts eight seconds and closes the dialog without saving edits. |

**Esc** closes a dialog, or quits when no dialog is open. **⌘H** hides the app, **⌘Q** quits. Use the Dock to reopen a hidden window. The app respects macOS display sleep. It cannot keep an external display rendering while the host sleeps.

## News editions

| Automatic match | Publisher and scope |
| --- | --- |
| CN | [China News Service](https://www.chinanews.com.cn/rss/) domestic and international feeds, up to four of each |
| HK | [RTHK](https://rthk.hk/rthk/news/rss/c_expressnews_clocal.xml) local news |
| SG | [CNA](https://www.channelnewsasia.com/rss) Singapore |
| GB | [BBC](https://feeds.bbci.co.uk/news/uk/rss.xml) UK |
| US or CA | [BBC](https://feeds.bbci.co.uk/news/world/us_and_canada/rss.xml) US and Canada |
| AU | [ABC](https://www.abc.net.au/news/feed/51120/rss.xml) Australian broadcaster’s latest news |
| Other or unknown | [BBC World](https://feeds.bbci.co.uk/news/world/rss.xml) |

These are country or regional editions. City-level coverage varies. Each refresh requests one feed, two for CNS, zero when off. The app selects up to eight distinct titles from the past 24 hours. Publisher availability and coverage vary by network. When no fresh headlines are available, the strip shows weather if available and the percentage of the day elapsed.

## Brightness and troubleshooting

- The standard build dims the app’s picture. On Apple silicon, `DDC=1 ./build.sh` includes [m1ddc](https://github.com/waydabber/m1ddc). This optional build tries hardware brightness on the selected full-screen secondary monitor. Windowed mode uses software dimming. It saves the previous brightness, attempts restoration on schedule or normal quit and falls back to software if adjustment fails. Hardware and cable support vary. If a forced quit leaves the screen dim, use the monitor controls.
- In **System Settings → Accessibility → Display**, turn on Reduce Motion for a still landscape and a headline change every 12 seconds. Long titles may be truncated.
- If news or weather is missing, check the city, region, network and Mac time. A saved observation can be shown for up to a day on refresh. Close and reopen to retry. Display sleep pauses scene timers and periodic requests.
- To update, quit, run `git pull --ff-only`, rebuild with the same options and replace the app in its original location. To uninstall, turn off login launch, quit and move the app to the Trash. Local defaults can persist.

## Sources and privacy

Weather requests send city coordinates to [Open-Meteo](https://open-meteo.com/en/docs), and searches send the entered name and UI language to its [geocoder](https://open-meteo.com/en/docs/geocoding-api) using GeoNames data. Weather data is attributed under [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/). The [free endpoint](https://open-meteo.com/en/terms) is for non-commercial use. News goes directly from the listed publishers to the Mac. Like other direct requests, these expose your network address to the provider. No search history is kept by GlanceIsle. Preferences, selected city, a weather response, a small per-edition headline cache and any saved display baseline stay in local macOS preferences. Turning off news stops polling and clears the ticker of headlines. Cached records can remain on disk.

Use feeds for personal reading. [CNA](https://www.channelnewsasia.com/rss) specifies personal, non-commercial use. Check each provider’s terms before redistribution, public signage or commercial deployment. News content is excluded from this repository’s MIT grant.
