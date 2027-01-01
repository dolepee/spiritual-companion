'use strict';

// User-controlled offline tools. Prayer times and reading progress stay separate.
const companionTools = (() => {
  const css = `<style>
 .ctPage{max-width:470px;margin:auto;text-align:center}
 .ctPage p,.ctPage button,.ctSheet button,.ctPage span{font-variant-numeric:tabular-nums}
 .ctSelect{width:100%;text-align:left;justify-content:space-between;border-bottom:1px solid var(--border);padding:8px 4px 14px;font-weight:400}
 .ctSelect>.i{margin-left:auto;transform:rotate(90deg);color:var(--active)}
 .ctSelect .glyph{margin-right:4px}
 .ctSelect strong{font-size:16px}
 .ctPhrase{margin:18px 0 4px}
 .ctPhrase [lang]{font:clamp(34px,5.1vh,44px)/1.6 "Noto Naskh Arabic",serif;color:var(--ink)}
 .ctDial{margin:14px auto;display:grid;place-items:center;position:relative;width:84%;max-width:305px}
 .ctDial svg.ctFace{width:100%;display:block;height:auto}
 button.ctDial{border-radius:50%;touch-action:manipulation;user-select:none;-webkit-user-select:none}
 button.ctDial:active{opacity:1}
 .ctDial:active .ctFill{fill:#14473f}
 .ctDial:focus-visible{outline-offset:3px}
 .ctCenter{position:absolute;inset:15%;display:flex;flex-direction:column;align-items:center;justify-content:center;color:#fffbed;font-size:14px;font-weight:400}
 .ctCenter .ctTotal{font-size:14px;color:#f5dfad}
 .ctCenter strong{font:clamp(50px,9vh,78px)/1.13 Fraunces,serif;font-variant-numeric:tabular-nums}
 .ctCenter .ctTap{display:flex;align-items:center;gap:5px;margin-top:4px;font-weight:700}
 .ctCenter .ctTap .i{width:17px;height:17px}
 .ctRow{display:flex;justify-content:space-between;align-items:center;gap:6px;max-width:350px;margin:16px auto}
 .ctRow button{gap:6px;font-size:14px;padding:0 8px}
 .ctRow .i{width:17px;height:17px}
 .ctRow .ctGoal{border-radius:15px;padding:0 14px;background:var(--pale);color:var(--active)}
 .ctSheet .cell{gap:10px;margin:0;padding:10px 0}
 .ctSheet .cell .i{margin-left:auto}
 .ctSheet .cell[aria-pressed=true]{color:var(--active)}
 .ctSheet #ctGoal{font-size:20px;width:100%;margin-top:5px}
 .ctSheet .ctWarning{color:var(--bronze);font-size:14px;margin-top:8px}
 .ctSheet .ctWarning:empty{margin:0}
 .ctSheet .field input{width:100%;font-size:16px;text-align:left}
 .ctPage .ctLocation{text-align:left;padding-top:1px}
 .ctLocation select{margin-bottom:0}
 .ctLocation .field{margin:6px 0 0}
 .ctLocation .link{display:flex;gap:5px;font-size:14px;margin:auto}
 .ctLocation .link .i{width:18px;height:18px}
 .ctBearing{font:42px/1.22 Fraunces,serif;margin-bottom:3px}
 .ctDirection{font-size:14px;font-weight:bold;color:var(--active)}
 .ctHeading{margin:6px auto 8px;text-wrap:balance}
 .ctAdvice{display:flex;align-items:flex-start;text-align:left;gap:10px;padding:14px 0 0;border-top:1px solid var(--border);margin:18px auto 0;max-width:390px}
 .ctAdvice .i{flex-shrink:0;width:19px;color:var(--bronze)}
 .ctAdvice .muted{font-size:13px}
 .ctStar{fill:none;stroke:var(--bronze);stroke-width:1;opacity:.2}
 @media(max-height:730px){.ctDial{max-width:246px;margin:10px auto}.ctPhrase,.ctRow{margin-top:10px}.ctAdvice{margin-top:10px}.ctRow{margin-bottom:8px}}
 @media(max-height:625px){.ctDial{max-width:216px;margin:8px auto}.ctPhrase{margin-top:6px}.ctSelect{padding:4px 0 9px}.ctRow{margin-top:8px}.ctCenter strong{font-size:49px}}
 @media(max-width:359px){.ctCenter strong{font-size:48px}.ctRow button{font-size:13px;padding:0 3px}.ctRow .ctGoal{padding:0 9px}.ctAdvice{gap:7px}.ctCenter .ctTap,.ctCenter .ctTotal{font-size:13px}}
 </style>`;
  const phrases = [
    ['SubhanAllah', 'سُبْحَانَ اللَّهِ', 'Glory be to Allah', 33],
    ['Alhamdulillah', 'الْحَمْدُ لِلَّهِ', 'All praise is due to Allah', 33],
    ['Allahu Akbar', 'اللَّهُ أَكْبَرُ', 'Allah is the Greatest', 34],
    ['Astaghfirullah', 'أَسْتَغْفِرُ اللَّهَ', 'I seek forgiveness from Allah', 100],
    ['Personal dhikr', '', 'Count your own remembrance', 100],
  ];
  const integer = (n, lo, hi, def) => (Number.isInteger(n) && n >= lo && n <= hi ? n : def);
  function counter() {
    const data = s.tasbih || {};
    const current = integer(data.current, 0, phrases.length - 1, 0);
    const goals = phrases.map((p, i) => integer(data.goals?.[i], 1, 999, p[3]));
    const counts = goals.map((n, i) => integer(data.counts?.[i], 0, n, 0));
    return { current, goals, counts };
  }
  function counterFace(c, g) {
    const total = Math.min(36, g);
    let beads = '';
    for (let i = 0; i < total; i++) {
      let filled = (i + 1) * g <= c * total;
      beads +=
        '<circle transform="rotate(' +
        (i * 360) / total +
        ' 150 150)" cx="150" cy="12" r="8.4" stroke="' +
        (filled ? '#bb8c43' : 'var(--border)') +
        '" stroke-width="1.4" fill="' +
        (filled ? '#e8bc71' : 'var(--pale)') +
        '"/>';
    }
    return `<svg class="ctFace" aria-hidden="true" viewBox="0 0 300 300">
   <circle cx="150" cy="150" r="138" fill="none" stroke="var(--border)" stroke-width="1.4"/>${beads}
   <circle cx="150" cy="150" r="122" fill="#0f5144" class="ctFill"/>
   <circle cx="150" cy="150" r="112" fill="none" stroke="#31685b" stroke-width="2"/>
   <circle cx="150" cy="150" r="112" fill="none" stroke="#f4d397" stroke-width="4" stroke-dasharray="${(2 * Math.PI * 112 * c) / g} 710" transform="rotate(-90 150 150)"/>
   <path d="M150 31l5 7-5 7-5-7z" fill="#f4d397"/>
   </svg><span class="ctCenter"><span class="ctTotal">Goal · ${g}</span>
   <strong>${c}</strong><span class="ctTap">${c === g ? ic('check') + 'Complete' : ic('plus') + 'Tap to count'}</span></span>`;
  }
  function tasbihView() {
    const { current, goals, counts } = counter();
    const [name, arabic, meaning] = phrases[current],
      c = counts[current],
      g = goals[current];
    return (
      css +
      bar('today', 'Tasbih', 'Dhikr counter') +
      '<div class="ctPage pad">' +
      btn(
        'tool:choose',
        glyph('beads') + '<strong>' + name + '</strong>' + ic('right'),
        'ctSelect',
        'Choose dhikr, ' + name,
      ) +
      '<section class="ctPhrase">' +
      (arabic ? '<p lang="ar" dir="rtl">' + arabic + '</p>' : '<h2>Personal dhikr</h2>') +
      '<p class="muted">' +
      meaning +
      '</p></section>' +
      btn(
        'tool:count',
        counterFace(c, g),
        'ctDial',
        'Count ' + name,
        'id="ctCounter" aria-describedby="ctProgress" ' + (c === g ? 'disabled style="opacity:1"' : ''),
      ) +
      '<div class="ctRow">' +
      btn('tool:undo', ic('undo') + 'Undo', 'link', 'Undo last count', c ? '' : 'disabled') +
      btn('tool:goal', 'Edit goal', 'ctGoal', 'Change goal, currently ' + g) +
      btn('tool:reset', 'Reset', 'link', 'Reset current count', c ? '' : 'disabled') +
      '</div>' +
      '<p class="fine" aria-live="polite" id="ctProgress">' +
      (c === g ? 'Goal reached. Choose your next dhikr.' : c + ' of ' + g + ' · Saved on this phone') +
      '</p>' +
      (c === g
        ? '<div class="spacer"></div>' + btn('tool:choose', 'Choose dhikr ' + ic('arrow'), 'primary')
        : '') +
      '</div>'
    );
  }
  function chooseCounter(data) {
    show(
      'Choose dhikr',
      '<div class="ctSheet">' +
        phrases
          .map(([name], i) =>
            btn(
              'tool:pick' + i,
              glyph('beads') +
                '<div class="fill"><strong>' +
                name +
                '</strong><p class="fine">' +
                data.counts[i] +
                ' of ' +
                data.goals[i] +
                '</p></div>' +
                ic(i === data.current ? 'check' : 'right'),
              'cell',
              '',
              'aria-pressed="' + (i === data.current) + '"',
            ),
          )
          .join('') +
        '</div><p class="muted">Each count is saved separately.</p>',
      'Tasbih',
    );
  }
  function changeGoal(c, g) {
    show(
      'Set your goal',
      '<div class="ctSheet"><p class="muted">Your current count stays at ' +
        c +
        '.</p><label class="field"><span>Number of recitations</span><input type="number" id="ctGoal" inputmode="numeric" min="' +
        Math.max(c, 1) +
        '" max="999" step="1" required value="' +
        g +
        '"></label><div class="chips">' +
        [33, 34, 99, 100]
          .map((n) => btn('tool:set' + n, n, 'chip', 'Set goal to ' + n, n < c ? 'disabled' : ''))
          .join('') +
        '</div><p id="ctWarning" role="alert" class="ctWarning"></p>' +
        btn('tool:apply', 'Save goal', 'primary') +
        '</div>',
      'Tasbih',
    );
  }
  function counterAction(a) {
    let data = counter(),
      i = data.current,
      c = data.counts[i],
      g = data.goals[i];
    const focus = document.activeElement?.dataset?.act;
    if (a === 'choose') return chooseCounter(data);
    if (a === 'goal') return changeGoal(c, g);
    if (a === 'reset')
      return show(
        'Reset ' + phrases[i][0] + '?',
        '<p class="muted">This clears your count of ' +
          c +
          '. Your other counts and goals stay saved.</p>' +
          btn('tool:clear', 'Reset to zero', 'primary') +
          btn('dismiss', 'Keep count', 'link', '', 'style="width:100%"'),
        'Tasbih',
      );
    if (/^set(33|34|99|100)$/.test(a)) {
      $('ctGoal').value = a.slice(3);
      $('ctWarning').textContent = '';
      return;
    }
    if (/^pick[0-4]$/.test(a)) data.current = +a.slice(4);
    else if (a === 'apply') {
      if (!$('ctGoal').checkValidity())
        return ($('ctWarning').textContent =
          'Choose a whole number from ' +
          Math.max(1, c) +
          ' to 999. Reset the count first for a lower goal.');
      data.goals[i] = Number($('ctGoal').value);
    } else if (a === 'count' && c < g) data.counts[i]++;
    else if (a === 'undo' && c) data.counts[i]--;
    else if (a === 'clear') data.counts[i] = 0;
    else return;
    if (!save('tasbih', { data })) return;
    if ((a === 'count' || a === 'undo') && c < g && data.counts[i] < g && $('ctCounter')) {
      const value = data.counts[i];
      $('ctCounter').innerHTML = counterFace(value, g);
      const undo = document.querySelector('[data-act="tool:undo"]');
      undo.disabled = value === 0;
      document.querySelector('[data-act="tool:reset"]').disabled = value === 0;
      $('ctProgress').textContent = value + ' of ' + g + ' · Saved on this phone';
      if (undo.disabled && focus === 'tool:undo') $('ctCounter').focus({ preventScroll: true });
      return;
    }
    render(true);
    if (a === 'count' || a === 'undo' || a === 'clear' || a === 'apply' || a.startsWith('pick')) {
      let destination =
        focus === 'tool:undo' && data.counts[i] > 0
          ? document.querySelector('[data-act="tool:undo"]')
          : $('ctCounter');
      if (destination?.disabled) destination = document.querySelector('[data-act="tool:choose"]');
      destination?.focus({ preventScroll: true });
    }
  }

  // Initial great-circle bearing to the Kaaba, measured clockwise from true north.
  // Do not manufacture a direction at a pole, the Kaaba itself or its antipode.
  function bearing(lat, lon) {
    if (!Number.isFinite(lat) || !Number.isFinite(lon) || Math.abs(lat) > 90 || Math.abs(lon) > 180)
      return null;
    const rad = Math.PI / 180,
      p = lat * rad,
      k = 21.4225 * rad,
      d = (39.8262 - lon) * rad;
    const y = Math.sin(d) * Math.cos(k),
      x = Math.cos(p) * Math.sin(k) - Math.sin(p) * Math.cos(k) * Math.cos(d);
    const z = Math.sin(p) * Math.sin(k) + Math.cos(p) * Math.cos(k) * Math.cos(d);
    const km = 6371.0088 * Math.atan2(Math.hypot(x, y), z);
    if (km < 0.1) return { near: true };
    if (Math.abs(lat) === 90 || Math.hypot(x, y) < 1e-8) return { undefined: true };
    return { degrees: (Math.atan2(y, x) / rad + 360) % 360, km };
  }
  function kaaba(x, y, size) {
    return `<g transform="translate(${x} ${y}) scale(${size})">
   <circle r="18" fill="#fff8e8" stroke="#c89547" stroke-width="1.2"/>
   <path d="M-10-7L1-10 10-6V8L-1 11-10 7Z" fill="#183731"/>
   <path d="M-10-7L1-10 10-6-1-3Z" fill="#527164"/>
   <path d="M-1-3L10-6V8L-1 11Z" fill="#102720"/>
   <path d="M-10-4L-1 0 10-3M1 2L5 1V7L1 8Z" fill="#e4b765" stroke="#e4b765" stroke-width="1.3"/>
  </g>`;
  }
  function compass(angle) {
    const placed = Number.isFinite(angle),
      a = placed ? angle : 0;
    const labels = ['N', 'E', 'S', 'W']
      .map(
        (v, i) =>
          `<text x="${150 + [0, 126, 0, -126][i]}" y="${155 + [-126, 0, 126, 0][i]}" text-anchor="middle" font-family="DM Sans,sans-serif" font-weight="bold" font-size="15" fill="${i ? 'var(--ink)' : 'var(--bronze)'}">${v}</text>`,
      )
      .join('');
    const ticks = Array.from(
      { length: 72 },
      (_, i) =>
        `<path d="M150 6V${i % 3 ? 10 : 13}" transform="rotate(${i * 5} 150 150)" stroke="var(--bronze)" stroke-width="${i % 3 ? 1 : 1.7}" opacity="${i % 3 ? 0.45 : 0.85}"/>`,
    ).join('');
    const pattern = Array.from(
      { length: 8 },
      (_, i) =>
        `<path transform="rotate(${i * 45} 150 150)" d="M150 44L170 100 150 150 130 100Z M150 44V150"/>`,
    ).join('');
    return `<div class="ctDial"><svg class="ctFace" viewBox="0 0 300 300" aria-hidden="true">
   <circle cx="150" cy="150" r="148" fill="var(--panel)" stroke="var(--border)"/>
   ${ticks}${labels}
   <circle cx="150" cy="150" r="110" fill="var(--pale)"/>
   <circle cx="150" cy="150" r="110" stroke="var(--bronze)" fill="none" opacity=".4"/>
   <g class="ctStar">${pattern}</g>
   ${
     placed
       ? `<g transform="rotate(${a} 150 150)">
    <path d="M150 226L138 150H162Z" fill="#b6a579"/>
    <path d="M150 78L135 153 150 146 165 153Z" fill="#0d4c41" stroke="#f7e8bf" stroke-width="1"/>
    <path d="M150 78L150 146 165 153Z" fill="#237966"/>
    <circle cx="150" cy="150" r="9" fill="#f7e6bc" stroke="#867343" stroke-width="1.5"/>
    <circle cx="150" cy="150" r="3" fill="#18493e"/>
    <g transform="rotate(${-a} 150 60)">${kaaba(150, 60, 1.18)}</g>
   </g>`
       : kaaba(150, 150, 2)
   }
  </svg></div>`;
  }
  let override = null;
  function coordinateSchedule() {
    const cfg = s.schedule;
    return cfg && Number.isFinite(cfg.lat) && Number.isFinite(cfg.lon) ? [cfg.lat, cfg.lon] : null;
  }
  function equalPair(a, b) {
    return !!a && !!b && a[0] === b[0] && a[1] === b[1];
  }
  function qiblaView() {
    const scheduled = coordinateSchedule();
    const coords = override || scheduled;
    const index = coords ? places.findIndex((p) => equalPair(p.slice(1), coords)) : -1;
    const position = coords ? bearing(...coords) : null;
    const custom = coords && index === -1;
    let output = '';
    if (position === null)
      output =
        '<h2 class="ctHeading">Find your Qibla</h2><p class="muted">Choose a nearby city or enter your coordinates.</p>';
    else if (position.near)
      output =
        '<h2 class="ctHeading">Near the Kaaba</h2><p class="muted">At the mosque, follow the prayer rows. Elsewhere in Makkah, enter your exact coordinates.</p>';
    else if (position.undefined)
      output =
        '<h2 class="ctHeading">Bearing unavailable</h2><p class="muted">No unique bearing is available at this location. Check your coordinates.</p>';
    else {
      const angle = (Math.round(position.degrees * 10) / 10) % 360;
      const direction = [
        'North',
        'Northeast',
        'East',
        'Southeast',
        'South',
        'Southwest',
        'West',
        'Northwest',
      ][Math.round(angle / 45) % 8];
      output =
        '<p class="ctBearing">' +
        angle.toFixed(1) +
        '°</p><p class="ctDirection">' +
        direction +
        ' · Clockwise from true north</p>';
    }
    const options = [...places.map((p) => p[0])];
    if (custom) options.push(coords.map((x) => x.toFixed(4) + '°').join(', '));
    const selected = custom ? options.length : index + 1;
    return (
      css +
      bar('prayer', 'Qibla', 'True north reference') +
      '<div class="ctPage pad">' +
      '<div class="ctLocation"><label class="field"><span>Location for Qibla</span><select id="ctCity"><option disabled value="0" ' +
      (!selected ? 'selected' : '') +
      '>Choose a city</option>' +
      options
        .map(
          (n, i) =>
            '<option value="' +
            (i + 1) +
            '" ' +
            (i + 1 === selected ? 'selected' : '') +
            '>' +
            n +
            '</option>',
        )
        .join('') +
      '</select></label>' +
      '<div class="flex">' +
      btn('tool:coords', (custom ? 'Edit' : 'Enter') + ' coordinates' + ic('right'), 'link') +
      (scheduled && override && !equalPair(scheduled, override)
        ? btn('tool:restore', 'Use prayer location', 'link')
        : '') +
      '</div></div>' +
      compass(position?.degrees) +
      '<div role="status">' +
      output +
      '</div>' +
      '<div class="ctAdvice">' +
      ic('info') +
      '<p class="muted">This dial stays fixed. Use a compass set to true north to align N, then face the Kaaba marker. City locations are approximate.</p></div></div>'
    );
  }
  function coordinates() {
    const [lat, lon] = override || coordinateSchedule() || ['', ''];
    show(
      'Enter coordinates',
      '<div class="ctSheet"><p class="muted">Use decimal degrees. Enter a minus sign for south or west. Your prayer timetable stays unchanged.</p><div class="flex">' +
        inputField('ctLat', 'Latitude', lat, '6.5244') +
        inputField('ctLon', 'Longitude', lon, '3.3792') +
        '</div><div role="alert" class="ctWarning" id="ctWarning"></div>' +
        btn('tool:find', 'Show Qibla ' + ic('arrow'), 'primary') +
        '</div>',
      'Location',
    );
  }
  function find() {
    const pair = [];
    for (const [id, label, limit] of [
      ['ctLat', 'Latitude', 90],
      ['ctLon', 'Longitude', 180],
    ]) {
      const field = $(id),
        value = field.value.trim().replace('−', '-').replace(',', '.');
      if (!/^[+-]?(?:\d+(?:\.\d*)?|\.\d+)$/.test(value) || Math.abs(Number(value)) > limit) {
        $('ctWarning').textContent = label + ' must be between −' + limit + ' and ' + limit + '.';
        field.setAttribute('aria-invalid', 'true');
        field.focus();
        return;
      }
      field.removeAttribute('aria-invalid');
      pair.push(Number(value));
    }
    override = pair;
    render();
    $('ctCity').focus({ preventScroll: true });
  }
  if (typeof document !== 'undefined')
    document.addEventListener('change', (e) => {
      if (e.target.id === 'ctCity') {
        const p = places[+e.target.value - 1];
        if (p) {
          override = [p[1], p[2]];
          render();
          $('ctCity').focus({ preventScroll: true });
        }
      }
    });
  function act(a) {
    if (a === 'coords') return coordinates();
    if (a === 'find') return find();
    if (a === 'restore') {
      override = null;
      return render();
    }
    return counterAction(a);
  }
  return { tasbihView, qiblaView, act, bearing, counter };
})();
function tasbih() {
  return companionTools.tasbihView();
}
function qibla() {
  return companionTools.qiblaView();
}
function toolsAction(b) {
  return companionTools.act(b);
}
