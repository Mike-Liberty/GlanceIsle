(() => {
  const box = s => document.querySelector(s).getBoundingClientRect();
  const receive = window.glanceIsle.receive;
  const failures = [];
  const near = (a, b) => Math.abs(a - b) <= 1;
  for (const theme of ['pine', 'mist', 'midnight']) for (const zh of [true, false]) {
    const check = (ok, name) => { if (!ok) failures.push([theme, zh, name]); };
    receive({type: 'options', zh, options: {theme, unit: 'F', date: 'auto', language: 'auto', region: 'auto'}});
    receive({type: 'city', city: {name: 'A very long example city name for layout checks'}});
    receive({type: 'weather', savedAt: Date.now()/1000, data: {
      current: {time: '2026-01-01T11:00', is_day: 1, temperature_2m: 40, apparent_temperature: 42, weather_code: 95},
      daily: {temperature_2m_min:[-30], temperature_2m_max:[40]}
    }});
    receive({type: 'newsSource', label: 'BBC US & Canada'});
    document.querySelector('#time').textContent = '08:58';
    document.querySelector('#weekday').textContent = zh ? '星期三' : 'Wednesday';
    const cells = document.querySelector('#days');
    while (cells.children.length < 42) cells.append(document.createElement('span'));
    const desk = box('#desk');
    check(near(desk.width, innerWidth) && near(desk.height, innerHeight), 'viewport coverage');
    check(box('.name').right <= box('.controls').left, 'header');
    check(box('#seconds').right < box('.local').right, 'clock');
    check(box('#weekday').right < box('.local').right, 'date');
    check(box('#days').bottom <= box('.ticker').top, 'six week calendar');
    check(box('.weather').bottom <= box('.ticker').top, 'weather');
    check(box('.conditions').right <= box('.weather').right, 'conditions');
    check(box('.landscape').height > innerHeight / 5, 'landscape');
    check(box('#tickerClip').width > innerWidth / 2, 'ticker');
    for (const id of ['night','city']) {
      document.getElementById(id).click();
      const dialog = document.getElementById(id + 'Dialog');
      const frame = dialog.getBoundingClientRect();
      check(dialog.open && frame.top >= 0 && frame.bottom <= innerHeight + 1, id + ' bounds');
      check(dialog.scrollWidth <= dialog.clientWidth + 1, id + ' horizontal overflow');
      if (id === 'night') check(box('.primary').bottom <= frame.bottom, 'save visible');
      dialog.close();
    }
  }
  return failures.length ? JSON.stringify(failures) : innerWidth + 'x' + innerHeight;
})()
