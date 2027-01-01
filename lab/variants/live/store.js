// Shared by the source page (index.html), the app pages (app.html), the pages
// behind them (version-history.html and details.html) and the Not found page
// (404.html).
(function () {
  // source.json is served at the site's root. Change if you move it.
  var SOURCE_URL = new URL('/source.json', location.href).href;
  var SITE_URL = new URL('/site.json', location.href).href;

  // Interface text, in one place. Pieces marked "sample" are the App Store's
  // own words. A line with a comment of its own says where its words come
  // from, and the rest are the old landing page's.
  var TEXT = {
    title: 'Kayden’s Apps',                         // the source page's title, the owner's (Nov 26, 2026)
    addSideStore: 'Add to SideStore',
    addAltStore: 'Add to AltStore',
    installAppDrop: 'Install with AppDrop',         // AppDrop's own link page is titled "Install Ammy" (Dec 17, 2026)
    copy: 'Copy Link',                              // Apple's words, in Safari's menu over a link
    copied: 'Copied',
    whatsNew: 'What’s New',
    more: 'more',                                   // sample, the button that opens shortened text
    version: function (v) { return 'Version ' + v; },   // no build number, the owner's choice (Dec 17, 2026)
    versionHistory: 'Version History',              // sample, the page What's New opens
    privacy: 'App Privacy',                         // sample
    privacyNote: function (app) { return 'If you choose to share app analytics, ' + app + ' sends the data below to its developer, {developer}. For more information, see {more}.'; },
    privacyIntro: function (app) { return 'When you first open ' + app + ', you choose whether to share app activity and errors with its developer, {developer}. ' + app + ' doesn’t share them without your permission. For more information, see {more}.'; },
    privacyRemoved: function (app, what) { return app + ' removes ' + what + ' before it shares anything.'; },
    privacyChange: function (app) { return 'To change your choice, go to Settings > Apps > ' + app + ', then turn Share App Analytics on or off.'; },
    analyticsOnGitHub: 'App Analytics on GitHub',
    unlinked: 'Data Not Linked to You',             // sample
    unlinkedNote: 'This data may be shared, but it isn’t linked to your identity:',
    unlinkedPurpose: 'This data may be shared for the purpose below, but it isn’t linked to your identity.',
    analytics: 'Analytics',                         // sample, the purpose
    notCollected: 'Data Not Collected',             // sample
    notCollectedNote: function (app) { return app + ' doesn’t send any data to its developer.'; },
    accessibility: 'Accessibility',                 // sample
    accessNote: function (app) { return app + ' works with these accessibility features.'; },
    supported: 'Supported Features',                // sample
    untested: 'Not tested yet.',
    untestedNote: function (app) { return app + '’s accessibility features haven’t been tested yet.'; },
    seeDetails: 'See Details',                      // sample, the Mac app's
    information: 'Information',                     // sample
    developer: 'Developer',                         // sample
    size: 'Size',                                   // sample
    category: 'Category',                           // sample
    compatibility: 'Compatibility',                 // sample
    requires: function (os) { return 'Requires ' + os + (/\d/.test(os) ? ' or later.' : '.'); },   // sample, such as "Requires iOS 18.0 or later." A name without a version, such as Flatpak, stands alone.
    sha256: 'SHA-256',
    github: 'GitHub',                               // where Apple has Developer Website (Dec 22, 2026)
    ipa: '.ipa',
    menu: 'Menu',                                   // the narrow window's menu button, to a screen reader
    back: 'Back',                                   // the Mac layout's button over an opened screenshot, to a screen reader
    close: 'Close',                                 // the other layouts' button there
    moreBy: function (who) { return 'More by ' + who; },   // sample
    seeAll: 'See All',                              // sample, the Mac app's
    preview: 'Preview',                             // sample, the iPhone app's heading over the screenshots
    screenshot: 'Screenshot',                       // sample, each screenshot, to a screen reader
    screenshots: function (platform) { return platform + ' App Previews and Screenshots'; },   // sample, to a screen reader
    platforms: function (names) { return names.join(', '); },   // sample, the row under the screenshots
    notFound: 'Not found',                          // the tab's title on a page that isn't there
    pageNotFound: "The page you're looking for can't be found.",   // Apple's Not found page, as it is
    error: 'An Error Occurred',                     // Apple's error page, as it is
    cannotConnect: 'Cannot Connect',                // the App Store apps' title on a page that doesn't load
    retry: 'Retry',                                 // sample, the button under it
    toSource: 'View Kayden’s Apps',                 // the capsule back to the source page
    unavailable: 'Source unavailable'               // the tab's title when source.json doesn't load
  };

  // What App Privacy's and Accessibility's cards list, by the names site.json
  // uses: the icon (SYMBOLS), the App Store's name for it, and for a feature
  // what the page behind the card says about it.
  var DATA = {
    identifiers: ['id-card', 'Identifiers'],
    usage: ['bar-chart', 'Usage Data'],
    diagnostics: ['settings', 'Diagnostics']
  };
  var FEATURES = {
    voiceover: ['volume-high', 'VoiceOver', 'Hear what’s on the screen, and control the app with gestures or a braille display.'],
    'voice-control': ['mic', 'Voice Control', 'Tap, swipe, and type with your voice.'],
    'larger-text': ['text', 'Larger Text', 'Make text at least twice as large as usual.'],
    dark: ['invert-mode', 'Dark Interface', 'Use the app on a dark background.'],
    shapes: ['shapes', 'Differentiate Without Color Alone', 'Tell things apart by text or shape, not only by color.'],
    contrast: ['contrast', 'Sufficient Contrast', 'Read text that stands out from its background.'],
    motion: ['pause-circle', 'Reduced Motion', 'Turn off moving text and large animations.']
  };

  // Nothing shows until the page is drawn (store.css). frame() draws last,
  // and start() always ends in it.
  document.documentElement.classList.add('drawing');

  // Text goes into a page through el(), textContent or a text node, never as a
  // string given to append(). A browser extension can put its own append() in
  // place of the browser's. One on an iPhone threw on a string, and every app's
  // page there ended in the error line (Dec 24, 2026).
  function el(tag, cls, text) {
    var e = document.createElement(tag);
    if (cls) e.className = cls;
    if (text != null) e.textContent = text;
    return e;
  }

  // Marks a name, an address or a hash that a browser's translation must leave
  // as it is, and returns the element.
  function noTranslate(e) {
    e.setAttribute('translate', 'no');
    return e;
  }

  // Moves the focus after the click `e`. Safari draws the focus ring when a
  // script moves the focus after a tap, so each move says whether a key made it.
  // A click made with a key has a detail of 0, as a key's own event does.
  function focus(target, e) { target.focus({ preventScroll: true, focusVisible: e.detail === 0 }); }

  // An app's page is at /<slug>, the last part of its bundle ID.
  function slugOf(app) {
    var id = String(app.bundleIdentifier || app.name || '');
    return id.split('.').pop().toLowerCase().replace(/[^a-z0-9-]+/g, '-');
  }
  function appURL(app) { return '/' + encodeURIComponent(slugOf(app)); }
  // An app's Version History, and the file with its versions that the page
  // lists, which the release scripts keep (keep_version, in build_source.py).
  function historyURL(app) { return appURL(app) + '/version-history'; }
  // The pages behind App Privacy and Accessibility (details.html).
  function privacyURL(app) { return appURL(app) + '/app-privacy'; }
  function accessURL(app) { return appURL(app) + '/accessibility'; }
  function versionsURL(slug) { return '/versions/' + encodeURIComponent(slug) + '.json'; }

  // An app's newest build, the first of its versions, or an empty object for
  // an app that has none.
  function newestVersion(app) { return (app.versions || [])[0] || {}; }

  // Every app the site lists, in the order its lists show them: the iOS apps
  // of source.json, which AltStore and SideStore read, then the desktop apps
  // of site.json, which only the site reads. A desktop app's version has a
  // download for each platform in place of the .ipa (scripts/build_site_app.py).
  function allApps(src, site) {
    return ((src && src.apps) || []).concat(site && Array.isArray(site.apps) ? site.apps : []);
  }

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

  // Writes a date in one of these forms. A form's formatter is made once, at
  // its first use, because making one takes a browser longer than using it,
  // and Version History has two dates for every version.
  var DATE_FORMS = {
    thisYear: { month: 'short', day: 'numeric' },
    earlier: { year: 'numeric', month: '2-digit', day: '2-digit' },
    full: { year: 'numeric', month: 'short', day: 'numeric' }
  }, formatters = {};
  function dateText(d, form) {
    formatters[form] = formatters[form] || new Intl.DateTimeFormat(undefined, DATE_FORMS[form]);
    return formatters[form].format(d);
  }

  // Returns a release's date in the two forms Apple writes it. The website:
  // "Oct 21" in the current year, "12/03/2025" before it. The App Store app:
  // its age, "4h ago" or "1d ago". The app's forms under an hour and for a
  // week or more aren't captured, so those keep the full date.
  function releaseDates(iso) {
    var d = new Date(iso), now = new Date(), hours = (now - d) / 3600000;
    var web = dateText(d, d.getFullYear() === now.getFullYear() ? 'thisYear' : 'earlier');
    var app = hours >= 1 && hours < 24 ? Math.floor(hours) + 'h ago'
      : hours >= 24 && hours < 168 ? Math.floor(hours / 24) + 'd ago'
      : dateText(d, 'full');
    return { web: web, app: app };
  }

  // A version's notes, with the date and `label`, which says which version it
  // is, as What's New and Version History show them.
  function release(v, label) {
    var box = el('div', 'whats-new'), facts = el('div', 'metadata');
    facts.appendChild(el('span', null, label));
    if (v.date) {
      var when = releaseDates(v.date), time = el('time');
      time.append(el('span', 'web', when.web), el('span', 'app', when.app));
      time.dateTime = v.date;
      facts.appendChild(time);
    }
    box.append(el('p', 'notes', v.localizedDescription), facts);
    return box;
  }

  // Cuts a paragraph to the lines store.css gives it, as the App Store does with
  // What's New. While some of the text is hidden, the last line ends in
  // "more", which opens the rest in its place. The text has an element of its
  // own inside the one that cuts it, whose height says whether it fits, after a
  // change of font, width or language too.
  function shorten(p) {
    var lines = el('span', 'lines'), text = el('span', null, p.textContent), more = el('button', 'more', TEXT.more);
    var fit = new ResizeObserver(function () { p.classList.toggle('cut', text.offsetHeight > lines.offsetHeight); });
    more.type = 'button';
    more.addEventListener('click', function (e) {
      fit.disconnect();
      more.remove();
      p.classList.remove('short', 'cut');
      p.tabIndex = -1;
      focus(p, e);
    });
    lines.appendChild(text);
    p.replaceChildren(lines, more);
    p.classList.add('short');
    fit.observe(text);
  }

  // With `lazy`, the browser fetches the icon only once it's laid out. A phone
  // hides the frame, so there the frame's icons have no address until the
  // layout changes. With an address, WebKit can keep a hidden icon's empty
  // place in its memory instead of the icon, and the next page would slide
  // without it at first.
  function icon(url, size, lazy) {
    var box = el('div', 'icon');
    if (url) {
      var img = el('img');
      if (lazy) img.loading = 'lazy';
      if (lazy && PHONE.matches) PHONE.addEventListener('change', function () { img.src = url; }, { once: true });
      else img.src = url;
      img.alt = ''; img.width = size; img.height = size;
      // The browser draws an icon that's already loaded in the page's first
      // frame, so a page sliding in on a phone shows its icons from the start.
      img.decoding = 'sync';
      box.appendChild(img);
    }
    return box;
  }

  // Returns `text` with an arrow into a tray before it, the label of every
  // button that downloads an app (the owner, Nov 26, 2026): ".ipa", or a
  // desktop app's platform. The owner chose the icon on Dec 24, 2026,
  // download-outline from Ionicons 8.1.1 (Ionicons-LICENSE.txt). It's as
  // Ionicons draws it, with the viewBox cut to its ink, and store.css gives it
  // its size and its lines. It isn't an SF Symbol, because Apple licenses
  // those only for apps on its own platforms.
  function downloadLabel(text) {
    var label = el('span');
    label.append(glyph('80 32 352 448', ['M336 176h40a40 40 0 0 1 40 40v208a40 40 0 0 1-40 40H136a40 40 0 0 1-40-40V216a40 40 0 0 1 40-40h40', 'm176 272 80 80 80-80M256 48v288'], 'symbol'),
      document.createTextNode(text));
    return label;
  }

  // Builds a lockup: the app's icon, its name, its subtitle, and a button that
  // downloads its .ipa. An app without a subtitle shows its category there, as
  // the App Store does. The button is in place of Apple's View, as the owner
  // asked on Nov 26, 2026: "remove the view button ... actually give it an ipa
  // button. and give it a download sf symbol inside the button". The symbol is
  // Ionicons', and an app with no .ipa gets no button, a desktop app
  // included, whose downloads are on its page. The button comes after the
  // text in every lockup, on the source's page and in More by alike, and
  // store.css puts it at the row's end or under the text, as each layout's
  // lockup has it. Where it would be at the row's end, a lockup with no
  // button gives its text the button's room, as the owner asked on Dec 17,
  // 2026: "give text the whole button's worth of space if the download
  // button is gone". The name links to the app's page, and store.css
  // stretches that link over the whole lockup, under the button, so the rest
  // of the lockup still opens the page. The name is an h2 on the source's
  // page, and an h3 in More by, under that section's h2.
  function lockup(app, small) {
    var box = el('div', 'lockup');
    box.appendChild(icon(app.iconURL, small ? 64 : 85));
    var meta = el('div', 'meta');
    var name = el(small ? 'h3' : 'h2', 'name');
    var link = noTranslate(el('a', null, app.name));
    link.href = appURL(app);
    name.appendChild(link);
    meta.appendChild(name);
    var sub = app.subtitle || categoryName(app.category);
    if (sub) meta.appendChild(el('p', 'subtitle', sub));
    box.appendChild(meta);
    var v = newestVersion(app);
    if (v.downloadURL) {
      var button = el('a', 'get-button');
      button.appendChild(downloadLabel(TEXT.ipa));
      button.href = v.downloadURL;
      box.appendChild(button);
    }
    return box;
  }

  function sourceLinks(sideA, altA) {
    sideA.href = 'sidestore://source?url=' + SOURCE_URL;
    altA.href = 'altstore://source?url=' + SOURCE_URL;
  }

  // The App Store's display classes of screenshots that the site shows, each
  // with its platform and the screens it's shown on, in points with the short
  // side first. A class's devices are the ones App Store Connect's screenshot
  // specifications list for it, read Dec 16, 2026, that run iOS 26 or
  // iPadOS 26. The Mac's one class takes 1280 x 800, 1440 x 900,
  // 2560 x 1600 and 2880 x 1800 pixels, the two screens below at 1x and 2x.
  // Windows has no App Store, so its class lists no screens, and a picture of
  // any size is its one picture. Linux has none either, and its class has a
  // picture of each desktop an app follows, as Issun's has GNOME's and KDE's.
  // Android's one class is a phone's, the 411 x 891 dp of Android Studio's
  // reference phone, the size Nuzzle's Android pictures are drawn at.
  var SHOT_CLASSES = {
    'iphone-dynamic-island-large': ['iPhone', [420, 912], [430, 932], [440, 956]],
    'iphone-face-id-large': ['iPhone', [414, 896], [428, 926]],
    'iphone-dynamic-island-medium': ['iPhone', [393, 852], [402, 874]],
    'iphone-face-id-medium': ['iPhone', [360, 780], [375, 812], [390, 844]],
    'iphone-home-button-medium': ['iPhone', [375, 667]],
    'ipad-13': ['iPad', [1024, 1366], [1032, 1376]],
    'ipad-11': ['iPad', [744, 1133], [820, 1180], [834, 1194], [834, 1210]],
    'ipad-10.5': ['iPad', [810, 1080], [834, 1112]],
    'ipad-9.7': ['iPad', [768, 1024]],
    'mac': ['Mac', [800, 1280], [900, 1440]],
    'windows': ['Windows'],
    'linux': ['Linux'],
    'android-phone': ['Android', [411, 891]]
  };

  // store.css's layouts, with its media queries: the Mac app's, the iPhone
  // app's, and the website's, which a tablet gets.
  var MAC = matchMedia('(hover: hover) and (pointer: fine) and (min-width: 1000px)');
  var PHONE = matchMedia('(hover: none) and (pointer: coarse) and (max-width: 599.98px), (hover: none) and (pointer: coarse) and (max-height: 599.98px)');
  var TOUCH = matchMedia('(hover: none) and (pointer: coarse)');

  // The reader's desktop system, by the name an app's downloads and pictures
  // have for it, or undefined on a touch screen and any other system. It comes
  // first on a desktop app's page. No layout uses it. userAgentData, where a
  // browser has it, says Windows, macOS or Linux, and tells ChromeOS from Linux.
  // navigator.platform says Win32, MacIntel or Linux x86_64.
  var agent = navigator.userAgentData, SYSTEM = TOUCH.matches ? undefined
    : { w: 'Windows', m: 'Mac', l: 'Linux' }[(agent && agent.platform || navigator.platform).charAt(0).toLowerCase()];

  // The kind of device of each platform in SHOT_CLASSES. The row under the
  // screenshots has one icon for each kind (DEVICES, below).
  var KINDS = { iPhone: 'phone', Android: 'phone', iPad: 'tablet', Mac: 'computer', Windows: 'computer', Linux: 'computer' };

  // The platforms in `names`, as one list for each kind of device. The kinds
  // are in the order of their first platforms, and a kind's platforms keep
  // theirs.
  function byKind(names) {
    var lists = [];
    names.forEach(function (name) {
      var same = names.filter(function (other) { return KINDS[other] === KINDS[name]; });
      if (same[0] === name) lists.push(same);
    });
    return lists;
  }

  // The platforms of the classes in `tags`, in the order in which the row
  // under the screenshots names them: the first of `wanted` that's among them,
  // then the others, with the platforms of one kind of device together.
  function platforms(tags, wanted) {
    var all = tags.map(function (tag) { return SHOT_CLASSES[tag][0]; });
    var first = wanted.find(function (platform) { return all.includes(platform); }) || all[0];
    return byKind(Array.from(new Set([first].concat(all)))).flat();
  }

  // The class of an app's screenshots that the App Store shows for a
  // platform, of the classes in `tags`. On a phone or tablet's own platform
  // (`own`), it's the class whose screen is nearest in size to this one.
  // Otherwise, as on a computer, it's the class of the largest screen. A
  // class that lists no screens, as Windows' doesn't, is its platform's only
  // class.
  function shotClass(tags, platform, own) {
    var w = Math.min(screen.width, screen.height), h = Math.max(screen.width, screen.height);
    var best = null, score = Infinity;
    tags.forEach(function (tag) {
      var c = SHOT_CLASSES[tag];
      if (c[0] !== platform) return;
      if (!best) best = tag;
      c.slice(1).forEach(function (s) {
        var d = own ? Math.hypot(s[0] - w, s[1] - h) : -s[0] * s[1];
        if (d < score) { score = d; best = tag; }
      });
    });
    return best;
  }

  // Apple's chevron from the row under its website's screenshots, with the
  // viewBox cut to the path's ink, which store.css places in each layout.
  // With `boxed`, the viewBox is the box Apple's website gives the same path
  // after a value in Information, 109.73 x 100, which store.css sizes and
  // places as Apple's stylesheet does.
  function chevronDown(boxed) {
    return glyph(boxed ? '0 0 109.73 100' : '12.461 23.019 84.805 47.739', 'M54.884 70.758c1.234 0 2.435-.477 3.286-1.431l37.78-38.673c.818-.829 1.316-1.885 1.316-3.139 0-2.538-1.907-4.496-4.444-4.496-1.192 0-2.383.528-3.202 1.295L52.251 62.483h5.225l-37.38-38.169c-.808-.767-1.907-1.295-3.139-1.295-2.549 0-4.496 1.958-4.496 4.496 0 1.254.508 2.32 1.326 3.15l37.822 38.673c.891.953 1.99 1.42 3.275 1.42');
  }

  // The icons in the row under the screenshots, one for each kind of device.
  // Apple's stores have an SF Symbol for each platform there, which Apple
  // licenses only for apps on its own platforms. The owner chose Ionicons on
  // Dec 22, 2026, and asked on Dec 24, 2026, that they stay as Ionicons draws
  // them, "but leave the gray fill", which is the App Store apps' own. With an
  // icon for each platform, Nuzzle's row had the same phone for iPhone and for
  // Android, and the owner wrote that day: "there are too many similar
  // platforms". So a kind of device has one icon. Each has the box round its
  // ink in Ionicons' 512-unit square, the screen to fill, which ends under the
  // lines, and the elements of version 8.1.1's file, word for word
  // (Ionicons-LICENSE.txt). They're phone-portrait-outline,
  // tablet-portrait-outline and laptop-outline.
  var DEVICES = {
    phone: ['112 0 288 512', 'M136 24h240v464H136z',
      '<rect width="256" height="480" x="128" y="16" rx="48" ry="48" fill="none" stroke="currentColor" stroke-linecap="round" stroke-linejoin="round" stroke-width="32px"/><path d="M176 16h24a8 8 0 0 1 8 8h0a16 16 0 0 0 16 16h64a16 16 0 0 0 16-16h0a8 8 0 0 1 8-8h24" fill="none" stroke="currentColor" stroke-linecap="round" stroke-linejoin="round" stroke-width="32px"/>'],
    tablet: ['64 0 384 512', 'M88 24h336v464H88z',
      '<rect width="352" height="480" x="80" y="16" rx="48" ry="48" fill="none" stroke="currentColor" stroke-linecap="round" stroke-linejoin="round" stroke-width="32px"/>'],
    computer: ['0 80 512 352', 'M56 104h400v288H56z',
      '<rect width="416" height="304" x="48" y="96" rx="32.14" ry="32.14" fill="none" stroke="currentColor" stroke-linejoin="round" stroke-width="32px"/><path d="M16 416h480" stroke="currentColor" stroke-linecap="round" stroke-miterlimit="10" stroke-width="32px"/>']
  };
  var masks = 0;

  // A kind of device's icon. Its drawing is a mask over one square in the
  // row's color, because the page shows through that color, and lines that
  // cross would come out darker.
  function device(kind) {
    var parts = DEVICES[kind], id = 'device-' + masks++, svg = glyph(parts[0], [], 'device ' + kind);
    svg.innerHTML = '<mask id="' + id + '"><path class="screen" d="' + parts[1] + '"/>' + parts[2] + '</mask><path mask="url(#' + id + ')" d="M0 0h512v512H0z"/>';
    return svg;
  }

  // The row that names platforms, by kind of device: each kind's icon, then
  // the names of its platforms.
  function platformLine(tag, cls, names) {
    var line = el(tag, cls), box = el('span', 'platform-names');
    byKind(names).forEach(function (same) {
      var group = el('span', 'platform-group');
      group.appendChild(device(KINDS[same[0]]));
      group.appendChild(document.createTextNode(TEXT.platforms(same)));
      box.appendChild(group);
    });
    line.appendChild(box);
    return line;
  }

  // The icons on the cards of App Privacy and Accessibility and on the pages
  // behind them, where Apple's stores have SF Symbols. They're Ionicons too,
  // the elements of version 8.1.1's files word for word, by the files' names.
  var SYMBOLS = {
    'unlink-outline': '<path fill="none" stroke="currentColor" stroke-linecap="round" stroke-linejoin="round" stroke-width="36" d="M208 352h-64a96 96 0 0 1 0-192h64M304 160h64a96 96 0 0 1 0 192h-64"/>',
    'checkmark-circle-outline': '<path d="M448 256c0-106-86-192-192-192S64 150 64 256s86 192 192 192 192-86 192-192Z" fill="none" stroke="currentColor" stroke-miterlimit="10" stroke-width="32px"/><path d="M352 176 217.6 336 160 272" fill="none" stroke="currentColor" stroke-linecap="round" stroke-linejoin="round" stroke-width="32px"/>',
    'id-card': '<path d="M368 16H144a64.07 64.07 0 0 0-64 64v352a64.07 64.07 0 0 0 64 64h224a64.07 64.07 0 0 0 64-64V80a64.07 64.07 0 0 0-64-64m-34.52 268.51c7.57 8.17 11.27 19.16 10.39 30.94C342.14 338.91 324.25 358 304 358s-38.17-19.09-39.88-42.55c-.86-11.9 2.81-22.91 10.34-31S292.4 272 304 272a39.65 39.65 0 0 1 29.48 12.51M192 80a16 16 0 0 1 16-16h96a16 16 0 0 1 0 32h-96a16 16 0 0 1-16-16m189 363.83a12.05 12.05 0 0 1-9.31 4.17H236.31a12.05 12.05 0 0 1-9.31-4.17 13 13 0 0 1-2.76-10.92c3.25-17.56 13.38-32.31 29.3-42.66C267.68 381.06 285.6 376 304 376s36.32 5.06 50.46 14.25c15.92 10.35 26.05 25.1 29.3 42.66a13 13 0 0 1-2.76 10.92"/>',
    'bar-chart': '<path d="M480 496H48a32 32 0 0 1-32-32V32a16 16 0 0 1 32 0v432h432a16 16 0 0 1 0 32"/><path d="M156 432h-40a36 36 0 0 1-36-36V244a36 36 0 0 1 36-36h40a36 36 0 0 1 36 36v152a36 36 0 0 1-36 36M300 432h-40a36 36 0 0 1-36-36V196a36 36 0 0 1 36-36h40a36 36 0 0 1 36 36v200a36 36 0 0 1-36 36M443.64 432h-40a36 36 0 0 1-36-36V132a36 36 0 0 1 36-36h40a36 36 0 0 1 36 36v264a36 36 0 0 1-36 36"/>',
    'settings': '<circle cx="256" cy="256" r="48"/><path d="m470.39 300-.47-.38-31.56-24.75a16.11 16.11 0 0 1-6.1-13.33v-11.56a16 16 0 0 1 6.11-13.22L469.92 212l.47-.38a26.68 26.68 0 0 0 5.9-34.06l-42.71-73.9a1.6 1.6 0 0 1-.13-.22A26.86 26.86 0 0 0 401 92.14l-.35.13-37.1 14.93a15.94 15.94 0 0 1-14.47-1.29q-4.92-3.1-10-5.86a15.94 15.94 0 0 1-8.19-11.82l-5.59-39.59-.12-.72A27.22 27.22 0 0 0 298.76 26h-85.52a26.92 26.92 0 0 0-26.45 22.39l-.09.56-5.57 39.67a16 16 0 0 1-8.13 11.82 175 175 0 0 0-10 5.82 15.92 15.92 0 0 1-14.43 1.27l-37.13-15-.35-.14a26.87 26.87 0 0 0-32.48 11.34l-.13.22-42.77 73.95a26.71 26.71 0 0 0 5.9 34.1l.47.38 31.56 24.75a16.11 16.11 0 0 1 6.1 13.33v11.56a16 16 0 0 1-6.11 13.22L42.08 300l-.47.38a26.68 26.68 0 0 0-5.9 34.06l42.71 73.9a1.6 1.6 0 0 1 .13.22 26.86 26.86 0 0 0 32.45 11.3l.35-.13 37.07-14.93a15.94 15.94 0 0 1 14.47 1.29q4.92 3.11 10 5.86a15.94 15.94 0 0 1 8.19 11.82l5.56 39.59.12.72A27.22 27.22 0 0 0 213.24 486h85.52a26.92 26.92 0 0 0 26.45-22.39l.09-.56 5.57-39.67a16 16 0 0 1 8.18-11.82c3.42-1.84 6.76-3.79 10-5.82a15.92 15.92 0 0 1 14.43-1.27l37.13 14.95.35.14a26.85 26.85 0 0 0 32.48-11.34 3 3 0 0 1 .13-.22l42.71-73.89a26.7 26.7 0 0 0-5.89-34.11m-134.48-40.24a80 80 0 1 1-83.66-83.67 80.21 80.21 0 0 1 83.66 83.67"/>',
    'accessibility-outline': '<circle cx="256" cy="56" r="40" fill="none" stroke="currentColor" stroke-linejoin="round" stroke-width="32"/><path fill="none" stroke="currentColor" stroke-linejoin="round" stroke-width="32" d="M204.23 274.44c2.9-18.06 4.2-35.52-.5-47.59-4-10.38-12.7-16.19-23.2-20.15L88 176.76c-12-4-23.21-10.7-24-23.94-1-17 14-28 29-24 0 0 88 31.14 163 31.14s162-31 162-31c18-5 30 9 30 23.79 0 14.21-11 19.21-24 23.94l-88 31.91c-8 3-21 9-26 18.18-6 10.75-5 29.53-2.1 47.59l5.9 29.63 37.41 163.9c2.8 13.15-6.3 25.44-19.4 27.74S308 489 304.12 476.28l-37.56-115.93q-2.71-8.34-4.8-16.87L256 320l-5.3 21.65q-2.52 10.35-5.8 20.48L208 476.18c-4 12.85-14.5 21.75-27.6 19.46s-22.4-15.59-19.46-27.74l37.39-163.83Z"/>',
    'volume-high': '<path d="M232 416a23.88 23.88 0 0 1-14.2-4.68 8 8 0 0 1-.66-.51L125.76 336H56a24 24 0 0 1-24-24V200a24 24 0 0 1 24-24h69.75l91.37-74.81a8 8 0 0 1 .66-.51A24 24 0 0 1 256 120v272a24 24 0 0 1-24 24M320 336a16 16 0 0 1-14.29-23.19c9.49-18.87 14.3-38 14.3-56.81 0-19.38-4.66-37.94-14.25-56.73a16 16 0 0 1 28.5-14.54C346.19 208.12 352 231.44 352 256c0 23.86-6 47.81-17.7 71.19A16 16 0 0 1 320 336"/><path d="M368 384a16 16 0 0 1-13.86-24C373.05 327.09 384 299.51 384 256c0-44.17-10.93-71.56-29.82-103.94a16 16 0 0 1 27.64-16.12C402.92 172.11 416 204.81 416 256c0 50.43-13.06 83.29-34.13 120a16 16 0 0 1-13.87 8"/><path d="M416 432a16 16 0 0 1-13.39-24.74C429.85 365.47 448 323.76 448 256c0-66.5-18.18-108.62-45.49-151.39a16 16 0 1 1 27-17.22C459.81 134.89 480 181.74 480 256c0 64.75-14.66 113.63-50.6 168.74A16 16 0 0 1 416 432"/>',
    'mic': '<path d="M192 448h128M384 208v32c0 70.4-57.6 128-128 128h0c-70.4 0-128-57.6-128-128v-32M256 368v80" fill="none" stroke="currentColor" stroke-linecap="round" stroke-linejoin="round" stroke-width="32px"/><path d="M256 320a78.83 78.83 0 0 1-56.55-24.1A80.9 80.9 0 0 1 176 239V128a79.69 79.69 0 0 1 80-80c44.86 0 80 35.14 80 80v111c0 44.66-35.89 81-80 81"/>',
    'text': '<path d="m292.6 407.78-120-320a22 22 0 0 0-41.2 0l-120 320a22 22 0 0 0 41.2 15.44l36.16-96.42a2 2 0 0 1 1.87-1.3h122.74a2 2 0 0 1 1.87 1.3l36.16 96.42a22 22 0 0 0 41.2-15.44m-185.84-129 43.37-115.65a2 2 0 0 1 3.74 0l43.37 115.67a2 2 0 0 1-1.87 2.7h-86.74a2 2 0 0 1-1.87-2.7ZM400.77 169.5c-41.72-.3-79.08 23.87-95 61.4a22 22 0 0 0 40.5 17.2c8.88-20.89 29.77-34.44 53.32-34.6 32.32-.22 58.41 26.5 58.41 58.85a1.5 1.5 0 0 1-1.45 1.5c-21.92.61-47.92 2.07-71.12 4.8-54.75 6.44-87.43 36.29-87.43 79.85 0 23.19 8.76 44 24.67 58.68C337.6 430.93 358 438.5 380 438.5c31 0 57.69-8 77.94-23.22h.06a22 22 0 1 0 44 .19v-143c0-56.18-45-102.56-101.23-102.97M380 394.5c-17.53 0-38-9.43-38-36 0-10.67 3.83-18.14 12.43-24.23 8.37-5.93 21.2-10.16 36.14-11.92 21.12-2.49 44.82-3.86 65.14-4.47a2 2 0 0 1 2 2.1C455 370.1 429.46 394.5 380 394.5"/>',
    'invert-mode': '<circle cx="256" cy="256" r="208" fill="none" stroke="currentColor" stroke-miterlimit="10" stroke-width="32"/><path d="M256 176v160a80 80 0 0 0 0-160M256 48v128a80 80 0 0 0 0 160v128c-114.88 0-208-93.12-208-208S141.12 48 256 48"/>',
    'shapes': '<path d="M336 336H32a16 16 0 0 1-14-23.81l152-272a16 16 0 0 1 27.94 0l152 272A16 16 0 0 1 336 336"/><path d="M336 160a161 161 0 0 0-32.57 3.32l74.47 133.27A48 48 0 0 1 336 368H183.33A160 160 0 1 0 336 160"/>',
    'contrast': '<path d="M256 32A224 224 0 0 0 97.61 414.39 224 224 0 1 0 414.39 97.61 222.53 222.53 0 0 0 256 32M64 256c0-105.87 86.13-192 192-192v384c-105.87 0-192-86.13-192-192"/>',
    'pause-circle': '<path d="M256 48C141.31 48 48 141.31 48 256s93.31 208 208 208 208-93.31 208-208S370.69 48 256 48m-32 272a16 16 0 0 1-32 0V192a16 16 0 0 1 32 0Zm96 0a16 16 0 0 1-32 0V192a16 16 0 0 1 32 0Z"/>'
  };
  function symbol(name) {
    var svg = glyph('0 0 512 512', [], 'ionicon');
    svg.innerHTML = SYMBOLS[name];
    return svg;
  }

  // A list of `items`, each an <li>. The role keeps it a list for VoiceOver in
  // Safari, which drops one that has no bullets.
  function list(cls, items) {
    var ul = el('ul', cls);
    ul.setAttribute('role', 'list');
    ul.append.apply(ul, items);
    return ul;
  }
  // An item of such a list: an icon beside `nodes`.
  function symbolItem(name, nodes) {
    var li = el('li'), text = el('div');
    text.append.apply(text, nodes);
    li.append(symbol(name), text);
    return li;
  }

  // A paragraph of `text`, with an element of `marks` for each name in braces.
  function paragraph(text, marks, cls) {
    var p = el('p', cls);
    text.split(/\{(\w+)\}/).forEach(function (part, i) {
      p.appendChild(i % 2 ? marks[part] : document.createTextNode(part));
    });
    return p;
  }
  // A paragraph about what an app shares, which names the developer and links
  // to App Analytics in the app's README, or to `readme`, the words and the
  // heading in site.json of an app that names it something else there.
  function privacyText(app, text, cls, readme) {
    readme = readme || [TEXT.analyticsOnGitHub, 'app-analytics'];
    var more = el('a', null, readme[0]);
    more.href = repoURL(newestVersion(app)) + '#' + readme[1];
    return paragraph(text, { developer: el('b', null, 'Kayden'), more: more }, cls);
  }

  // An SVG of one path, or of a list of paths, which screen readers skip.
  function glyph(viewBox, paths, cls) {
    var NS = 'http://www.w3.org/2000/svg', svg = document.createElementNS(NS, 'svg');
    svg.setAttribute('viewBox', viewBox);
    svg.setAttribute('aria-hidden', 'true');
    if (cls) svg.setAttribute('class', cls);
    [].concat(paths).forEach(function (d) {
      var path = document.createElementNS(NS, 'path');
      path.setAttribute('d', d);
      svg.appendChild(path);
    });
    return svg;
  }

  // The address of an app's page on GitHub, from its newest version's download
  // there, or '' when the download is somewhere else.
  function repoURL(v) {
    var m = String(v.downloadURL || ((v.downloads || [])[0] || {}).downloadURL || '').match(/^https:\/\/github\.com\/[^\/]+\/[^\/]+/);
    return m ? m[0] : '';
  }

  // A link to an app's page on GitHub: the word, then GitHub's mark, which the
  // Mac and phone layouts show where Apple's apps have a glyph.
  function repoLink(url) {
    var a = el('a', 'repo');
    a.href = url;
    a.append(noTranslate(el('span', null, TEXT.github)), glyph('0 0 24 24', 'M10.226 17.284c-2.965-.36-5.054-2.493-5.054-5.256 0-1.123.404-2.336 1.078-3.144-.292-.741-.247-2.314.09-2.965.898-.112 2.111.36 2.83 1.01.853-.269 1.752-.404 2.853-.404 1.1 0 1.999.135 2.807.382.696-.629 1.932-1.1 2.83-.988.315.606.36 2.179.067 2.942.72.854 1.101 2 1.101 3.167 0 2.763-2.089 4.852-5.098 5.234.763.494 1.28 1.572 1.28 2.807v2.336c0 .674.561 1.056 1.235.786 4.066-1.55 7.255-5.615 7.255-10.646C23.5 6.188 18.334 1 11.978 1 5.62 1 .5 6.188.5 12.545c0 4.986 3.167 9.12 7.435 10.669.606.225 1.19-.18 1.19-.786V20.63a2.9 2.9 0 0 1-1.078.224c-1.483 0-2.359-.808-2.987-2.313-.247-.607-.517-.966-1.034-1.033-.27-.023-.359-.135-.359-.27 0-.27.45-.471.898-.471.652 0 1.213.404 1.797 1.235.45.651.921.943 1.483.943.561 0 .92-.202 1.437-.719.382-.381.674-.718.944-.943'));
    return a;
  }

  // A list of an app's pictures of one class, with the class `cls` and the
  // class of its platform's kind of device (KINDS), which store.css names
  // after Apple's platform of that kind. With `app`, each picture is a button
  // that opens it larger.
  function pictures(cls, tag, pics, app) {
    var platform = SHOT_CLASSES[tag][0];
    var list = el('ul', cls + ' ' + { phone: 'iphone', tablet: 'ipad', computer: 'mac' }[KINDS[platform]]);
    list.setAttribute('role', 'list');
    pics.forEach(function (pic, i) {
      var li = el('li'), shot = el(app ? 'button' : 'div', 'shot ' + tag), img = el('img');
      shot.style.setProperty('--ratio', pic.width / pic.height);
      if (app) {
        shot.type = 'button';
        shot.addEventListener('click', function (e) { gallery(app, tag, pics, i, e); });
      }
      // Safari's engine starts the fetch at src, so `loading` comes first.
      img.loading = 'lazy'; img.decoding = 'async';
      if (app) img.addEventListener('load', glass);
      img.src = pic.url; img.alt = TEXT.screenshot; img.width = pic.width; img.height = pic.height;
      shot.appendChild(img);
      li.appendChild(shot);
      list.appendChild(li);
    });
    return list;
  }

  // A bar for the top of the window, with an app's icon and name in it, or a
  // page's title alone. Each layout shows what its platform's bar has
  // (store.css).
  function titleBar(cls, name, iconURL) {
    var box = el('div', cls), text = el('span', 'bar-name', name);
    if (iconURL) { box.appendChild(icon(iconURL, 40)); noTranslate(text); }
    box.appendChild(text);
    return box;
  }

  // The bar over a page that has scrolled. Once the page's title, or an app's
  // icon, is under it, <html> gets the class "scrolled", and store.css brings
  // the bar in and fades what it shows, the class "in-bar", from the page.
  // That's when it ends 44 px from the window's top, so the bar covers it and
  // nothing under it. The observer's first report is of the page as it opened,
  // and a page that opens scrolled has its bar at once. From the second on, the
  // class "moves" gives all of it its motion. Screen readers skip the title in
  // the bar, because the page has the same one.
  function pageBar(main) {
    var title = main.querySelector('h1'), art = main.querySelector('.hero .icon img'), shown = art ? art.parentNode : title;
    var track = el('div', 'bar-track'), hold = el('div', 'bar-hold'), bar = el('div', 'page-bar'), name = titleBar('bar-title', title.textContent, art && art.src), button = barButton(main), speed = scrollSpeed(), opened, away;
    track.appendChild(hold).appendChild(bar);
    name.setAttribute('aria-hidden', 'true');
    bar.appendChild(name);
    if (button) bar.appendChild(button);
    shown.classList.add('in-bar');
    function look(place) {
      if (away) return;
      // A title that's out of view beside the window, as in a page that slides
      // in, isn't under the bar.
      var scrolled = place.bottom < 44;
      if (opened) { barSpring(bar, scrolled ? .45 : .7, speed()); root.classList.add('moves'); }
      opened = true;
      root.classList.toggle('scrolled', scrolled);
    }
    new IntersectionObserver(function (seen) { look(seen.pop().boundingClientRect); }, { rootMargin: '-44px 0px 0px 0px' }).observe(shown);
    // Safari on an iPhone keeps a page whole when another follows it. As the page
    // comes back, Safari first tells it that it's at its top, and 60 to 80 ms
    // later where it was. So the bar stays as it was left for half a second.
    addEventListener('pagehide', function () { away = true; });
    addEventListener('pageshow', function (e) {
      if (e.persisted) setTimeout(function () { away = false; look(shown.getBoundingClientRect()); }, 500);
    });
    return track;
  }

  // The spring that brings in what's in the bar, or takes it out, as ktiays's
  // UiUi has it (setInlineTitleHidden in NavigationBar/Internal/ContentView.cpp,
  // read at 02fb420). The faster the page scrolls, up to 2000 px a second, the
  // shorter the spring's response, down to half, and the bigger its bounce, up to
  // .4. UiUi brings a title in at the speed of the scroll that last took one out.
  // Here both go by the scroll at hand, as the owner asked on Dec 25, 2026: "nav
  // bar animation speed should vary with scroll speed". The curve is drawn over
  // 1.5 times the response, and the spring is at rest by then.
  function barSpring(bar, response, speed) {
    var fast = Math.min(Math.abs(speed) / 2000, 1), damping = 1 - .4 * fast, wave = Math.sqrt(1 - damping * damping), curve = [];
    for (var i = 0; i < 40; i++) {
      var t = 3 * Math.PI * i / 40;
      curve.push((1 - Math.exp(-damping * t) * (Math.cos(wave * t) + damping * (wave ? Math.sin(wave * t) / wave : t))).toFixed(4));
    }
    bar.style.setProperty('--bar-curve', 'linear(' + curve + ', 1)');
    bar.style.setProperty('--bar-time', 1.5 * response * (1 - fast / 2) + 's');
  }
  // How fast the page scrolls, in px a second. As UiUi does with a finger's, it
  // takes a fifth of the last move's speed and the rest from the one before, and
  // starts over with each new scroll, here after .13 s without a move. How long a
  // scroll's first move took isn't known, so it counts as one frame. Safari can
  // report the title under the bar before it reports that move.
  function scrollSpeed() {
    var place = scrollY, time = 0, last, speed = 0;
    function first() { return 60 * (scrollY - place); }
    addEventListener('scroll', function (e) {
      var passed = Math.max(e.timeStamp - time, 1), rest = passed > 130, move = rest ? first() : 1000 * (scrollY - place) / passed;
      speed = rest || last === undefined ? move : .2 * move + .8 * last;
      place = scrollY; time = e.timeStamp; last = rest ? undefined : move;
    }, { passive: true });
    return function () { return performance.now() - time > 130 ? first() : speed; };
  }

  // The button at the end of an app's bar, where the App Store has Get. It's a
  // copy of the page's first blue button, with its words and its address. On a
  // desktop app's page that's the one for the reader's own system (app.html).
  function barButton(main) {
    var button = main.querySelector('.hero-button.blue:not([hidden])');
    if (!button) return;
    button.classList.add('in-bar');
    button = button.cloneNode(true);
    button.removeAttribute('id');
    button.className = 'bar-button';
    return button;
  }

  // The library that draws Liquid Glass (liquid-glass.js), for the round X over
  // an opened screenshot, which is glass in the App Store app on an iPhone. A
  // screenshot fetches it once it has loaded, so the page and its pictures come
  // first. There's none, and the X keeps its fill, where the browser can't draw
  // it, where the reader asks for more contrast or less transparency, and in
  // the Mac layout, whose button copies the Mac's glass. In dark that's darker
  // than the page, and the library's, the iPhone's, is lighter.
  var SOLID = matchMedia('(prefers-contrast: more), (prefers-reduced-transparency: reduce), (forced-colors: active)');
  var glassFile;
  function glass() {
    if (MAC.matches || SOLID.matches || !('transferControlToOffscreen' in HTMLCanvasElement.prototype)) return;
    return glassFile = glassFile || import('/liquid-glass.js?v=cdeffd8');
  }

  // Draws a round button as glass that answers a finger as iOS's does. A press
  // grows and lightens it, a drag stretches it toward the finger, and it
  // springs back when it's let go. The motion is the library's press machine,
  // whose numbers are those of ktiays's UiUi (FlexInteraction). This feeds it
  // as the library's own button does. The library pulls a circle into a
  // capsule, and iOS pulls it into an oval (measured in the iOS 26.5 and 27.2
  // simulators). So the library draws a circle as wide as the longer side
  // here, and the whole button is pressed flat along the other. The glass may
  // reach 69 px past the button, the room the library keeps for the farthest
  // pull. `until` ends the listeners on the window.
  function flex(library, scene, button, until) {
    var surface = scene.addSurface(button, { radius: 'capsule', overhang: 69 }), drawing = button.querySelector('.cross'), size = button.offsetWidth, finger, moving;
    var machine = library.createPressMachine({ reducedMotion: function () { return scene.reducedMotion; } });
    machine.size(size, size);
    function tell(what, e) {
      var home = button.offsetParent.getBoundingClientRect();
      machine[what]({ x: e.clientX - home.left - button.offsetLeft, y: e.clientY - home.top - button.offsetTop });
      moving = true;
      scene.requestFrame();
    }
    function end(e) { if (e.pointerId === finger) { finger = null; tell('release', e); } }
    button.addEventListener('pointerdown', function (e) { if (e.isPrimary && !e.button) { finger = e.pointerId; tell('press', e); } });
    addEventListener('pointermove', function (e) { if (e.pointerId === finger) tell('move', e); }, until);
    addEventListener('pointerup', end, until);
    addEventListener('pointercancel', end, until);
    scene.animate(function (now, dt) {
      if (!moving) return;
      var frame = machine.advance(dt), body = frame.body, rest = !frame.moving && !machine.pressed, long = Math.max(body.width, body.height), edge = (size - long) / 2;
      surface.setShapes(rest ? [] : library.pressShapes({ body: { x: edge, y: edge, width: long, height: long }, scale: long / size, light: frame.light }, surface.radii), 'press');
      drawing.style.transform = rest ? '' : 'scale(' + long / size + ')';
      button.style.transform = rest ? '' : 'translate(' + (body.x + (body.width - size) / 2) + 'px,' + (body.y + (body.height - size) / 2) + 'px) scale(' + body.width / long + ',' + body.height / long + ')';
      return moving = frame.moving;
    });
  }

  // Opens a row of pictures as large as the window takes, at the one at `at`,
  // as the App Store does with a screenshot that's clicked. The button that
  // was clicked gets the focus back. In the Mac layout the
  // picture is beside the sidebar, which goes on working, as in the app. The
  // view's button, Escape, a click beside the picture and the browser's Back
  // all close it, so a swipe back on a phone stays on the app's page.
  function gallery(app, tag, pics, at, e) {
    var opener = e.currentTarget, layer = el('div', 'gallery-layer'), box = layer.appendChild(el('div', 'gallery')), bar = titleBar('gallery-bar', app.name, app.iconURL), close = el('button', 'gallery-close');
    var list = pictures('gallery-row', tag, pics), file = glass(), life = new AbortController(), until = { signal: life.signal }, held, scene;
    var behind = document.querySelector(MAC.matches ? '.main-column' : '.app-container');
    // On a phone the view slides away (store.css), over a page that already
    // works again. A swipe back has the browser's own motion, and nothing
    // slides after it.
    function shut(e) {
      life.abort();
      behind.inert = false;
      behind.style.width = '';
      focus(opener, e);
      if (history.state === 'gallery') history.back();
      box.inert = true;
      var slide = !e.hasUAVisualTransition && box.getAnimations().find(function (a) { return a.transitionProperty; });
      if (slide) slide.finished.then(gone, gone); else gone();
    }
    function gone() {
      if (scene) scene.destroy();
      layer.remove();
    }
    box.setAttribute('role', 'dialog');
    box.setAttribute('aria-label', TEXT.screenshots(SHOT_CLASSES[tag][0]));
    close.type = 'button';
    close.setAttribute('aria-label', MAC.matches ? TEXT.back : TEXT.close);
    // The App Store app's cross, and the Mac app's chevron for the Mac layout.
    close.append(glyph('0 0 44 44', 'M14.54 14.54l14.92 14.92m0-14.92L14.54 29.46', 'cross'), glyph('0 0 38 38', 'M21.2 12.8L15.05 18.9l6.15 6.15', 'back'));
    bar.prepend(close);
    box.append(bar, list);
    // A press that begins on the button and ends off it does nothing, as on
    // iOS. A mouse sends that press's click to the view.
    box.addEventListener('pointerdown', function (e) { held = close.contains(e.target); });
    box.addEventListener('click', function (e) { if (close.contains(e.target) || !held && !e.target.closest('.shot')) shut(e); });
    history.pushState('gallery', '');
    addEventListener('popstate', shut, until);
    addEventListener('keydown', function (e) { if (e.key === 'Escape') shut(e); }, until);
    MAC.addEventListener('change', shut, until);
    // The page behind keeps its width when its scroll bar goes, so its text
    // doesn't wrap again as the picture fades in over it.
    behind.style.width = behind.getBoundingClientRect().width + 'px';
    behind.inert = true;
    document.body.appendChild(layer);
    list.children[at].scrollIntoView({ inline: 'center' });
    focus(close, e);
    // Safari doesn't tell a page where the reader's Liquid Glass slider is, so
    // the tint is the slider's middle, where iOS starts it.
    if (file) file.then(function (library) {
      if (!box.isConnected) return;
      scene = library.createGlassScene({ root: box, tintAmount: .5 });
      flex(library, scene, close, until);
    });
  }

  // Draws the screenshots of an app's page in `box`, from the app's entry in
  // site.json, which has its pictures for each display class, and draws them
  // again when the layout changes. The first shelf is the platform of the
  // device's own screen on a phone or tablet, iPad in the Mac layout, as on
  // the Mac App Store, and iPhone otherwise, as on Apple's website. A desktop
  // app has neither, so its first shelf is the reader's own system's, or else
  // the first in SHOT_CLASSES' order, the Mac before Windows and Linux. Under
  // it, a row names the platforms. With more than one, it's a button that
  // opens a shelf for each other platform, built only then, so a closed
  // shelf's pictures don't load. The shelves stay open through a change of
  // layout.
  function media(box, sets, app) {
    // The classes the app has pictures for, in SHOT_CLASSES' order.
    var tags = Object.keys(SHOT_CLASSES).filter(function (tag) { return sets && sets[tag] && sets[tag].length; });
    if (!tags.length) return;
    box.hidden = false;
    var open = false;
    function shelf(platform, own) {
      var tag = shotClass(tags, platform, own);
      var section = el('section', 'media-set');
      section.setAttribute('aria-label', TEXT.screenshots(platform));
      var list = pictures('shots', tag, sets[tag], app);
      list.tabIndex = -1;
      section.appendChild(list);
      return section;
    }
    function draw() {
      // PHONE's query is TOUCH's with a size, so a phone is a touch screen too.
      var phone = PHONE.matches, touch = TOUCH.matches, mac = MAC.matches;
      var order = platforms(tags, !phone && (touch || mac) ? ['iPad', 'iPhone', SYSTEM] : ['iPhone', 'iPad', SYSTEM]);
      box.textContent = '';
      if (phone) {
        var title = el('div', 'shelf-title-row');
        title.appendChild(el('h2', 'shelf-title', TEXT.preview));
        box.appendChild(title);
      }
      var first = shelf(order[0], touch), rest = order.slice(1);
      box.appendChild(first);
      if (!rest.length) {
        box.appendChild(platformLine('p', 'media-platforms', order));
      } else {
        // Apple's stores take the button away when it's used, and the
        // shelves take its place, in the row's order, each ending in its
        // platform's name. The name has no icon, as the owner asked on Dec 24,
        // 2026: "for the expanded rows, remove the icons". Focus that was on
        // the button goes to the first new shelf.
        var expand = el('div', 'media-expand');
        var openShelves = function () {
          open = true;
          first.appendChild(el('p', 'media-label', order[0]));
          expand.textContent = '';
          rest.forEach(function (platform) {
            var more = shelf(platform, false);
            more.appendChild(el('p', 'media-label', platform));
            expand.appendChild(more);
          });
        };
        if (open) openShelves();
        else {
          var button = platformLine('button', 'media-more', order);
          button.type = 'button';
          // The row's text has no comma between two kinds of device, so a
          // screen reader gets the names as the one list they are.
          button.setAttribute('aria-label', TEXT.platforms(order));
          button.appendChild(chevronDown());
          button.addEventListener('click', function () {
            var focused = document.activeElement === button;
            openShelves();
            if (focused) expand.querySelector('.shots').focus();
          });
          expand.appendChild(button);
        }
        box.appendChild(expand);
      }
      if (!phone && !mac) box.appendChild(el('div', 'media-divider'));
    }
    draw();
    [MAC, PHONE, TOUCH].forEach(function (q) { q.addEventListener('change', draw); });
  }

  // A shelf's heading that opens a page. It ends in the website's chevron and
  // the iPhone app's, drawn from its measured box (9.29 x 15.59) and stroke
  // (2.88), and store.css shows the layout's own.
  function headingLink(text, href) {
    var a = el('a', 'shelf-title');
    a.href = href;
    a.append(el('span', null, text),
      glyph('0 0 51.108 87.687', 'M51.108 43.834c-.018-1.997-.718-3.638-2.334-5.23L11.214 1.877C9.974.6 8.453 0 6.64 0 2.96 0 .001 2.897.001 6.55 0 8.326.765 10.004 2.068 11.344l33.398 32.472L2.07 76.325C.784 77.665 0 79.305 0 81.137c0 3.653 2.96 6.55 6.641 6.55 1.796 0 3.334-.601 4.572-1.877l37.561-36.746c1.636-1.591 2.334-3.25 2.334-5.23', 'chevron'),
      glyph('0 0 9.29 15.59', 'M1.44 1.44 7.85 7.795 1.44 14.15', 'chevron-app'));
    return a;
  }

  // Makes `a` the way up from a page behind an app's page, with the app's name.
  // When the app's page is the one before this, the link goes back to it, so
  // it's where it was, as the app's back button leaves it. A browser without
  // the Navigation API, which says what the page before is, follows the link.
  function upLink(a, app) {
    a.textContent = app.name;
    a.href = appURL(app);
    a.addEventListener('click', function (e) {
      var nav = window.navigation, before = nav && nav.entries()[nav.currentEntry.index - 1];
      if (!before || before.url !== a.href || e.metaKey || e.ctrlKey || e.shiftKey) return;
      e.preventDefault();
      window.history.back();
    });
  }

  // Draws the frame of Apple's website round the page's <main>: the sidebar,
  // a top bar with a menu under 484 px, the bar over a scrolled page unless the
  // page has nothing to show, and the footer. It shows only what the
  // site has: the source's name where Apple's wordmark is, the site's pages as
  // the sidebar's items, and the source's address in the footer. `here` is
  // the page's own item, '' for the source's page or an app's slug. `src` may
  // be null, when source.json didn't load, and `site` too, and then the
  // sidebar lists no desktop apps.
  function frame(src, here, site) {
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
    header.append(menu, noTranslate(el('span', 'wordmark', src && src.name || '')));
    var items = el('ul', 'navigation-items');
    // `isApp` is true for an app's item, whose name a translation leaves alone.
    // The other item is the source's own. Its icon is a picture and not an app
    // icon, so store.css gives it a hairline, and its label is the page's
    // title, which a translation may change.
    function item(label, href, iconURL, current, isApp) {
      var li = el('li', 'navigation-item' + (current ? ' selected' : '') + (isApp ? '' : ' source'));
      var a = el('a');
      a.href = href;
      // An app's Version History selects the app's item, which isn't its own.
      if (current) a.setAttribute('aria-current', href === location.pathname ? 'page' : 'true');
      var slot = el('span', 'navigation-item-icon');
      slot.appendChild(icon(iconURL, 18, true));
      var text = el('span', 'navigation-item-label', label);
      a.append(slot, isApp ? noTranslate(text) : text);
      li.appendChild(a);
      items.appendChild(li);
    }
    item(TEXT.title, '/', src && src.iconURL || '/source-icon.jpg', here === '', false);
    allApps(src, site).forEach(function (a) { item(a.name, appURL(a), a.iconURL, here === slugOf(a), true); });
    nav.append(header, items);
    var footer = el('footer', 'footer');
    footer.appendChild(noTranslate(el('p', null, SOURCE_URL)));
    var column = el('div', 'main-column');
    main.parentNode.insertBefore(app, main);
    if (!document.documentElement.classList.contains('missing')) column.appendChild(pageBar(main));
    column.append(main, footer);
    app.append(nav, column);
    document.documentElement.classList.remove('drawing');
  }

  // Draws a page that has nothing to show: the page's own content hidden, one
  // line in its place and, unless the page is the source's own, the capsule
  // back to it. On a phone the page takes the App Store app's colors
  // (store.css). Returns the box around the line.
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
    document.documentElement.classList.remove('product', 'home', 'subpage');
    document.documentElement.classList.add('missing');
    return box;
  }

  // Draws a page in place of one that start() couldn't draw. When its files
  // didn't load, that's the App Store apps' title and their button, which calls
  // `retry`. When they did, `retry` is false, and it's Apple's website's line.
  function unavailable(retry, toSource) {
    document.title = TEXT.unavailable;
    if (!retry) return message(TEXT.error, toSource);
    var button = el('button', 'get-button', TEXT.retry);
    button.type = 'button';
    button.addEventListener('click', retry);
    message(TEXT.cannotConnect).appendChild(button);
  }

  // The spinner of Apple's website, eight nibs that light up in turn. store.css
  // shows it once a page has waited a second for its files.
  function spinner() {
    var svg = glyph('-106 -106 212 212', Array(8).fill('M56.5-14h33a16.5 14 0 0 1 0 28h-33a16.5 14 0 0 1 0-28z'), 'spinner');
    Array.from(svg.children).forEach(function (nib, i) {
      nib.setAttribute('transform', 'rotate(' + i * 45 + ')');
      nib.style.animationDelay = (i - 8) / 10 + 's';
    });
    return svg;
  }

  // The label says Copied only once the address is on the clipboard. `status`
  // is a line only screen readers get (.live in store.css), and it says Copied
  // too, because a screen reader doesn't reliably announce a change to the
  // focused button's own label. Every tap uses the same timer, so an earlier
  // tap's timer can't change the label back to Copy Link while a later tap's
  // Copied is showing.
  var copyReset;
  function copySourceURL(button, status) {
    function result(copied, why) {
      clearTimeout(copyReset);
      button.textContent = copied ? TEXT.copied : TEXT.copy;
      status.textContent = copied ? TEXT.copied : '';
      if (copied) copyReset = setTimeout(function () { button.textContent = TEXT.copy; status.textContent = ''; }, 1400);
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

  // load() fetches a JSON file fresh each time and keeps it for the session
  // under its address, so start() can draw the next page from it at once. A
  // page that slides in on a phone has to have its content in its first frame.
  // After any failure it tries again, three times at most, after 1, 2 and 4
  // seconds, as TanStack Query does by default
  // (design-research/cross-platform/retry-after-a-failed-load/NOTES.md).
  // `waits` is what's left of those, in milliseconds.
  function load(url, waits) {
    waits = waits || [1000, 2000, 4000];
    return fetch(url, { cache: 'no-cache' }).then(function (r) {
      if (!r.ok) throw new Error('HTTP ' + r.status);
      return r.text();
    }).then(function (text) {
      var data = JSON.parse(text);
      try { sessionStorage.setItem(url, text); } catch (e) {}
      return data;
    }).catch(function (e) {
      if (!waits.length) throw e;
      console.warn('Could not load ' + url + ', trying again in ' + waits[0] + ' ms:', e);
      return new Promise(function (resolve) {
        setTimeout(function () { resolve(load(url, waits.slice(1))); }, waits[0]);
      });
    });
  }
  function saved(url) {
    try { var text = sessionStorage.getItem(url); return text ? JSON.parse(text) : null; } catch (e) { return null; }
  }
  // For the files with what source.json can't hold: site.json, with the
  // screenshots and the desktop apps, and an app's versions. A page draws
  // without one that doesn't load.
  function loadExtra(url) {
    return load(url).catch(function (e) { console.warn('Could not load ' + url + ':', e); return {}; });
  }

  // Draws a page from source.json and always ends with the page drawn in its
  // frame. With a copy saved this session, it draws from that copy at once,
  // so a page that slides in on a phone has its content in its first frame,
  // and then fetches a fresh copy for next time. Otherwise it fetches
  // source.json and draws from that. draw(src, saved) draws the page's content
  // and returns its item in the frame (frame()'s `here`), or returns false,
  // having drawn nothing, to wait for the fetched copy. Its third argument is
  // site.json, saved or fetched with source.json, or {} when there's none,
  // and the frame lists that copy's desktop apps. A page that gives the
  // address of an app's versions as `history` gets that file as draw()'s
  // fourth argument in the same way. A saved copy that draw()
  // throws on is treated the same way, after the elements it added to <main>
  // before it threw are taken out, so the fetched copy's content doesn't land
  // beside them. While the page waits for the files, a spinner shows. When the
  // fetched copy doesn't load, or drawing from it fails, failed() draws in its
  // place and returns the item. Then, each time the device comes back online or
  // the person comes back to the page, the files are fetched again, and once they
  // load, the page reloads and draws from their saved copies. Until then what
  // failed() drew stays on screen. failed() gets the click handler of a Retry
  // button, which does the same with the spinner in the page's place, or false
  // when the files had loaded.
  function start(draw, failed, history) {
    function log(e) { console.error('Could not draw the page from source.json:', e); }
    function fetchAll() { return Promise.all([load(SOURCE_URL), loadExtra(SITE_URL), history && loadExtra(history)]); }
    var main = document.querySelector('main');
    var original = new Set(main.querySelectorAll('*'));
    var src = saved(SOURCE_URL), site = saved(SITE_URL) || {}, versions = history && saved(history), here = false;
    if (src && (versions || !history)) try { here = draw(src, true, site, versions); } catch (e) {
      log(e);
      main.querySelectorAll('*').forEach(function (added) { if (!original.has(added)) added.remove(); });
    }
    if (here !== false) {
      frame(src, here, site);
      loadExtra(SOURCE_URL);
      loadExtra(SITE_URL);
      if (history) loadExtra(history);
    } else {
      var loaded;
      document.body.appendChild(spinner());
      fetchAll()
        .then(function (r) {
          loaded = r[1].apps;
          frame(r[0], draw(r[0], false, r[1], r[2]), r[1]);
        })
        .catch(function (e) {
          log(e);
          function again() { return fetchAll().then(function () { location.reload(); }); }
          function back() { if (!document.hidden) again().catch(log); }
          function retry(click) {
            root.classList.add('drawing');
            again().catch(function (e) {
              log(e);
              root.classList.remove('drawing');
              focus(click.target, click);
            });
          }
          frame(null, failed(!loaded && retry));
          addEventListener('online', back);
          document.addEventListener('visibilitychange', back);
        });
    }
  }

  // start() for a page about one app, the one whose slug is in the address,
  // /<slug>. /app?id=<slug> works too. draw(app, src, site) draws the
  // page, and with `history` it gets the file of the app's versions as well.
  // An app that isn't in this session's saved copies may be newer than they
  // are, so the page waits for the fetched ones. When the app isn't in those
  // either, the page is Not found, and the frame selects no item.
  function startApp(draw, history) {
    var slug;
    try {
      slug = decodeURIComponent(new URLSearchParams(location.search).get('id') || location.pathname.split('/')[1]).toLowerCase();
    } catch (e) {
      // An address that doesn't decode names no app. slugOf() never makes a
      // slug with a percent sign, so this one matches none.
      slug = '%';
    }
    start(function (src, saved, site, versions) {
      var app = allApps(src, site).filter(function (a) { return slugOf(a) === slug; })[0];
      if (!app) {
        if (saved) return false;
        // When site.json didn't load, the app may be one of the desktop apps there.
        if (!site.apps) throw new Error('site.json did not load');
        document.title = TEXT.notFound;
        message(TEXT.pageNotFound, true);
        return null;
      }
      draw(app, src, site, versions);
      return slug;
    }, function (retry) { unavailable(retry, true); return null; }, history && versionsURL(slug));
  }

  // These listeners slide one page over another on a phone (store.css). A page
  // reached by following a link on the site slides in over the page before it,
  // as iOS's push does. A page reached any other way, such as by going back,
  // is uncovered as the page before it slides off, as iOS's pop does. The link
  // up to the app from a page behind it goes back too, so it's a pop.
  //
  // The browser offers a view transition to the page that's left when there's to
  // be a slide. The page skips it, because store.css says what a transition
  // leaves out on an iPhone, and saves a copy of itself. The page that arrives
  // shows the copy beside its own content and moves both. The copy is in a
  // shadow tree, because a page's class on <html> lays out everything outside
  // one.
  var LINKED = 'store.linked', LAST = 'store.lastPage', root = document.documentElement, lastPage;

  function topOf(part) { return part.getBoundingClientRect().top; }
  // The page as it stands, as HTML. What starts more than 20 px under the screen
  // stays out, because laying out a long Version History would hold up the
  // slide. A row in those 20 px draws its line above itself, on the screen. The
  // copy is made in a document of its own, where its pictures don't load again.
  function copyPage() {
    var page = document.querySelector('.main-column'), copy = document.implementation.createHTMLDocument('').importNode(page, true);
    var copies = copy.querySelectorAll('*');
    page.querySelectorAll('*').forEach(function (part, i) {
      var c = copies[i];
      if (topOf(part) > screen.height + 20) return c.remove();
      if (part.complete) { c.loading = 'eager'; c.decoding = 'sync'; }
      if (part.scrollLeft) Array.from(c.children).forEach(function (item) { item.style.translate = -part.scrollLeft + 'px'; });
      // The bar can't stick to the window in the copy. Its track gets no layer there, since that would be as tall as the page.
      if (part.classList.contains('bar-hold')) { c.style.position = 'relative'; c.style.top = topOf(part) - topOf(part.parentNode) + 'px'; c.parentNode.style.willChange = 'auto'; }
    });
    copy.style.marginTop = topOf(page) + 'px';
    return '<div class="' + root.className + '">' + copy.outerHTML + '</div>';
  }
  // Takes the copy that the page before this one saved. That's done as this
  // script starts, so a picture that the browser has dropped from its memory has
  // time to load. A page that comes back whole from the browser's memory doesn't
  // run the script again, so it takes its copy when it shows.
  function takeCopy() {
    var copy = saved(LAST);
    if (!copy) return;
    sessionStorage.removeItem(LAST);
    lastPage = el('div', 'last-page');
    lastPage.inert = true;
    lastPage.attachShadow({ mode: 'open' }).innerHTML = copy;
    lastPage.shadowRoot.prepend(document.querySelector('link[rel="stylesheet"]').cloneNode());
  }
  // Scrolls by the 120 px that store.css puts above a page while it slides in.
  function scrollPast(room) { scrollTo({ top: scrollY + room, behavior: 'instant' }); }
  function endSlide() {
    var pushed = root.matches('.sliding:not(.pop)');
    root.classList.remove('sliding', 'pop');
    if (pushed) scrollPast(-120);
    if (lastPage) lastPage.remove();
    lastPage = null;
  }

  takeCopy();
  document.addEventListener('click', function (e) {
    var a = e.target.closest && e.target.closest('a[href]');
    if (a && a.origin === location.origin && !a.closest('.up')) try { sessionStorage.setItem(LINKED, '1'); } catch (x) {}
  }, true);
  window.addEventListener('pageswap', function (e) {
    endSlide();
    if (!e.viewTransition) return;
    e.viewTransition.ready.catch(function () {});
    e.viewTransition.skipTransition();
    if (document.querySelector('.main-column')) try { sessionStorage.setItem(LAST, JSON.stringify(copyPage())); } catch (x) {}
  });
  window.addEventListener('pagereveal', function () {
    var linked = false, app = document.querySelector('.app-container');
    try { linked = sessionStorage.getItem(LINKED) === '1'; sessionStorage.removeItem(LINKED); } catch (x) {}
    takeCopy();
    if (!lastPage || !app) return;
    app.prepend(lastPage);
    root.classList.add('sliding');
    root.classList.toggle('pop', !linked);
    if (linked) scrollPast(120);
    var slide = lastPage.shadowRoot.firstChild.sheet && lastPage.getAnimations()[0];
    if (slide) slide.finished.then(endSlide, endSlide); else endSlide();
  });

  window.Store = {
    TEXT: TEXT, DATA: DATA, FEATURES: FEATURES, el: el, noTranslate: noTranslate, slugOf: slugOf, appURL: appURL, historyURL: historyURL, versionsURL: versionsURL, privacyURL: privacyURL, accessURL: accessURL,
    newestVersion: newestVersion, allApps: allApps,
    megabytes: megabytes, megabyteParts: megabyteParts, categoryName: categoryName, release: release, shorten: shorten, SYSTEM: SYSTEM, unavailable: unavailable,
    icon: icon, lockup: lockup, downloadLabel: downloadLabel, chevronDown: chevronDown, repoURL: repoURL, repoLink: repoLink,
    symbol: symbol, symbolItem: symbolItem, list: list, privacyText: privacyText, sourceLinks: sourceLinks, headingLink: headingLink, upLink: upLink,
    copySourceURL: copySourceURL, message: message, media: media, loadExtra: loadExtra, start: start, startApp: startApp, PHONE: PHONE
  };
})();
