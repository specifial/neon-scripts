/* Neon Scripts — rendu du catalogue, copie, recherche, visionneuse de code. */
(function () {
  "use strict";

  var DATA = window.NEON_SITE || { scripts: [], filters: [] };
  var SCRIPTS = DATA.scripts || [];

  function $(sel, root) { return (root || document).querySelector(sel); }
  function $$(sel, root) { return Array.prototype.slice.call((root || document).querySelectorAll(sel)); }

  function esc(s) {
    return String(s == null ? "" : s)
      .replace(/&/g, "&amp;")
      .replace(/</g, "&lt;")
      .replace(/>/g, "&gt;")
      .replace(/"/g, "&quot;")
      .replace(/'/g, "&#39;");
  }

  // Échappe le HTML puis transforme `code` en <code>code</code>.
  function mdInline(s) {
    return esc(s).replace(/`([^`]+)`/g, "<code>$1</code>");
  }

  // Minuscules sans accents, pour une recherche tolérante (tete -> tête).
  function norm(s) {
    s = String(s == null ? "" : s);
    if (s.normalize) s = s.normalize("NFD").replace(/[\u0300-\u036f]/g, "");
    return s.toLowerCase();
  }

  function fmtBytes(n) {
    if (n >= 1024 * 1024) return (n / (1024 * 1024)).toFixed(1).replace(".", ",") + " Mo";
    if (n >= 1024) return Math.round(n / 1024) + " Ko";
    return n + " o";
  }

  function fmtInt(n) {
    return String(n).replace(/\B(?=(\d{3})+(?!\d))/g, "\u202f");
  }

  /* ------------------------------ COPIE / TOAST ------------------------------ */

  var toastEl = document.getElementById("toast");
  var toastTimer = null;

  function toast(msg) {
    if (!toastEl) return;
    toastEl.textContent = msg;
    toastEl.classList.add("show");
    clearTimeout(toastTimer);
    toastTimer = setTimeout(function () { toastEl.classList.remove("show"); }, 2200);
  }

  function copyFallback(text) {
    try {
      var ta = document.createElement("textarea");
      ta.value = text;
      ta.setAttribute("readonly", "");
      ta.style.position = "fixed";
      ta.style.top = "-1000px";
      ta.style.opacity = "0";
      document.body.appendChild(ta);
      ta.focus();
      ta.select();
      ta.setSelectionRange(0, ta.value.length);
      var ok = document.execCommand("copy");
      ta.remove();
      return ok;
    } catch (e) {
      return false;
    }
  }

  function copyText(text) {
    return new Promise(function (resolve) {
      var done = false;
      function finish(ok) {
        if (done) return;
        done = true;
        resolve(ok);
      }
      function fallback() { finish(copyFallback(text)); }
      if (navigator.clipboard && window.isSecureContext) {
        // Certains navigateurs / aperçus laissent writeText en attente : on bascule
        // sur execCommand("copy") au bout d'un court délai plutôt que de bloquer.
        var timer = setTimeout(fallback, 700);
        try {
          navigator.clipboard.writeText(text).then(
            function () { clearTimeout(timer); finish(true); },
            function () { clearTimeout(timer); fallback(); }
          );
        } catch (e) {
          clearTimeout(timer);
          fallback();
        }
      } else {
        fallback();
      }
    });
  }

  function flashButton(btn, ok, idleLabel) {
    if (!btn) return;
    if (btn._label == null) btn._label = idleLabel || btn.innerHTML;
    btn.classList.remove("copied", "failed");
    btn.classList.add(ok ? "copied" : "failed");
    btn.innerHTML = ok ? "✅ Copié !" : "❌ Copie impossible";
    clearTimeout(btn._t);
    btn._t = setTimeout(function () {
      btn.classList.remove("copied", "failed");
      btn.innerHTML = btn._label;
    }, 1500);
  }

  /* ------------------------------ COLORATION LUAU ------------------------------ */

  var KEYWORDS = {};
  ("local function end if then else elseif for in do while repeat until return break continue and or not nil true false export type typeof self").split(" ").forEach(function (k) { KEYWORDS[k] = true; });

  var BUILTINS = {};
  ("game workspace script Instance Enum Vector2 Vector3 CFrame Color3 UDim UDim2 Ray TweenInfo NumberRange NumberSequence ColorSequence ColorSequenceKeypoint NumberSequenceKeypoint task warn print tostring tonumber pcall xpcall ipairs pairs next select type math string table os debug bit32 coroutine loadstring require setmetatable getmetatable rawget rawset rawequal rawlen getgenv gethui hookmetamethod getnamecallmethod getrawmetatable protect_gui protectgui syn request HttpGet tick time wait spawn delay newproxy buffer function").split(" ").forEach(function (k) { BUILTINS[k] = true; });

  var LINE_RE = /(--.*)|("(?:[^"\\]|\\.)*"?|'(?:[^'\\]|\\.)*'?|`(?:[^`\\]|\\.)*`?)|(\b0[xX][0-9a-fA-F]+\b|\b\d+(?:\.\d+)?(?:[eE][+-]?\d+)?\b)|([A-Za-z_][A-Za-z0-9_]*)|(\s+|.)/g;

  function hlLine(line) {
    var out = "";
    var m;
    LINE_RE.lastIndex = 0;
    while ((m = LINE_RE.exec(line))) {
      if (m[0] === "") { LINE_RE.lastIndex++; continue; }
      if (m[1]) out += '<span class="tok-c">' + esc(m[1]) + "</span>";
      else if (m[2]) out += '<span class="tok-s">' + esc(m[2]) + "</span>";
      else if (m[3]) out += '<span class="tok-n">' + esc(m[3]) + "</span>";
      else if (m[4]) {
        var w = m[4];
        if (KEYWORDS[w]) out += '<span class="tok-k">' + w + "</span>";
        else if (BUILTINS[w]) out += '<span class="tok-b">' + w + "</span>";
        else out += w;
      } else {
        out += esc(m[0]);
      }
    }
    return out;
  }

  var codeCache = Object.create(null);

  function highlightCode(text) {
    var lines = String(text).replace(/\r\n?/g, "\n").split("\n");
    var out = [];
    for (var i = 0; i < lines.length; i++) out.push('<span class="cl">' + (hlLine(lines[i]) || " ") + "</span>");
    return out.join("");
  }

  /* ------------------------------ RENDU DES CARTES ------------------------------ */

  function previewOf(text) {
    var lines = String(text || "").replace(/\r\n?/g, "\n").split("\n");
    var picked = [];
    for (var i = 0; i < lines.length && picked.length < 3; i++) {
      var l = lines[i];
      if (!l.trim()) continue;
      picked.push(l.length > 74 ? l.slice(0, 73) + "…" : l);
    }
    return picked.join("\n");
  }

  function mirrorsHtml(mirrors) {
    var links = mirrors.map(function (m) {
      return '<a href="' + esc(m.url) + '" target="_blank" rel="noopener noreferrer">' + esc(m.label || m.url) + "</a>";
    }).join('<span class="sep" aria-hidden="true">·</span>');
    return '<div class="mirrors"><span>Miroirs :</span>' + links + "</div>";
  }

  function fileDownloadBtn(f) {
    return '<a class="btn ghost tiny" href="files/' + encodeURIComponent(f.filename) + '" download="' + esc(f.filename) + '" title="Télécharger ' + esc(f.filename) + '" aria-label="Télécharger ' + esc(f.filename) + '">⬇</a>';
  }

  function cardHtml(e) {
    var planned = e.status === "planned";
    var badges = (e.badges || []).map(function (b) { return '<span class="badge">' + esc(b) + "</span>"; }).join("");
    var ver = planned
      ? '<span class="ver soon">à venir</span>'
      : (e.version ? '<span class="ver">' + esc(e.versionPrefix != null ? e.versionPrefix : "v") + esc(e.version) + "</span>" : "");

    var prov = "";
    if (e.author) {
      var author = e.authorUrl
        ? '<a href="' + esc(e.authorUrl) + '" target="_blank" rel="noopener noreferrer">' + esc(e.author) + "</a>"
        : esc(e.author);
      prov = '<p class="provenance">' + (e.thirdParty ? '<span class="tp-mark">Import tiers</span>' : "") +
        "<span>Par " + author + "</span>" +
        (e.sourceUrl ? '<a class="prov-link" href="' + esc(e.sourceUrl) + '" target="_blank" rel="noopener noreferrer">Voir la source ↗</a>' : "") +
        "</p>";
    }

    var h = '<article class="card' + (planned ? " planned" : "") + (e.thirdParty ? " third-party" : "") + '" data-accent="' + esc(e.accent || "cyan") + '" data-id="' + esc(e.id) + '">';
    h += '<header class="card-head">';
    h += '<div class="card-icon" aria-hidden="true">' + esc(e.icon || "📜") + "</div>";
    h += '<div class="card-titles"><div class="title-row"><h2>' + esc(e.title) + "</h2>" + ver + "</div>";
    if (e.tagline) h += '<p class="tagline">' + mdInline(e.tagline) + "</p>";
    h += prov;
    h += "</div>";
    if (badges) h += '<div class="badges">' + badges + "</div>";
    h += "</header>";
    if (e.description) h += '<p class="desc">' + mdInline(e.description) + "</p>";

    // Colonne gauche : fonctionnalités, détails, notes
    var left = "";
    if (e.features && e.features.length) {
      left += '<h3 class="sec-title">' + esc(e.featuresTitle || "Ce que ça fait") + '</h3><ul class="feat">';
      e.features.forEach(function (f) { left += "<li>" + mdInline(f) + "</li>"; });
      left += "</ul>";
    }
    (e.details || []).forEach(function (d, i) {
      left += '<details class="details"' + (i === 0 ? " open" : "") + "><summary>" + esc(d.title) + "</summary><ul>";
      (d.items || []).forEach(function (it) { left += "<li>" + mdInline(it) + "</li>"; });
      left += "</ul></details>";
    });
    if (e.notes && e.notes.length) {
      left += '<ul class="notes">';
      e.notes.forEach(function (n) { left += "<li>" + mdInline(n) + "</li>"; });
      left += "</ul>";
    }

    // Colonne droite : loader / script à coller + fichiers
    var right = "";
    if (!planned) {
      var hasLoader = !!e.loader;
      var copyFile = null;
      if (!hasLoader && e.copyFile) {
        var found = (e.files || []).filter(function (f) { return f.filename === e.copyFile; })[0];
        if (found) copyFile = found;
      }
      var mainFile = hasLoader ? e.loader : copyFile;
      if (mainFile) {
        right += '<div class="panel loader-panel">';
        right += '<div class="panel-head"><span>' + (hasLoader ? "⚡ " : "📄 ") + esc(hasLoader ? e.loader.label : "Script à coller") + '</span><span class="pill">' + fmtInt(mainFile.lines) + " lignes</span></div>";
        right += '<pre class="loader-preview" aria-hidden="true">' + esc(previewOf(mainFile.text)) + "</pre>";
        right += '<div class="actions">';
        right += '<button class="btn primary" type="button" data-copy="' + esc(e.id) + '">📋 Copier ' + (hasLoader ? "le loader" : "le script") + "</button>";
        right += '<button class="btn ghost" type="button" data-view="' + esc(e.id) + '" data-file="' + esc(mainFile.filename) + '">Voir</button>';
        right += '<a class="btn ghost" href="files/' + encodeURIComponent(mainFile.filename) + '" download="' + esc(mainFile.filename) + '" title="Télécharger ' + esc(mainFile.filename) + '" aria-label="Télécharger ' + esc(mainFile.filename) + '">⬇</a>';
        right += "</div>";
        if (e.mirrors && e.mirrors.length) right += mirrorsHtml(e.mirrors);
        right += "</div>";
      }

      var extraFiles = (e.files || []).filter(function (f) { return !hasLoader ? (e.files.length > 1 || !copyFile) : true; });
      if (extraFiles.length) {
        right += '<div class="panel files-panel"><div class="panel-head"><span>📦 Fichiers</span><span class="pill">' + extraFiles.length + (extraFiles.length > 1 ? " fichiers" : " fichier") + "</span></div>";
        right += '<ul class="files">';
        extraFiles.forEach(function (f) {
          right += '<li><div class="fname"><strong>' + esc(f.label) + "</strong>";
          if (f.note) right += "<small>" + mdInline(f.note) + "</small>";
          right += '<small class="meta">' + esc(f.filename) + " · " + fmtBytes(f.bytes) + " · " + fmtInt(f.lines) + " lignes</small></div>";
          right += '<div class="fbtns"><button class="btn ghost tiny" type="button" data-view="' + esc(e.id) + '" data-file="' + esc(f.filename) + '">Voir</button>' + fileDownloadBtn(f) + "</div></li>";
        });
        right += "</ul></div>";
      }
    }

    if (left || right) {
      h += '<div class="card-grid">';
      h += "<div>" + left + "</div>";
      if (right) h += '<aside class="col-side">' + right + "</aside>";
      h += "</div>";
    }
    h += "</article>";
    return h;
  }

  /* ------------------------------ STATS ------------------------------ */

  function initStats() {
    var ready = SCRIPTS.filter(function (e) { return e.status !== "planned"; });
    var files = 0;
    var bytes = 0;
    ready.forEach(function (e) {
      if (e.loader) { files++; bytes += e.loader.bytes; }
      (e.files || []).forEach(function (f) { files++; bytes += f.bytes; });
    });
    var date = DATA.generatedAt ? new Date(DATA.generatedAt) : new Date();
    var label = date.toLocaleDateString("fr-FR", { day: "numeric", month: "long", year: "numeric" });

    function stat(v, l) { return '<div class="stat"><strong>' + esc(v) + "</strong><span>" + esc(l) + "</span></div>"; }
    var statsEl = document.getElementById("stats");
    if (statsEl) {
      statsEl.innerHTML =
        stat(ready.length, "scripts prêts") +
        stat(files, files > 1 ? "fichiers téléchargeables" : "fichier téléchargeable") +
        stat(fmtBytes(bytes), "de code au total") +
        stat(label, "dernière mise à jour");
    }
    var up = document.getElementById("updatedAt");
    if (up) up.textContent = "Mis à jour le " + label;
    var fd = document.getElementById("footerDate");
    if (fd) fd.textContent = "mis à jour le " + label;
  }

  /* ------------------------------ RECHERCHE / FILTRES ------------------------------ */

  var cardsEl = document.getElementById("cards");
  var filtersEl = document.getElementById("filters");
  var searchEl = document.getElementById("search");
  var view = { filter: "Tous", query: "" };

  function entryHaystack(e) {
    var parts = [e.title, e.version || "", e.category || "", e.tagline || "", e.description || "", e.author || "", e.sourceUrl || ""];
    (e.badges || []).forEach(function (x) { parts.push(x); });
    (e.features || []).forEach(function (x) { parts.push(x); });
    (e.details || []).forEach(function (d) {
      parts.push(d.title || "");
      (d.items || []).forEach(function (x) { parts.push(x); });
    });
    (e.notes || []).forEach(function (x) { parts.push(x); });
    (e.mirrors || []).forEach(function (m) { parts.push(m.label || "", m.url || ""); });
    if (e.loader) parts.push(e.loader.filename);
    (e.files || []).forEach(function (f) { parts.push(f.filename, f.label || "", f.note || ""); });
    return norm(parts.join(" "));
  }

  function matchesQuery(e, tokens) {
    if (!tokens.length) return true;
    if (!e._hay) e._hay = entryHaystack(e);
    for (var i = 0; i < tokens.length; i++) if (e._hay.indexOf(tokens[i]) === -1) return false;
    return true;
  }

  function currentTokens() {
    return norm(view.query).split(/\s+/).filter(Boolean);
  }

  function matchesFilter(e, filter) {
    return filter === "Tous" || (e.tags || []).indexOf(filter) !== -1;
  }

  function renderFilters() {
    if (!filtersEl) return;
    var filters = ["Tous"].concat(DATA.filters || []);
    var tokens = currentTokens();
    filtersEl.innerHTML = filters.map(function (f) {
      var count = SCRIPTS.filter(function (e) { return matchesFilter(e, f) && matchesQuery(e, tokens); }).length;
      var active = view.filter === f;
      return '<button class="chip' + (active ? " active" : "") + '" type="button" data-filter="' + esc(f) + '" aria-pressed="' + (active ? "true" : "false") + '">' + esc(f) + " <span>" + count + "</span></button>";
    }).join("");
  }

  function renderCards() {
    if (!cardsEl) return;
    var tokens = currentTokens();
    var list = SCRIPTS.filter(function (e) { return matchesFilter(e, view.filter) && matchesQuery(e, tokens); });
    if (!list.length) {
      cardsEl.innerHTML =
        '<div class="empty" data-accent="cyan"><strong>Aucun script trouvé</strong>' +
        "Rien ne correspond à « " + esc(view.query || "…") + " »" +
        (view.filter !== "Tous" ? " dans « " + esc(view.filter) + " »" : "") +
        '.<br><button class="btn primary" type="button" id="resetFilters">Réinitialiser la recherche</button></div>';
    } else {
      cardsEl.innerHTML = list.map(cardHtml).join("");
    }
    renderFilters();
  }

  function entryById(id) {
    for (var i = 0; i < SCRIPTS.length; i++) if (SCRIPTS[i].id === id) return SCRIPTS[i];
    return null;
  }

  function copyTextFor(entry) {
    if (entry.loader) return entry.loader.text;
    if (entry.copyFile) {
      var f = (entry.files || []).filter(function (x) { return x.filename === entry.copyFile; })[0];
      if (f) return f.text;
    }
    return null;
  }

  /* ------------------------------ VISIONNEUSE DE CODE ------------------------------ */

  var modal = document.getElementById("codeModal");
  var modalState = { entry: null, files: [], current: null };

  function filesOf(entry) {
    var list = [];
    if (entry.loader) list.push({ filename: entry.loader.filename, label: entry.loader.label, tabLabel: "Loader", file: entry.loader });
    (entry.files || []).forEach(function (f) {
      list.push({ filename: f.filename, label: f.label, tabLabel: f.label, file: f });
    });
    return list;
  }

  function renderModalTabs() {
    var tabsEl = document.getElementById("modalTabs");
    if (!tabsEl) return;
    if (!modalState.files || modalState.files.length < 2) { tabsEl.innerHTML = ""; return; }
    tabsEl.innerHTML = modalState.files.map(function (it) {
      var active = modalState.current && modalState.current.filename === it.filename;
      return '<button class="tab' + (active ? " active" : "") + '" type="button" data-modal-file="' + esc(it.filename) + '">' + esc(it.tabLabel) + "</button>";
    }).join("");
  }

  function resetModalCopy() {
    var btn = document.getElementById("modalCopy");
    if (!btn) return;
    delete btn._label;
    btn.classList.remove("copied", "failed");
    btn.innerHTML = "📋 Copier ce fichier";
  }

  function showModalFile(item) {
    if (!item || !modalState.entry) return;
    modalState.current = item;
    var f = item.file;
    var entry = modalState.entry;
    document.getElementById("modalTitle").textContent = item.label;
    document.getElementById("modalMeta").textContent = f.filename + " · " + fmtInt(f.lines) + " lignes · " + fmtBytes(f.bytes) + " · SHA-256 " + f.sha256;
    var key = entry.id + "::" + f.filename;
    if (!codeCache[key]) codeCache[key] = highlightCode(f.text);
    document.getElementById("modalCodeInner").innerHTML = codeCache[key];
    var pre = document.getElementById("modalCode");
    pre.scrollTop = 0;
    pre.scrollLeft = 0;
    var dl = document.getElementById("modalDownload");
    dl.href = "files/" + encodeURIComponent(f.filename);
    dl.setAttribute("download", f.filename);
    resetModalCopy();
    renderModalTabs();
  }

  function openCode(entryId, filename) {
    var entry = entryById(entryId);
    if (!entry || !modal) return;
    var list = filesOf(entry);
    if (!list.length) return;
    var picked = null;
    if (filename) picked = list.filter(function (x) { return x.filename === filename; })[0] || null;
    if (!picked) picked = list[0];
    modalState.entry = entry;
    modalState.files = list;
    modalState.current = picked;
    document.getElementById("modalKicker").textContent = entry.title + (entry.version ? " · " + (entry.versionPrefix != null ? entry.versionPrefix : "v") + entry.version : "");
    showModalFile(picked);
    if (typeof modal.showModal === "function") {
      if (!modal.open) modal.showModal();
    } else if (!modal.hasAttribute("open")) {
      modal.setAttribute("open", "");
    }
  }

  function closeCode() {
    if (!modal) return;
    if (typeof modal.close === "function" && modal.open) modal.close();
    else modal.removeAttribute("open");
  }

  /* ------------------------------ ÉVÉNEMENTS ------------------------------ */

  if (filtersEl) {
    filtersEl.addEventListener("click", function (ev) {
      var btn = ev.target.closest ? ev.target.closest("[data-filter]") : null;
      if (!btn) return;
      view.filter = btn.getAttribute("data-filter") || "Tous";
      renderCards();
    });
  }

  if (searchEl) {
    searchEl.addEventListener("input", function () {
      view.query = searchEl.value || "";
      renderCards();
    });
  }

  if (cardsEl) {
    cardsEl.addEventListener("click", function (ev) {
      var reset = ev.target.closest ? ev.target.closest("#resetFilters") : null;
      if (reset) {
        view.query = "";
        view.filter = "Tous";
        if (searchEl) searchEl.value = "";
        renderCards();
        return;
      }
      var btn = ev.target.closest ? ev.target.closest("[data-copy],[data-view]") : null;
      if (!btn) return;

      if (btn.hasAttribute("data-copy")) {
        var entry = entryById(btn.getAttribute("data-copy"));
        if (!entry) return;
        var text = copyTextFor(entry);
        if (text == null) return;
        var copyLabel = btn.innerHTML;
        copyText(text).then(function (ok) {
          flashButton(btn, ok, copyLabel);
          if (ok) {
            toast("Copié dans le presse-papiers — colle-le dans Xeno 🎄");
          } else {
            toast("Copie bloquée par le navigateur — ouverture du code pour copier à la main.");
            var target = entry.loader ? entry.loader.filename : entry.copyFile;
            openCode(entry.id, target);
          }
        });
        return;
      }

      if (btn.hasAttribute("data-view")) {
        openCode(btn.getAttribute("data-view"), btn.getAttribute("data-file"));
      }
    });
  }

  if (modal) {
    modal.addEventListener("click", function (ev) {
      if (ev.target === modal) closeCode();
      var tab = ev.target.closest ? ev.target.closest("[data-modal-file]") : null;
      if (tab && modalState.files) {
        var name = tab.getAttribute("data-modal-file");
        var item = modalState.files.filter(function (x) { return x.filename === name; })[0];
        if (item) showModalFile(item);
      }
    });
    var closeBtn = document.getElementById("modalClose");
    if (closeBtn) closeBtn.addEventListener("click", closeCode);
    var copyBtn = document.getElementById("modalCopy");
    if (copyBtn) {
      copyBtn.addEventListener("click", function () {
        if (!modalState.current) return;
        var file = modalState.current.file;
        copyText(file.text).then(function (ok) {
          flashButton(copyBtn, ok, "📋 Copier ce fichier");
          if (ok) toast(file.filename + " copié dans le presse-papiers.");
        });
      });
    }
    modal.addEventListener("close", function () { modalState.entry = null; });
  }

  document.addEventListener("keydown", function (ev) {
    if (ev.key !== "/" || ev.ctrlKey || ev.metaKey || ev.altKey) return;
    var t = ev.target;
    var tag = t && t.tagName ? String(t.tagName).toLowerCase() : "";
    if (tag === "input" || tag === "textarea" || (t && t.isContentEditable)) return;
    if (modal && modal.open) return;
    if (searchEl) {
      ev.preventDefault();
      searchEl.focus();
    }
  });

  /* ------------------------------ NEIGE ------------------------------ */

  function initSnow() {
    var canvas = document.getElementById("snow");
    if (!canvas) return;
    var reduce = window.matchMedia && window.matchMedia("(prefers-reduced-motion: reduce)").matches;
    if (reduce) { canvas.remove(); return; }
    var ctx = canvas.getContext("2d");
    if (!ctx) { canvas.remove(); return; }

    var flakes = [];
    var W = 0, H = 0;
    var DPR = Math.min(window.devicePixelRatio || 1, 2);
    var running = true;

    function makeFlake() {
      var r = Math.random();
      return {
        x: Math.random() * W,
        y: Math.random() * H,
        r: 0.8 + Math.random() * 2.2,
        s: 0.25 + Math.random() * 0.85,
        a: 0.22 + Math.random() * 0.5,
        p: Math.random() * Math.PI * 2,
        d: 0.3 + Math.random() * 0.7,
        hue: r < 0.22 ? "255,120,140" : (r < 0.52 ? "120,230,255" : "235,245,255")
      };
    }

    function resize() {
      W = window.innerWidth;
      H = window.innerHeight;
      canvas.width = Math.floor(W * DPR);
      canvas.height = Math.floor(H * DPR);
      canvas.style.width = W + "px";
      canvas.style.height = H + "px";
      ctx.setTransform(DPR, 0, 0, DPR, 0, 0);
      var target = Math.max(26, Math.min(85, Math.floor(W / 16)));
      while (flakes.length < target) flakes.push(makeFlake());
      flakes.length = target;
    }

    function frame(t) {
      if (!running) return;
      ctx.clearRect(0, 0, W, H);
      for (var i = 0; i < flakes.length; i++) {
        var f = flakes[i];
        f.y += f.s;
        f.x += Math.sin(t * 0.0005 + f.p) * f.d * 0.35;
        if (f.y > H + 6) { f.y = -6; f.x = Math.random() * W; }
        if (f.x < -6) f.x = W + 6; else if (f.x > W + 6) f.x = -6;
        ctx.beginPath();
        ctx.fillStyle = "rgba(" + f.hue + "," + f.a + ")";
        ctx.arc(f.x, f.y, f.r, 0, Math.PI * 2);
        ctx.fill();
      }
      requestAnimationFrame(frame);
    }

    window.addEventListener("resize", resize);
    document.addEventListener("visibilitychange", function () {
      var shouldRun = !document.hidden;
      if (shouldRun && !running) {
        running = true;
        requestAnimationFrame(frame);
      } else if (!shouldRun) {
        running = false;
      }
    });
    resize();
    requestAnimationFrame(frame);
  }

  /* ------------------------------ DÉMARRAGE ------------------------------ */

  initStats();
  renderCards();
  initSnow();
})();
