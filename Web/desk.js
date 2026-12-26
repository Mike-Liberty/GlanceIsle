'use strict';

const get = (id) => document.getElementById(id);
const bridge = window.webkit?.messageHandlers?.desk;
const send = (type, values = {}) => bridge?.postMessage({ type, ...values });
const cityDialog = get('cityDialog');
const nightDialog = get('nightDialog');
const canvas = get('land');
const sky = canvas.getContext('2d');
const reducedMotion = matchMedia('(prefers-reduced-motion: reduce)');
let screensAsleep = false;
let clockTimer;
let sceneTimer;
const weekdays = ['星期日', '星期一', '星期二', '星期三', '星期四', '星期五', '星期六'];
let lastDate;
let weather;
let weatherTime;
let weatherState = 'loading';
let localHour = new Date().getHours();

const pad = (value) => String(value).padStart(2, '0');
let zh = true;
let options = { theme: 'pine', language: 'auto', unit: 'auto', date: 'auto', region: 'auto' };
let unit = 'C';
const tr = (cn, en) => zh ? cn : en;
const number = value => Math.round(unit === 'F' ? value * 1.8 + 32 : value);
const degrees = (value) => Number.isFinite(value) ? number(value) + '°' : '—';

function resize() {
  if (!innerWidth || !innerHeight) return;
  // Keep text proportions intact. Share surplus height between the two columns.
  const scale = Math.min(innerWidth / 1280, innerHeight / 720);
  const height = Math.min(820, innerHeight / scale);
  const desk = get('desk');
  desk.style.width = Math.min(1300, innerWidth / scale) + 'px';
  desk.style.height = height + 'px';
  desk.style.setProperty('--extra', (height - 720) + 'px');
  desk.style.setProperty('--scale', scale);
  sendStripLayout();
}
addEventListener('resize', resize);

function tick() {
  const now = new Date();
  localHour = now.getHours();
  const clock = get('time');
  const time = pad(localHour) + ':' + pad(now.getMinutes());
  if (clock.dateTime !== time) {
    clock.firstChild.data = time;
    clock.dateTime = time;
  }
  const seconds = get('seconds').firstChild;
  const second = pad(now.getSeconds());
  if (seconds.data !== second) seconds.data = second;
  const y = now.getFullYear();
  const m = now.getMonth();
  const d = now.getDate();
  const key = [y, pad(m + 1), pad(d)].join('-');
  if (lastDate === key) {
    if (now.getSeconds() === 0 && now.getMinutes() % 15 === 0) renderTicker();
    return;
  }
  lastDate = key;
  get('date').dateTime = key;
  const formats = {
    auto: tr(y + '年' + (m + 1) + '月' + d + '日', now.toLocaleDateString('en-US', {month: 'short', day: 'numeric', year: 'numeric'})),
    ymd: key, mdy: [pad(m+1), pad(d), y].join('/'), dmy: [pad(d), pad(m+1), y].join('/')
  };
  get('date').textContent = formats[options.date];
  get('weekday').textContent = tr(weekdays[now.getDay()], now.toLocaleDateString('en-US', {weekday: 'long'}));
  get('month').textContent = tr((m + 1) + ' 月日历', now.toLocaleDateString('en-US', {month: 'long'}));
  const cells = document.createDocumentFragment();
  const offset = (new Date(y, m, 1).getDay() + 6) % 7;
  const count = new Date(y, m + 1, 0).getDate();
  for (let index = 0; index < offset + count; index++) {
    const cell = document.createElement('span');
    const day = index - offset + 1;
    if (day > 0) cell.textContent = day;
    if (day === d) cell.setAttribute('aria-current', 'date');
    cells.append(cell);
  }
  get('days').replaceChildren(cells);
  renderTicker();
}

function weatherKind(code) {
  if (code === 0) return [tr('晴', 'Clear'), 'clear'];
  if (code === 1 || code === 2) return [tr('多云', 'Partly cloudy'), 'cloud'];
  if (code === 3) return [tr('阴', 'Overcast'), 'cloud'];
  if ([45, 48].includes(code)) return [tr('有雾', 'Fog'), 'fog'];
  if ([71, 73, 75, 77, 85, 86].includes(code)) return [tr('下雪', 'Snow'), 'snow'];
  if (code >= 95) return [tr('雷阵雨', 'Thunderstorms'), 'rain'];
  if ([51, 53, 55, 56, 57].includes(code)) return [tr('小雨', 'Drizzle'), 'rain'];
  if ([61, 63, 65, 66, 67, 80, 81, 82].includes(code)) return [tr('有雨', 'Rain'), 'rain'];
  return [tr('天气未知', 'Unknown'), 'cloud'];
}

function renderWeather() {
  if (weatherTime && Date.now() - weatherTime >= 86400000) { weather = null; weatherState = 'error'; }
  const current = weather?.current;
  const daily = weather?.daily;
  get('temp').textContent = Number.isFinite(current?.temperature_2m) ? number(current.temperature_2m) : '—';
  get('condition').textContent = current ? weatherKind(current.weather_code)[0] : weatherState === 'error' ? tr('暂时离线', 'Offline') : tr('载入中', 'Loading');
  get('feels').textContent = current ? tr('体感 ', 'Feels like ') + degrees(current.apparent_temperature) : '';
  get('range').textContent = daily ? degrees(daily.temperature_2m_min?.[0]) + ' / ' + degrees(daily.temperature_2m_max?.[0]) : '—';
  get('sunrise').textContent = daily?.sunrise?.[0]?.slice(11, 16) || '—';
  get('sunset').textContent = daily?.sunset?.[0]?.slice(11, 16) || '—';
  const updatedRecently = weatherTime && Date.now() - weatherTime < 45 * 60000;
  get('weatherStatus').textContent = current ? (updatedRecently && weatherState === 'live' ? tr('更新于 ', 'Updated ') : tr('缓存 · ', 'Saved ')) + current.time.slice(11, 16) : '';
  renderTicker();
  if (reducedMotion.matches && !document.hidden && !screensAsleep) drawScene();
}

function sendStripLayout() {
  const { left, bottom, width, height } = get('tickerClip').getBoundingClientRect();
  send('stripLayout', { x: left, y: innerHeight - bottom, width, height,
    hidden: document.hidden || cityDialog.open || nightDialog.open });
}

function renderTicker() {
  const now = new Date();
  const progress = Math.floor((now.getHours() * 60 + now.getMinutes()) / 14.4);
  const items = [tr('今天已过去 ' + progress + '%', progress + '% of today has passed')];
  if (weather?.current) {
    const current = weather.current;
    items.unshift(get('cityName').textContent + '　' + weatherKind(current.weather_code)[0] + '　' + degrees(current.temperature_2m) + unit);
  }
  send('tickerExtras', { items });
}

function updateDisplayTimers() {
  clearTimeout(clockTimer);
  clearInterval(sceneTimer);
  sendStripLayout();
  if (document.hidden || screensAsleep) return;

  function updateClock() {
    tick();
    clockTimer = setTimeout(updateClock, 1000 - Date.now() % 1000);
  }
  updateClock();
  drawScene(performance.now());
  renderTicker();
  if (reducedMotion.matches) return;
  // Slow clouds only move two pixels per second. Use a faster timer for precipitation.
  const wet = ['rain', 'snow'].includes(weatherKind(weather?.current?.weather_code)[1]);
  sceneTimer = setInterval(() => drawScene(performance.now()), wet ? 150 : 500);
}

function rect(color, x, y, w, h) {
  sky.fillStyle = color;
  sky.fillRect(Math.round(x), Math.round(y), w, h);
}

function stepped(points, color, ridge = true) {
  sky.fillStyle = color;
  sky.beginPath();
  sky.moveTo(points[0][0], points[0][1]);
  for (let i = 1; i < points.length; i++) {
    const [x, y] = points[i];
    const [fromX, fromY] = points[i - 1];
    const steps = Math.max(1, Math.ceil(Math.abs(x - fromX) / 3));
    for (let step = 1; step <= steps; step++) {
      const endX = Math.round(fromX + (x - fromX) * step / steps);
      sky.lineTo(endX, Math.round(fromY + (y - fromY) * (step - 1) / steps));
      sky.lineTo(endX, Math.round(fromY + (y - fromY) * step / steps));
    }
  }
  if (ridge) {
    sky.lineTo(224, 104);
    sky.lineTo(0, 104);
  }
  sky.closePath();
  sky.fill();
}

function orb(x, y, radius, color) {
  for (let dy = -radius; dy <= radius; dy++) {
    const half = Math.floor(Math.sqrt(radius * radius - dy * dy));
    rect(color, x - half, y + dy, half * 2 + 1, 1);
  }
}

function cloud(x, y, scale, color) {
  for (const [dx, dy, w, h] of [[0, 7, 42, 4], [5, 4, 31, 5], [11, 0, 13, 7], [17, 2, 14, 5], [28, 6, 11, 3]]) {
    rect(color, x + dx * scale, y + dy * scale, Math.round(w * scale), Math.round(h * scale));
  }
}

const stars = [[8, 14], [23, 30], [41, 12], [52, 28], [63, 6], [87, 19], [111, 8], [126, 31], [145, 21], [174, 8], [192, 18], [209, 34], [217, 8]];
const farRidge = [[0, 68], [18, 54], [28, 57], [47, 33], [57, 41], [62, 39], [79, 55], [102, 63], [126, 47], [139, 49], [158, 34], [174, 50], [186, 43], [211, 58], [224, 48]];
const midRidge = [[0, 78], [21, 70], [36, 57], [54, 68], [72, 58], [87, 69], [113, 81], [144, 72], [160, 58], [169, 62], [184, 51], [197, 58], [206, 56], [224, 67]];
const nearRidge = [[0, 83], [15, 74], [29, 77], [45, 86], [67, 82], [95, 91], [113, 90], [129, 86], [153, 90], [173, 78], [192, 73], [212, 78], [224, 70]];

function drawScene(time = 0) {
  const now = reducedMotion.matches ? 0 : time / 1000;
  const fresh = weatherTime && Date.now() - weatherTime < 5 * 3600000;
  const current = fresh ? weather?.current : null;
  const kind = weatherKind(current?.weather_code)[1];
  const night = current ? current.is_day === 0 : localHour < 6 || localHour >= 18;
  const nightColors = ['#182b34', '#27454c', '#375456', '#536968', '#536961', '#567367', '#2e4f48', '#203932', '#89ab9b', '#adad81'];
  const clearColors = ['#587959', '#719268', '#91a576', '#b4b785', '#c9bf87', '#708c6c', '#4c7158', '#284c3c', '#a2aa79', '#e9c887'];
  const overcastColors = ['#465f56', '#5a7468', '#718879', '#8d9c82', '#a5ab8c', '#627e69', '#426451', '#294a3b', '#899b80', '#dfbf86'];
  const mist = options.theme === 'mist';
  const midnight = options.theme === 'midnight';
  const colors = night && midnight
    ? ['#0c1126','#141e3b','#202c50','#394576','#556288','#404f79','#233660','#111e37','#8792bc','#bfd5eb']
    : night && mist
    ? ['#263c59','#385576','#516d88','#748ba3','#9aaec1','#7492ab','#445f79','#213c53','#acbdcc','#ecce96']
    : !night && mist
    ? ['#76a8cc','#8fbcdb','#acd0e3','#c8e2ec','#ede9d7','#8daec0','#527f9b','#25536b','#e4eff5','#ffd58a']
    : !night && midnight
    ? ['#304572','#42588d','#5770a1','#8b91ba','#b7abd0','#4b6395','#293f6a','#142443','#a1add5','#ffcb94']
    : night ? nightColors : kind === 'clear' ? clearColors : overcastColors;
  for (let i = 0; i < 5; i++) rect(colors[i], 0, i * 15, 224, 16);
  if (night) {
    stars.forEach(([x, y], i) => rect(i % 3 ? '#a9b898' : '#e7dcb1', x, y, i % 3 ? 1 : 2, 1));
    orb(168, 28, 10, '#deddb0');
    orb(173, 24, 9, colors[1]);
  } else if (kind === 'clear' || kind === 'cloud') {
    orb(169, 30, 14, colors[9]);
    if (kind === 'cloud') cloud(144, 26, 1.12, colors[3]);
    else rect(colors[2], 154, 34, 31, 2);
  }
  const drift = (now * 2) % 254;
  const cloudColor = night ? '#657b73' : '#c0b997';
  cloud(drift - 47, 18, 0.8, cloudColor);
  cloud((drift + 111) % 254 - 40, 38, 0.65, colors[2]);
  if (kind === 'cloud' || kind === 'rain') cloud((drift * 0.7 + 64) % 254 - 35, 24, 1, colors[3]);
  stepped(farRidge, colors[5]);
  stepped([[30, 54], [47, 33], [57, 41], [62, 39], [73, 50], [59, 47], [53, 49], [47, 44], [38, 52]], colors[8], false);
  stepped(midRidge, colors[6]);
  stepped(nearRidge, colors[7]);
  for (const [x, y, height] of [[9, 85, 16], [20, 81, 13], [27, 87, 15], [40, 95, 11], [181, 84, 12], [194, 81, 16], [207, 84, 13], [216, 83, 20]]) {
    rect(colors[7], x, y - height, 2, height + 2);
    for (let dy = 0; dy < height - 3; dy += 2) rect(colors[7], x - Math.floor(dy / 3), y - height + dy, 2 + Math.floor(dy / 3) * 2, 2);
  }
  const river = midnight ? '#537cb0' : mist ? '#8dc5db' : night ? '#648881' : '#82a28a';
  rect(river, 104, 91, 11, 1);
  rect(river, 101, 92, 11, 1);
  rect(river, 95, 93, 13, 1);
  rect(river, 94, 94, 17, 1);
  rect(river, 101, 95, 22, 1);
  rect(river, 112, 96, 21, 1);
  rect(river, 120, 97, 28, 2);
  rect(river, 117, 99, 32, 1);
  rect(river, 105, 100, 34, 2);
  if (kind === 'rain' || kind === 'snow') {
    for (let i = 0; i < 30; i++) {
      const snow = kind === 'snow';
      const x = (i * 41 + now * (snow ? 4 : -15) + 224 * 1000) % 224;
      const y = (i * 19 + now * (snow ? 8 : 44)) % 102;
      rect(snow ? '#e2e4d2' : '#adc8be', x, y, snow ? 2 : 1, snow ? 2 : 4);
    }
  } else if (kind === 'fog') {
    for (let i = 0; i < 6; i++) rect('#a2ada1a0', (i * 41 + drift) % 270 - 44, 55 + i * 6, 53, 2);
  }
}

function openCity() {
  if (cityDialog.open || nightDialog.open) return;
  get('cityQuery').value = '';
  get('searchStatus').textContent = '';
  get('cityResults').replaceChildren();
  cityDialog.showModal();
  sendStripLayout();
  get('cityQuery').focus();
}

function populateOptions() {
  function list(id, values, current) {
    const element = get(id);
    element.replaceChildren(...Object.entries(values).map(([key, label]) => new Option(label, key)));
    element.value = current;
  }
  const system = tr('跟随系统', 'System');
  list('language', {auto: system, zh: '简体中文', en: 'English'}, options.language);
  list('unit', {auto: system, C: '°C', F: '°F'}, options.unit);
  list('dateFormat', {auto: tr('跟随语言', 'Language default'), ymd: 'YYYY-MM-DD', mdy: 'MM/DD/YYYY', dmy: 'DD/MM/YYYY'}, options.date);
  list('region', {
    auto: tr('跟随天气城市', 'Match weather city'), cn: tr('中国 · 中新网', 'China · CNS'),
    hk: tr('香港 · 香港电台', 'Hong Kong · RTHK'), sg: tr('新加坡 · CNA', 'Singapore · CNA'),
    gb: tr('英国 · BBC', 'UK · BBC'), na: tr('美国和加拿大 · BBC', 'US & Canada · BBC'),
    au: tr('澳大利亚 · ABC', 'Australia · ABC'), world: tr('全球 · BBC', 'World · BBC'),
    off: tr('关闭新闻', 'News off')
  }, options.region);
}

const themes = ['pine', 'mist', 'midnight'];
function applyTheme() {
  document.documentElement.dataset.theme = options.theme;
  const index = themes.indexOf(options.theme);
  const names = tr(['松林','晨雾','午夜'], ['Pine','Mist','Midnight']);
  get('themeName').textContent = names[index];
  const hint = tr('切换主题 · ', 'Switch theme · ') + names[(index+1) % themes.length];
  get('theme').title = hint;
  get('theme').setAttribute('aria-label', hint);
  drawScene(performance.now());
}
get('theme').addEventListener('click', () => {
  options.theme = themes[(themes.indexOf(options.theme) + 1) % themes.length];
  applyTheme();
  send('theme', {theme: options.theme});
});

function translate() {
  applyTheme();
  document.documentElement.lang = tr('zh-CN', 'en');
  if (["Shanghai","上海"].includes(get("cityName").textContent)) get("cityName").textContent = tr("上海", "Shanghai");
  const text = (selector, value) => { document.querySelector(selector).textContent = value; };
  const labels = (selector, values) => document.querySelectorAll(selector).forEach((el, i) => { el.textContent = values[i]; });
  text('h1', tr('晴屿 · 副屏时钟与天气', 'GlanceIsle · Clock & Weather'));
  text('.unit', '°' + unit);
  text('#weatherTitle', tr('当地天气', 'Weather'));
  labels('.forecast-label', tr(['今日低 / 高','日出','日落'], ['Low / High','Sunrise','Sunset']));
  labels('.week span', tr('一二三四五六日', ['Mon','Tue','Wed','Thu','Fri','Sat','Sun']));
  labels('.setting-row > span', tr(
    ['界面语言','温度单位','日期格式','新闻地区','登录后自动打开','定时进入夜间模式','夜间画面亮度'],
    ['Language','Temperature','Date format','News region','Open at login','Night schedule','Night brightness']));
  document.querySelectorAll('.night-times label').forEach((el, i) => {
    el.firstChild.data = tr(['变暗 ', '恢复 '], ['Dim ', 'Restore '])[i];
  });
  text('#previewNight', tr('预览 8 秒', 'Preview 8s'));
  text('.primary', tr('保存', 'Save'));
  text('#systemLoginSettings', tr('打开系统登录项设置', 'Open Login Items'));
  text('.search button', tr('搜索', 'Search'));
  get('cityQuery').placeholder = tr('输入城市，例如杭州或 Tokyo', 'City name, e.g. London');
  get('cityQuery').setAttribute('aria-label', tr('城市名称', 'City name'));
  document.querySelector('.clock').setAttribute('aria-label', tr('本机时间', 'Mac time'));
  for (const id of ['city','night']) {
    const title = id === 'city' ? tr('切换天气城市','Choose weather city') : tr('小屏设置','Settings');
    get(id + 'Title').textContent = title;
    get(id).title = title;
    get(id).setAttribute('aria-label', title);
  }
  for (const el of document.querySelectorAll('.dismiss')) el.setAttribute('aria-label', tr('关闭', 'Close'));
  lastDate = null;
  tick();
  renderWeather();
  sendStripLayout();
}

get('credit').addEventListener('click', () => send('attribution'));

function fillNightSettings(schedule) {
  get('nightEnabled').checked = schedule.enabled;
  get('nightStart').value = schedule.start;
  get('nightEnd').value = schedule.end;
  get('nightLevel').value = schedule.level;
  updateNightControls();
}

function updateNightControls() {
  const off = !get('nightEnabled').checked;
  get('nightStart').disabled = off;
  get('nightEnd').disabled = off;
  get('nightLevelValue').textContent = get('nightLevel').value + '%';
}

function openNight() {
  if (nightDialog.open || cityDialog.open) return;
  populateOptions();
  nightDialog.showModal();
  sendStripLayout();
  send('nightSettings');
}

function updateLogin({ status, error }) {
  get('loginToggle').disabled = false;
  get('loginToggle').checked = status === 'enabled';
  const needsApproval = status === 'requiresApproval';
  get('loginStatus').textContent = needsApproval ? tr('请在 macOS 登录项设置中启用。', 'Allow GlanceIsle in Login Items.') : error || '';
  get('loginStatus').hidden = !get('loginStatus').textContent;
  get('systemLoginSettings').hidden = !needsApproval;
}

get('city').addEventListener('click', openCity);
get('night').addEventListener('click', openNight);
get('cancelNight').addEventListener('click', () => nightDialog.close());
get('nightEnabled').addEventListener('change', updateNightControls);
get('nightLevel').addEventListener('input', updateNightControls);
get('loginToggle').addEventListener('change', (event) => {
  event.target.disabled = true;
  send('setLogin', { enabled: event.target.checked });
});
get('systemLoginSettings').addEventListener('click', () => send('showLoginSettings'));
get('previewNight').addEventListener('click', () => {
  send('previewNight', { level: Number(get('nightLevel').value) });
  nightDialog.close();
});
get('nightForm').addEventListener('submit', (event) => {
  event.preventDefault();
  const enabled = get('nightEnabled').checked;
  const start = get('nightStart');
  const end = get('nightEnd');
  end.setCustomValidity(enabled && start.value === end.value ? tr('请选择不同的开始和恢复时间', 'Choose different start and end times.') : '');
  if (!end.reportValidity()) return;
  send('setNight', { options: {
    theme: options.theme, language: get('language').value, unit: get('unit').value,
    date: get('dateFormat').value, region: get('region').value
  }, enabled, start: start.value, end: end.value, level: Number(get('nightLevel').value) });
  nightDialog.close();
});
for (const id of ['nightStart', 'nightEnd', 'nightEnabled']) {
  get(id).addEventListener('input', () => get('nightEnd').setCustomValidity(''));
}
for (const dialog of [cityDialog, nightDialog]) {
  dialog.addEventListener('close', sendStripLayout);
  dialog.addEventListener('cancel', (event) => {
    event.preventDefault();
    dialog.close();
  });
}
get('cancelCity').addEventListener('click', () => cityDialog.close());
get('cityForm').addEventListener('submit', (event) => {
  event.preventDefault();
  const query = get('cityQuery').value.trim();
  if (query.length < 2) {
    get('searchStatus').textContent = tr('请输入至少两个字符', 'Enter at least two characters.');
    return;
  }
  get('searchStatus').textContent = tr('正在搜索…', 'Searching…');
  get('cityResults').replaceChildren();
  send('search', { query });
});
document.addEventListener('keydown', (event) => {
  if (event.key === 'Escape' && !cityDialog.open && !nightDialog.open) send('quit');
});

window.glanceIsle = {
  receive(message) {
    switch (message.type) {
      case 'options':
        options = message.options;
        zh = message.zh;
        unit = options.unit === 'auto' ? (message.fahrenheit ? 'F' : 'C') : options.unit;
        translate();
        break;
      case 'newsSource':
        get('tickerSource').textContent = message.label || tr('今日', 'Today');
        sendStripLayout();
        break;
      case 'city':
        get('cityName').textContent = message.city.name;
        weather = message.weather ?? null;
        weatherTime = message.savedAt ? message.savedAt * 1000 : null;
        weatherState = 'loading';
        renderWeather();
        updateDisplayTimers();
        break;
      case 'weather':
        if (message.data) {
          weather = message.data;
          weatherTime = message.savedAt * 1000;
        }
        weatherState = message.data ? 'live' : 'error';
        renderWeather();
        updateDisplayTimers();
        break;
      case 'search':
        if (!cityDialog.open || get('cityQuery').value.trim() !== message.query) return;
        get('searchStatus').textContent = message.error ? tr('城市查询暂时不可用，请稍后再试', 'Search unavailable. Please try again.') : message.cities.length ? tr('选择一个城市', 'Choose a city') : tr('未找到城市，可以试试拼音或英文', 'No results. Try another spelling.');
        for (const [index, city] of message.cities.entries()) {
          const button = document.createElement('button');
          button.type = 'button';
          button.textContent = city.name;
          const region = document.createElement('small');
          region.textContent = [city.admin1, city.country].filter(Boolean).join(' · ');
          button.append(region);
          button.addEventListener('click', () => {
            send('select', { index });
            cityDialog.close();
          });
          get('cityResults').append(button);
        }
        break;
      case 'citySettings':
        openCity();
        break;
      case 'openNightSettings':
        openNight();
        break;
      case 'nightSettings':
        fillNightSettings(message.schedule);
        updateLogin(message);
        break;
      case 'login':
        updateLogin(message);
        break;
      case 'dimming':
        get('dimLayer').style.opacity = message.opacity;
        break;
      case 'screensAsleep':
        screensAsleep = message.value;
        updateDisplayTimers();
        break;
      case 'wake':
        updateDisplayTimers();
        break;
    }
  }
};

resize();
document.addEventListener('visibilitychange', updateDisplayTimers);
reducedMotion.addEventListener('change', updateDisplayTimers);
updateDisplayTimers();

send('ready');
