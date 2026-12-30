// For the lab alone. It scrolls the page to ?y= once it's drawn, and tells the lab's server where the page is, how far it's zoomed and whether the bar shows, whenever one of them changes. A tab opened at /ammy?go&from=420 scrolls 420, opens What's New, scrolls 900 and goes back, by itself. One opened at /ammy?gallery opens the first screenshot and closes it.
(function () {
  var last = '';
  function say(what, more) {
    var line = { what: what, y: Math.round(scrollY * 2) / 2, zoom: Math.round(visualViewport.scale * 100) / 100, bar: document.documentElement.classList.contains('scrolled'), window: innerWidth + 'x' + innerHeight, screen: screen.width + 'x' + screen.height, page: location.pathname, height: document.documentElement.scrollHeight };
    for (var k in more) line[k] = more[k];
    navigator.sendBeacon('/log', JSON.stringify(line));
  }
  addEventListener('error', function (e) { say('error', { message: e.message }); });
  addEventListener('load', function () {
    var y = new URLSearchParams(location.search).get('y');
    // The first page of a tab is drawn once its data has come.
    var tall = setInterval(function () {
      if (y && document.documentElement.scrollHeight < +y + innerHeight) return;
      clearInterval(tall);
      if (y) scrollTo({ top: +y, behavior: 'instant' });
      setTimeout(function () { say('ready'); }, 1200);
    }, 100);
    setInterval(function () {
      var now = [Math.round(scrollY), visualViewport.scale.toFixed(2), document.documentElement.className].join(' ');
      if (now !== last) say('at');
      last = now;
    }, 200);
  });
  // The spring that the bar's title takes each time it comes or goes, with the last places of the page and of the finger.
  var moves = [], finger = [];
  function keep(list, e, y) { list.push([Math.round(e.timeStamp * 10) / 10, Math.round(y * 10) / 10]); if (list.length > 6) list.shift(); }
  addEventListener('scroll', function (e) { keep(moves, e, scrollY); }, { passive: true });
  addEventListener('touchstart', function (e) { finger = []; keep(finger, e, e.touches[0].clientY); }, { passive: true });
  addEventListener('touchmove', function (e) { keep(finger, e, e.touches[0].clientY); }, { passive: true });
  new MutationObserver(function (all) {
    var bar = all[0].target;
    if (bar.className === 'page-bar') say('spring', { time: bar.style.getPropertyValue('--bar-time'), now: Math.round(performance.now()), moves: moves.slice(), finger: finger.slice(), version: location.search });
  }).observe(document, { attributes: true, attributeFilter: ['style'], subtree: true });
  // The bar built another way, to find what makes Safari stop drawing its parts as they begin to go.
  var BARS = {
    live: '',
    narrow: '.bar-hold { top: 0 !important; width: 50%; height: var(--bar-height) !important; } .page-bar { inset: auto auto 0 0 !important; width: 200%; }',
    inside: '.bar-hold { top: 0 !important; width: 50%; height: var(--bar-height) !important; } .page-bar { inset: auto auto 0 0 !important; width: 200%; } .bar-track { inset: 0 !important; }',
    fixed: '.bar-track { will-change: opacity !important; } .bar-hold { position: fixed !important; left: 0; right: 0; transform: translateY(0); }',
    own: '.bar-hold { will-change: transform; }',
    flat: '.bar-track { will-change: auto !important; }',
    short: '.bar-hold { top: 0 !important; height: var(--bar-height) !important; }',
    page: 'main .in-bar { opacity: 1 !important; visibility: visible !important; transition: none !important; }',
    blur: '.page-bar::before, .page-bar::after { -webkit-backdrop-filter: none !important; backdrop-filter: none !important; -webkit-mask: none !important; mask: none !important; } .page-bar::after { content: none !important; }',
    place: '.page-bar > * { transform: none !important; }',
    curve: '.page-bar { --bar-curve: cubic-bezier(.2, .8, .2, 1) !important; --bar-time: 1s !important; }',
    class: ''
  };
  var style = document.createElement('style'), query = new URLSearchParams(location.search), root = document.documentElement;
  function build(name) {
    style.textContent = '.mark { position: absolute; bottom: 20px; width: 8px; height: 8px; opacity: 1 !important; transition: none !important; transform: none !important; }' +
      (/&still/.test(location.search) ? '.page-bar { visibility: visible !important; transition: none !important; }' : '') +
      (/&layers/.test(location.search) ? '.page-bar::before, .page-bar::after, .page-bar > * { will-change: opacity, transform; }' : '') + BARS[name];
    // For "class", what the page's root is told goes to the bar's own box alone, so nothing else on the page changes with it.
    var track = document.querySelector('.bar-track'), list = root.classList;
    delete list.toggle; delete list.add; track.classList.remove('scrolled', 'moves');
    if (name === 'class') {
      list.remove('scrolled', 'moves');
      list.toggle = function (c, on) { return DOMTokenList.prototype.toggle.call(c === 'scrolled' ? track.classList : list, c, on); };
      list.add = function (c) { DOMTokenList.prototype.add.call(c === 'moves' ? track.classList : list, c); };
    }
  }
  // With &auto=live,narrow the page goes down and back to its top eight times for each of them, by itself.
  function tour() {
    var names = query.get('auto').split(','), trip = 0;
    (function next() {
      if (trip === names.length * 8) return say('done');
      var name = names[Math.floor(trip / 8)], first = trip % 8 === 0;
      if (first) build(name);
      setTimeout(function () {
        scrollTo({ top: 420, behavior: 'smooth' });
        setTimeout(function () { say('leave', { bar: name, trip: trip % 8 }); trip++; scrollTo({ top: 0, behavior: 'smooth' }); setTimeout(next, 1500); }, 1500);
      }, first ? 2500 : 0);
    })();
  }
  // At /ammy?marks the bar has three squares that never fade. The green one is beside the bar, the yellow one in it, and the magenta one in it but visible by itself. With &still the bar is never hidden, and with &layers its parts keep layers of their own. &v= takes one of the bars above.
  if (/[?]marks/.test(location.search)) addEventListener('load', function () {
    document.head.appendChild(style);
    var ready = setInterval(function () {
      var bar = document.querySelector('.page-bar');
      if (!bar) return;
      clearInterval(ready);
      [[bar.parentNode, 4, '#00ff00', 'inherit'], [bar, 16, '#ffff00', 'inherit'], [bar, 28, '#ff00ff', 'visible']].forEach(function (m) {
        var mark = document.createElement('i');
        mark.className = 'mark'; mark.style.cssText = 'left:' + m[1] + 'px;background:' + m[2] + ';visibility:' + m[3];
        m[0].appendChild(mark);
      });
      build(query.get('v') || 'live');
      if (query.has('auto')) setTimeout(tour, 1500);
    }, 50);
  });
  var slow = 0;
  function wait() { return slow ? 5600 : 1500; }
  // Opens the first screenshot, holds it on the screen and closes it.
  if (/[?]gallery/.test(location.search)) addEventListener('load', function () {
    var ready = setInterval(function () {
      var shot = document.querySelector('.shots .shot');
      if (!shot) return;
      clearInterval(ready);
      slow = document.querySelector('head > style');
      shot.scrollIntoView({ block: 'center', behavior: 'instant' });
      setTimeout(function () { say('open'); shot.click(); }, 1500);
      if (/gallery=stay/.test(location.search)) return;
      setTimeout(function () { say('close'); document.querySelector('.gallery-close').click(); }, 1500 + (slow ? 5000 : 2200));
      setTimeout(function () { say('done'); }, 3200 + (slow ? 9500 : 2200));
    }, 100);
  });
  var steps = [
    function () { scrollTo({ top: +new URLSearchParams(location.search).get('from') || 420, behavior: 'instant' }); setTimeout(function () { document.querySelector('#newTitle a').click(); }, 1300); },
    function () { scrollTo({ top: 900, behavior: 'instant' }); setTimeout(function () { history.back(); }, 1300); },
    function () { say('done'); }
  ];
  addEventListener('pageshow', function () {
    slow = document.querySelector('head > style');
    if (/[?]go/.test(location.search) && !sessionStorage.getItem('step')) sessionStorage.setItem('step', '0');
    var step = sessionStorage.getItem('step');
    if (step === null) return;
    sessionStorage.setItem('step', +step + 1);
    if (steps[step]) setTimeout(steps[step], wait());
  });
  addEventListener('pagereveal', function () { setTimeout(function () { say('reveal', { copy: !!document.querySelector('.last-page') }); }); });
})();
