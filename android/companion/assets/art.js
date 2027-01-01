'use strict';
// Shared visual assets for the main interface and Android drawable export.
const paths = {
  type: 'M3 6V4H15V6M9 4V20M6 20H12M14 12V10H22V12M18 10V20M15 20H21',
  offline: 'M5 4H19Q21 4 21 6V19Q21 21 19 21H5Q3 21 3 19V6Q3 4 5 4M7 12L10 15L17 8',
  contract: 'M3 9H9V3M15 3V9H21M21 15H15V21M9 21V15H3',
  expand: 'M3 9V3H9M15 3H21V9M21 15V21H15M9 21H3V15',
  menu: 'M4 6H20M4 12H20M4 18H20',
  copy: 'M9 8H20V21H9ZM15 5V3H4V16H6',
  search: 'M17 10A7 7 0 1 1 3 10A7 7 0 1 1 17 10M15 15L21 21',
  more: 'M5 12H5.2M12 12H12.2M19 12H19.2',
  play: 'M7 4L20 12L7 20Z',
  pause: 'M8 5V19M16 5V19',
  stop: 'M6 6H18V18H6Z',
  home: 'M3 10 12 3 21 10V20Q21 21 20 21H15V14H9V21H4Q3 21 3 20Z',
  book: 'M12 6Q7 3 2 5V19Q7 17 12 20Q17 17 22 19V5Q17 3 12 6V20M5 8L9 9M19 8L15 9',
  beads: 'M12 20Q4 20 4 11A8 8 0 1 1 20 11Q20 17 15 19M12 19V22M10 22H14',
  bell: 'M5 10A7 7 0 1 1 19 10V13L21 17H3L5 13ZM10 20Q12 23 14 20M12 2V3',
  settings:
    'M10 2H14L14.8 4.4 17 5.5 19.6 5 21.5 8.2 19.7 10.4V13.6L21.5 15.8 19.6 19 17 18.5 14.8 19.6 14 22H10L9.2 19.6 7 18.5 4.4 19 2.5 15.8 4.3 13.6V10.4L2.5 8.2 4.4 5 7 5.5 9.2 4.4Z M15.6 12A3.6 3.6 0 1 1 8.4 12 3.6 3.6 0 1 1 15.6 12',
  arrow: 'M4 12H20M13 5 20 12 13 19',
  right: 'M9 6 15 12 9 18',
  back: 'M20 12H4M11 5 4 12 11 19',
  left: 'M15 6 9 12 15 18',
  close: 'M5 5 19 19M19 5 5 19',
  Fajr: 'M2 18H22M6 21H18M6 15A6 6 0 0 1 18 15M12 2V6M3.5 7 6 9M20.5 7 18 9M2 14H3M21 14H22',
  Dhuhr:
    'M17 12A5 5 0 1 1 7 12A5 5 0 1 1 17 12M12 2V4M12 20V22M2 12H4M20 12H22M5 5 6.5 6.5M17.5 17.5 19 19M19 5 17.5 6.5M6.5 17.5 5 19',
  Asr: 'M8 12A5 5 0 1 1 17 10M12 1V3M4 4 6 6M19 4 18 5M2 10H4M5 20A3 3 0 0 1 5 14A5 5 0 0 1 14 13A3.7 3.7 0 1 1 16 20Z',
  Maghrib: 'M2 17H22M6 21H18M7 17A5 5 0 1 1 17 17M12 2V8M9 5 12 8 15 5M3 8 5 10M21 8 19 10',
  Isha: 'M20 16A9 9 0 0 1 9 3A9.4 9.4 0 1 0 20 16ZM17 3V9M14 6H20',
  check: 'M4 12 9 17 20 6',
  info: 'M22 12A10 10 0 1 1 2 12A10 10 0 1 1 22 12M12 11V16M12 7V7.5',
  plus: 'M4 12H20M12 4V20',
  minus: 'M4 12H20',
  undo: 'M4 10H15A6 6 0 0 1 15 22H12M10 4 4 10 10 16',
  zoom: 'M18 10.5A7.5 7.5 0 1 1 3 10.5 7.5 7.5 0 1 1 18 10.5M16 16 22 22M7 10.5H14M10.5 7V14',
  fit: 'M3 9H9V3M15 3V9H21M21 15H15V21M9 21V15H3',
  timer: 'M22 12A10 10 0 1 1 2 12A10 10 0 1 1 22 12M12 6V12L16 15',
};
function ic(n) {
  return (
    '<svg aria-hidden="true" class="i" viewBox="0 0 24 24">' +
    (n === 'beads'
      ? Array.from(
          { length: 13 },
          (_, i) =>
            '<circle cx="12" cy="3" r="1.48" transform="rotate(' +
            (i * 26 - 156) +
            ' 12 11)" stroke-width="1.26"/>',
        ).join('') + '<path d="M12 19v3M10 22h4"/>'
      : '<path d="' + paths[n] + '"/>') +
    '</svg>'
  );
}
function rose(x, y, r, color) {
  return (
    '<g transform="translate(' +
    x +
    ' ' +
    y +
    ') scale(' +
    r / 20 +
    ')" stroke="' +
    color +
    '" fill="none" stroke-width="1.5"><path d="M0 -20 6 -14 14 -14 14 -6 20 0 14 6 14 14 6 14 0 20 -6 14 -14 14 -14 6 -20 0 -14 -6 -14 -14 -6 -14Z"/><path d="M0 -14 4 -4 14 0 4 4 0 14 -4 4 -14 0 -4 -4Z M-10 -10 0 -6 10 -10 6 0 10 10 0 6 -10 10 -6 0Z"/><circle r="3" fill="' +
    color +
    '"/></g>'
  );
}
const brand =
  '<div class="brand"><svg aria-hidden="true" viewBox="21 21 66 62" fill="currentColor"><path d="M28 51C39 49 47 52 52 57L52 77C46 72 37 70 28 71ZM80 51C69 49 61 52 56 57L56 77C62 72 71 70 80 71Z M56 26A14 14 0 1 0 68 45A15 15 0 0 1 56 26Z M65 28L67 33 72 35 67 37 65 42 63 37 58 35 63 33Z"/></svg>Spiritual Companion</div>';
function book() {
  return (
    '<svg class="book" aria-hidden="true" viewBox="0 0 90 104"><defs><linearGradient id="cover" x2=".9" y2="1"><stop stop-color="#2e7261"/><stop offset=".57" stop-color="#125446"/><stop offset="1" stop-color="#0a3b32"/></linearGradient></defs><g transform="rotate(12 45 52)"><rect x="15" y="10" width="63" height="88" rx="5" fill="#0f382d" opacity=".12"/><rect x="12" y="8" width="63" height="86" rx="4" fill="#0d382c"/><rect x="14" y="9" width="60" height="83" rx="3" fill="#dfc387"/><path d="M18 89H74M18 91H73" stroke="#faf2d6"/><path d="M54 90V102L58 98 62 102V90" fill="#ab7037"/><rect x="11" y="5" width="65" height="83" rx="3" fill="url(#cover)"/><path d="M69 6V87M71 7V85" stroke="#104337"/><g fill="none" stroke="#e3c07b" stroke-width=".75"><rect x="15" y="9" width="50.5" height="75" rx="1"/><path d="M24 12H57Q57 18 63 18V75Q57 75 57 81H24Q24 75 18 75V18Q24 18 24 12Z"/><path d="M41 18Q44 29 55 35Q66 46 55 57Q44 63 41 75Q38 63 27 57Q16 46 27 35Q38 29 41 18Z"/><path d="M11 15H15M11 17H15M11 77H15M11 79H15M70 14H76M70 16H76M70 76H76M70 78H76"/></g>' +
    rose(41, 46, 15, '#f3d28b') +
    [
      [20, 14],
      [61, 14],
      [20, 79],
      [61, 79],
      [41, 26],
      [41, 66],
    ]
      .map((p) => rose(...p, 3, '#dfbc75'))
      .join('') +
    '</g></svg>'
  );
}
function mini(pm) {
  return (
    '<svg class="mini" aria-hidden="true" viewBox="0 0 68 68"><defs><clipPath id="m' +
    pm +
    '"><circle cx="34" cy="34" r="32"/></clipPath></defs><g clip-path="url(#m' +
    pm +
    ')"><path fill="' +
    (pm ? '#406069' : '#f4d59f') +
    '" d="M0 0H68V68H0Z"/>' +
    (pm
      ? '<path d="M36 11a14 14 0 1 0 14 21Q30 34 36 11" fill="#ffedbd"/><path d="M47 12v8m4-4h-8M18 22v4m2-2h-4" stroke="#fff2ce"/>'
      : '<circle cx="35" cy="32" r="20" fill="#ffe5a8"/><circle cx="35" cy="32" r="12" fill="#fffae7"/><path d="M11 22q4 0 5 3 1-4 5-5M46 14q3 1 4 3 2-3 5-3" stroke="#815c31" fill="none"/>') +
    '<path fill="' +
    (pm ? '#97abb3' : '#d5a163') +
    '" d="M0 32Q16 39 30 39T68 24V68H0Z"/><path fill="#749284" d="M0 30Q19 32 39 48T68 46V68H0Z"/><path fill="#345f57" d="M0 56Q35 55 50 43T68 39V68H0Z"/><path fill="#1a4741" d="M0 42Q15 46 25 53T68 57V68H0Z"/></g></svg>'
  );
}
// The mihrab window changes with the prayer day. All artwork is local.
function art(pm, phase = pm ? 4 : 0) {
  const [sky, haze, light, sun, hills, ridge, near, water, tower, wall] = [
    [
      '#52968c',
      '#e4bc80',
      '#f5d699',
      '#fff1bc',
      '#ac9772',
      '#628579',
      '#365f57',
      '#809e8c',
      '#193f3e',
      '#0c433e',
    ],
    [
      '#5caca6',
      '#92cdc3',
      '#c5ded0',
      '#fff3bf',
      '#7eb2a0',
      '#60998d',
      '#407971',
      '#88b6a4',
      '#194f4a',
      '#0b4743',
    ],
    [
      '#77a299',
      '#e8c67f',
      '#f5d68c',
      '#fff1bf',
      '#bd9763',
      '#7f926a',
      '#3a6a5d',
      '#9ca87e',
      '#1b4a43',
      '#104b42',
    ],
    [
      '#526b83',
      '#bf8378',
      '#ebb07e',
      '#ffdf99',
      '#987476',
      '#746e75',
      '#3d6864',
      '#8c8276',
      '#183d41',
      '#103e3d',
    ],
    [
      '#1e4056',
      '#365a6f',
      '#54778a',
      '#ffedbf',
      '#405f71',
      '#37596a',
      '#27505a',
      '#466772',
      '#122e3b',
      '#0b3737',
    ],
  ][phase];
  const arch =
    'M193 260V144C193 105 211 91 238 76Q273 57 296 31Q319 57 354 76C381 91 399 105 399 144V260Z';
  const stars = Array.from(
    { length: 56 },
    (_, i) =>
      '<circle cx="' +
      (194 + ((i * 73) % 207)) +
      '" cy="' +
      (38 + ((i * 37) % 94)) +
      '" r="' +
      (0.32 + (i % 3) * 0.26) +
      '" fill="#fff4d2" opacity="' +
      (0.35 + (i % 5) * 0.13) +
      '"/>',
  ).join('');
  const frames = [1.18, 1.1, 1.065, 1.025]
    .map(
      (k, i) =>
        '<path d="' +
        arch +
        '" transform="translate(296 147) scale(' +
        k +
        ') translate(-296 -147)" stroke="#f1d298" stroke-width="' +
        (i === 2 ? 1.6 : 0.85) +
        '" opacity="' +
        [0.17, 0.55, 0.84, 0.6][i] +
        '"/>',
    )
    .join('');
  function towerAt(x, y, k) {
    return (
      '<g transform="translate(' +
      x +
      ' ' +
      y +
      ') scale(' +
      k +
      ')" fill="' +
      tower +
      '">' +
      '<path d="M0 1V14" stroke="' +
      tower +
      '" stroke-width="1.1"/><circle cy="8" r="1.6"/>' +
      '<path d="M0 10L-3 21V32H-5L-4 36V50H-7L-5 55V69H-8L-6 75L-7 120H7L6 75H8V69H5V55L7 50H4V36L5 32H3V21Z"/>' +
      '<path d="M-5 32H5M-7 50H7M-8 69H8" stroke="' +
      tower +
      '" stroke-width="2"/>' +
      '<path d="M-1 23V29M1 23V29M-2 39V45M1 39V45M-3 59V65M0 59V65M3 59V65" stroke="#f1cc85" stroke-width="1"/>' +
      '<path d="M-5 78L-6 100H-3V78Z" fill="#fff" opacity=".08"/></g>'
    );
  }
  function cypress(x, y, k) {
    return (
      '<path transform="translate(' +
      x +
      ' ' +
      y +
      ') scale(' +
      k +
      ')" fill="' +
      tower +
      '" d="M0 0C-9 23 -7 31 -1 34V42H1V34C8 31 6 17 0 0Z"/>'
    );
  }
  function dome(x, y, k) {
    return (
      '<g transform="translate(' +
      x +
      ' ' +
      y +
      ') scale(' +
      k +
      ')" fill="' +
      tower +
      '"><path d="M-24 0C-24 -17 -11 -15 0 -28C11 -15 24 -17 24 0Z M-22 2H22V13H-22ZM-25 15H25V40H-25Z"/>' +
      '<path d="M0 -38V-25" stroke="' +
      tower +
      '" stroke-width="1.1"/><circle cy="-31" r="1.8"/><path d="M-1 -42A4 4 0 1 0 4 -38Q-2 -38 -1 -42"/>' +
      '<path d="M-20 -1Q-22 -13 0 -24Q-14 -12 -15 -1Z" fill="#f8d18c" opacity=".3"/><path d="M-10 -1Q-9 -17 0 -24Q-6 -12 -6 -1Z" fill="#ffecb0" opacity=".14"/>' +
      Array.from(
        { length: 7 },
        (_, i) => '<path d="M' + (i * 5.6 - 18) + ' 10v-4q1.5-4 3 0v4Z" fill="#f6cb82"/>',
      ).join('') +
      '</g>'
    );
  }
  const terraces = Array.from(
    { length: 15 },
    (_, i) =>
      '<path d="M' +
      (271 + 9 * i) +
      ' 187v-8q2.6-8 5.2 0v8Z" fill="' +
      (i % 3 ? '#e9b86e' : '#ffe3a1') +
      '"/>',
  ).join('');
  const waterlines = Array.from(
    { length: 16 },
    (_, i) =>
      '<path d="M' +
      (232 + ((17 * i) % 31)) +
      ' ' +
      (181 + i * 1.65) +
      'h' +
      (8 + ((13 * i) % 26)) +
      '" stroke="' +
      sun +
      '" opacity="' +
      (0.3 + 0.13 * (i % 4)) +
      '"/>',
  ).join('');
  return (
    '<svg class="art" aria-hidden="true" viewBox="0 0 400 244" preserveAspectRatio="xMaxYMax slice"><defs><clipPath id="window"><path d="' +
    arch +
    '"/></clipPath></defs>' +
    '<rect width="400" height="244" fill="' +
    wall +
    '"/>' +
    '<g fill="none">' +
    frames +
    '</g><g opacity=".12">' +
    rose(163, 213, 41, '#fce3ae') +
    rose(183, 67, 20, '#fce3ae') +
    rose(230, 25, 27, '#fce3ae') +
    '</g>' +
    '<g clip-path="url(#window)"><rect width="400" height="244" fill="' +
    sky +
    '"/>' +
    (pm || !phase ? stars : '') +
    '<path d="M186 117Q239 74 290 91T405 72V224H186Z" fill="' +
    haze +
    '" opacity=".5"/>' +
    '<path d="M186 120Q225 97 285 111T405 89V201H186Z" fill="' +
    haze +
    '"/>' +
    '<path d="M186 143Q221 115 288 124T405 110V204H186Z" fill="' +
    light +
    '"/>' +
    '<g fill="none" stroke="' +
    sun +
    '" stroke-width=".65" opacity=".61"><circle cx="259" cy="126" r="41"/><circle cx="259" cy="126" r="47"/></g>' +
    (pm
      ? '<path d="M263 91A24 24 0 1 0 279 130Q253 127 263 91Z" fill="' +
        sun +
        '"/><path d="M283 90L284.5 96 290 97 284.5 99 283 105 281 99 276 97 281 96Z" fill="' +
        sun +
        '"/>'
      : '<circle cx="259" cy="128" r="33" fill="' +
        sun +
        '" opacity=".38"/><circle cx="259" cy="128" r="24" fill="' +
        sun +
        '"/>' +
        '<path d="M209 108q5-1 8 3 2-5 7-5M222 97q4-1 7 3 1-5 7-5M229 115q4-1 6 2 2-4 6-4" fill="none" stroke="#19423f" stroke-width="1.4" stroke-linecap="round"/>') +
    '<path d="M171 121L201 131 216 135 228 132 249 143 267 140 304 122 342 139 367 127 398 116 410 117V240H171Z" fill="' +
    hills +
    '"/>' +
    '<path d="M179 133Q220 148 247 151T307 141L361 139 411 121V242H179Z" fill="' +
    ridge +
    '"/>' +
    '<path d="M182 147Q212 145 242 158T287 160Q330 136 400 148V220H182Z" fill="' +
    near +
    '"/>' +
    '<path d="M184 170H402V235H184Z" fill="' +
    water +
    '"/>' +
    waterlines +
    towerAt(295, 76, 0.98) +
    towerAt(372, 68, 1.08) +
    towerAt(271, 113, 0.61) +
    dome(334, 149, 1.12) +
    dome(303, 161, 0.54) +
    dome(367, 161, 0.58) +
    '<path d="M267 169H406V200H267ZM305 165H363V182H305Z" fill="' +
    tower +
    '"/>' +
    terraces +
    cypress(201, 140, 1.25) +
    cypress(211, 154, 0.82) +
    cypress(222, 166, 0.7) +
    cypress(281, 157, 0.92) +
    cypress(391, 129, 1.55) +
    '<path d="M167 171Q219 181 250 202T315 196Q359 199 404 173V246H167Z" fill="' +
    tower +
    '"/>' +
    '<path d="M162 196Q217 183 263 210T421 196V266H162Z" fill="' +
    wall +
    '"/></g>' +
    '<path fill="none" d="' +
    arch +
    '" stroke="#efcd89" stroke-width="1.4"/></svg>'
  );
}

Object.assign(paths, {
  mosque:
    'M2 21H22M4 20V8M20 20V8M2.5 8H5.5L4 4ZM18.5 8H21.5L20 4ZM7 20V13H17V20M7 13C5 9 10 8 12 5C14 8 19 9 17 13M10.5 21V17Q12 14 13.5 17V21M12 3V5',
  calendar:
    'M4 5H20Q21 5 21 7V19Q21 21 19 21H5Q3 21 3 19V7Q3 5 4 5M7 2V7M17 2V7M3 10H21M8 14H9M12 14H13M16 14H17M8 17H9M12 17H13',
  compass: 'M22 12A10 10 0 1 1 2 12A10 10 0 1 1 22 12M7 17 10 10 17 7 14 14Z M10 10 14 14',
  locate:
    'M20 12A8 8 0 1 1 4 12A8 8 0 1 1 20 12M12 1V4M1 12H4M12 20V23M20 12H23M15 12A3 3 0 1 1 9 12A3 3 0 1 1 15 12',
  stats: 'M3 21H21M6 16V11M12 16V4M18 16V8',
  translate: 'M3 5H15M9 2V5M5 9Q7 13 12 15M13 5Q12 13 3 17M12 21 17 9 22 21M14 17H20',
});
