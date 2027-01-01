'use strict';
let chapterFocus = 0,
  failedPrint = false,
  bookState = {},
  bookTimer,
  verseFocus = '',
  loadedPage = 0;
function bookStatus() {
  const b = api('pageStatus');
  return typeof b.ready === 'boolean'
    ? b
    : { ready: true, available: true, busy: false, progress: 604, issue: '' };
}
function bookLabel(b) {
  if (b.busy)
    return (
      (b.checking ? 'Checking' : b.repair ? 'Repairing' : 'Saving') +
      ' pages · ' +
      b.progress +
      ' of 604'
    );
  if (b.repair) return 'Printed pages need repair';
  return b.ready
    ? '604 printed pages saved'
    : b.available
      ? 'Reading from the Test app'
      : 'Arabic text ready · Add printed pages';
}
function refreshBook() {
  clearTimeout(bookTimer);
  bookState = bookStatus();
  if ($('bookLabel')) $('bookLabel').textContent = bookLabel(bookState);
  if ($('bookDetails')) $('bookDetails').innerHTML = bookContents(bookState);
  if (bookState.busy) bookTimer = setTimeout(refreshBook, 1300);
}
function bookContents(b) {
  const desc = b.busy
    ? 'Keep the app open while the pages are checked. You can continue reading.'
    : b.repair
      ? 'Use the original Test APK to repair only the affected pages. Your reading history stays in place.'
      : b.ready
        ? b.verified
          ? 'All 604 files passed the check. The printed Mushaf is ready offline.'
          : 'The framed Madinah pages open offline. Check all 604 files before removing a previous copy.'
        : b.available
          ? 'Printed pages are available from the Test app. Keep it installed until all 604 pages have been saved.'
          : 'Arabic text, translation and tafsir are ready offline. For printed pages, choose the original Spiritual Companion · Test APK in Downloads or WhatsApp Documents.';
  const action = b.busy
    ? ''
    : b.ready
      ? btn('checkPages', ic('check') + 'Check saved pages', 'primary') +
        note('The check runs on this phone and uses no mobile data.')
      : btn(
          'importBook',
          b.repair ? 'Repair from original APK' : 'Choose original APK',
          'primary',
        ) +
        note(
          b.repair
            ? 'Only damaged or missing files are replaced.'
            : 'Allow 200 MB of free storage. No installation or mobile data needed.',
        );
  return (
    '<div class="panel"><h3>' +
    bookLabel(b) +
    '</h3><p class="muted">' +
    desc +
    '</p>' +
    (b.busy
      ? '<div class="smallTrack"><i style="width:' + (100 * b.progress) / 604 + '%"></i></div>'
      : '') +
    '</div>' +
    (b.issue ? note(html(b.issue)) : '') +
    action +
    btn('dismiss', 'Close', 'secondary')
  );
}
function bookSheet() {
  refreshBook();
  show(
    'Madinah Mushaf',
    '<div id="bookDetails">' + bookContents(bookState) + '</div>',
    'Offline reading',
  );
}
function openMain(forPrayer, notification = false) {
  if (!s.page) return action('restart');
  if (notification) origin = 'today';
  else if (view !== 'reader') origin = view === 'success' ? 'today' : view;
  mode = forPrayer && !done() ? 'routine' : 'continue';
  num = s.page;
  session = s.slot;
  chapterFocus = 0;
  failedPrint = false;
  verseFocus = '';
  view = 'reader';
  render();
}
function hasChapter(p, c) {
  return !!meanings[p]?.some(([ref]) => +ref.split(':')[0] === c);
}
function openFree(p, chapter = 0, focus = '') {
  if (!info[p]) return;
  if (view !== 'reader') origin = view;
  const belongs = chapter && hasChapter(p, chapter) ? chapter : 0;
  if (!save('browse', { chapter: belongs, page: p })) return;
  chapterFocus = belongs;
  mode = 'browse';
  num = p;
  failedPrint = false;
  verseFocus = focus;
  view = 'reader';
  render();
}
function openChapter(c) {
  const entry = chapters[c - 1];
  if (!entry) return;
  const p = entry[1],
    saved = s.places[c];
  if (saved && saved !== p && hasChapter(saved, c)) {
    return show(
      entry[0],
      '<p class="muted">Your main reading stays ' +
        (s.page ? 'on page ' + s.page : 'complete') +
        '.</p>' +
        btn('resumeChapter:' + c, 'Continue on page ' + saved, 'primary') +
        btn('newChapter:' + c, 'From the beginning · Page ' + p, 'secondary'),
      'Free reading',
    );
  }
  return openFree(p, c);
}
function savedChapters() {
  return chapters.map((_, i) => i + 1).filter((i) => s.places[i] && hasChapter(s.places[i], i));
}
function chapterPlaces() {
  const entries = savedChapters()
    .map((i) => {
      const p = s.places[i],
        title = html(chapters[i - 1][0]);
      return cell(
        'resumeChapter:' + i,
        'book',
        title,
        'Page ' + p + (i === s.places.chapter && p === s.places.page ? ' · Last opened' : ''),
      );
    })
    .join('');
  show(
    'Reading places',
    '<p class="muted">Each surah remembers its own page. Opening one keeps your main reading separate.</p>' +
      '<div class="panel list">' +
      entries +
      '</div>' +
      btn('dismiss', 'Close', 'secondary'),
    'Free reading',
  );
}
function freePanel() {
  const p = s.places.page,
    c = hasChapter(p, s.places.chapter) ? s.places.chapter : 0;
  const name = c ? chapters[c - 1][0] : p ? info[p][0] : '';
  const freely = p
    ? btn(
        'freeLast',
        glyph('book') +
          '<span class="fill"><strong>' +
          html(name) +
          '</strong><span class="fine">Continue on page ' +
          p +
          '</span></span>' +
          ic('right'),
        'freeRecent',
      )
    : '';
  const count = savedChapters().length;
  const places =
    count > (c ? 1 : 0)
      ? btn('places', 'All reading places (' + count + ') ' + ic('right'), 'link placeLink')
      : '';
  return (
    '<div class="freeHead"><div class="spread"><h3>Free reading</h3>' +
    btn('surah:18', ic('Isha') + 'Al-Kahf', 'link') +
    '</div><p class="fine">Choose any surah. ' +
    (s.page
      ? 'Your main place stays on page ' + s.page + '.'
      : 'Your completed reading stays saved.') +
    '</p>' +
    freely +
    places +
    '</div>'
  );
}
function focusedChapter() {
  return chapterFocus || Number(meanings[num][0][0].split(':')[0]);
}
function pageReadings() {
  return chapterFocus
    ? meanings[num].filter(([key]) => +key.split(':')[0] === chapterFocus)
    : meanings[num];
}
// A focused surah can omit verses on a shared page in text mode.
// The printed image always shows every verse on the page.
function partialReading(text) {
  return (
    text && mode === 'browse' && !!chapterFocus && pageReadings().length !== meanings[num].length
  );
}
function arabicPage() {
  return (
    '<div class="scroll verseScroll" id="frame">' +
    (!bookState.available || failedPrint
      ? btn('printed', ic('book') + 'Add printed pages', 'link printHint')
      : '') +
    '<article class="textPage">' +
    pageReadings()
      .map(([ref, en]) => {
        const [ch, verse] = ref.split(':').map(Number);
        const caption = verse === 1 ? '<h3>' + html(chapters[ch - 1][0]) + '</h3>' : '';
        const pinned = Object.prototype.hasOwnProperty.call(s.verses, ref);
        return (
          caption +
          '<section id="verse-' +
          ref +
          '" class="verseBlock"><div class="spread"><strong>' +
          ref +
          '</strong>' +
          btn(
            'verse:' + ref,
            ic(pinned ? 'check' : 'plus') + (pinned ? 'Saved' : 'Save verse'),
            'link',
          ) +
          '</div><p class="arabic" dir="rtl" lang="ar" style="font-size:' +
          s.size +
          'px">' +
          html(uthmani[ref]) +
          '</p>' +
          (s.options.showEnglish ? '<p class="enVerse">' + html(en) + '</p>' : '') +
          (s.options.showTafsir
            ? '<p class="arabic tafsir" dir="rtl" lang="ar">' + html(tafsir[ref]) + '</p>'
            : '') +
          '</section>'
        );
      })
      .join('') +
    '</article></div>'
  );
}
function reader() {
  const daily = mode === 'routine',
    free = mode === 'browse',
    ref = info[num],
    prev = info[num - 1],
    nextPage = info[num + 1];
  const usePrint = bookState.available && !failedPrint && !s.options.textReader && !verseFocus;
  const cap =
    (daily
      ? s.configured
        ? 'After ' + now()
        : 'Daily reading'
      : free
        ? 'Free reading'
        : 'My reading') +
    ' · Page ' +
    num;
  const title = chapterFocus ? chapters[chapterFocus - 1][0] : ref[0];
  const endTools =
    '<div class="readerTools">' +
    libraryTools(num) +
    (usePrint
      ? icon('zoom', 'expand', 'Full-screen reading')
      : btn('size', 'Aa', 'icon', 'Reading options')) +
    icon('readMenu', 'menu', 'Reading tools', 'edge') +
    '</div>';
  let sheet = usePrint
    ? '<div class="pageFrame ' +
      (num <= 2 ? 'first' : '') +
      '" id="frame" tabindex="0" role="region" aria-label="Printed page. Tap for Focus, pinch to zoom, drag to move."><div class="printStage"><img draggable="false" id="folio" data-act="zoom" alt="Madinah Mushaf, page ' +
      num +
      ', ' +
      html(ref[0]) +
      ', ' +
      html(ref[1]) +
      '"></div></div>'
    : arabicPage();
  const saved = s.page ? 'Page ' + s.page + ' stays saved' : 'Mushaf complete';
  let line = free
    ? num === 293 && usePrint
      ? 'Al-Kahf starts below Al-Israa · ' + saved
      : (!usePrint && chapterFocus ? chapters[chapterFocus - 1][0] : ref[1]) + ' · ' + saved
    : daily
      ? 'Page ' + num + ' of 604 &nbsp;·&nbsp; ' + ref[1]
      : 'Main reading · ' + ref[1];
  const button = btn(
    daily ? 'mark' : 'advance',
    ic('check') + (daily ? 'Mark page ' + num + ' as read' : 'Finish page ' + num),
    'primary',
    '',
    'id="mark" ' + (usePrint ? 'disabled' : ''),
  );
  const nav =
    '<div class="flex freeNav">' +
    (prev ? btn('turn:' + (num - 1), ic('left') + 'Page ' + (num - 1), 'secondary') : '') +
    btn('leave', 'Close', 'secondary') +
    (nextPage ? btn('turn:' + (num + 1), 'Page ' + (num + 1) + ic('right'), 'secondary') : '') +
    '</div>';
  const partial = partialReading(!usePrint);
  const dual =
    free && s.page === num
      ? btn(
          partial ? 'continue' : 'countMain',
          partial ? 'Read the full page in my main reading' : 'Count this page in my main reading',
          'link inMain',
          '',
          'id="mark" ' + (usePrint ? 'disabled' : ''),
        )
      : '';
  const alt =
    daily && s.configured
      ? btn(
          'outside',
          'Read outside salah',
          'link inMain',
          '',
          'id="extraRead" ' + (usePrint ? 'disabled' : ''),
        )
      : !daily && !free && !done()
        ? btn('forSalah', 'Read after ' + (s.configured ? now() : 'salah'), 'link inMain')
        : '';
  return (
    '<div class="reader">' +
    bar('leave', html(title), cap, endTools) +
    sheet +
    '<footer class="foot center">' +
    (usePrint ? zoomControls() : '') +
    '<p class="fine ' +
    (usePrint ? 'printMeta' : '') +
    '">' +
    line +
    '</p>' +
    (free ? nav + dual : button + alt) +
    '</footer></div>'
  );
}
// Search, tafsir and the reader share one local script. Only the latest
// request may update the same screen and dialog that started it.
let pendingText = null;
function withText(fn) {
  if (typeof uthmani !== 'undefined') return fn();
  const busy = !!pendingText,
    screen = screenEl.firstElementChild,
    dialog = modal.firstElementChild,
    from = view,
    page = num;
  pendingText = (ready) => {
    if (
      view !== from ||
      num !== page ||
      screen !== screenEl.firstElementChild ||
      dialog !== modal.firstElementChild
    )
      return;
    if (ready) return fn();
    if ($('openingText')) {
      $('openingText').innerHTML =
        '<p>The saved Arabic text could not open.</p>' + btn('retryText', 'Try again', 'secondary');
    } else flash('The saved text could not open. Please try again.');
  };
  if (busy) return;
  const file = document.createElement('script');
  file.src = 'study.js';
  file.onload = file.onerror = () => {
    const finish = pendingText;
    pendingText = null;
    file.remove();
    finish(typeof uthmani !== 'undefined' && typeof tafsir !== 'undefined');
  };
  document.head.appendChild(file);
}
function visiblePassage() {
  const el = $('frame');
  if (!el || !el.classList.contains('verseScroll')) return null;
  const edge = el.getBoundingClientRect().top;
  const verse = Array.from(el.querySelectorAll('.verseBlock')).find(
    (v) => v.getBoundingClientRect().bottom > edge + 12,
  );
  if (!verse) return null;
  const r = verse.getBoundingClientRect();
  return { id: verse.id, offset: r.top - edge, extent: r.height };
}
function renderReader(keep, top, previousPrint, passage) {
  loadedPage = 0;
  refreshBook();
  if (
    (verseFocus || s.options.textReader || !bookState.available || failedPrint) &&
    typeof uthmani === 'undefined'
  ) {
    screenEl.innerHTML =
      bar('leave', 'Quran', 'Page ' + num) +
      '<div id="openingText" class="pad center muted">Opening the Arabic text…</div>';
    return withText(() => renderReader(false, 0));
  }
  screenEl.innerHTML = reader();
  const img = $('folio'),
    frame = $('frame');
  if (!img) {
    loadedPage = num;
    const ref = verseFocus;
    if (keep && passage && $(passage.id)) {
      const v = $(passage.id).getBoundingClientRect();
      const shift =
        passage.offset < 0 ? (passage.offset * v.height) / passage.extent : passage.offset;
      frame.scrollTop = v.top - frame.getBoundingClientRect().top - shift;
    } else if (keep) frame.scrollTop = top;
    else if (ref && $('verse-' + ref)) $('verse-' + ref).scrollIntoView({ block: 'start' });
    return;
  }
  const pageControls = screenEl.querySelectorAll('.lensBar button,.readerTools [data-act="zoom"]');
  pageControls.forEach((b) => (b.disabled = true));
  img.onload = () => {
    if ($('folio') !== img) return;
    loadedPage = num;
    pageControls.forEach((b) => (b.disabled = false));
    attachPrintedView(frame, img, num, previousPrint);
    if ($('mark')) $('mark').disabled = false;
    if ($('extraRead')) $('extraRead').disabled = false;
  };
  img.onerror = () => {
    if ($('folio') !== img) return;
    failedPrint = true;
    render();
    flash('The printed page could not open. Showing the Arabic text.');
  };
  img.src = photos[num];
}
function readerMenu() {
  const text = !$('folio');
  const partial = partialReading(text);
  return show(
    'Reading tools',
    '<div class="panel list">' +
      cell(
        'readerMode',
        'book',
        text ? 'Printed Mushaf' : 'Read by ayah',
        text ? 'View the framed Madinah page' : 'Arabic, English, tafsir and verse notes',
      ) +
      cell('meaning', 'translate', 'English translation', 'Saheeh International') +
      cell('tafsir', 'book', 'Arabic tafsir', 'Al-Muyassar') +
      cell('listen', 'play', 'Listen to a surah', 'Streaming uses data') +
      cell('readPrefs', 'settings', 'Reading preferences', 'Text, translation and Arabic size') +
      cell('printed', 'book', 'Offline pages', bookLabel(bookState)) +
      (mode === 'browse' && s.page === num
        ? cell(
            partial ? 'continue' : 'countMain',
            partial ? 'book' : 'check',
            partial ? 'Read the full page' : 'Count in my main reading',
            partial
              ? 'This page includes another surah'
              : 'Moves your saved place to the next page',
          )
        : '') +
      (mode === 'continue' && !done()
        ? cell('routine', 'mosque', 'Read after salah', 'Count this page for a prayer')
        : '') +
      '</div>',
    'Page ' + num + ' · ' + html(info[num][0]),
  );
}
function changeReaderMode() {
  if (!$('folio') && (!bookState.available || failedPrint)) return bookSheet();
  verseFocus = '';
  if (preference({ textReader: !!$('folio') })) render();
}
function readerOptions() {
  show(
    'Reading preferences',
    printPreferences() +
      '<h3 class="sub">Read by ayah</h3><div class="panel list">' +
      cell(
        'switchRead:showEnglish',
        'translate',
        'English translation',
        'Under each ayah',
        toggle(s.options.showEnglish),
      ) +
      cell(
        'switchRead:showTafsir',
        'book',
        'Arabic tafsir',
        'Under each ayah',
        toggle(s.options.showTafsir),
      ) +
      cell('size', 'book', 'Arabic typography', s.size + ' px') +
      '</div>' +
      btn('asText', 'Open text view', 'primary'),
    'Quran',
  );
}
function verseEdit(ref) {
  if (!uthmani[ref]) return;
  const saved = Object.prototype.hasOwnProperty.call(s.verses, ref);
  show(
    'Ayah ' + ref,
    '<div class="ql-note"><p dir="rtl" lang="ar" class="arabic">' +
      html(uthmani[ref]) +
      '</p><label for="verseNote"><strong>Personal note</strong> · optional</label><textarea id="verseNote" dir="auto" rows="3" maxlength="1500"></textarea>' +
      btn('saveVerse:' + ref, ic('check') + 'Save verse', 'primary') +
      (saved ? btn('deleteVerse:' + ref, 'Remove saved verse', 'link') : '') +
      '</div>',
    'Quran · ' + html(chapters[+ref.split(':')[0] - 1][0]),
  );
  $('verseNote').value = s.verses[ref] || '';
}
function pageForVerse(ref) {
  return Object.keys(meanings)
    .map(Number)
    .find((n) => meanings[n].some(([k]) => k === ref));
}
function savedVerses() {
  const refs = Object.keys(s.verses);
  if (!refs.length) return '';
  return (
    '<h3 class="sub">Saved ayahs</h3><div class="panel list">' +
    refs
      .map((ref) =>
        cell(
          'goVerse:' + ref,
          'book',
          html(chapters[+ref.split(':')[0] - 1][0]) + ' ' + ref,
          html(s.verses[ref]?.slice(0, 80) || 'View verse'),
        ),
      )
      .join('') +
    '</div>'
  );
}
function advanceMain() {
  if (view !== 'reader' || loadedPage !== num || num !== s.page) return;
  if (partialReading(!$('folio'))) return openMain(false);
  if (!save('advance', { page: num })) return;
  lastPage = num;
  lastPrayer = -1;
  lastTicket = s.undoTicket;
  session = null;
  view = 'success';
  render();
}

let lastPrayer = 0,
  lastPage = 0,
  lastTicket = '';
function switchPurpose(forPrayer) {
  if (view !== 'reader' || mode === 'browse' || num !== s.page || loadedPage !== num) return;
  if (forPrayer && done()) return;
  mode = forPrayer ? 'routine' : 'continue';
  session = s.slot;
  render(true);
  flash(
    forPrayer
      ? 'This page will count after salah.'
      : 'Finish this page to move your main place without a prayer mark.',
  );
}
function askUndo() {
  if (view !== 'success' || !lastTicket) return;
  show(
    'Return to page ' + lastPage + '?',
    '<p class="muted">Only this last reading will be removed. Your prayer marks, free reading and Adhkar will stay saved.</p>' +
      btn('confirmUndo', ic('undo') + 'Undo this reading', 'primary') +
      btn('dismiss', 'Keep reading saved', 'secondary'),
    'Undo reading',
  );
}
function success() {
  const after = lastPrayer >= 0,
    total = Object.keys(s.read).length;
  const sentence = !s.page
    ? 'Alhamdulillah. You’ve reached the end of the Mushaf.'
    : after
      ? 'Page ' +
        s.page +
        ' is saved for ' +
        (s.configured ? next() : done() ? 'tomorrow' : 'your next prayer') +
        '.'
      : 'Your next reading starts on page ' + s.page + '.';
  const progress = after
    ? '<section class="dayComplete" aria-label="Reading progress"><div class="spread"><strong>After salah</strong><span>' +
      total +
      ' of 5 pages</span></div>' +
      '<div class="readSegments">' +
      names
        .map(
          (n, i) =>
            '<span class="' +
            (s.read[i] ? 'filled' : '') +
            '">' +
            '<i></i>' +
            n +
            (s.read[i] ? ic('check') : '') +
            '</span>',
        )
        .join('') +
      '</div></section>'
    : '';
  const seal =
    '<div class="seal" aria-hidden="true"><svg viewBox="0 0 120 120">' +
    rose(60, 60, 58, 'currentColor') +
    rose(60, 60, 48, 'currentColor') +
    '</svg>' +
    glyph('check') +
    '</div>';
  const more = s.page
    ? btn('continue', ic('book') + 'Keep reading · Page ' + s.page, 'secondary')
    : btn('restart', 'Begin again', 'secondary');
  return (
    '<div class="pad complete center">' +
    seal +
    '<p class="eyebrow">' +
    (after ? names[lastPrayer] + ' reading complete' : 'Reading saved') +
    '</p><h2>Page ' +
    lastPage +
    ' read</h2><p class="muted">' +
    sentence +
    '</p>' +
    progress +
    btn('today', 'Back to Home', 'primary') +
    more +
    btn(
      'begin:' + Number(evening()),
      periodName(Number(evening())) + ' Adhkar ' + ic('arrow'),
      'link toAdhkar',
    ) +
    (lastTicket ? btn('undoReading', ic('undo') + 'Undo reading', 'link undoReading') : '') +
    '</div>'
  );
}
const reciters = [
  'Mishary Alafasy',
  'Abdurrahman As-Sudais',
  'Maher Al-Muaiqly',
  'Saud Ash-Shuraim',
  'Muhammad Siddiq Al-Minshawi',
  'Mahmoud Khalil Al-Husary',
];
let playing = { state: 'stopped' },
  seeking = false;
function timecode(ms) {
  const seconds = Math.max(0, Math.floor(ms / 1000));
  return Math.floor(seconds / 60) + ':' + String(seconds % 60).padStart(2, '0');
}
function activePlayer() {
  return ['loading', 'playing', 'paused'].includes(playing.state);
}
function controls() {
  if (!activePlayer()) return '';
  const label = playing.chapter ? chapters[playing.chapter - 1][0] : 'Adhan';
  const opts =
    playing.state === 'loading'
      ? '<small>Opening…</small>'
      : icon(
          playing.state === 'playing' ? 'pause' : 'play',
          playing.state === 'playing' ? 'pause' : 'play',
          playing.state === 'playing' ? 'Pause' : 'Play',
        );
  return (
    '<div class="audioPanel"><div class="spread"><div class="fill"><strong>' +
    html(label) +
    '</strong><p class="fine">' +
    html(playing.chapter ? reciters[playing.reciter] : 'On this phone') +
    '</p></div>' +
    opts +
    icon('silence', 'stop', 'Stop') +
    '</div>' +
    (playing.duration > 0
      ? '<div class="flex"><small id="played">' +
        timecode(playing.position) +
        '</small><input type="range" id="seek" aria-label="Playback position" min="0" max="' +
        playing.duration +
        '" value="' +
        playing.position +
        '"><small>' +
        timecode(playing.duration) +
        '</small></div>'
      : '') +
    '</div>'
  );
}
function audioSheet() {
  const playingNow = activePlayer();
  const options = Array.from(new Set(meanings[num].map(([ref]) => Number(ref.split(':')[0]))));
  const chapter = focusedChapter();
  const select =
    options.length > 1
      ? '<label class="field"><span>Surah</span><select id="audioChapter">' +
        options
          .map(
            (n) =>
              '<option value="' +
              n +
              '" ' +
              (chapter === n ? 'selected' : '') +
              '>' +
              html(chapters[n - 1][0]) +
              '</option>',
          )
          .join('') +
        '</select></label>'
      : '<h3 class="sub">' + html(chapters[chapter - 1][0]) + '</h3>';
  show(
    'Recitation',
    '<div id="audioUI">' +
      controls() +
      '</div>' +
      select +
      selectField('reciter', 'Reciter', reciters, s.options.reciter || 0) +
      note(
        'Streaming the full surah from MP3Quran uses internet data. Playback stops when you leave the app. The Quran text and printed pages stay offline.',
      ) +
      btn('stream', ic('play') + (playingNow ? 'Start a new stream' : 'Stream surah'), 'primary') +
      btn('dismiss', 'Return to reading', 'secondary'),
    'Listen',
  );
}
function audioUpdate(state) {
  const previous = playing;
  playing = state;
  if (state.state === 'error')
    flash('Audio unavailable. Check the connection or choose another reciter.');
  if ($('audioUI')) {
    if (
      previous.state !== playing.state ||
      previous.duration !== playing.duration ||
      previous.reciter !== playing.reciter ||
      previous.chapter !== playing.chapter
    )
      $('audioUI').innerHTML = controls();
    else if ($('seek') && !seeking) {
      $('seek').value = playing.position;
      $('played').textContent = timecode(playing.position);
    }
  }
  if ($('floatingAudio'))
    $('floatingAudio').innerHTML =
      activePlayer() && modal.hidden
        ? btn(
            'showPlayer',
            ic('play') + html(playing.chapter ? chapters[playing.chapter - 1][0] : 'Adhan'),
            'pill',
          )
        : '';
}
function playback(a) {
  if (a === 'stream') {
    const chapter = Number($('audioChapter')?.value || focusedChapter()),
      reciter = +$('reciter').value;
    if (!preference({ reciter })) return;
    api('audio', { command: 'stream', chapter, reciter });
    return;
  }
  if (a === 'showPlayer')
    return show(
      'Now playing',
      '<div id="audioUI">' + controls() + '</div>' + btn('dismiss', 'Close', 'secondary'),
      'Audio',
    );
  if (a === 'sound') {
    show(
      'Adhan preview',
      '<div id="audioUI"></div><p class="muted">This recording is stored on your phone.</p>' +
        btn('silence', 'Stop preview', 'secondary'),
      'Prayer',
    );
    api('audio', { command: 'adhansample' });
    return;
  }
  api('audio', { command: a === 'silence' ? 'stop' : a });
  if (a === 'silence' && !$('reciter')) dismiss();
}
document.addEventListener('input', (e) => {
  if (e.target.id === 'seek') {
    seeking = true;
    $('played').textContent = timecode(e.target.value);
  }
});
document.addEventListener('change', (e) => {
  if (e.target.id === 'seek') {
    seeking = false;
    api('audio', { command: 'seek', position: +e.target.value });
  }
});

const otherLabels = ['Morning Adhkar', 'Evening Adhkar', 'Friday Al-Kahf'];
const alertKeys = ['morning', 'evening', 'friday'],
  defaultMinutes = [390, 1050, 480];
function openWorship(dest) {
  resumeApp('');
  if (dest === 'daily') {
    openMain(true, true);
    return;
  }
  if (dest === 'friday') {
    action('quran');
    openChapter(18);
    return;
  }
  if (dest === 'prayer') {
    action('prayer');
    return;
  }
  if (dest === 'morning' || dest === 'evening') action('begin:' + (dest === 'evening' ? 1 : 0));
}
function alertRow(i) {
  const key = alertKeys[i],
    on = !!s.options[key + 'On'];
  return cell(
    'alertAt:' + i,
    ['Fajr', 'Isha', 'book'][i],
    otherLabels[i],
    on
      ? clock(s.options[key + 'Time'] ?? defaultMinutes[i]) + (i === 2 ? ' · Fridays' : ' · Daily')
      : 'Off',
    ic('right'),
  );
}
function otherAlerts() {
  return (
    bar('settings', 'Other reminders', 'Optional alerts on this phone') +
    '<div class="pad">' +
    (!s.allowed
      ? '<div class="headerCard"><p>Allow Android notifications to see reminders.</p>' +
        btn('permission', 'Allow alerts', 'link') +
        '</div>'
      : '') +
    '<h3 class="sub">Prayer time</h3><div class="panel list">' +
    (s.configured
      ? cell(
          'adhan',
          'mosque',
          'Prayer alerts',
          ['Off', 'Phone tone', 'Adhan', 'Silent'][s.options.adhanMode || 0],
        )
      : cell('setup', 'mosque', 'Set prayer times', 'For prayer alerts and reading reminders')) +
    cell('sound', 'play', 'Preview Adhan', 'Plays the local recording') +
    '</div>' +
    '<h3 class="sub">Daily & weekly</h3><div class="panel list">' +
    [0, 1, 2].map(alertRow).join('') +
    '</div>' +
    note(
      'These alerts use your local clock. Opening an alert leaves your Quran reading progress unchanged.',
    ) +
    '<div class="panel list">' +
    cell('reminders', 'bell', 'One page after salah', 'Adjust the delay for each prayer') +
    cell('notifications', 'settings', 'Android notifications', 'Sound and permissions') +
    (!s.precise
      ? cell('precise', 'timer', 'Allow precise timing', 'Android may otherwise delay reminders')
      : '') +
    '</div></div>'
  );
}
function prayerSound() {
  const active = s.options.adhanMode || 0;
  show(
    'Prayer alerts',
    '<p class="muted">Choose a sound for the start of each prayer. Quran reading reminders have their own settings.</p><div class="panel list">' +
      ['Off', 'Phone tone', 'Adhan', 'Silent notification']
        .map((label, i) =>
          cell(
            'chooseAdhan:' + i,
            ['close', 'bell', 'mosque', 'Isha'][i],
            label,
            '',
            active === i ? ic('check') : '',
          ),
        )
        .join('') +
      '</div>',
    'Prayer time',
  );
}
function timedAlert(i) {
  const k = alertKeys[i],
    on = !!s.options[k + 'On'];
  return show(
    otherLabels[i],
    '<p class="muted">' +
      (i === 2
        ? 'Every Friday · opens Al-Kahf in free reading.'
        : 'Every day · opens your ' + (i ? 'evening' : 'morning') + ' Adhkar.') +
      '</p><label class="field"><span>Local time</span><input type="time" id="extraTime" value="' +
      hhmm(s.options[k + 'Time'] ?? defaultMinutes[i]) +
      '" required></label>' +
      btn('setOther:' + i, on ? 'Save time' : 'Enable reminder', 'primary') +
      (on ? btn('offOther:' + i, 'Turn off', 'secondary') : '') +
      note('Times are personal preferences. Choose one that fits your routine.'),
    'Reminder',
  );
}
function changeAlert(changes, ask) {
  if (!save('options', { data: { ...s.options, ...changes }, schedule: true })) return;
  render(true);
  if (ask && !s.allowed) api('permission');
  else flash(ask ? 'Reminder saved.' : 'Reminder off.');
}

function normVerse(x) {
  return x
    .normalize('NFKD')
    .toLowerCase()
    .replace(/[\u0300-\u036f\u0640\u064b-\u065f\u0670\u06d6-\u06ed]/g, '')
    .replace(/ٱ/g, 'ا')
    .replace(/[٠-٩]/g, (d) => d.charCodeAt(0) - 1632)
    .replace(/[۰-۹]/g, (d) => d.charCodeAt(0) - 1776)
    .replace(/\s+/g, ' ')
    .trim();
}
let searchRows = [],
  searchTitle = '',
  searchLimit = 0;
function searchAyah() {
  const value = $('ql-query')?.value.trim();
  if (!value) return;
  $('ql-query').blur();
  const q = normVerse(value).replace(/\s*:\s*/g, ':');
  if (q.length < 2) return flash('Enter at least two letters.');
  withText(() => {
    if (view !== 'quran' || $('ql-query')?.value.trim() !== value) return;
    const exact = /^\d+:\d+$/.test(q),
      ar = /[\u0600-\u06ff]/.test(q);
    searchRows = [];
    searchTitle = html(value);
    searchLimit = 0;
    for (const pg of Object.keys(meanings)) {
      for (const [ref, english] of meanings[pg]) {
        const text = ar ? uthmani[ref] : english;
        if (exact ? q === ref : normVerse(text).includes(q)) searchRows.push({ ref, pg, text, ar });
      }
    }
    show(
      searchRows.length
        ? searchRows.length === 1
          ? '1 ayah'
          : searchRows.length + ' ayahs'
        : 'No matching ayahs',
      '<p class="muted searchTerm" dir="auto">' +
        searchTitle +
        '</p><div id="verseResults"></div>' +
        (searchRows.length > 20
          ? btn('moreResults', 'Show more results', 'secondary', '', 'id="loadMore"')
          : '') +
        (!searchRows.length ? note('Try a shorter phrase or a reference such as 18:1.') : '') +
        btn('dismiss', 'Back to the library', 'link'),
      'Search the Quran',
    );
    moreResults();
  });
}
function moreResults() {
  if (!$('verseResults')) return;
  const rows = searchRows.slice(searchLimit, searchLimit + 20);
  $('verseResults').insertAdjacentHTML(
    'beforeend',
    rows
      .map(({ ref, pg, text, ar }) => {
        const preview = text.length > 146 ? text.slice(0, 146).replace(/\s+\S*$/u, '') + '…' : text;
        return btn(
          'goVerse:' + ref,
          '<div class="fill"><strong>' +
            html(chapters[Number(ref.split(':')[0]) - 1][0]) +
            ' ' +
            ref +
            ' · Page ' +
            pg +
            '</strong><p class="' +
            (ar ? 'arabic' : 'enVerse') +
            '" ' +
            (ar ? 'lang="ar" dir="rtl"' : 'lang="en" dir="ltr"') +
            '>' +
            html(preview) +
            '</p></div>' +
            ic('right'),
          'cell verseHit',
        );
      })
      .join(''),
  );
  searchLimit += rows.length;
  if ($('loadMore') && searchLimit >= searchRows.length) $('loadMore').remove();
}
