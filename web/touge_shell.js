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
})();
