// Offline preview. Draws only the packaged atlas PNGs, using the packaged timing data.
(function () {
  'use strict';
  var D = window.GROUND_READ;
  var CELL = D.cell_px;
  var TOTAL = D.durations_ms.reduce(function (a, b) { return a + b; }, 0);
  var TINTS = [
    ['none', null], ['red', '#ff5a4f'], ['amber', '#ffb454'],
    ['blue', '#5aa8ff'], ['green', '#6fd67a'], ['violet', '#c08bff'],
  ];
  var FLOOR_LABELS = { dark: 'Dark', light: 'Light', checker: 'Checker' };
  var ENDINGS = { cancel: 'Cancel', trigger: 'Trigger' };
  var SPEEDS = { '1': 'Normal', '0.25': 'Quarter' };
  var state = {
    shape: Object.keys(D.shapes)[0], direction: 'e', look: 'mono',
    tint: 'red', floor: 'dark', ending: 'cancel', speed: 1,
  };
  var atlases = {};
  var floors = {};
  var start = performance.now();
  var lastFile = '';
  var $ = function (id) { return document.getElementById(id); };

  function clipFor(shape, direction) {
    var options = D.clips.filter(function (c) { return c.shape === shape; });
    return options.filter(function (c) { return c.direction === direction; })[0] || options[0];
  }
  function currentClip() { return clipFor(state.shape, state.direction); }
  function hasDirections(shape) { return clipFor(shape).direction !== null; }

  // The timeline never reads pixels, so it also works from file:// where canvas reads are blocked.
  function frameAt(ms, ending) {
    var durations = D.durations_ms.slice();
    var last = ending === 'trigger' ? D.trigger_index : durations.length - 1;
    var length = 0;
    for (var i = 0; i <= last; i++) length += durations[i];
    var gap = 400;
    var t = ms % (length + gap);
    for (var f = 0; f <= last; f++) {
      if (t < durations[f]) return f;
      t -= durations[f];
    }
    return -1;
  }
  function phaseName(f) {
    if (f < 0) return 'gap before replay';
    if (f < D.phases.hold.first) return 'warning';
    return f === D.phases.hold.first ? 'hold' : 'cancel';
  }

  var tintCanvas = document.createElement('canvas');
  tintCanvas.width = tintCanvas.height = CELL;
  var tintCtx = tintCanvas.getContext('2d');

  function activeTint() {
    if (!D.looks[state.look].tintable) return null;
    return TINTS.filter(function (t) { return t[0] === state.tint; })[0][1];
  }

  function drawCell(ctx, clip, frame, x, y, scale, tint) {
    if (frame < 0) return;
    var atlas = atlases[state.look];
    ctx.imageSmoothingEnabled = false;
    var sx = frame * CELL, sy = clip.row * CELL;
    if (!tint) {
      ctx.drawImage(atlas, sx, sy, CELL, CELL, x, y, CELL * scale, CELL * scale);
      return;
    }
    tintCtx.globalCompositeOperation = 'source-over';
    tintCtx.clearRect(0, 0, CELL, CELL);
    tintCtx.drawImage(atlas, sx, sy, CELL, CELL, 0, 0, CELL, CELL);
    tintCtx.globalCompositeOperation = 'multiply';
    tintCtx.fillStyle = tint;
    tintCtx.fillRect(0, 0, CELL, CELL);
    tintCtx.globalCompositeOperation = 'destination-in';
    tintCtx.drawImage(atlas, sx, sy, CELL, CELL, 0, 0, CELL, CELL);
    ctx.drawImage(tintCanvas, 0, 0, CELL, CELL, x, y, CELL * scale, CELL * scale);
  }

  function drawFloor(ctx, w, h, scale) {
    ctx.imageSmoothingEnabled = false;
    if (state.floor === 'checker') {
      var s = 8 * scale;
      for (var cy = 0; cy < h; cy += s) {
        for (var cx = 0; cx < w; cx += s) {
          ctx.fillStyle = ((cx / s + cy / s) % 2) ? '#9a9aa2' : '#6e6e78';
          ctx.fillRect(cx, cy, s, s);
        }
      }
      return;
    }
    var img = floors[state.floor], size = img.width * scale;
    for (var y = 0; y < h; y += size) {
      for (var x = 0; x < w; x += size) ctx.drawImage(img, x, y, size, size);
    }
  }

  function drawStrip(clip, frame) {
    var c = $('strip'), ctx = c.getContext('2d');
    var w = D.frames_per_clip * CELL;
    if (c.width !== w) { c.width = w; c.height = CELL + 6; }
    drawFloor(ctx, w, CELL, 1);
    ctx.clearRect(0, CELL, w, 6);
    var tint = activeTint();
    for (var i = 0; i < D.frames_per_clip; i++) drawCell(ctx, clip, i, i * CELL, 0, 1, tint);
    if (frame >= 0) {
      ctx.fillStyle = '#ffb454';
      ctx.fillRect(frame * CELL, CELL + 2, CELL, 4);
    }
  }

  function repClip(shape) { return clipFor(shape, 'e') ; }

  function drawAll(ms) {
    var c = $('all'), ctx = c.getContext('2d');
    var names = Object.keys(D.shapes);
    var cols = Math.min(names.length, Math.max(2, Math.floor(Math.min(c.parentNode.clientWidth - 26, 1100) / (CELL + 8))));
    var rows = Math.ceil(names.length / cols);
    var w = cols * (CELL + 8), h = rows * (CELL + 8);
    if (c.width !== w || c.height !== h) { c.width = w; c.height = h; }
    drawFloor(ctx, w, h, 1);
    var tint = activeTint();
    names.forEach(function (name, i) {
      var clip = name === state.shape ? currentClip() : repClip(name);
      drawCell(ctx, clip, frameAt(ms, state.ending), (i % cols) * (CELL + 8) + 4, Math.floor(i / cols) * (CELL + 8) + 4, 1, tint);
    });
  }

  function drawThumbs() {
    Object.keys(D.shapes).forEach(function (name) {
      var c = document.querySelector('[data-thumb="' + name + '"]');
      if (!c) return;
      var ctx = c.getContext('2d');
      ctx.clearRect(0, 0, CELL, CELL);
      drawCell(ctx, name === state.shape ? currentClip() : repClip(name), D.trigger_index, 0, 0, 1, activeTint());
    });
  }

  function render(now) {
    var ms = (now - start) * state.speed;
    var clip = currentClip();
    var frame = frameAt(ms, state.ending);
    var tint = activeTint();

    var nativeCtx = $('native').getContext('2d');
    drawFloor(nativeCtx, 128, 128, 1);
    drawCell(nativeCtx, clip, frame, 32, 32, 1, tint);

    var zoom = $('zoom'), zoomCtx = zoom.getContext('2d');
    var side = CELL * 3 + 16;
    if (zoom.width !== side) { zoom.width = side; zoom.height = side; }
    drawFloor(zoomCtx, side, side, 3);
    drawCell(zoomCtx, clip, frame, 8, 8, 3, tint);
    var px = 8 + clip.pivot_px[0] * 3, py = 8 + clip.pivot_px[1] * 3;
    zoomCtx.fillStyle = '#ffffff';
    zoomCtx.fillRect(px - 9, py - 1, 6, 2); zoomCtx.fillRect(px + 3, py - 1, 6, 2);
    zoomCtx.fillRect(px - 1, py - 9, 2, 6); zoomCtx.fillRect(px - 1, py + 3, 2, 6);
    zoomCtx.fillStyle = '#000000';
    zoomCtx.fillRect(px - 1, py - 1, 2, 2);

    drawStrip(clip, frame);
    drawAll(ms);

    $('r-clip').textContent = clip.name;
    $('r-phase').textContent = phaseName(frame);
    $('r-frame').textContent = frame < 0 ? '-' : frame + ' of 0-' + (D.frames_per_clip - 1) + ' (' + D.durations_ms[frame] + ' ms)';
    $('r-pivot').textContent = clip.pivot_px[0] + ', ' + clip.pivot_px[1] + ' px';
    var file = 'sheets/' + state.look + '/' + clip.name + '.png';
    if (file !== lastFile) {
      // Break only after a slash, never inside a file name.
      lastFile = file;
      var fileBox = $('r-file');
      fileBox.textContent = '';
      file.split('/').forEach(function (part, i, parts) {
        fileBox.append(i < parts.length - 1 ? part + '/' : part);
        if (i < parts.length - 1) fileBox.append(document.createElement('wbr'));
      });
    }
    $('trigger-lamp').className = frame === D.trigger_index ? 'on' : '';
    $('trigger-text').textContent = 'trigger_index ' + D.trigger_index + ': your game applies its attack here';
    window.GROUND_READ_STATUS = { clip: clip.name, frame: frame, phase: phaseName(frame), look: state.look, floor: state.floor };
    requestAnimationFrame(render);
  }

  function group(hostId, entries, isOn, choose, className) {
    var host = $(hostId);
    host.innerHTML = '';
    entries.forEach(function (entry) {
      var b = document.createElement('button');
      b.type = 'button';
      b.textContent = entry.label;
      b.dataset.value = entry.value;
      if (className) b.className = className;
      if (entry.swatch) {
        b.style.background = entry.swatch;
        b.style.setProperty('--swatch', entry.swatch);
        b.setAttribute('aria-label', entry.value);
        b.textContent = '';
      }
      b.setAttribute('aria-pressed', String(isOn(entry.value)));
      b.addEventListener('click', function () { choose(entry.value); refresh(); });
      host.appendChild(b);
    });
  }

  function buildShapeButtons() {
    var host = $('shapes');
    Object.keys(D.shapes).forEach(function (name) {
      var b = document.createElement('button');
      b.type = 'button';
      b.dataset.value = name;
      var c = document.createElement('canvas');
      c.width = c.height = CELL;
      c.dataset.thumb = name;
      b.appendChild(c);
      b.appendChild(document.createTextNode(D.shapes[name]));
      b.addEventListener('click', function () { state.shape = name; start = performance.now(); refresh(); });
      host.appendChild(b);
    });
  }

  function refresh() {
    document.querySelectorAll('#shapes button').forEach(function (b) {
      b.setAttribute('aria-pressed', String(b.dataset.value === state.shape));
    });
    var dirs = D.clips.filter(function (c) { return c.shape === state.shape && c.direction; })
      .map(function (c) { return c.direction; });
    $('direction-block').hidden = !dirs.length;
    if (dirs.length && dirs.indexOf(state.direction) < 0) state.direction = dirs[0];
    group('directions', dirs.map(function (d) { return { value: d, label: d.toUpperCase() }; }),
      function (v) { return v === state.direction; }, function (v) { state.direction = v; start = performance.now(); });
    group('looks', Object.keys(D.looks).map(function (l) { return { value: l, label: l }; }),
      function (v) { return v === state.look; }, function (v) { state.look = v; });
    $('tint-block').hidden = !D.looks[state.look].tintable;
    group('tints', TINTS.map(function (t) { return { value: t[0], label: t[0], swatch: t[1] || '#ffffff' }; }),
      function (v) { return v === state.tint; }, function (v) { state.tint = v; }, 'swatch');
    group('floors', Object.keys(FLOOR_LABELS).map(function (f) { return { value: f, label: FLOOR_LABELS[f] }; }),
      function (v) { return v === state.floor; }, function (v) { state.floor = v; });
    group('endings', Object.keys(ENDINGS).map(function (e) { return { value: e, label: ENDINGS[e] }; }),
      function (v) { return v === state.ending; }, function (v) { state.ending = v; start = performance.now(); });
    group('speeds', Object.keys(SPEEDS).map(function (s) { return { value: s, label: SPEEDS[s] }; }),
      function (v) { return Number(v) === state.speed; }, function (v) { state.speed = Number(v); start = performance.now(); });
    drawThumbs();
  }

  function loadImage(src) {
    return new Promise(function (resolve, reject) {
      var img = new Image();
      img.onload = function () { resolve(img); };
      img.onerror = function () { reject(new Error('Could not load ' + src + '. Extract the whole ZIP before opening index.html.')); };
      img.src = src;
    });
  }

  var loads = Object.keys(D.looks).map(function (look) {
    return loadImage(D.looks[look].atlas).then(function (img) { atlases[look] = img; });
  }).concat(['dark', 'light'].map(function (f) {
    return loadImage('preview/floor-' + f + '.png').then(function (img) { floors[f] = img; });
  }));

  Promise.all(loads).then(function () {
    $('summary').textContent = Object.keys(D.shapes).length + ' shapes, ' + D.clips.length + ' clips, ' +
      Object.keys(D.looks).length + ' looks. Warning ' + (TOTAL - D.durations_ms.slice(D.trigger_index).reduce(function (a, b) { return a + b; }, 0)) +
      ' ms, then hold, then trigger or cancel.';
    buildShapeButtons();
    refresh();
    start = performance.now();
    requestAnimationFrame(render);
    window.GROUND_READ_READY = true;
  }).catch(function (e) { $('error').textContent = e.message; });
})();
