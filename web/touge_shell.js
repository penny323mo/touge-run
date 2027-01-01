// TougeRun web shell additions (loaded via export html/head_include, before the engine).
(function () {
  // Allow content under the notch so safe-area insets are meaningful; block pinch/double-tap zoom.
  function fixViewport() {
    var m = document.querySelector('meta[name="viewport"]');
    if (!m) { m = document.createElement('meta'); m.name = 'viewport'; document.head.appendChild(m); }
    m.content = 'width=device-width, initial-scale=1.0, maximum-scale=1.0, user-scalable=no, viewport-fit=cover';
  }
  fixViewport();
  // Fetch already decodes compressed packs. Godot's HTTPRequest otherwise
  // tries to decompress them again or trusts the compressed byte count.
  var fetchOriginal = window.fetch;
  var packRoot = new URL('packs/', location.href).href;
  var releaseRoot, reserved;
  function releaseCourse() {
    if (!reserved) return;
    var active = reserved;
    reserved = null;
    clearTimeout(active.timer);
    active.consumer?.removeEventListener('abort', releaseCourse);
    active.controller.abort();
  }

  // A preload link alone can cause two transfers in WebKit. Reserve one
  // response until Godot requests the selected course, then let it validate
  // the bytes and mount the pack. Re-selection and retries always start clean.
  window.__tougeCourseLoader = function (tag) {
    if (!/^g_[a-f0-9]+_[0-9]+$/.test(tag)) return;
    releaseRoot = packRoot + tag + '/';
    return function (track) {
      var url = /^TRK-1[5-8]$/.test(track) && releaseRoot + 'course_trk' + track.slice(4) + '.pck';
      if (reserved && reserved.url === url) return;
      releaseCourse();
      if (!url || typeof AbortController === 'undefined' || window.navigator?.connection?.saveData) return;
      var controller = new AbortController();
      var pending = fetchOriginal.call(window, url, {signal: controller.signal});
      // Observe early failures even if the player changes course before delivery.
      pending.catch(function () {});
      // Also bound the interval before the engine starts its own HTTPRequest.
      reserved = {url, controller, pending, timer: setTimeout(releaseCourse, 20000)};
    };
  };

  // For a second race there may be no early download. Godot frees its
  // HTTPRequest but cannot abort a fetch still waiting for its headers.
  // Loading cards and the course selection they can take over arm transfers.
  // The garage and unrelated background work remain independent.
  var downloads = new Map();
  window.__tougePackDownload = function (name, state) {
    if (!releaseRoot || typeof AbortController === 'undefined' || !/^[a-z0-9_]+$/.test(name)) return;
    var url = releaseRoot + name + '.pck';
    if (state === 'begin') {
      if (!downloads.has(url)) downloads.set(url, {});
      return;
    }
    var active = downloads.get(url);
    downloads.delete(url);
    active?.finish?.(state === 'cancel');
  };

  function ordinaryGet(input, options) {
    if (input instanceof Request) {
      if ((options && Object.keys(options).length) || input.credentials !== 'same-origin' || input.cache !== 'default' ||
          input.mode !== 'cors' || input.redirect !== 'follow' || input.integrity) return false;
      options = input;
    } else if (options && Object.keys(options).some(k => !['method', 'headers', 'body', 'signal'].includes(k))) {
      return false;
    }
    if (!options) return true;
    if (options.signal?.aborted || options.body != null || (options.method && options.method !== 'GET')) return false;
    var headers = new Headers(options.headers);
    headers.delete('accept-encoding');  // Godot sets this. Browsers handle it internally.
    return headers.keys().next().done;
  }

  window.fetch = function (input, options) {
    var url = new URL(input instanceof Request ? input.url : input, location.href);
    var pending, stopBody, active = downloads.get(url.href);
    if (reserved && reserved.pending && reserved.url === url.href && ordinaryGet(input, options)) {
      pending = reserved.pending;
      reserved.pending = null;
      reserved.consumer = input instanceof Request ? input.signal : options?.signal;
      reserved.consumer?.addEventListener('abort', releaseCourse, {once: true});
      // The early loader already owns this exact download and its deadline.
      if (active) downloads.delete(url.href);
    } else if (active && !active.finish && ordinaryGet(input, options)) {
      var controller = new AbortController();
      var owner = input instanceof Request ? input.signal : options?.signal;
      var cancel = () => controller.abort();
      owner?.addEventListener('abort', cancel, {once: true});
      active.finish = function (aborted) {
        owner?.removeEventListener('abort', cancel);
        // Once a decoded reader is locked, close that reader first. Aborting
        // fetch concurrently can reject a second cancel() outside Godot.
        if (aborted) (stopBody || cancel)();
      };
      pending = fetchOriginal.call(window, input, {...options, signal: controller.signal});
    } else {
      pending = fetchOriginal.call(window, input, options);
    }
    if (!url.href.startsWith(packRoot) || !url.pathname.endsWith('.pck')) return pending;
    return pending.then(function (response) {
      if (response.status !== 200 || !response.headers.has('content-encoding')) return response;
      var headers = new Headers(response.headers);
      headers.delete('content-encoding');
      headers.delete('content-length');
      var body = response.body;
      // Only this release's measured shared city and four special course packs.
      var measured = releaseRoot && url.href.startsWith(releaseRoot) &&
        /^(city|course_trk1[5-8])\.pck$/.test(url.href.slice(releaseRoot.length));
      if (!measured || !body || typeof ReadableStream === 'undefined') {
        return new Response(body, {status: 200, headers: headers});
      }
      var wrapped = packStream(body.getReader(), headers);
      stopBody = wrapped.abort;
      return wrapped;
    });
  };

  // Godot drains a fetch read before it asks for the next one, usually on
  // another frame. Batch small decoded pieces up to HTTPRequest's 512 KiB.
  // Leave large browser chunks intact and stop reading when the game stops.
  function packStream(reader, headers) {
    var limit = 512 * 1024;
    var stopped = false, output;
    function stop(reason) {
      if (stopped) return;
      stopped = true;
      return reader.cancel(reason);
    }
    var stream = new ReadableStream({
      start(controller) { output = controller; },
      async pull(controller) {
        var buffer, used = 0, started = performance.now();
        while (!stopped) {
          var part;
          try { part = await reader.read(); }
          catch (error) { stopped = true; throw error; }
          if (stopped) return;
          if (part.done || part.value.length >= limit - used) {
            if (used) controller.enqueue(buffer.subarray(0, used));
            if (part.done) {
              stopped = true;
              controller.close();
            } else {
              controller.enqueue(part.value);
            }
            return;
          }
          if (!part.value.length) continue;
          if (!buffer) buffer = new Uint8Array(limit);
          buffer.set(part.value, used);
          used += part.value.length;
          // Keep progress moving on a slow connection.
          if (used >= limit * 3 / 4 || performance.now() - started >= 80) {
            controller.enqueue(buffer.subarray(0, used));
            return;
          }
        }
      },
      cancel: stop
    }, {highWaterMark: 0});
    var response = new Response(stream, {status: 200, headers: headers});
    // The exported engine calls abort() on the response when freeing a request.
    response.abort = function () {
      if (stopped) return;
      output.close();
      // Godot ignores the returned promise after freeing its HTTPRequest.
      // A concurrent abort by the upstream owner may already have won.
      return stop().catch(function (error) {
        if (error.name !== 'AbortError') console.warn('Pack stream cleanup failed', error);
      });
    };
    return response;
  }

  // An invited preview can carry its deployment-scoped invitation in the fragment.
  // Keep game links free of other URL parameters (debug starts, car overrides, etc.).
  window.__tougeShareDaily = function (day, text, title, copyLabel, closeLabel, metres, splits, splitLabel) {
    var url = new URL(location.pathname, location.origin);
    url.searchParams.set('daily', day);
    if (Number.isSafeInteger(metres) && metres >= 0 && metres <= 999999999) {
      url.searchParams.set('target', String(metres));
    }
    var invite = new URLSearchParams(location.hash.slice(1)).get('invite');
    if (location.hostname.endsWith('.vercel.app') && invite && /^[a-zA-Z0-9_-]{16,128}$/.test(invite)) {
      url.searchParams.set('_vercel_share', invite);
      url.hash = 'invite=' + invite;
    }
    offerLink(url, text, title, copyLabel, closeLabel, splits, splitLabel, 'splits');
  };

  // Start from a clean route. Never forward debugging options, invitation
  // parameters, a friend's previous result, a token or a private fragment.
  window.__tougeShareLap = function (route, text, title, copyLabel, closeLabel, gates, gatesLabel) {
    var lap = JSON.parse(route);
    var url = new URL(location.pathname, location.origin);
    url.searchParams.set('track', lap.track);
    url.searchParams.set('car', lap.car);
    if (lap.reverse) url.searchParams.set('dir', 'rev');
    if (lap.time) url.searchParams.set('time', lap.time);
    if (lap.weather) url.searchParams.set('weather', lap.weather);
    url.searchParams.set('beat', String(lap.ms));
    offerLink(url, text, title, copyLabel, closeLabel, gates, gatesLabel, 'gates');
  };

  function offerLink(url, text, title, copyLabel, closeLabel, splits, splitLabel, key) {
    var lap = key === 'gates';
    var payload = { title: title, text: text, url: url.href };
    function showLink() {
      if (document.querySelector('#touge-share-dialog')) { return; }
      var dialog = document.createElement('dialog');
      dialog.id = 'touge-share-dialog';
      dialog.setAttribute('aria-label', title);
      if (lap) {
        dialog.className = 'lap-invite';
        var route = document.createElement('p');
        route.textContent = text;
        dialog.appendChild(route);
      }
      var label = document.createElement('label');
      label.textContent = title;
      var input = document.createElement('input');
      input.value = url.href;
      input.readOnly = true;
      label.appendChild(input);
      dialog.appendChild(label);
      if (splits) {
        var option = document.createElement('label');
        var checkbox = document.createElement('input');
        checkbox.type = 'checkbox';
        checkbox.onchange = function () {
          if (checkbox.checked) { url.searchParams.set(key, splits); }
          else { url.searchParams.delete(key); }
          payload.url = input.value = url.href;
        };
        option.append(checkbox, splitLabel);
        dialog.appendChild(option);
      }
      function action(caption, fn) {
        var button = document.createElement('button');
        button.textContent = caption;
        button.onclick = fn;
        dialog.appendChild(button);
      }
      if (navigator.share) {
        action(title, function () {
          navigator.share(payload).then(function () { dialog.close(); }).catch(function () { input.select(); });
        });
      }
      action(copyLabel, function () {
        input.select();
        if (navigator.clipboard) {
          navigator.clipboard.writeText(lap ? url.href : text + '\n' + url.href).then(function () { dialog.close(); }).catch(function () { input.select(); });
        }
      });
      action(closeLabel, function () { dialog.close(); });
      dialog.onclose = function () { dialog.remove(); };
      document.body.appendChild(dialog);
      dialog.showModal();
      input.select();
    }
    if (!lap && !splits && navigator.share && navigator.userActivation && navigator.userActivation.isActive) {
      navigator.share(payload).catch(function (error) { if (error.name !== 'AbortError') { showLink(); } });
    } else { showLink(); }
  }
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
  // Several named channels at once (the room page listens to every room slot). Transport: Supabase
  // Realtime broadcast when TOUGE_NET is configured (cross-device), otherwise a BroadcastChannel
  // (tabs of the same browser: local testing). Messages are short JSON strings.
  // Supabase Realtime (broadcast only: no tables, no accounts). The publishable key is public by design.
  // Project shared with Penny's other Supabase project (free plan: two projects); channels are "touge-*".
  var TOUGE_NET = { url: 'https://djbhipofzbonxfqriovi.supabase.co', key: 'sb_publishable_DX7aNwHHI7tb6RUiWWe0qg_qPzuLcld' };
  if (/[?&]net=local\b/.test(location.search)) { TOUGE_NET = { url: '', key: '' }; }   // dev: same-browser tabs only
  var SUPABASE_JS = 'https://cdn.jsdelivr.net/npm/@supabase/supabase-js@2.45.4/dist/umd/supabase.min.js';
  var chans = {};            // name -> { inbox, state, bc, ch, bye }
  var client = null;
  var sbState = 'idle';      // idle | loading | ready | error
  var sbWaiting = [];
  function clean(name) { return String(name).replace(/[^0-9A-Za-z_-]/g, '').slice(0, 24); }
  function push(c, m) { if (typeof m === 'string' && m.length < 2000 && c.inbox.length < 500) { c.inbox.push(m); } }
  function withSupabase(done) {
    if (sbState === 'ready') { done(); return; }
    sbWaiting.push(done);
    if (sbState === 'loading') { return; }
    sbState = 'loading';
    var sc = document.createElement('script');
    sc.src = SUPABASE_JS; sc.async = true;
    sc.onload = function () {
      if (!window.supabase || !window.supabase.createClient) { sbState = 'error'; return; }
      client = window.supabase.createClient(TOUGE_NET.url, TOUGE_NET.key, { auth: { persistSession: false } });
      sbState = 'ready';
      var w = sbWaiting; sbWaiting = [];
      w.forEach(function (f) { f(); });
    };
    sc.onerror = function () { sbState = 'error'; };
    document.head.appendChild(sc);
  }
  function closeChan(c) {
    if (c.bc) { c.bc.close(); c.bc = null; }
    if (c.ch && client) { client.removeChannel(c.ch); c.ch = null; }
    c.state = 'closed';
  }
  window.__tougeNet = {
    open: function (name) {
      name = clean(name);
      if (chans[name]) { closeChan(chans[name]); }
      var c = { inbox: [], state: 'closed', bc: null, ch: null, bye: '' };
      chans[name] = c;
      if (TOUGE_NET.url && TOUGE_NET.key) {
        c.state = 'connecting';
        withSupabase(function () {
          if (chans[name] !== c) { return; }
          c.ch = client.channel('touge-' + name, { config: { broadcast: { self: false, ack: false } } });
          c.ch.on('broadcast', { event: 'm' }, function (e) { if (e && e.payload) { push(c, e.payload.d); } });
          c.ch.subscribe(function (st) {
            if (st === 'SUBSCRIBED') { c.state = 'open'; }
            else if (st === 'CHANNEL_ERROR' || st === 'TIMED_OUT') { c.state = 'error'; }
          });
        });
        setTimeout(function () { if (sbState === 'error' || sbState === 'loading') { c.state = 'error'; } }, 12000);
      } else if (typeof BroadcastChannel !== 'undefined') {
        c.bc = new BroadcastChannel('touge-' + name);
        c.bc.onmessage = function (e) { push(c, e.data); };
        c.state = 'open';
      } else {
        c.state = 'error';
      }
    },
    send: function (name, msg) {
      var c = chans[clean(name)];
      if (!c || c.state !== 'open') { return; }
      if (c.bc) { c.bc.postMessage(msg); }
      else if (c.ch) { c.ch.send({ type: 'broadcast', event: 'm', payload: { d: msg } }); }
    },
    setBye: function (name, msg) { var c = chans[clean(name)]; if (c) { c.bye = msg; } },
    drain: function (name) {
      var c = chans[clean(name)];
      if (!c) { return '[]'; }
      var a = c.inbox; c.inbox = []; return JSON.stringify(a);
    },
    status: function (name) {
      var c = chans[clean(name)];
      return (c ? c.state : 'closed') + (TOUGE_NET.url ? '' : ':local');
    },
    close: function (name) {
      var c = chans[clean(name)];
      if (c) { closeChan(c); delete chans[clean(name)]; }
    }
  };
  window.addEventListener('pagehide', function (event) {
    if (event.persisted) { return; }
    Object.keys(chans).forEach(function (k) { var c = chans[k]; if (c.state === 'open' && c.bye) { window.__tougeNet.send(k, c.bye); } });
  });
})();
