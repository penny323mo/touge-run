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

  // Online rooms (two players): a dumb message pipe; the room rules live in the game (NetRoom).
  // Transport: Supabase Realtime broadcast when TOUGE_NET is configured (cross-device), otherwise a
  // BroadcastChannel (tabs of the same browser: local testing). Messages are short JSON strings.
  var TOUGE_NET = { url: '', key: '' };      // filled in when the Supabase project exists
  var SUPABASE_JS = 'https://cdn.jsdelivr.net/npm/@supabase/supabase-js@2.45.4/dist/umd/supabase.min.js';
  var net = { inbox: [], bye: '', state: 'closed', bc: null, ch: null, client: null, room: '' };
  function netPush(m) { if (typeof m === 'string' && m.length < 2000 && net.inbox.length < 500) { net.inbox.push(m); } }
  function loadSupabase(done) {
    if (window.supabase && window.supabase.createClient) { done(); return; }
    var sc = document.createElement('script');
    sc.src = SUPABASE_JS; sc.async = true;
    sc.onload = done;
    sc.onerror = function () { net.state = 'error'; };
    document.head.appendChild(sc);
  }
  window.__tougeNet = {
    open: function (room) {
      this.close();
      net.room = String(room).replace(/[^0-9A-Za-z]/g, '').slice(0, 12);
      net.inbox = [];
      if (TOUGE_NET.url && TOUGE_NET.key) {
        net.state = 'connecting';
        loadSupabase(function () {
          if (!window.supabase) { net.state = 'error'; return; }
          if (!net.client) { net.client = window.supabase.createClient(TOUGE_NET.url, TOUGE_NET.key, { auth: { persistSession: false } }); }
          net.ch = net.client.channel('touge-room-' + net.room, { config: { broadcast: { self: false, ack: false } } });
          net.ch.on('broadcast', { event: 'm' }, function (e) { if (e && e.payload) { netPush(e.payload.d); } });
          net.ch.subscribe(function (st) {
            if (st === 'SUBSCRIBED') { net.state = 'open'; }
            else if (st === 'CHANNEL_ERROR' || st === 'TIMED_OUT') { net.state = 'error'; }
            else if (st === 'CLOSED') { net.state = 'closed'; }
          });
        });
      } else if (typeof BroadcastChannel !== 'undefined') {
        net.bc = new BroadcastChannel('touge-room-' + net.room);
        net.bc.onmessage = function (e) { netPush(e.data); };
        net.state = 'open';
      } else {
        net.state = 'error';
      }
    },
    send: function (msg) {
      if (net.state !== 'open') { return; }
      if (net.bc) { net.bc.postMessage(msg); }
      else if (net.ch) { net.ch.send({ type: 'broadcast', event: 'm', payload: { d: msg } }); }
    },
    setBye: function (msg) { net.bye = msg; },
    drain: function () { var a = net.inbox; net.inbox = []; return JSON.stringify(a); },
    status: function () { return net.state + (TOUGE_NET.url ? '' : ':local'); },
    close: function () {
      if (net.bc) { net.bc.close(); net.bc = null; }
      if (net.ch && net.client) { net.client.removeChannel(net.ch); net.ch = null; }
      net.state = 'closed';
    }
  };
  window.addEventListener('pagehide', function () {
    if (net.state === 'open' && net.bye) { window.__tougeNet.send(net.bye); }
  });
})();
