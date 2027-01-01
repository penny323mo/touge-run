(function () {
  'use strict';
  const root = document.getElementById('launch');
  const status = root.querySelector('[role=status]');
  const output = root.querySelector('output');
  const progress = root.querySelector('progress');
  const retry = root.querySelector('#launch-retry');
  const buttons = Array.from(root.querySelectorAll('[data-launch]'));
  const query = new URLSearchParams(location.search);
  const direct = ['track', 'car', 'dir', 's', 'daily', 'garage'].some(key => query.get(key)) ||
    ['traffic', 'rally'].some(key => query.get(key) === '1');
  const courses = {macau:'TRK-15', harbour:'TRK-16', twisk:'TRK-17', tokyo:'TRK-18'};
  // A previously cached shell may not have the optional early loader.
  const chooseCourse = window.__tougeCourseLoader?.('__TOUGE_PACK_TAG__') || (() => {});
  // WebAssembly and the base pack share the player's connection with the
  // course. Starting all three at once can spend the whole 20s course timeout
  // before Godot gets to it. Overlap engine setup, not its downloads.
  let gameFilesReady = false;
  function filesReady() {
    if (gameFilesReady) return;
    gameFilesReady = true;
    if (!direct) chooseCourse(courses[choice]);
    else if (!query.get('daily') && query.get('rally') !== '1') chooseCourse(query.get('track'));
  }
  const marks = {};
  const text = (zh, en) => english ? en : zh;
  const mark = key => {
    if (['packs', 'pack_error', 'pack_cancelled', 'failed'].includes(key)) chooseCourse(null);
    if (!(key in marks)) {
      marks[key] = Math.round(performance.now());
      performance.mark('touge-' + key);
      if (key === 'garage' && !failed) {
        status.textContent = text('準備車房', 'Preparing garage');
        progress.removeAttribute('value');
        output.textContent = '360°';
      }
    }
  };
  let english = query.get('lang') === 'en';
  let choice = '', claimed = false, failed = false;
  try {
    if (!query.has('lang')) english = localStorage.getItem('touge-language') === 'en';
  } catch (_) { /* Storage can be disabled. */ }
  function labels() {
    root.lang = english ? 'en' : 'zh-HK';
    root.querySelectorAll('button').forEach(button => {
      button.textContent = text(button.dataset.zh, button.dataset.en);
    });
  }
  function select(button) {
    if (failed || direct || claimed) return;
    choice = button.dataset.launch;
    if (gameFilesReady) chooseCourse(courses[choice]);
    buttons.forEach(b => b.setAttribute('aria-pressed', String(b === button)));
    status.textContent = text('準備中', 'Preparing') + ' · ' + button.textContent;
    mark('selected');
    if (marks.engine !== undefined) window.dispatchEvent(new Event('touge-launch'));
  }
  function keyboard(event) {
    if (event.key !== 'Enter' && event.key !== ' ') return;
    if (root.contains(event.target) && event.target.tagName === 'BUTTON') return;
    event.preventDefault();
    if (!event.repeat) (failed ? retry : buttons[0]).click();
  }
  let stall;
  let downloaded = 0;
  function watchDownload() {
    clearTimeout(stall);
    stall = setTimeout(fail, 30000);
  }
  function fail() {
    if (!root.isConnected || failed) return;
    clearTimeout(stall);
    failed = true;
    root.classList.add('failed');
    output.textContent = '';
    status.textContent = text('未能載入遊戲，請檢查網絡後再試。', 'Could not load. Check your connection and retry.');
    retry.hidden = false;
    mark('failed');
  }
  function close() {
    if (!root.isConnected || failed) return;
    clearTimeout(stall);
    document.removeEventListener('keydown', keyboard, true);
    root.remove();
    document.getElementById('canvas').focus();
  }
  labels();
  root.classList.toggle('direct', direct);
  buttons.forEach(button => button.addEventListener('click', () => select(button)));
  document.addEventListener('keydown', keyboard, true);
  retry.addEventListener('click', () => {
    try { sessionStorage.setItem('touge-retry', choice); } catch (_) {}
    location.reload();
  });
  status.textContent = text('載入遊戲', 'Loading');
  try {
    const saved = sessionStorage.getItem('touge-retry');
    sessionStorage.removeItem('touge-retry');
    const previous = buttons.find(b => b.dataset.launch === saved);
    if (previous) select(previous);
  } catch (_) {}
  window.__tougeStartup = {
    marks, mark, fail, close,
    progress(current, total) {
      if (failed || marks.engine !== undefined) return;
      if (current > downloaded) {
        downloaded = current;
        watchDownload();
      }
      if (!(total > 0)) return;
      progress.max = total;
      progress.value = current;
      output.textContent = Math.min(100, Math.floor(current * 100 / total)) + '%';
      if (current >= total) {
        filesReady();
        if (!choice) status.textContent = text('啟動引擎', 'Starting engine');
      }
    },
    take(lang) {
      if (claimed) return '';
      if (lang) {
        // A stalled transfer may finish before the player presses Retry.
        failed = false;
        root.classList.remove('failed');
        retry.hidden = true;
        english = lang === 'en';
        labels();
        clearTimeout(stall);
        mark('engine');
        filesReady(); // Fallback when the transfer length is unknown.
      }
      if (!choice && !direct) return 'pending';
      claimed = true;
      return choice;
    },
    ready() {
      if (failed || claimed) return;
      mark('showroom');
      root.classList.add('ready');
      root.classList.add('live');
      output.textContent = '';
      status.textContent = text('準備就緒', 'Ready');
    }
  };
  watchDownload();
  if (!direct) mark('menu');
}());
