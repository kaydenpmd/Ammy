// Shared by the source page (index.html) and the app pages (app.html).
(function () {
  // source.json is served at the site's root. Change if you move it.
  var SOURCE_URL = new URL('/source.json', location.href).href;

  // Interface text, in one place. Pieces marked "sample" are the App Store's
  // own words, shown until the owner writes theirs (the wording page); the
  // rest is the old landing page's text.
  var TEXT = {
    title: "Kayden's Apps",                         // the source page's title, the owner's (26 Nov 2026)
    addSideStore: 'Add to SideStore',
    addAltStore: 'Add to AltStore',
    copy: 'Copy',
    copied: 'Copied',
    whatsNew: "What's new",
    version: function (v, build) { return 'Version ' + v + (build ? ' (build ' + build + ')' : ''); },
    information: 'Information',                     // sample
    developer: 'Developer',                         // sample
    size: 'Size',                                   // sample
    category: 'Category',                           // sample
    compatibility: 'Compatibility',                 // sample
    requires: function (v) { return 'Requires iOS ' + v + ' or later.'; },
    sha256: 'SHA-256',
    ipa: '.ipa',
    menu: 'Menu',                                   // the narrow window's menu button, to a screen reader
    moreBy: function (who) { return 'More by ' + who; },   // sample
    notFound: 'Not found',                          // the tab's title on a page that isn't there
    pageNotFound: "The page you're looking for can't be found.",   // Apple's Not found page, as it is
    error: 'An Error Occurred',                     // Apple's error page, as it is
    toSource: "View Kayden's Apps",                 // the capsule back to the source page
    unavailable: 'Source unavailable'               // the tab's title when source.json doesn't load
  };

  // Nothing shows until the page is drawn (store.css). frame() draws last,
  // and start() always ends in it.
  document.documentElement.classList.add('drawing');

  function el(tag, cls, text) {
    var e = document.createElement(tag);
    if (cls) e.className = cls;
    if (text != null) e.textContent = text;
    return e;
  }

  // An app's page is at /app/<slug>, the last part of its bundle ID.
  function slugOf(app) {
    var id = String(app.bundleIdentifier || app.name || '');
    return id.split('.').pop().toLowerCase().replace(/[^a-z0-9-]+/g, '-');
  }
  function appURL(app) { return '/app/' + encodeURIComponent(slugOf(app)); }

  // A size as its number and its unit, which the ribbon shows on two lines.
  function megabyteParts(n) {
    if (!n) return null;
    var mb = n / 1048576;
    return [mb >= 10 ? mb.toFixed(0) : mb.toFixed(1), 'MB'];
  }
  function megabytes(n) {
    var parts = megabyteParts(n);
    return parts ? parts.join(' ') : '';
  }

  // source.json's categories are lower case ("entertainment").
  function categoryName(c) {
    c = String(c || '');
    return c ? c.charAt(0).toUpperCase() + c.slice(1) : '';
  }

  // A release's date in the two forms Apple writes it. The website: "Oct 21"
  // in the current year, "12/03/2025" before it. The App Store app: its age,
  // "4h ago" or "1d ago". The app's forms under an hour and for a week or
  // more aren't captured, so those keep the full date.
  function releaseDates(iso) {
    var d = new Date(iso), now = new Date(), hours = (now - d) / 3600000;
    var web = d.toLocaleDateString(undefined, d.getFullYear() === now.getFullYear()
      ? { month: 'short', day: 'numeric' } : { year: 'numeric', month: '2-digit', day: '2-digit' });
    var app = hours >= 1 && hours < 24 ? Math.floor(hours) + 'h ago'
      : hours >= 24 && hours < 168 ? Math.floor(hours / 24) + 'd ago'
      : d.toLocaleDateString(undefined, { year: 'numeric', month: 'short', day: 'numeric' });
    return { web: web, app: app };
  }

  // `lazy` waits until the icon is laid out, so a phone, which hides the
  // frame, doesn't fetch the frame's icons.
  function icon(url, size, lazy) {
    var box = el('div', 'icon');
    if (url) {
      var img = el('img');
      if (lazy) img.loading = 'lazy';
      img.src = url; img.alt = ''; img.width = size; img.height = size;
      // Drawn with the page's first frame when it's already loaded, so a page
      // sliding in on a phone shows its icons from the start.
      img.decoding = 'sync';
      box.appendChild(img);
    }
    return box;
  }

  // ".ipa" with a circled down arrow before it, the label of every button
  // that downloads an app (the owner, 26 Nov 2026). The arrow is a character
  // of Pretendard, the font the site serves: U+E139 (store.css sets it in that
  // font). Not an SF Symbol, because Apple licenses those for apps on its own
  // platforms only.
  function ipaLabel() {
    var label = el('span');
    var symbol = el('span', 'symbol', '\uE139');
    symbol.setAttribute('aria-hidden', 'true');
    label.appendChild(symbol);
    label.appendChild(document.createTextNode(TEXT.ipa));
    return label;
  }

  // A lockup: icon, name, the subtitle or, as the App Store does for an app
  // without one, its category, and a button that downloads the app's .ipa,
  // in place of Apple's View (the owner, 26 Nov 2026: "remove the view
  // button ... actually give it an ipa button. and give it a download sf
  // symbol inside the button"), the symbol Pretendard's; an app with no .ipa
  // gets no button. The name links to the app's page, and store.css stretches that
  // link over the whole lockup, under the button, so the rest of the lockup
  // still opens the page.
  function lockup(app, small) {
    var box = el('div', 'lockup');
    box.appendChild(icon(app.iconURL, small ? 64 : 85));
    var meta = el('div', 'meta');
    var name = el('h3', 'name');
    var link = el('a', null, app.name);
    link.href = appURL(app);
    name.appendChild(link);
    meta.appendChild(name);
    var sub = app.subtitle || categoryName(app.category);
    if (sub) meta.appendChild(el('p', 'subtitle', sub));
    box.appendChild(meta);
    var v = (app.versions || [])[0] || {};
    if (v.downloadURL) {
      var button = el('a', 'get-button');
      button.appendChild(ipaLabel());
      button.href = v.downloadURL;
      if (small) box.appendChild(button); else meta.appendChild(button);
    }
    return box;
  }

  function sourceLinks(sideA, altA) {
    if (sideA) sideA.href = 'sidestore://source?url=' + SOURCE_URL;
    if (altA) altA.href = 'altstore://source?url=' + SOURCE_URL;
  }

  // The frame of Apple's website round the page's <main>: the sidebar, a top
  // bar with a menu under 484 px, and the footer. It shows only what the site
  // has: the source's name where Apple's wordmark is, the site's pages as the
  // sidebar's items, and the source's address in the footer. `here` is the
  // page's own item, '' for the source's page or an app's slug. `src` may be
  // null, when source.json didn't load.
  function frame(src, here) {
    var main = document.querySelector('main');
    var app = el('div', 'app-container');
    var nav = el('nav', 'navigation');
    var header = el('div', 'navigation-header');
    var menu = el('button', 'menuicon');
    menu.type = 'button';
    menu.setAttribute('aria-label', TEXT.menu);
    menu.setAttribute('aria-expanded', 'false');
    menu.innerHTML = '<span class="menuicon-bread menuicon-bread-top"><span class="menuicon-bread-crust menuicon-bread-crust-top"></span></span>' +
      '<span class="menuicon-bread menuicon-bread-bottom"><span class="menuicon-bread-crust menuicon-bread-crust-bottom"></span></span>';
    menu.addEventListener('click', function () {
      menu.setAttribute('aria-expanded', String(nav.classList.toggle('is-expanded')));
    });
    header.append(menu, el('span', 'wordmark', src && src.name || ''));
    var items = el('ul', 'navigation-items');
    function item(label, href, iconURL, current) {
      var li = el('li', current ? 'navigation-item selected' : 'navigation-item');
      var a = el('a');
      a.href = href;
      if (current) a.setAttribute('aria-current', 'page');
      var slot = el('span', 'navigation-item-icon');
      slot.appendChild(icon(iconURL, 18, true));
      a.append(slot, el('span', 'navigation-item-label', label));
      li.appendChild(a);
      items.appendChild(li);
    }
    item(TEXT.title, '/', src && src.iconURL || '/source-icon.jpg', here === '');
    ((src && src.apps) || []).forEach(function (a) { item(a.name, appURL(a), a.iconURL, here === slugOf(a)); });
    nav.append(header, items);
    var footer = el('footer', 'footer');
    footer.appendChild(el('p', null, SOURCE_URL));
    var column = el('div', 'main-column');
    main.parentNode.insertBefore(app, main);
    column.append(main, footer);
    app.append(nav, column);
    document.documentElement.classList.remove('drawing');
  }

  // A page with nothing to show: the page's own content hidden, one line in
  // its place and, unless the page is the source's own, the capsule back to
  // it. On a phone the page takes the App Store app's colours (store.css).
  function message(text, toSource) {
    var main = document.querySelector('main');
    for (var i = 0; i < main.children.length; i++) main.children[i].hidden = true;
    var box = el('div', 'message');
    box.appendChild(el('p', null, text));
    if (toSource) {
      var a = el('a', 'get-button', TEXT.toSource);
      a.href = '/';
      box.appendChild(a);
    }
    main.appendChild(box);
    document.documentElement.classList.remove('product', 'home');
    document.documentElement.classList.add('missing');
  }

  // The label says Copied only once the address is on the clipboard. It has
  // one timer, so an earlier tap's timer can't cut a later Copied short.
  var copyReset;
  function copySourceURL(button) {
    function result(copied, why) {
      clearTimeout(copyReset);
      button.textContent = copied ? TEXT.copied : TEXT.copy;
      if (copied) copyReset = setTimeout(function () { button.textContent = TEXT.copy; }, 1400);
      else console.warn('Copy failed:', why);
    }
    if (navigator.clipboard && navigator.clipboard.writeText) {
      navigator.clipboard.writeText(SOURCE_URL).then(function () { result(true); }, function (e) { result(false, e); });
    } else {
      var t = el('textarea'), ok = false;
      t.value = SOURCE_URL;
      document.body.appendChild(t); t.select();
      try { ok = document.execCommand('copy'); } catch (e) {}
      document.body.removeChild(t); result(ok, 'execCommand');
    }
  }

  // source.json, fetched fresh each time and kept for the session, so the
  // next page can draw itself from it at once. A page that slides in on a
  // phone has to have its content in its first frame.
  var CACHE = 'store.source';
  function loadSource() {
    return fetch(SOURCE_URL, { cache: 'no-cache' }).then(function (r) {
      if (!r.ok) throw new Error('HTTP ' + r.status);
      return r.text();
    }).then(function (text) {
      var src = JSON.parse(text);
      try { sessionStorage.setItem(CACHE, text); } catch (e) {}
      return src;
    });
  }
  function cachedSource() {
    try { var text = sessionStorage.getItem(CACHE); return text ? JSON.parse(text) : null; } catch (e) { return null; }
  }

  // Draws a page from source.json, and it always ends drawn, in its frame.
  // The session's copy draws at once, so a page that slides in on a phone has
  // its content in its first frame, and the copy is refreshed for next time.
  // Without a copy, the network's draws. draw(src, saved) draws the page's
  // content and returns its item in the frame (frame()'s `here`), or false,
  // having drawn nothing, to wait for the network's copy. When source.json
  // doesn't load, or drawing from it fails, failed() draws in its place and
  // returns the item.
  function start(draw, failed) {
    function log(e) { console.error('Could not draw the page from source.json:', e); }
    var saved = cachedSource(), here = false;
    if (saved) try { here = draw(saved, true); } catch (e) { log(e); }
    if (here !== false) {
      frame(saved, here);
      loadSource().catch(function (e) { console.warn('Could not refresh the saved source.json:', e); });
    } else {
      loadSource().then(function (src) { frame(src, draw(src, false)); }).catch(function (e) { log(e); frame(null, failed()); });
    }
  }

  // Which way a page moves on a phone (store.css, the view transition): one
  // reached by following a link on the site slides in over the page before
  // (iOS's push); any other arrival, as by going back, slides that page off
  // to uncover it (iOS's pop).
  var LINKED = 'store.linked';
  document.addEventListener('click', function (e) {
    var a = e.target.closest && e.target.closest('a[href]');
    if (a && a.origin === location.origin) try { sessionStorage.setItem(LINKED, '1'); } catch (x) {}
  }, true);
  window.addEventListener('pagereveal', function (e) {
    var linked = false;
    try { linked = sessionStorage.getItem(LINKED) === '1'; sessionStorage.removeItem(LINKED); } catch (x) {}
    if (!e.viewTransition) return;
    var root = document.documentElement;
    root.classList.toggle('pop', !linked);
    e.viewTransition.finished.then(function () { root.classList.remove('pop'); }, function () { root.classList.remove('pop'); });
  });

  window.Store = {
    TEXT: TEXT, el: el, slugOf: slugOf, appURL: appURL,
    megabytes: megabytes, megabyteParts: megabyteParts, categoryName: categoryName, releaseDates: releaseDates,
    icon: icon, lockup: lockup, ipaLabel: ipaLabel, sourceLinks: sourceLinks, copySourceURL: copySourceURL, message: message,
    start: start
  };
})();
