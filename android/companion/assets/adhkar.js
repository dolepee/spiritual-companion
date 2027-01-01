'use strict';
// The text and order come from assets/adhkar_data.json in the original project.
const html = (v) =>
  String(v ?? '')
    .replace(/&/g, '&amp;')
    .replace(/</g, '&lt;')
    .replace(/>/g, '&gt;')
    .replace(/"/g, '&quot;')
    .replace(/'/g, '&#39;');
const originalEvening = dhikrs[1].slice();
const eveningPraise = { ...dhikrs[0].find((v) => v.id === 91), category: 'evening', supplement: true };
function useAdhkarOptions() {
  dhikrs[1] = originalEvening.slice();
  if (s.options.plusTasbeeh)
    dhikrs[1].splice(
      dhikrs[1].findIndex((v) => v.id === 92),
      0,
      eveningPraise,
    );
}
const periodName = (t) => (t ? 'Evening' : 'Morning');
const countOf = (v, t = period) => s.counts[t][v.id] || 0;
const goalOf = (v, t = period) => (v.id === 92 && t === 0 && s.options.longTahleel ? 100 : v.total);
const isRead = (v, t = period) => countOf(v, t) >= goalOf(v, t);
const nextUnfinished = (t) => dhikrs[t].findIndex((v) => !isRead(v, t));
function recited(t) {
  return dhikrs[t].filter((v) => isRead(v, t)).length;
}
function preference(patch) {
  return save('options', { data: { ...s.options, ...patch } });
}
function dhikrName(v) {
  return (
    {
      75: 'Ayatul Kursi',
      76: 'The three Quls',
      77: 'Allah’s sovereignty',
      78: period ? 'Entering the evening' : 'Entering the morning',
      79: 'Sayyid al-Istighfar',
      81: 'Gratitude for blessings',
      91: 'Tasbeeh',
      92: 'Tahleel',
      94: 'Morning Tasbeeh',
      95: 'Beneficial knowledge',
      96: 'Istighfar',
      97: 'Refuge in Allah’s perfect words',
    }[v.id] || v.title
  );
}
// A compact dawn or evening scene. It is decorative and adds no image downloads.
function horizon(pm) {
  const c = pm
    ? ['#263e50', '#33546b', '#5a8391', '#7fa1a2', '#396775', '#153846', '#e1ecca', '#fff3c8']
    : ['#f6ebd1', '#fae2b2', '#edc37f', '#c99554', '#908a57', '#425f50', '#fff4ce', '#fffcdf'];
  const stars = pm
    ? [
        [38, 12],
        [26, 32],
        [111, 14],
        [94, 31],
        [123, 40],
        [58, 18],
        [106, 62],
        [55, 56],
      ]
        .map(
          ([x, y], i) =>
            '<circle cx="' + x + '" cy="' + y + '" r="' + (i % 2 ? 1 : 0.65) + '" fill="' + c[7] + '"/>',
        )
        .join('') +
      '<path d="M89 9l1.2 4 4 1-4 1-1.2 4-1-4-4-1 4-1Z" fill="' +
      c[7] +
      '"/>'
    : '<path d="M37 27q5-1 8 3 1-4 6-5M48 19q4 0 6 3 1-4 5-4" fill="none" stroke="#796139" stroke-linecap="round"/>';
  return (
    '<svg class="horizon" aria-hidden="true" viewBox="0 0 138 114" preserveAspectRatio="xMaxYMax meet">' +
    '<circle cx="84" cy="53" r="51" fill="' +
    c[1] +
    '"/><circle cx="84" cy="53" r="42" fill="none" stroke="' +
    c[2] +
    '" stroke-width=".6"/>' +
    (pm
      ? '<path d="M83 23a19 19 0 1 0 20 26Q79 46 83 23Z" fill="' + c[7] + '"/>'
      : '<circle cx="84" cy="53" r="30" fill="' +
        c[6] +
        '"/><circle cx="84" cy="53" r="20" fill="' +
        c[7] +
        '"/>') +
    stars +
    '<path d="M29 77L51 60 60 64 78 56 85 61 94 58 101 63 119 52 138 48V114H29Z" fill="' +
    c[2] +
    '"/>' +
    '<path d="M15 94Q45 65 64 70T99 73Q124 68 138 54V114H15Z" fill="' +
    c[3] +
    '"/>' +
    '<path d="M8 104Q31 74 68 77Q88 79 115 89L138 65V114H8Z" fill="' +
    c[4] +
    '"/>' +
    '<path d="M0 114Q26 100 57 99T96 87T138 78V114Z" fill="' +
    c[5] +
    '"/>' +
    '<g fill="' +
    c[5] +
    '"><path d="M99 73Q98 67 112 60Q126 67 125 73ZM100 74H124V87H100Z M93 82V63H92V61H93V54L95 48 97 54V61H98V63H97V82Z M129 80V51H128V49H129V40L131 34 133 40V49H134V51H133V80Z"/>' +
    '<path d="M112 57V64M95 46V51M131 32V37M98 73h28" stroke="' +
    c[5] +
    '"/>' +
    '<path d="M110 53a3 3 0 1 0 4 4Q110 57 110 53M68 99Q65 89 71 72Q77 92 74 97M77 96Q73 91 80 79Q84 91 82 96"/></g>' +
    '<path fill="' +
    c[7] +
    '" d="M104 80v-2q1-3 2 0v2ZM109 80v-2q1-3 2 0v2ZM114 80v-2q1-3 2 0v2ZM119 80v-2q1-3 2 0v2Z"/></svg>'
  );
}
function sittingCard(t) {
  const name = periodName(t),
    n = recited(t),
    all = dhikrs[t].length;
  const started = Object.values(s.counts[t]).some(Boolean);
  const label = n === all ? 'Complete' : started ? 'Resume' : 'Begin';
  const progress = started ? n + ' of ' + all : all + ' Adhkar';
  return btn(
    'begin:' + t,
    horizon(t) +
      '<span class="sittingBody"><span class="sittingHeading">' +
      name +
      '</span><span class="sittingInfo">' +
      progress +
      '</span>' +
      '<span class="sitLink">' +
      (n === all ? ic('check') + label : label + ic('arrow')) +
      '</span></span><span class="smallTrack"><i style="width:' +
      (n * 100) / all +
      '%"></i></span>',
    'sitting ' + (t ? 'night' : ''),
    label + ' ' + name + ' Adhkar, ' + n + ' of ' + all + ' complete',
  );
}
function adhkar() {
  const a = dhikrs[period],
    n = recited(period),
    unread = nextUnfinished(period),
    begun = Object.values(s.counts[period]).some(Boolean);
  const label =
    unread < 0
      ? 'Review collection'
      : begun
        ? 'Resume ' + periodName(period).toLowerCase() + ' Adhkar'
        : 'Begin ' + periodName(period).toLowerCase() + ' Adhkar';
  const nextTitle = unread < 0 ? 'Alhamdulillah' : dhikrName(a[unread]);
  return (
    '<div class="pad dailyAd"><header class="head spread"><div><div class="eyebrow">Fortress of the Muslim</div><h1>Adhkar</h1></div>' +
    btn('size', 'Aa', 'icon outlined typeButton', 'Reading options') +
    '</header>' +
    '<div class="adTabs" role="group" aria-label="Choose a collection">' +
    [0, 1]
      .map((t) =>
        btn(
          'list:' + t,
          ic(t ? 'Isha' : 'Fajr') + periodName(t) + ' <small>' + dhikrs[t].length + '</small>',
          '',
          '',
          'aria-pressed="' + (t === period) + '"',
        ),
      )
      .join('') +
    '</div>' +
    '<section class="adBanner ' +
    (period ? 'moonlit' : '') +
    '"><div class="adHeader">' +
    horizon(period) +
    '<div class="adBlurb"><p class="eyebrow">' +
    (unread < 0 ? 'All done' : n || begun ? 'Continue with' : 'Start with') +
    '</p><h2>' +
    html(nextTitle) +
    '</h2>' +
    '<p class="adTotal">' +
    n +
    ' of ' +
    a.length +
    ' complete</p></div></div>' +
    '<div class="smallTrack"><i style="width:' +
    (n * 100) / a.length +
    '%"></i></div>' +
    btn('begin:' + period, label + ic('arrow'), 'primary') +
    '</section>' +
    '<div class="spread adTitle"><h3>All remembrances</h3>' +
    btn('adfind', ic('search') + 'Find', 'link', 'Search Adhkar') +
    '</div><div class="dhikrRows">' +
    adhkarRows('') +
    '</div>' +
    (period
      ? '<h3 class="sub">Also from Fortress</h3><div class="panel list">' +
        cell(
          'eveningPraise',
          'beads',
          'Evening Tasbeeh',
          'Subhanallahi wa bihamdihi · 100 times',
          toggle(s.options.plusTasbeeh),
        ) +
        '</div><p class="fine plusNote">Optional addition to the original 19. See Fortress of the Muslim 91 and Sahih Muslim 2692.</p>'
      : '') +
    note('Your counts are saved on this phone. Each full set of the three Quls counts once.') +
    '</div>'
  );
}
function adhkarRows(q) {
  const norm = (x) =>
    x
      .toLowerCase()
      .normalize('NFKD')
      .replace(/[\u0300-\u036f\u0640\u064b-\u065f\u0670\u06d6-\u06ed]/g, '')
      .replace(/ٱ/g, 'ا')
      .trim();
  const query = norm(q);
  return (
    dhikrs[period]
      .map((v, i) => {
        if (
          query &&
          !norm(
            [i + 1, v.title, dhikrName(v), v.duaId, v.arabic, v.transcription, v.english].join(' '),
          ).includes(query)
        )
          return '';
        const c = countOf(v),
          g = goalOf(v),
          full = c >= g;
        return btn(
          'item:' + i,
          '<span class="adNumber ' +
            (full ? 'filled' : '') +
            '">' +
            (full ? ic('check') : String(i + 1).padStart(2, '0')) +
            '</span><span class="fill"><strong>' +
            html(dhikrName(v)) +
            '</strong><span class="fine">' +
            (v.id === 76
              ? 'Al-Ikhlas, Al-Falaq, An-Nas'
              : html(v.duaId) + ' · ' + html(v.repeatCount) + (v.supplement ? ' · Added' : '')) +
            '</span></span><small>' +
            (full ? 'Done' : c ? c + ' / ' + g : '') +
            '</small>' +
            ic('right'),
          'cell',
        );
      })
      .join('') || '<p class="muted emptyAd">No matches in this collection.</p>'
  );
}
function adfind() {
  show(
    'Find a remembrance',
    '<input class="entry" type="search" dir="auto" id="adSearch" placeholder="Title, Arabic or English" aria-label="Find a remembrance"><div id="adMatches" class="dhikrRows">' +
      adhkarRows('') +
      '</div>',
    periodName(period) + ' Adhkar',
  );
  $('adSearch').focus();
}
document.addEventListener('input', (e) => {
  if (e.target.id === 'adSearch') $('adMatches').innerHTML = adhkarRows(e.target.value);
});
function dhikrText(v) {
  const fields = [
    ['transcription', 'Transliteration', 'latin'],
    ['english', 'English meaning', 'meaning'],
    ['reference', 'Source & notes', 'source'],
  ];
  return fields
    .map(
      ([key, title, flag]) =>
        '<details class="duaMore" ' +
        (s.options[flag] ? 'open' : '') +
        '><summary>' +
        title +
        ic('right') +
        '</summary><p>' +
        html(v[key]) +
        '</p></details>',
    )
    .join('');
}
function dhikr() {
  const a = dhikrs[period],
    v = a[pos],
    g = goalOf(v),
    c = countOf(v),
    full = c >= g;
  const sets = v.id === 76,
    pick = v.id === 92 && period === 0;
  const repeat = sets ? 'Three sets' : g === 1 ? 'Recite once' : 'Recite ' + g + ' times';
  const arabic = v.arabic
    .split('\n\n')
    .map(
      (x, i) =>
        (sets
          ? '<div class="qulLabel"><span>' + ['Al-Ikhlas', 'Al-Falaq', 'An-Nas'][i] + '</span></div>'
          : '') +
        '<div class="arabic ' +
        (x.length > 115 ? 'longText' : 'shortText') +
        '" lang="ar" dir="rtl">' +
        html(x) +
        '</div>',
    )
    .join('');
  const quietly = s.options.quietAd;
  const controls =
    '<div class="adTools">' +
    icon(
      'quiet',
      quietly ? 'contract' : 'expand',
      quietly ? 'Show reading details' : 'Focus on the Arabic',
    ) +
    btn('size', 'Aa', 'icon edge typeButton', 'Reading options') +
    '</div>';
  return (
    '<div class="remembrance ' +
    (quietly ? 'quiet' : '') +
    '">' +
    bar(
      'adhkar',
      periodName(period) + ' Adhkar',
      pos + 1 + ' of ' + a.length + ' · ' + html(v.duaId),
      controls,
    ) +
    '<div class="adStrip" aria-hidden="true">' +
    a
      .map(
        (z, i) =>
          '<i class="' +
          (i === pos ? 'here' : '') +
          '"><b style="width:' +
          100 * Math.min(1, countOf(z) / goalOf(z)) +
          '%"></b></i>',
      )
      .join('') +
    '</div>' +
    '<div class="scroll" id="reading"><article class="dhikr center">' +
    '<div class="dhikrTitle"><div class="reciteLabel">' +
    ic(period ? 'Isha' : 'Fajr') +
    repeat +
    '</div><h2>' +
    html(dhikrName(v)) +
    '</h2></div>' +
    (sets ? '<p class="fine setGuide">Read all three surahs, then count one set.</p>' : '') +
    (pick
      ? '<div class="chips adChoice">' +
        [10, 100]
          .map((m) =>
            btn(
              'target:' + m,
              m + ' times',
              'chip ' + (m === g ? 'on' : ''),
              '',
              'aria-pressed="' + (m === g) + '" ' + (m === 10 && c > 10 ? 'disabled' : ''),
            ),
          )
          .join('') +
        '</div>'
      : '') +
    '<div class="duaBody">' +
    arabic +
    '</div><div class="adDetails">' +
    dhikrText(v) +
    '</div>' +
    btn('copyDhikr', ic('copy') + 'Copy remembrance', 'link copyDua') +
    '</article></div>' +
    '<footer class="foot adFoot"><div class="spread adStep">' +
    btn('prevdhikr', ic('left') + 'Prev', 'link', 'Previous remembrance', pos ? '' : 'disabled') +
    btn('adhkar', ic('menu') + 'All ' + a.length, 'link', 'All remembrances') +
    btn(
      'forward',
      'Next' + ic('right'),
      'link',
      'Next remembrance',
      pos + 1 < a.length ? '' : 'disabled',
    ) +
    '</div>' +
    '<div class="flex counterRow"><div class="adRing" style="--percent:' +
    100 * Math.min(1, c / g) +
    '%" role="status" aria-live="polite" aria-atomic="true"><strong>' +
    c +
    '</strong><small>of ' +
    g +
    '</small></div>' +
    btn(
      full ? 'finishdhikr' : 'count',
      full
        ? (pos === a.length - 1 ? 'Finish' : 'Continue') + ic('arrow')
        : ic(g === 1 ? 'check' : 'plus') +
            (g === 1 ? 'Mark recited' : sets ? 'Count set' : 'Count recitation'),
      'primary adCount',
    ) +
    btn(
      'undo',
      ic('undo') + '<small>Undo</small>',
      'icon undo',
      'Undo last count',
      c ? '' : 'disabled',
    ) +
    '</div></footer></div>'
  );
}
let savedDhikrLine = null;
function readingPreferences() {
  const sample = html(dhikrs[0].find((x) => x.id === 91).arabic);
  function family(useAmiri) {
    const chosen = !!s.options.amiri === useAmiri;
    const name = useAmiri ? 'Amiri' : 'Noto Naskh Arabic';
    return btn(
      'font:' + (useAmiri ? 1 : 0),
      '<span class="spread"><strong>' +
        name +
        '</strong><span class="prayed ' +
        (chosen ? 'checked' : '') +
        '">' +
        (chosen ? ic('check') : '') +
        '</span></span>' +
        '<span class="arabic ' +
        (useAmiri ? 'showAmiri' : 'showNaskh') +
        '" dir="rtl" lang="ar">' +
        sample +
        '</span>',
      'fontChoice',
      name,
      'aria-pressed="' + chosen + '"',
    );
  }
  const option = (key, title, iconName) =>
    btn(
      'pref:' + key,
      glyph(iconName) + '<strong class="fill">' + title + '</strong>' + toggle(s.options[key]),
      'cell',
      '',
      'role="switch" aria-checked="' + !!s.options[key] + '"',
    );
  show(
    'Reading options',
    '<div class="spread typeHeading"><strong>Arabic text size</strong><span>' +
      s.size +
      ' px</span></div>' +
      '<div class="typeSizes">' +
      btn(
        'stepSize:' + Math.max(24, s.size - 2),
        ic('minus'),
        'icon',
        'Smaller text',
        s.size === 24 ? 'disabled' : '',
      ) +
      [26, 30, 36, 42]
        .map((v, i) =>
          btn(
            'setsize:' + v,
            ['S', 'M', 'L', 'XL'][i],
            'chip ' + (s.size === v ? 'on' : ''),
            v + ' pixels',
            'aria-pressed="' + (s.size === v) + '"',
          ),
        )
        .join('') +
      btn(
        'stepSize:' + Math.min(46, s.size + 2),
        ic('plus'),
        'icon',
        'Larger text',
        s.size === 46 ? 'disabled' : '',
      ) +
      '</div>' +
      '<div class="fonts" role="group" aria-label="Arabic typeface">' +
      family(true) +
      family(false) +
      '</div>' +
      '<h3 class="sub">Adhkar</h3><div class="panel list readingList">' +
      option('quietAd', 'Focus on the Arabic', 'expand') +
      option('latin', 'Show transliteration', 'translate') +
      option('meaning', 'Show English meaning', 'book') +
      option('source', 'Show references', 'info') +
      option('haptic', 'Vibrate on each count', 'beads') +
      '</div><div class="typeDone">' +
      btn('dismiss', 'Done', 'primary') +
      '</div>',
    'Adhkar & Quran text',
  );
}
function updateReadingOptions(op, args) {
  const scroll = modal.querySelector('.sheet')?.scrollTop || 0;
  const focus = document.activeElement?.dataset.act;
  const place = savedDhikrLine;
  if (!save(op, args)) return;
  render(true);
  if (place) restoreLine(place);
  readingPreferences();
  modal.querySelector('.sheet').scrollTop = scroll;
  if (focus) modal.querySelector('[data-act="' + focus + '"]')?.focus({ preventScroll: true });
}
// Find the word near the upper edge before reflow. A raw scroll offset
// drifts by several lines when large Arabic text wraps to a new width.
function rememberLine(scroller) {
  if (!scroller.scrollTop) return null;
  const edge = scroller.getBoundingClientRect().top;
  const nodes = Array.from(scroller.querySelectorAll('.duaBody .arabic'));
  const i = nodes.findIndex((el) => el.getBoundingClientRect().bottom >= edge + 22);
  if (i < 0) return { bottom: scroller.scrollHeight - scroller.scrollTop };
  const box = nodes[i].getBoundingClientRect();
  const off = box.top - edge;
  if (off >= 0) return { i, off };
  const y = edge + Math.min(35, box.bottom - edge - 1);
  const range = document.caretRangeFromPoint?.(box.left + box.width / 2, y);
  if (range && nodes[i].contains(range.startContainer) && range.startContainer.nodeType === 3)
    return { i, offset: range.startOffset, off: range.getBoundingClientRect().top - edge };
  return { i, ratio: off / box.height };
}
function restoreLine(place) {
  const el = $('reading');
  if (!el || !place) return;
  function align() {
    if (!el.isConnected) return;
    if (place.bottom != null) {
      el.scrollTop = el.scrollHeight - place.bottom;
      return;
    }
    const node = el.querySelectorAll('.duaBody .arabic')[place.i];
    if (!node) return;
    let rect = node.getBoundingClientRect();
    if (place.offset != null) {
      const range = document.createRange();
      range.setStart(node.firstChild, Math.min(node.textContent.length, place.offset));
      range.collapse(true);
      rect = range.getBoundingClientRect();
    }
    el.scrollTop += rect.top - el.getBoundingClientRect().top - (place.off ?? place.ratio * rect.height);
  }
  align();
  document.fonts?.ready.then(align);
}
function finishDhikr() {
  const a = dhikrs[period],
    left = a.length - recited(period);
  return show(
    left ? 'Your counts are saved' : 'Alhamdulillah',
    '<p class="muted">' +
      (left
        ? left + (left === 1 ? ' remembrance remains.' : ' remembrances remain.')
        : 'All ' + a.length + ' ' + periodName(period).toLowerCase() + ' remembrances are complete.') +
      '</p>' +
      (left ? btn('begin:' + period, 'Resume remaining ' + ic('right'), 'primary') : '') +
      btn('today', 'Back to Home', left ? 'secondary' : 'primary') +
      btn('adhkar', 'Review collection', 'link'),
    periodName(period) + ' Adhkar',
  );
}
function countAction(v, by) {
  if (view !== 'dhikr' || !v) return;
  const g = goalOf(v),
    wasFull = isRead(v);
  if (by === 1 && wasFull) return;
  if (!save('count', { day: s.day, period, id: v.id, total: g, by })) return resumeApp('');
  if (by > 0 && s.options.haptic) api('buzz');
  const c = countOf(v),
    full = c >= g;
  const ring = document.querySelector('.adRing');
  ring.style.setProperty('--percent', 100 * Math.min(1, c / g) + '%');
  ring.querySelector('strong').textContent = c;
  document.querySelector('.adStrip .here b').style.width = 100 * Math.min(1, c / g) + '%';
  document.querySelector('.undo').disabled = !c;
  const opt = document.querySelector('[data-act="target:10"]');
  if (opt) opt.disabled = c > 10;
  if (full !== wasFull) {
    const button = document.querySelector('.adCount');
    button.dataset.act = full ? 'finishdhikr' : 'count';
    button.innerHTML = full
      ? (pos === dhikrs[period].length - 1 ? 'Finish' : 'Continue') + ic('arrow')
      : ic(g === 1 ? 'check' : 'plus') +
        (g === 1 ? 'Mark recited' : v.id === 76 ? 'Count set' : 'Count recitation');
  }
  if (by === 1 && !full && v.id === 76) $('reading').scrollTop = 0;
}
