'use strict';
// Run with node tests/tools-checks.js from the project root.
const fs = require('fs');
const vm = require('vm');
const assert = require('assert').strict;
const ctx = {
  s: {},
  render: () => {},
  document: {
    addEventListener() {},
    activeElement: null,
    querySelector() {
      return null;
    },
  },
  $: () => null,
};
ctx.save = (op, args) => {
  assert.equal(op, 'tasbih');
  ctx.s.tasbih = JSON.parse(JSON.stringify(args.data));
  return true;
};
vm.runInNewContext(fs.readFileSync('assets/tools.js', 'utf8') + ';this.tools=companionTools;', ctx);
const { bearing, act, counter } = ctx.tools;

// Reference initial great-circle directions using the Kaaba at 21.4225 N, 39.8262 E.
for (const [city, lat, lon, expected] of [
  ['Lagos', 6.5244, 3.3792, 63.33],
  ['Madinah', 24.47, 39.6111, 176.24],
  ['New York', 40.7128, -74.006, 58.48],
  ['London', 51.5072, -0.1276, 118.99],
  ['Jakarta', -6.2, 106.8, 295.16],
  ['Anchorage', 61.2, -149.9, 350.88],
  ['Quito', 0, -78.4, 66.0],
  ['Brisbane', -27.47, 153.025, 280.26],
  ['Auckland', -36.85, 174.76, 261.2],
  ['North', 0, 39.8262, 0],
  ['South', 45, 39.8262, 180],
])
  assert.ok(Math.abs(bearing(lat, lon).degrees - expected) < 0.01, city);
assert.equal(bearing(21.4225, 39.8262).near, true);
assert.equal(bearing(-21.4225, -140.1738).undefined, true);
assert.equal(bearing(90, 0).undefined, true);
for (const [x, y] of [
  [0, 181],
  [-91, 0],
  [NaN, 1],
  [0, Infinity],
  ['0', 0],
])
  assert.equal(bearing(x, y), null);
console.log('PASS Offline Qibla bearings, wraparound, poles, antipode, Kaaba and invalid coordinates');

assert.equal(counter().current, 0);
act('undo');
assert.equal(counter().counts[0], 0);
for (let i = 0; i < 40; i++) act('count');
assert.equal(counter().counts[0], 33);
act('pick2');
act('count');
act('count');
act('undo');
assert.equal(counter().counts[2], 1);
act('pick0');
assert.equal(counter().counts[0], 33);
act('clear');
assert.equal(counter().counts[0], 0);
assert.equal(counter().counts[2], 1);
ctx.s.tasbih = { current: -40, goals: [1000000], counts: [-1] };
assert.equal(counter().current, 0);
assert.equal(counter().goals[0], 33);
assert.equal(counter().counts[0], 0);
console.log('PASS Tasbih saved counts, goal limit, undo, separate reset and invalid state defaults');
