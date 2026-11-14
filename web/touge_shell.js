// TougeRun web shell additions (loaded via export html/head_include, before the engine).
(function () {
  // Allow content under the notch so safe-area insets are meaningful; block pinch/double-tap zoom.
  function fixViewport() {
    var m = document.querySelector('meta[name="viewport"]');
    if (!m) { m = document.createElement('meta'); m.name = 'viewport'; document.head.appendChild(m); }
    m.content = 'width=device-width, initial-scale=1.0, maximum-scale=1.0, user-scalable=no, viewport-fit=cover';
  }
  fixViewport();
  document.addEventListener('DOMContentLoaded', function () {
    fixViewport();
    var p = document.createElement('div');
    p.id = 'touge-safe-probe';
    document.body.appendChild(p);
  });
  window.__tougeSafeArea = function () {
    var p = document.getElementById('touge-safe-probe');
    var cs = p ? getComputedStyle(p) : null;
    var f = function (k) { return cs ? parseFloat(cs[k]) || 0 : 0; };
    return { top: f('paddingTop'), right: f('paddingRight'), bottom: f('paddingBottom'), left: f('paddingLeft'),
             innerWidth: window.innerWidth, innerHeight: window.innerHeight, dpr: window.devicePixelRatio };
  };
  // iOS Safari: suppress gesture zoom and long-press menus that would steal touches mid-drive.
  ['gesturestart', 'gesturechange', 'gestureend'].forEach(function (t) {
    document.addEventListener(t, function (e) { e.preventDefault(); }, { passive: false });
  });
  document.addEventListener('contextmenu', function (e) { e.preventDefault(); });

  // Tilt steering: latest gravity reading from the motion sensor, in device axes. iOS only hands it
  // out after DeviceMotionEvent.requestPermission() is called inside a real tap, and the game's own
  // buttons fire outside the DOM event, so the request is made here on the next touchend / click.
  var tilt = { state: 'off', ax: 0, ay: 0, want: false, asked: false, timer: 0 };
  function onMotion(e) {
    var a = e.accelerationIncludingGravity;
    if (!a || a.x === null || a.y === null) { return; }
    tilt.ax = a.x; tilt.ay = a.y; tilt.state = 'on';
  }
  function startTilt() {
    window.addEventListener('devicemotion', onMotion);
    if (tilt.state !== 'on') { tilt.state = 'waiting'; }
    clearTimeout(tilt.timer);
    tilt.timer = setTimeout(function () { if (tilt.want && tilt.state === 'waiting') { tilt.state = 'nosensor'; } }, 2500);
  }
  function askTilt() {
    if (!tilt.want || tilt.asked || tilt.state === 'on' || tilt.state === 'denied') { return; }
    if (typeof DeviceMotionEvent === 'undefined') { tilt.state = 'unsupported'; return; }
    tilt.asked = true;
    if (typeof DeviceMotionEvent.requestPermission === 'function') {
      DeviceMotionEvent.requestPermission().then(function (r) {
        if (r === 'granted') { startTilt(); } else { tilt.state = 'denied'; }
      }).catch(function () { tilt.asked = false; tilt.state = 'needs_tap'; });
    } else {
      startTilt();
    }
  }
  ['touchend', 'click'].forEach(function (t) { document.addEventListener(t, askTilt, true); });
  window.__tougeTilt = {
    enable: function () {
      if (tilt.want) { return; }
      tilt.want = true;
      if (typeof DeviceMotionEvent !== 'undefined' && typeof DeviceMotionEvent.requestPermission === 'function') {
        tilt.state = 'needs_tap';        // asked on the next tap
      } else {
        askTilt();
      }
    },
    disable: function () {
      tilt.want = false; tilt.asked = false; tilt.state = 'off'; tilt.ax = 0; tilt.ay = 0;
      clearTimeout(tilt.timer);
      window.removeEventListener('devicemotion', onMotion);
    },
    packed: function () {
      return tilt.state + ',' + tilt.ax + ',' + tilt.ay + ',' + (window.innerWidth >= window.innerHeight ? 1 : 0);
    }
  };
})();
