'use strict';

/*
 * Keep gestures inside the printed image. The stage is at least as big as
 * the viewport. Positions are fractions of the original page, so neither
 * changes in the controls nor rotation move the reader to another line.
 */
let printedView;
function detachPrintedView() {
  if (printedView) printedView.destroy();
  printedView = null;
}
function zoomControls() {
  return (
    '<div class="lensBar" role="group" aria-label="Printed page zoom">' +
    '<div class="lensSteps">' +
    icon('lens:minus', 'minus', 'Zoom out') +
    '<output id="scaleValue" aria-label="Magnification">100%</output>' +
    icon('lens:plus', 'plus', 'Zoom in') +
    '</div>' +
    btn('lens:fit', ic('fit') + 'Fit', 'lensAction', 'Fit the whole page') +
    btn('lens:focus', ic('expand') + 'Focus', 'lensAction focusAction', 'Open full-screen reading') +
    '</div>'
  );
}
function printPreferences() {
  const selected = s.options.printFit || 'frame';
  const items = [
    ['frame', 'Framed page', 'Use the space around the margins'],
    ['lines', 'Larger text', 'Fill the width with the Arabic lines'],
    ['whole', 'Whole sheet', 'Show every printed margin'],
  ];
  return (
    '<h3 class="sub">Open printed pages at</h3><div class="panel list">' +
    items
      .map(([key, label, hint]) =>
        btn(
          'pageFit:' + key,
          '<span class="fill"><strong>' +
            label +
            '</strong><span class="fine">' +
            hint +
            '</span></span>' +
            '<span class="prayed ' +
            (key === selected ? 'checked' : '') +
            '">' +
            (key === selected ? ic('check') : '') +
            '</span>',
          'cell fitChoice',
          '',
          'aria-pressed="' + (key === selected) + '"',
        ),
      )
      .join('') +
    '</div>' +
    note('Pinch to zoom or drag to move. Tap the page to enter or leave Focus.')
  );
}
function attachPrintedView(frame, img, page, previous) {
  detachPrintedView();
  const host = frame.closest('.reader'),
    stage = img.parentElement;
  const opening = page <= 2;
  // In the framed Madinah print, the gutter swaps sides on every turn.
  const middle = opening ? (page === 2 ? 0.63 : 0.37) : page % 2 ? 0.439 : 0.561;
  const ratio = img.naturalHeight / img.naturalWidth;
  const pointers = new Map(),
    maxScale = 5;
  const bounds = (n, min, max) => Math.max(min, Math.min(max, n));
  const size = () => ({ w: frame.clientWidth, h: frame.clientHeight });
  let W = 0,
    H = 0,
    width = 0,
    height = 0,
    scale = 1,
    profile = '',
    tracking = null,
    blocked = false;
  let origin = null,
    preFocus = null,
    dead = false,
    resize;
  function setDimensions() {
    const box = size();
    W = box.w;
    H = box.h;
  }
  function minWidth() {
    return Math.min(W, H / ratio);
  }
  function frameWidth() {
    return opening ? Math.min(W / 0.575, H / (ratio * 0.614)) : Math.min(W / 0.795, H / (ratio * 0.905));
  }
  function lineWidth() {
    return W * (opening ? 2.12 : 1.415);
  }
  function center() {
    return { x: W / 2, y: H / 2 };
  }
  function point(at) {
    return {
      x: (at.x + frame.scrollLeft - Math.max(0, W - width) / 2) / width,
      y: (at.y + frame.scrollTop - Math.max(0, H - height) / 2) / height,
    };
  }
  function anchor(pos, at) {
    frame.scrollLeft = width * pos.x - at.x;
    frame.scrollTop = height * pos.y - at.y;
  }
  function draw(wanted, at, pos) {
    if (!W || !H) return;
    width = bounds(wanted, minWidth(), Math.max(lineWidth(), W * maxScale));
    height = width * ratio;
    scale = width / minWidth();
    stage.style.width = width + 'px';
    stage.style.height = height + 'px';
    anchor(pos, at);
    frame.classList.toggle('zoom', scale > 1.01);
    frame.dataset.fit = profile;
    $('scaleValue').value = Math.round(scale * 100) + '%';
    host.querySelector('[data-act="lens:minus"]').disabled = scale <= 1.001;
    host.querySelector('[data-act="lens:plus"]').disabled = width >= W * maxScale - 0.2;
  }
  function choose(name) {
    profile = name;
    if (name === 'whole') draw(minWidth(), center(), { x: 0.5, y: 0.5 });
    else if (name === 'lines') {
      const w = lineWidth();
      // Keep the first line in view on short and landscape screens.
      draw(
        w,
        { x: W / 2, y: Math.max(0, (H - w * ratio * (opening ? 0.54 : 0.85)) / 2) },
        { x: middle, y: opening ? 0.23 : 0.075 },
      );
    } else draw(frameWidth(), center(), { x: middle, y: 0.495 });
  }
  function snapshot() {
    return {
      profile,
      relative: width / W,
      at: point(center()),
      focused: host.classList.contains('focused'),
      preFocus,
    };
  }
  function restore(state) {
    if (!state) return choose(s.options.printFit || 'frame');
    if (state.profile) choose(state.profile);
    else {
      profile = '';
      draw(state.relative * W, center(), state.at);
    }
  }
  function immersive(on) {
    host.classList.toggle('focused', on);
    const button = host.querySelector('.focusAction');
    button.innerHTML = ic(on ? 'close' : 'expand') + (on ? 'Exit' : 'Focus');
    button.setAttribute('aria-label', on ? 'Exit full screen' : 'Open full-screen reading');
    setDimensions();
  }
  function focus() {
    if (host.classList.contains('focused')) {
      immersive(false);
      restore(preFocus);
      preFocus = null;
    } else {
      preFocus = snapshot();
      immersive(true);
      if (!preFocus.profile && preFocus.relative * W > lineWidth()) restore(preFocus);
      else choose('lines');
    }
  }
  function control(kind) {
    if (kind === 'focus') return focus();
    if (kind === 'fit') return choose('whole');
    if (kind === 'lines') return choose('lines');
    const at = center(),
      pos = point(at);
    profile = '';
    draw(width * (kind === 'plus' ? 1.2 : 1 / 1.2), at, pos);
  }
  function pair() {
    const [a, b] = Array.from(pointers.values());
    if (!b) return { x: a.x, y: a.y, d: 0 };
    return { x: (a.x + b.x) / 2, y: (a.y + b.y) / 2, d: Math.max(1, Math.hypot(a.x - b.x, a.y - b.y)) };
  }
  function eventPoint(e) {
    const rect = frame.getBoundingClientRect();
    return { x: e.clientX - rect.left, y: e.clientY - rect.top };
  }
  function startMove() {
    const p = pair();
    tracking = { start: p, pos: point(p), width, left: frame.scrollLeft, top: frame.scrollTop };
  }
  function down(e) {
    if (e.pointerType === 'mouse' && e.button !== 0) return;
    if (!pointers.size) {
      origin = {
        ...eventPoint(e),
        time: performance.now(),
        moved: false,
        multi: false,
        swipe: mode === 'browse' && !host.classList.contains('focused') && !!profile,
      };
      blocked = false;
    } else {
      origin.multi = true;
      blocked = true;
    }
    pointers.set(e.pointerId, eventPoint(e));
    try {
      frame.setPointerCapture(e.pointerId);
    } catch (_) {}
    startMove();
  }
  function move(e) {
    if (!pointers.has(e.pointerId) || !tracking) return;
    pointers.set(e.pointerId, eventPoint(e));
    const cur = pair(),
      t = tracking;
    if (cur.d && t.start.d) {
      profile = '';
      draw((t.width * cur.d) / t.start.d, cur, t.pos);
      return;
    }
    const dx = cur.x - t.start.x,
      dy = cur.y - t.start.y;
    if (!origin.moved && Math.hypot(dx, dy) < 7) return;
    origin.moved = blocked = true;
    if (origin.swipe && !origin.multi && Math.abs(dx) > Math.abs(dy) * 1.5) return;
    const old = frame.scrollLeft,
      top = frame.scrollTop;
    frame.scrollLeft = t.left - dx;
    frame.scrollTop = t.top - dy;
    if (frame.scrollLeft !== old || frame.scrollTop !== top) {
      profile = '';
      origin.swipe = false;
    }
  }
  function up(e) {
    if (!pointers.has(e.pointerId)) return;
    const cancel = e.type !== 'pointerup';
    if (cancel) {
      blocked = true;
      origin.multi = true;
    }
    pointers.delete(e.pointerId);
    if (pointers.size) {
      startMove();
      return;
    }
    const start = origin,
      end = eventPoint(e),
      dx = end.x - start.x,
      dy = end.y - start.y;
    const elapsed = performance.now() - start.time;
    origin = tracking = null;
    blocked = true;
    if (cancel || start.multi || dead || !modal.hidden || loadedPage !== page) return;
    if (!start.moved && Math.hypot(dx, dy) < 8 && elapsed < 550) {
      focus();
      return;
    }
    if (start.swipe && elapsed < 780 && Math.abs(dx) >= 70 && Math.abs(dy) < Math.abs(dx) * 0.55) {
      const next = page + (dx > 0 ? 1 : -1);
      if (info[next]) openFree(next, chapterFocus);
    }
  }
  // The page already handles taps, swipes and pinch through Pointer Events.
  // A browser fling can otherwise consume the first toolbar tap after a turn.
  // Leave toolbar buttons on the normal click path for touch and keyboard.
  frame.addEventListener(
    'touchstart',
    (event) => {
      if (event.cancelable) event.preventDefault();
    },
    { passive: false },
  );
  frame.addEventListener('pointerdown', down);
  frame.addEventListener('pointermove', move);
  for (const event of ['pointerup', 'pointercancel', 'lostpointercapture'])
    frame.addEventListener(event, up);
  // A synthesized click after two lifted fingers must never close Focus or
  // activate a button that has moved into the old touch position.
  frame.addEventListener(
    'click',
    (e) => {
      if (blocked && e.detail !== 0) {
        e.preventDefault();
        e.stopPropagation();
      }
    },
    true,
  );
  frame.addEventListener('contextmenu', (e) => e.preventDefault());
  frame.addEventListener('keydown', (e) => {
    const command = { '+': 'plus', '=': 'plus', '-': 'minus', 0: 'fit', Enter: 'focus', ' ': 'focus' }[
      e.key
    ];
    if (command) {
      e.preventDefault();
      control(command);
    }
  });
  function reflow() {
    if (dead || !frame.isConnected) return;
    const { w, h } = size();
    if (!w || !h || (w === W && h === H)) return;
    const saved = snapshot();
    pointers.clear();
    tracking = origin = null;
    setDimensions();
    restore(saved);
  }
  if (previous?.focused) {
    preFocus = previous.preFocus;
    immersive(true);
  }
  setDimensions();
  restore(previous);
  if (window.ResizeObserver) {
    resize = new ResizeObserver(reflow);
    resize.observe(frame);
  } else window.addEventListener('resize', reflow);
  printedView = {
    control,
    snapshot,
    focus,
    full: () => host.classList.contains('focused'),
    destroy() {
      dead = true;
      resize?.disconnect();
      window.removeEventListener('resize', reflow);
      pointers.clear();
    },
  };
}
