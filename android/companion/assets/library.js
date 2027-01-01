'use strict';
// The index follows the same 604 printed pages as the reader.
// Everything here is offline. The native bridge owns saved pages and notes.
const scLibrary = (function () {
  const namesAr =
    'الفاتحة البقرة آل_عمران النساء المائدة الأنعام الأعراف الأنفال التوبة يونس هود يوسف الرعد إبراهيم الحجر النحل الإسراء الكهف مريم طه الأنبياء الحج المؤمنون النور الفرقان الشعراء النمل القصص العنكبوت الروم لقمان السجدة الأحزاب سبأ فاطر يس الصافات ص الزمر غافر فصلت الشورى الزخرف الدخان الجاثية الأحقاف محمد الفتح الحجرات ق الذاريات الطور النجم القمر الرحمن الواقعة الحديد المجادلة الحشر الممتحنة الصف الجمعة المنافقون التغابن الطلاق التحريم الملك القلم الحاقة المعارج نوح الجن المزمل المدثر القيامة الإنسان المرسلات النبأ النازعات عبس التكوير الانفطار المطففين الانشقاق البروج الطارق الأعلى الغاشية الفجر البلد الشمس الليل الضحى الشرح التين العلق القدر البينة الزلزلة العاديات القارعة التكاثر العصر الهمزة الفيل قريش الماعون الكوثر الكافرون النصر المسد الإخلاص الفلق الناس'
      .split(' ')
      .map((n) => n.replace('_', ' '));
  const verseCounts = [
    7, 286, 200, 176, 120, 165, 206, 75, 129, 109, 123, 111, 43, 52, 99, 128, 111, 110, 98, 135, 112, 78,
    118, 64, 77, 227, 93, 88, 69, 60, 34, 30, 73, 54, 45, 83, 182, 88, 75, 85, 54, 53, 89, 59, 37, 35,
    38, 29, 18, 45, 60, 49, 62, 55, 78, 96, 29, 22, 24, 13, 14, 11, 11, 18, 12, 12, 30, 52, 52, 44, 28,
    28, 20, 56, 40, 31, 50, 40, 46, 42, 29, 19, 36, 25, 22, 17, 19, 26, 30, 20, 15, 21, 11, 8, 8, 19, 5,
    8, 8, 11, 11, 8, 3, 9, 5, 4, 7, 3, 6, 3, 5, 4, 5, 6,
  ];
  // Page, surah and first verse. Some Juz boundaries fall partway down a page.
  const starts = [
    [1, 1, 1],
    [22, 2, 142],
    [42, 2, 253],
    [62, 3, 93],
    [82, 4, 24],
    [102, 4, 148],
    [121, 5, 82],
    [142, 6, 111],
    [162, 7, 88],
    [182, 8, 41],
    [201, 9, 93],
    [222, 11, 6],
    [242, 12, 53],
    [262, 15, 1],
    [282, 17, 1],
    [302, 18, 75],
    [322, 21, 1],
    [342, 23, 1],
    [362, 25, 21],
    [382, 27, 56],
    [402, 29, 46],
    [422, 33, 31],
    [442, 36, 28],
    [462, 39, 32],
    [482, 41, 47],
    [502, 46, 1],
    [522, 51, 31],
    [542, 58, 1],
    [562, 67, 1],
    [582, 78, 1],
  ];
  const aliases = {
    1: 'Fatiha',
    3: 'Al Imran',
    20: 'Ta Ha',
    23: 'Muminun',
    24: 'Nur',
    29: 'Ankabut',
    30: 'Rum',
    36: 'Ya Sin',
    40: 'Mumin',
    51: 'Dhariyat',
    56: 'Waqiah',
    63: 'Munafiqun',
    71: 'Nuh',
    74: 'Mudathir',
    77: 'Mursalat',
    85: 'Buruj',
    92: 'Layl',
    94: 'Inshirah',
    101: 'Qariah',
    104: 'Humazah',
    106: 'Quraysh',
    107: 'Maun',
    108: 'Kauthar',
    109: 'Kafirun',
    111: 'Lahab',
  };
  const escapeHTML = (v) =>
    String(v)
      .replace(/&/g, '&amp;')
      .replace(/</g, '&lt;')
      .replace(/>/g, '&gt;')
      .replace(/"/g, '&quot;')
      .replace(/'/g, '&#39;');
  function key(value) {
    return value
      .toLowerCase()
      .normalize('NFKD')
      .replace(/[\u0300-\u036f\u0640\u064b-\u065f\u0670]/g, '')
      .replace(/[٠-٩]/g, (d) => d.charCodeAt(0) - 1632)
      .replace(/[۰-۹]/g, (d) => d.charCodeAt(0) - 1776)
      .replace(/ٱ/g, 'ا')
      .replace(/[^\da-z\u0621-\u064a]/g, '')
      .replace(/aa/g, 'a')
      .replace(/(ee|ii)/g, 'i')
      .replace(/(uu|oo)/g, 'u')
      .replace(/ة/g, 'ه');
  }
  const index = chapters.map(([title, page], i) => ({
    title,
    page,
    arabic: namesAr[i],
    keys: [title, namesAr[i], aliases[i + 1] || ''].map(key),
  }));
  const tabs = ['Surahs', 'Juz', 'Saved'];
  let tab = 0,
    query = '',
    restore = 0;
  const css = document.createElement('style');
  css.textContent =
    '.ql{padding:0 var(--unit) 24px;font-variant-numeric:tabular-nums}' +
    '.ql .head{padding-left:0;padding-right:0}.ql .head .eyebrow{margin:2px 0 5px}.ql .head .link{font-size:14px;gap:6px;padding:0 3px;align-self:flex-end}.ql .head .i{width:19px}' +
    '.ql-resume{position:relative;isolation:isolate;overflow:hidden;background:#10493f;color:#fffef3;text-align:left;width:100%;padding:16px 18px;border-radius:21px;gap:14px;font-weight:400}' +
    '.ql-resume .book{width:62px;height:77px}.ql-resume .eyebrow{color:#f1ce8b;font-size:10px;margin-bottom:4px}.ql-resume h3{font-size:24px;overflow-wrap:anywhere;margin:4px 0}.ql-resume .fine{color:#e1ece4;font-size:13px}' +
    '.ql-pattern{position:absolute;z-index:-1;inset:-13px 0 0 -21px;width:128px;color:#ffffff16}.ql-resume>.i{width:19px}' +
    '.ql-pin{background:var(--paper);position:sticky;z-index:1;top:0;padding:4px 0 7px}.ql-sections{display:flex;margin:5px 0 10px;border-bottom:1px solid var(--border)}' +
    '.ql-sections button{flex:1;font-size:14px;color:var(--muted);border-bottom:2px solid transparent;gap:5px}.ql-sections button[aria-pressed=true]{color:var(--active);border-color:var(--active)}' +
    '.ql-search{display:flex;gap:10px;align-items:center;color:var(--muted);background:var(--panel);border:1px solid var(--border);border-radius:15px;padding-left:14px;min-height:50px}.ql-search:focus-within{outline:2px solid var(--active)}' +
    '.ql-search input{font:16px "DM Sans",sans-serif;color:var(--ink);min-width:0;flex:1;border:0;outline:none;background:none;min-height:48px}.ql-search .i{width:20px}.ql-search .icon[hidden]{display:none}.ql-search .icon .i{width:17px}.ql-search input::-webkit-search-cancel-button{display:none}' +
    '.ql-label{font-weight:400;color:var(--muted);font-size:13px;margin:4px 0 8px}.ql-label:empty{display:none}' +
    '.ql-line{display:flex;align-items:center;gap:6px}.ql-line+.ql-line{border-top:1px solid var(--border)}.ql-item{width:100%;min-width:0;gap:14px;text-align:left;justify-content:flex-start;padding:13px 2px;min-height:73px;font-weight:400}.ql-item strong{font-size:16px;overflow-wrap:anywhere;display:block;margin-bottom:2px}' +
    '.ql-item .fine{font-size:13px}.ql-ar{font:25px/1.65 "Noto Naskh Arabic",serif;color:var(--active);text-align:right;flex-shrink:0}.ql-medal{width:40px;height:40px;position:relative;display:grid;place-items:center;flex-shrink:0;font-size:13px;color:var(--active);font-weight:bold}' +
    '.ql-medal svg{position:absolute;inset:0;width:100%;height:100%;color:var(--bronze)}.ql-medal b{position:relative}.ql-edit{color:var(--active)}' +
    '.ql-blank{margin:16px 0;padding:20px 12px;text-align:center}.ql-blank .muted{margin:8px auto 6px;max-width:310px}.ql-blank .glyph{margin:0 auto 14px}.ql-note textarea{resize:vertical;font:16px/1.5 "DM Sans",sans-serif;display:block;min-height:94px;width:100%;margin:8px 0;padding:11px 13px;border:1px solid var(--border);border-radius:14px;background:var(--panel);color:var(--ink)}' +
    '.ql-note textarea:focus{outline:2px solid var(--active)}.ql-note .cell{gap:10px}.ql-note .primary{margin-top:12px}.ql-note .link{padding:0 5px}.ql-jump .entry{width:100%;margin:10px auto 2px;font-variant-numeric:tabular-nums}' +
    '@media(max-width:360px){.ql-item{gap:10px}.ql-item strong{font-size:15px}.ql-ar{font-size:22px}.ql-resume{padding:14px;gap:11px}.ql-resume h3{font-size:21px}.ql-resume .book{width:48px;height:64px}.ql-resume .fine{font-size:12px}.ql .head .eyebrow{font-size:10px}.ql .head .link{font-size:13px}.ql-item .fine{font-size:12px}}';
  document.head.appendChild(css);
  const svg = (d) => '<svg class="i" aria-hidden="true" viewBox="0 0 24 24">' + d + '</svg>';
  const ribbon = (on) =>
    svg(
      '<path fill="' +
        (on ? 'currentColor' : 'none') +
        '" d="M6 4a1.5 1.5 0 0 1 1.5-1.5h9A1.5 1.5 0 0 1 18 4v17l-6-4-6 4Z"/>',
    );
  const magnifier = svg('<circle cx="10" cy="10" r="7"/><path d="m15 15 6 6"/>');
  function medal(n) {
    return (
      '<span class="ql-medal"><svg aria-hidden="true" viewBox="0 0 44 44"><path d="M22 1 28 7H37V16L43 22 37 28V37H28L22 43 16 37H7V28L1 22 7 16V7H16Z" fill="var(--panel)" stroke="currentColor" stroke-opacity=".6" stroke-width="1.2"/><circle cx="22" cy="22" r="13.6" fill="var(--pale)"/></svg><b>' +
      n +
      '</b></span>'
    );
  }
  function tools(page) {
    const on = !!s.bookmarks?.[page],
      hasNote = !!s.notes?.[page];
    return btn(
      'lib:edit' + page,
      ribbon(on || hasNote),
      'icon ql-edit',
      'Bookmark and notes for page ' +
        page +
        (on ? ' · bookmarked' : '') +
        (hasNote ? ' · has note' : ''),
    );
  }
  function resume() {
    const page = s.page,
      p = page;
    const cap = !page ? 'Reading complete' : 'Continue my reading';
    const title = page ? info[p][0] : 'Alhamdulillah';
    const detail = page ? 'Page ' + p + ' &nbsp;·&nbsp; ' + info[p][1] : 'Begin again';
    const go = !page ? 'restart' : 'continue';
    return btn(
      go,
      '<svg class="ql-pattern" viewBox="0 0 160 160" aria-hidden="true">' +
        [78, 61, 46].map((r) => rose(80, 80, r, 'currentColor')).join('') +
        '</svg>' +
        book() +
        '<div class="fill"><div class="eyebrow">' +
        cap +
        '</div><h3>' +
        title +
        '</h3><div class="fine">' +
        detail +
        '</div></div>' +
        ic('right'),
      'ql-resume',
    );
  }
  function saved() {
    return Object.keys(info)
      .map(Number)
      .filter((p) => s.bookmarks?.[p] || s.notes?.[p]);
  }
  function sections() {
    const n = saved().length + Object.keys(s.verses || {}).length;
    return (
      '<div class="ql-sections" role="group" aria-label="Browse Quran">' +
      tabs
        .map((name, i) =>
          btn(
            'lib:tab' + i,
            name + (i === 2 && n ? ' ' + n : ''),
            '',
            '',
            'aria-pressed="' + (i === tab) + '"',
          ),
        )
        .join('') +
      '</div>' +
      (tab === 0
        ? '<div class="ql-search">' +
          magnifier +
          '<input id="ql-query" type="search" dir="auto" enterkeyhint="search" aria-label="Search by surah name, ayah number or phrase" placeholder="Surah, ayah or phrase" value="' +
          escapeHTML(query) +
          '" autocomplete="off" maxlength="80">' +
          btn('lib:clear', ic('close'), 'icon', 'Clear search', query ? '' : 'hidden') +
          '</div>'
        : '')
    );
  }
  function row(page, leading, title, detail, ar, edit = false, chapter = 0) {
    const txt =
      leading +
      '<div class="fill"><strong>' +
      escapeHTML(title) +
      '</strong><p class="fine">' +
      detail +
      '</p></div>' +
      (ar ? '<span class="ql-ar" lang="ar" dir="rtl">' + ar + '</span>' : ic('right'));
    return (
      '<div class="ql-line">' +
      btn(chapter ? 'surah:' + chapter : 'browse:' + page, txt, 'ql-item') +
      (edit ? tools(page) : '') +
      '</div>'
    );
  }
  function matches(x, i, q) {
    if (!q) return true;
    return /^\d+$/.test(q) ? i + 1 === Number(q) : x.keys.some((k) => k.includes(q));
  }
  function results() {
    if (tab === 1)
      return starts
        .map(([page, n, v], i) =>
          row(
            page,
            medal(i + 1),
            'Juz ' + (i + 1),
            chapters[n - 1][0] + ' ' + n + ':' + v + ' &nbsp;·&nbsp; p. ' + page,
            namesAr[n - 1],
          ),
        )
        .join('');
    if (tab === 2) {
      const pages = saved();
      const savedAyahs = savedVerses();
      if (!pages.length && savedAyahs) return savedAyahs;
      if (!pages.length)
        return (
          '<div class="ql-blank"><div class="glyph">' +
          ribbon(false) +
          '</div><h3>Keep a page here</h3><p class="muted">Open any page and tap the bookmark to save it or write a private note.</p>' +
          btn('lib:tab0', 'Find a surah ' + ic('arrow'), 'link') +
          '</div>'
        );
      return (
        '<p class="ql-label">Bookmarks and notes on this phone</p>' +
        pages
          .map((p) =>
            row(
              p,
              '',
              'Page ' + p + ' · ' + info[p][0],
              info[p][1] + (s.notes?.[p] ? ' &nbsp;·&nbsp; Note' : ''),
              '',
              true,
            ),
          )
          .join('') +
        savedAyahs
      );
    }
    const q = key(query);
    const rows = index
      .map((x, i) =>
        matches(x, i, q)
          ? row(
              x.page,
              medal(i + 1),
              x.title,
              verseCounts[i] + ' ayahs &nbsp;·&nbsp; Page ' + x.page,
              x.arabic,
              false,
              i + 1,
            )
          : '',
      )
      .filter(Boolean);
    const search =
      query.trim().length > 1
        ? btn(
            'searchAyah',
            ic('search') + 'Search verses for “' + escapeHTML(query.trim()) + '”',
            'link scanText',
          )
        : '';
    return (
      search +
      (rows.length
        ? rows.join('')
        : '<div class="ql-blank"><h3>No matching surah</h3><p class="muted">Try an ayah reference such as 2:255, or a word in English or Arabic.</p>' +
          btn('lib:clear', 'Clear search', 'link') +
          '</div>')
    );
  }
  function panel() {
    if (restore) {
      const y = restore;
      restore = 0;
      requestAnimationFrame(() => {
        if ($('ql-list') && $('mainScroll')) $('mainScroll').scrollTop = y;
      });
    }
    return (
      '<div class="ql"><header class="head spread"><div class="fill"><div class="eyebrow">Madinah Mushaf · Hafs</div><h1>Quran</h1></div>' +
      btn(
        'lib:jump',
        svg(
          '<path d="M14 2H6a2 2 0 0 0-2 2v16a2 2 0 0 0 2 2h12a2 2 0 0 0 2-2V8Z M14 2V8H20M8 12H16M8 16H13"/>',
        ) + 'Go to page',
        'link',
      ) +
      '</header>' +
      resume() +
      freePanel() +
      '<div class="ql-pin" id="ql-pin">' +
      sections() +
      '</div><div id="ql-list">' +
      results() +
      '</div></div>'
    );
  }
  function refresh() {
    const list = $('ql-list'),
      pin = $('ql-pin'),
      scroll = $('mainScroll');
    if (!list || !pin || !scroll) return;
    const wasStuck = pin.getBoundingClientRect().top <= scroll.getBoundingClientRect().top + 1;
    list.innerHTML = results();
    if (wasStuck)
      scroll.scrollTop = Math.max(
        0,
        scroll.scrollTop + list.getBoundingClientRect().top - pin.getBoundingClientRect().bottom,
      );
  }
  function changeTab(n) {
    tab = n;
    $('ql-pin').innerHTML = sections();
    refresh();
    document.querySelector('.ql-sections button[aria-pressed=true]').focus({ preventScroll: true });
  }
  function jump() {
    show(
      'Go to page',
      '<div class="ql-jump"><p class="muted">Choose a page from 1 to 604. Your daily reading will stay in place.</p><input id="goPage" class="entry" type="number" min="1" max="604" step="1" inputmode="numeric" enterkeyhint="go" placeholder="1–604" aria-label="Mushaf page" required>' +
        btn('pageGo', 'Open page ' + ic('arrow'), 'primary') +
        '</div>',
      'Madinah Mushaf',
    );
    $('goPage').focus();
  }
  function bookmarkRow(page) {
    const on = !!s.bookmarks?.[page];
    return btn(
      'lib:toggle' + page,
      '<span class="glyph">' +
        ribbon(on) +
        '</span><strong class="fill">Bookmark page</strong>' +
        toggle(on),
      'cell',
      'Bookmark page ' + page,
      'role="switch" aria-checked="' + on + '"',
    );
  }
  function editor(page) {
    const text = s.notes?.[page] || '';
    show(
      'Page ' + page + ' · ' + info[page][0],
      '<div class="ql-note"><div id="ql-bookmark">' +
        bookmarkRow(page) +
        '</div>' +
        '<label for="ql-text"><strong>Personal note</strong></label><textarea id="ql-text" dir="auto" rows="4" spellcheck="false" autocomplete="off" maxlength="2000" placeholder="What would you like to remember?"></textarea>' +
        '<div class="spread"><span class="fine">Only on this phone</span><span id="ql-total" class="fine">' +
        text.length +
        ' / 2000</span></div>' +
        btn('lib:save' + page, ic('check') + 'Save note', 'primary', '', 'id="ql-save" disabled') +
        (text ? btn('lib:confirm' + page, 'Delete note', 'link') : '') +
        '</div>',
      'Bookmarks & notes',
    );
    $('ql-text').value = text;
  }
  function sync(page) {
    if ($('ql-list')) {
      $('ql-pin').innerHTML = sections();
      $('ql-list').innerHTML = results();
    } else if ($('screen')) {
      const tool = $('screen').querySelector('[data-act="lib:edit' + page + '"]');
      if (tool) tool.outerHTML = tools(page);
    }
  }
  function act(command) {
    if (command === 'jump') return jump();
    if (command === 'clear') {
      query = '';
      $('ql-query').value = '';
      $('ql-query').focus();
      document.querySelector('.ql-search button').hidden = true;
      refresh();
      return;
    }
    if (/^tab[0-2]$/.test(command)) return changeTab(+command.slice(-1));
    const m = /^(edit|toggle|confirm|save|delete)(\d{1,3})$/.exec(command);
    if (!m) return;
    const op = m[1],
      page = Number(m[2]);
    if (!info[page]) return;
    if (op === 'edit') return editor(page);
    if (op === 'toggle') {
      if (!save('bookmark', { page, on: !s.bookmarks?.[page] })) return;
      $('ql-bookmark').innerHTML = bookmarkRow(page);
      $('ql-bookmark').querySelector('button').focus({ preventScroll: true });
      sync(page);
      return;
    }
    if (op === 'confirm') {
      show(
        'Delete this note?',
        '<p class="muted">Your note on page ' +
          page +
          ' will be permanently removed. Your bookmark and reading progress will stay the same.</p>' +
          btn('lib:delete' + page, 'Delete note', 'primary') +
          btn('lib:edit' + page, 'Keep note', 'link'),
        'Personal note',
      );
      return;
    }
    const text = op === 'delete' ? '' : $('ql-text').value.trim();
    if (op === 'save' && !text) return;
    if (!save('note', { page, text })) return;
    dismiss();
    sync(page);
    flash(op === 'delete' ? 'Note deleted.' : 'Note saved on page ' + page + '.');
  }
  document.addEventListener('input', (e) => {
    const el = e.target;
    if (el.id === 'ql-query') {
      query = el.value;
      document.querySelector('.ql-search button').hidden = !query;
      refresh();
    }
    if (el.id === 'ql-text') {
      $('ql-total').textContent = el.value.length + ' / 2000';
      $('ql-save').disabled = !el.value.trim();
    }
  });
  document.addEventListener(
    'click',
    (e) => {
      if (
        $('ql-list') &&
        e.target.closest(
          '[data-act^="browse:"],[data-act^="surah:"],[data-act="freeLast"],[data-act="continue"],[data-act="pageGo"]',
        )
      )
        restore = $('mainScroll').scrollTop;
    },
    true,
  );
  document.addEventListener('keydown', (e) => {
    if (e.key !== 'Enter' || e.isComposing) return;
    if (e.target.id === 'goPage' && $('ql-list')) {
      e.preventDefault();
      action('pageGo');
    }
    if (e.target.id === 'ql-query') {
      e.preventDefault();
      const hits = document.querySelectorAll('.ql-item');
      if (hits.length === 1) hits[0].click();
      else if (hits.length === 0 && query.trim().length > 1) action('searchAyah');
      else e.target.blur();
    }
  });
  return { panel, act, tools };
})();
function library() {
  return scLibrary.panel();
}
function libraryAction(b) {
  return scLibrary.act(b);
}
function libraryTools(page) {
  return scLibrary.tools(page);
}
