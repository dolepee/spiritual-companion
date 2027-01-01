'use strict';
const fs = require('node:fs'),
  assert = require('node:assert/strict'),
  vm = require('node:vm');
const read = (f) => fs.readFileSync(__dirname + '/../' + f, 'utf8');
const pages = JSON.parse(read('page-index.json')).pages;
const context = vm.createContext({
  document: {
    head: { appendChild() {} },
    createElement() {
      return {};
    },
    addEventListener() {},
  },
  freePanel: () => '',
  savedVerses: () => '',
  s: { places: {}, verses: {}, bookmarks: {}, notes: {}, page: 2, read: {} },
  done: () => false,
  book: () => '',
  rose: () => '',
  ic: () => '',
  btn: (act, txt, cls, aria) =>
    '<button aria-label="' + aria + '" data-act="' + act + '">' + txt + '</button>',
});
vm.runInContext(
  read('assets/content.js') +
    '\n' +
    read('assets/library.js').replace(
      /return\s*\{\s*panel\s*,\s*act\s*,\s*tools\s*,?\s*\}\s*;/,
      'return {panel,act,tools,starts,namesAr,verseCounts,index,key,matches,results,saved,escapeHTML};',
    ),
  context,
);
const lib = vm.runInContext('scLibrary', context);
assert.equal(lib.index.length, 114);
assert.equal(lib.namesAr.length, 114);
assert.equal(
  lib.verseCounts.reduce((x, y) => x + y),
  6236,
);
assert.equal((lib.results().match(/data-act="surah:/g) || []).length, 114);
assert.equal(lib.starts.length, 30);
for (const [page, n, v] of lib.starts)
  assert.ok(
    pages[page - 1].segments.some((s) => s.surah === n && s.firstAyah <= v && v <= s.lastAyah),
    'Juz start on page ' + page,
  );
lib.index.forEach((row, i) => {
  assert.ok(
    pages[row.page - 1].segments.some((s) => s.surah === i + 1 && s.firstAyah === 1),
    'Surah ' + (i + 1) + ' starts on page ' + row.page,
  );
  const bounds = pages.flatMap((p) => p.segments.filter((s) => s.surah === i + 1));
  assert.equal(bounds.at(-1).lastAyah, lib.verseCounts[i]);
  for (const q of [row.title, row.arabic, String(i + 1)]) assert.ok(lib.matches(row, i, lib.key(q)), q);
});
for (const [query, i] of [
  ['Al-Kahf', 18],
  ['الكهف', 18],
  ['كَهْف', 18],
  ['Yasin', 36],
  ['Al Imran', 3],
  ['ٱلْبَقَرَة', 2],
  ['١١٤', 114],
  ['۰۱۸', 18],
  ['Ikhlas', 112],
]) {
  assert.ok(lib.matches(lib.index[i - 1], i - 1, lib.key(query)), query);
}
assert.equal(lib.saved().length, 0);
context.s.bookmarks = { 1: true, 2: true, 3: false, 605: true };
context.s.notes = { 2: 'note', 293: '<img src=x />' };
assert.equal(lib.saved().join(','), '1,2,293');
assert.equal(lib.escapeHTML('</textarea>'), '&lt;/textarea&gt;');
assert.match(lib.tools(293), /has note/);
assert.ok(!lib.panel().includes('<img src=x'));
console.log(
  'Library checks passed. All 114 surahs, 6,236 verses, 30 juz, search, saved states and HTML safety.',
);
