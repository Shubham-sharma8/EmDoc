/* EmDoc 2.0 Windows Workstation Controller — 100% Offline Engine */
(function () {
  "use strict";

  const TOKEN = new URLSearchParams(window.location.search).get("token") || "";
  if (window.pdfjsLib) {
    window.pdfjsLib.GlobalWorkerOptions.workerSrc = "/vendor/pdf.worker.min.js";
  }

  async function api(path, opts = {}) {
    const headers = Object.assign({ "X-EmDoc-Token": TOKEN }, opts.headers || {});
    if (opts.json !== undefined) {
      headers["Content-Type"] = "application/json";
      opts.body = JSON.stringify(opts.json);
    }
    const res = await fetch("/api" + path, Object.assign({}, opts, { headers }));
    if (!res.ok) {
      const txt = await res.text();
      throw new Error(txt || res.statusText);
    }
    const ct = res.headers.get("content-type") || "";
    if (ct.includes("application/json")) return res.json();
    return res;
  }

  // Global Application State
  const App = {
    persisted: {
      recents: [],
      sessions: [],
      defaultInitialZoom: "remember",
      rememberPerFile: true,
      watchExternalFiles: true,
      theme: "dark",
      authorName: "Reviewer",
    },
    winStatus: { isDefaultPdfApp: false, isContextMenuEnabled: false },
    homeSection: "recent",
    tabs: [], // { id, path, title, bytes: Uint8Array, pdfJsDoc, pageCount, currentPage, zoom, filter, mode, tool, color, strokeWidth, isModified, modTimeUnix, annotations:[], bookmarks:[], measurements:[], backStack:[], fwdStack:[], undoStack:[], redoStack:[], selectedOrgPages: Set, pageTexts: [] }
    activeTabId: null,
    recentlyClosedPaths: [],
    isHomeActive: true,
    isSplitView: false,
    isPresentationMode: false,
    isSpacePanning: false,
    isSpeaking: false,
    pageObserver: null,
    searchState: { matches: [], currentIdx: 0, matchCase: false, wholeWord: false, regex: false, accentInsensitive: true },
    measureScale: { unit: "in", ratio: 1.0 }, // pt -> unit * ratio
  };

  let toastTimer = null;
  function showToast(msg) {
    setStatus(msg);
    const pill = document.getElementById("toast-pill");
    if (!pill) return;
    pill.textContent = msg;
    pill.classList.remove("hidden");
    clearTimeout(toastTimer);
    toastTimer = setTimeout(() => pill.classList.add("hidden"), 2600);
  }

  const UNIT_FACTORS = { pt: 1.0, in: 1 / 72, mm: 25.4 / 72, cm: 2.54 / 72, ft: 1 / 864, m: 0.0254 / 72 };

  function uid() {
    return Math.random().toString(36).slice(2, 10) + Date.now().toString(36);
  }

  function formatBytes(bytes) {
    if (!bytes || bytes <= 0) return "0 KB";
    if (bytes < 1024 * 1024) return (bytes / 1024).toFixed(1) + " KB";
    return (bytes / (1024 * 1024)).toFixed(2) + " MB";
  }

  function setStatus(msg) {
    const el = document.getElementById("status-message");
    if (el) el.textContent = msg;
  }

  function activeTab() {
    return App.tabs.find((t) => t.id === App.activeTabId) || null;
  }

  // De-hyphenate and unwrap PDF lines cleanly for Markdown export
  function dehyphenateText(raw) {
    const lines = (raw || "").replace(/\r\n/g, "\n").split("\n");
    const paras = [];
    let buf = "";
    for (const ln of lines) {
      const t = ln.trim();
      if (!t) {
        if (buf) { paras.push(buf); buf = ""; }
        continue;
      }
      if (/^([•\-*]|\d+[.)])\s+/.test(t)) {
        if (buf) paras.push(buf);
        buf = t;
        continue;
      }
      if (!buf) buf = t;
      else if (buf.endsWith("-") && buf.length > 2 && /^[a-z]/.test(t)) buf = buf.slice(0, -1) + t;
      else buf += " " + t;
    }
    if (buf) paras.push(buf);
    return paras.join("\n\n");
  }

  // Modal Helper
  function showModal(title, bodyHtml, buttons = []) {
    const root = document.getElementById("modal-root");
    document.getElementById("modal-title").textContent = title;
    const body = document.getElementById("modal-body");
    body.innerHTML = bodyHtml;
    const footer = document.getElementById("modal-footer");
    footer.innerHTML = "";
    buttons.forEach((b) => {
      const btn = document.createElement("button");
      btn.className = b.primary ? "primary-btn" : b.danger ? "danger-btn" : "pill-btn";
      btn.textContent = b.label;
      btn.onclick = () => b.onClick(closeModal);
      footer.appendChild(btn);
    });
    root.classList.remove("hidden");
  }

  function closeModal() {
    document.getElementById("modal-root").classList.add("hidden");
  }
  document.getElementById("modal-close-x").onclick = closeModal;

  // Theme
  function applyTheme(theme) {
    App.persisted.theme = theme;
    document.body.classList.toggle("light-theme", theme === "light");
  }

  // Home Tools Definition
  const HOME_TOOLS = [
    { title: "✏ Edit & Add Text", desc: "Add text, stamps, images & watermarks.", act: () => openPdfIntoMode("edit") },
    { title: "🖍 Highlight & Annotate", desc: "Highlight, pen draw, shapes & notes.", act: () => openPdfIntoMode("annotate") },
    { title: "⊞ Organize Pages", desc: "Reorder, rotate, split, halve & clean blanks.", act: () => openPdfIntoMode("organize") },
    { title: "⧉ Merge & Interleave", desc: "Combine PDFs or zipper-merge duplex scans.", act: () => openMergeModal() },
    { title: "📏 Measure & Scale", desc: "Calibrated distance & area ruler.", act: () => openPdfIntoMode("measure") },
    { title: "⬛ Redact & Encrypt", desc: "Burn-in blackout redaction & AES-256.", act: () => openPdfIntoMode("redact") },
    { title: "⊞ N-Up & Booklet", desc: "Create 2/4/6/9-Up handouts or fold booklets.", act: () => openImpositionModal() },
    { title: "✨ Enhance Scanned PDF", desc: "Whiten backgrounds, boost contrast & B&W.", act: () => openEnhanceScanModal() },
    { title: "◫ Compare Two PDFs", desc: "Visual side-by-side & magenta pixel-diff.", act: () => openCompareModal() },
    { title: "🔲 Stamp QR Code", desc: "Generate offline QR codes onto pages.", act: () => openQrStampModal() },
    { title: "📋 Export Markdown (.md)", desc: "Convert PDF to clean de-hyphenated Markdown.", act: () => exportMarkdownFlow() },
    { title: "⇣ Compress PDF", desc: "Optimize & shrink PDF file size offline.", act: () => compressActiveOrPick() },
  ];

  async function openPdfIntoMode(mode) {
    if (!activeTab()) {
      await promptAndOpenPDF(false);
    }
    const t = activeTab();
    if (t) {
      App.isHomeActive = false;
      t.mode = mode;
      renderShell();
    }
  }

  function renderHomeTools() {
    const grid = document.getElementById("home-tools-grid");
    grid.innerHTML = "";
    HOME_TOOLS.forEach((tool) => {
      const card = document.createElement("div");
      card.className = "tool-card";
      card.innerHTML = `<strong>${tool.title}</strong><span>${tool.desc}</span>`;
      card.onclick = tool.act;
      grid.appendChild(card);
    });
  }

  function renderWindowsBanner() {
    const titleEl = document.getElementById("win-banner-title");
    const descEl = document.getElementById("win-banner-desc");
    const btnDef = document.getElementById("btn-set-default-pdf");
    const btnCtx = document.getElementById("btn-enable-context-menu");

    if (App.winStatus.isDefaultPdfApp && App.winStatus.isContextMenuEnabled) {
      titleEl.textContent = "✓ EmDoc 2.0 is integrated with Windows Explorer & Default PDF Apps";
      descEl.textContent = "Right-click any PDF or Image in File Explorer for instant EmDoc actions.";
      btnDef.textContent = "✓ Default PDF App Active";
      btnCtx.textContent = "✓ Right-Click Menu Active";
    } else {
      if (App.winStatus.isContextMenuEnabled) {
        btnCtx.textContent = "✓ Right-Click Menu Enabled";
      }
      if (App.winStatus.isDefaultPdfApp) {
        btnDef.textContent = "✓ Default PDF App Active";
      }
    }
  }

  function renderRecents() {
    const list = document.getElementById("recents-list");
    const q = (document.getElementById("recent-search").value || "").trim().toLowerCase();
    document.getElementById("recents-heading").textContent =
      App.homeSection === "starred" ? "Starred Documents" : "Recent Documents";

    let items = App.persisted.recents || [];
    if (App.homeSection === "starred") items = items.filter((i) => i.starred);
    if (q) items = items.filter((i) => (i.name || "").toLowerCase().includes(q) || (i.path || "").toLowerCase().includes(q));

    if (!items.length) {
      list.innerHTML = `<div style="padding:28px;text-align:center;color:var(--muted);">No documents to display yet. Drop a PDF above or click Open PDF File.</div>`;
      return;
    }

    list.innerHTML = "";
    items.forEach((item) => {
      const row = document.createElement("div");
      row.className = "recent-row";
      row.innerHTML = `
        <div style="width:28px;height:34px;border-radius:5px;background:rgba(239,68,68,0.16);color:#ef4444;display:flex;align-items:center;justify-content:center;font-weight:800;font-size:9.5px;">PDF</div>
        <div class="recent-meta">
          <strong>${escapeHtml(item.name || "Document.pdf")}</strong>
          <small>${escapeHtml(item.path || "")}</small>
        </div>
        <span style="font-size:11px;color:var(--muted);">${item.lastPage > 0 ? "p." + (item.lastPage + 1) + " • " : ""}${formatBytes(item.sizeBytes)}</span>
        <button class="icon-btn btn-star" title="Toggle Star">${item.starred ? "⭐" : "☆"}</button>
        <button class="icon-btn btn-reveal" title="Show in Windows Explorer">📂</button>
        <button class="icon-btn btn-remove" title="Remove from list">✕</button>
      `;
      row.onclick = (ev) => {
        if (ev.target.closest("button")) return;
        openDocumentFromPath(item.path);
      };
      row.querySelector(".btn-star").onclick = async (ev) => {
        ev.stopPropagation();
        const nextStar = !item.starred;
        App.persisted = await api("/recents/update-session", { method: "POST", json: { path: item.path, page: -1, starred: nextStar } });
        renderRecents();
      };
      row.querySelector(".btn-reveal").onclick = (ev) => {
        ev.stopPropagation();
        api("/win/reveal", { method: "POST", json: { path: item.path } });
      };
      row.querySelector(".btn-remove").onclick = async (ev) => {
        ev.stopPropagation();
        App.persisted = await api("/recents/update-session", { method: "POST", json: { path: item.path, remove: true } });
        renderRecents();
      };
      list.appendChild(row);
    });
  }

  function escapeHtml(s) {
    return String(s).replace(/[&<>"']/g, (c) => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;" }[c]));
  }

  // Create Blank PDF via PDF-Lib
  async function createNewBlankTab() {
    const pdfDoc = await PDFLib.PDFDocument.create();
    pdfDoc.addPage([612, 792]);
    const bytes = await pdfDoc.save();
    await loadTabFromBytes("", "Untitled Document.pdf", bytes, 0);
  }

  async function promptAndOpenPDF(multi = true) {
    const res = await api("/dialog/open", {
      method: "POST",
      json: {
        title: "Open PDF Document in EmDoc 2.0",
        multiSelect: multi,
        filters: ["PDF Documents (*.pdf)", "*.pdf", "All Files (*.*)", "*.*"],
      },
    });
    if (res && res.paths && res.paths.length) {
      for (const p of res.paths) {
        await openDocumentFromPath(p);
      }
    }
  }

  async function openDocumentFromPath(filePath) {
    if (!filePath) return;
    if (filePath.toLowerCase().startsWith("emdoc://")) {
      handleDeepLink(filePath);
      return;
    }
    const existing = App.tabs.find((t) => t.path && t.path.toLowerCase() === filePath.toLowerCase());
    if (existing) {
      App.activeTabId = existing.id;
      App.isHomeActive = false;
      renderShell();
      return;
    }

    try {
      setStatus("Opening " + filePath + "…");
      const resp = await fetch(`/api/file/bytes?path=${encodeURIComponent(filePath)}&token=${encodeURIComponent(TOKEN)}`);
      if (!resp.ok) throw new Error("Could not read file from disk");
      const modUnix = Number(resp.headers.get("X-EmDoc-ModTime") || "0");
      const buf = await resp.arrayBuffer();
      const name = filePath.split(/[\\/]/).pop() || "Document.pdf";
      await loadTabFromBytes(filePath, name, new Uint8Array(buf), modUnix);

      App.persisted = await api("/recents/record", {
        method: "POST",
        json: { path: filePath, name },
      });
      renderRecents();
    } catch (err) {
      alert("Unable to open PDF: " + err.message);
    }
  }

  async function loadTabFromBytes(filePath, title, uint8Bytes, modTimeUnix) {
    let pdfJsDoc;
    try {
      pdfJsDoc = await pdfjsLib.getDocument({ data: uint8Bytes.slice() }).promise;
    } catch (err) {
      const pw = prompt("This PDF is password protected. Enter password to unlock:");
      if (!pw) return;
      pdfJsDoc = await pdfjsLib.getDocument({ data: uint8Bytes.slice(), password: pw }).promise;
    }

    // Restore per-file session if enabled
    const savedRec = (App.persisted.recents || []).find((r) => r.path && filePath && r.path.toLowerCase() === filePath.toLowerCase());
    let initPage = 0;
    let initZoom = 1.0;
    let initFilter = "original";
    if (App.persisted.rememberPerFile && savedRec) {
      if (savedRec.lastPage >= 0 && savedRec.lastPage < pdfJsDoc.numPages) initPage = savedRec.lastPage;
      if (savedRec.lastZoom >= 0.25 && savedRec.lastZoom <= 4) initZoom = savedRec.lastZoom;
      if (savedRec.filter) initFilter = savedRec.filter;
    }
    if (App.persisted.defaultInitialZoom && App.persisted.defaultInitialZoom !== "remember") {
      const parsed = parseFloat(App.persisted.defaultInitialZoom);
      if (!isNaN(parsed)) initZoom = parsed;
    }

    const tab = {
      id: uid(),
      path: filePath,
      title: title,
      bytes: uint8Bytes,
      pdfJsDoc: pdfJsDoc,
      pageCount: pdfJsDoc.numPages,
      currentPage: initPage,
      zoom: initZoom,
      filter: initFilter,
      mode: "view",
      tool: "pointer", // pointer, highlight, note, text, pen, rect, signature, stamp, redact
      color: "#facc15",
      strokeWidth: 3,
      stampLabel: "APPROVED",
      isModified: false,
      isUnsavedNew: !filePath,
      modTimeUnix: modTimeUnix || 0,
      annotations: [], // { id, pageIndex, kind, x, y, w, h, points:[], text, color, opacity, author }
      bookmarks: [],
      measurements: [],
      backStack: [],
      fwdStack: [],
      undoStack: [],
      redoStack: [],
      selectedOrgPages: new Set([0]),
      pageTexts: [],
      textItemsByPage: [],
    };

    // Extract page texts in background for instant search, Markdown export & TTS
    extractAllPageTexts(tab);

    App.tabs.push(tab);
    App.activeTabId = tab.id;
    App.isHomeActive = false;
    renderShell();
    setStatus(`Loaded ${title} (${tab.pageCount} pages)`);
  }

  async function extractAllPageTexts(tab) {
    const texts = [];
    const itemsPerPage = [];
    for (let i = 1; i <= tab.pdfJsDoc.numPages; i++) {
      try {
        const p = await tab.pdfJsDoc.getPage(i);
        const vp = p.getViewport({ scale: 1.0 });
        const tc = await p.getTextContent();
        let lastY = null;
        let pageStr = "";
        const normItems = [];
        for (const item of tc.items) {
          const y = item.transform ? item.transform[5] : 0;
          const x = item.transform ? item.transform[4] : 0;
          const h = Math.max(8, Math.abs(item.height || (item.transform ? item.transform[3] : 12)));
          const w = Math.max(4, item.width || (item.str || "").length * h * 0.5);
          if (item.str && item.str.trim()) {
            normItems.push({
              str: item.str,
              nx: Math.max(0, Math.min(1, x / vp.width)),
              ny: Math.max(0, Math.min(1, (vp.height - y - h) / vp.height)),
              nw: Math.min(1, w / vp.width),
              nh: Math.min(1, (h * 1.25) / vp.height),
            });
          }
          if (lastY !== null && Math.abs(y - lastY) > 6) pageStr += "\n";
          else if (pageStr && !pageStr.endsWith(" ") && !pageStr.endsWith("\n")) pageStr += " ";
          pageStr += item.str || "";
          lastY = y;
        }
        texts.push(pageStr);
        itemsPerPage.push(normItems);
      } catch (_) {
        texts.push("");
        itemsPerPage.push([]);
      }
    }
    tab.pageTexts = texts;
    tab.textItemsByPage = itemsPerPage;
  }

  function pushUndoSnapshot(tab, label, includeBytes = false) {
    tab.undoStack.push({
      label,
      bytesSnap: includeBytes ? tab.bytes.slice() : null,
      annotations: JSON.parse(JSON.stringify(tab.annotations)),
      bookmarks: JSON.parse(JSON.stringify(tab.bookmarks)),
      measurements: JSON.parse(JSON.stringify(tab.measurements)),
    });
    if (tab.undoStack.length > 40) tab.undoStack.shift();
    tab.redoStack = [];
    tab.isModified = true;
    renderTabsBar();
  }

  async function performUndo() {
    const t = activeTab();
    if (!t || !t.undoStack.length) return;
    const prev = t.undoStack.pop();
    t.redoStack.push({
      label: prev.label,
      bytesSnap: prev.bytesSnap ? t.bytes.slice() : null,
      annotations: JSON.parse(JSON.stringify(t.annotations)),
      bookmarks: JSON.parse(JSON.stringify(t.bookmarks)),
      measurements: JSON.parse(JSON.stringify(t.measurements)),
    });
    t.annotations = prev.annotations;
    t.bookmarks = prev.bookmarks;
    t.measurements = prev.measurements;
    if (prev.bytesSnap) {
      t.bytes = prev.bytesSnap;
      t.pdfJsDoc = await pdfjsLib.getDocument({ data: t.bytes.slice() }).promise;
      t.pageCount = t.pdfJsDoc.numPages;
      t.currentPage = Math.min(t.currentPage, t.pageCount - 1);
      extractAllPageTexts(t);
      renderShell();
    } else {
      renderAllOverlays(t);
      renderInspector();
    }
    showToast("Undid " + (prev.label || "edit"));
  }

  async function performRedo() {
    const t = activeTab();
    if (!t || !t.redoStack.length) return;
    const next = t.redoStack.pop();
    t.undoStack.push({
      label: next.label,
      bytesSnap: next.bytesSnap ? t.bytes.slice() : null,
      annotations: JSON.parse(JSON.stringify(t.annotations)),
      bookmarks: JSON.parse(JSON.stringify(t.bookmarks)),
      measurements: JSON.parse(JSON.stringify(t.measurements)),
    });
    t.annotations = next.annotations;
    t.bookmarks = next.bookmarks;
    t.measurements = next.measurements;
    if (next.bytesSnap) {
      t.bytes = next.bytesSnap;
      t.pdfJsDoc = await pdfjsLib.getDocument({ data: t.bytes.slice() }).promise;
      t.pageCount = t.pdfJsDoc.numPages;
      t.currentPage = Math.min(t.currentPage, t.pageCount - 1);
      extractAllPageTexts(t);
      renderShell();
    } else {
      renderAllOverlays(t);
      renderInspector();
    }
    showToast("Redid " + (next.label || "edit"));
  }

  // Ensures current in-memory PDF bytes (including unsaved annotations/edits or dropped files) exist on disk for native pdfcpu operations!
  async function ensureSyncedDiskPath(tab) {
    if (tab.path && !tab.isModified && tab.annotations.length === 0) {
      return tab.path;
    }
    const compiledBytes = await compileEditedPdfBytes(tab);
    const res = await fetch(`/api/file/stage-temp?name=${encodeURIComponent(tab.title || "Document.pdf")}&token=${encodeURIComponent(TOKEN)}`, {
      method: "POST",
      body: compiledBytes,
    }).then((r) => r.json());
    if (!res || !res.ok) throw new Error(res?.error || "Failed staging PDF");
    return res.path;
  }

  // Bake all annotations, text boxes, stamps, signatures & redactions into standard PDF bytes via PDF-Lib
  async function compileEditedPdfBytes(tab) {
    const pdfDoc = await PDFLib.PDFDocument.load(tab.bytes, { ignoreEncryption: true });
    const helv = await pdfDoc.embedFont(PDFLib.StandardFonts.Helvetica);
    const helvBold = await pdfDoc.embedFont(PDFLib.StandardFonts.HelveticaBold);
    const pages = pdfDoc.getPages();

    function hexToRgb(hex) {
      const clean = (hex || "#eab308").replace("#", "");
      const num = parseInt(clean.length === 6 ? clean : "eab308", 16);
      return PDFLib.rgb(((num >> 16) & 255) / 255, ((num >> 8) & 255) / 255, (num & 255) / 255);
    }

    for (const ann of tab.annotations) {
      const page = pages[ann.pageIndex];
      if (!page) continue;
      const { width: pw, height: ph } = page.getSize();
      // ann coordinates are normalized 0..1 from top-left! Convert to PDF bottom-left space:
      const x = ann.x * pw;
      const w = (ann.w || 0.15) * pw;
      const h = (ann.h || 0.04) * ph;
      const y = ph - ann.y * ph - h;
      const rgb = hexToRgb(ann.color);

      if (ann.kind === "highlight") {
        page.drawRectangle({ x, y, width: w, height: h, color: rgb, opacity: 0.36 });
      } else if (ann.kind === "redact") {
        page.drawRectangle({ x, y, width: w, height: h, color: PDFLib.rgb(0, 0, 0), opacity: 1.0 });
      } else if (ann.kind === "rect") {
        page.drawRectangle({ x, y, width: w, height: h, borderColor: rgb, borderWidth: 2, opacity: 0.9 });
      } else if (ann.kind === "text" || ann.kind === "signature") {
        const fSize = ann.kind === "signature" ? 20 : 13;
        page.drawText(ann.text || "", {
          x: x + 2,
          y: ph - ann.y * ph - fSize,
          size: fSize,
          font: ann.kind === "signature" ? helvBold : helv,
          color: hexToRgb(ann.color || "#111827"),
        });
      } else if (ann.kind === "note") {
        page.drawRectangle({ x, y: ph - ann.y * ph - 22, width: 170, height: 26, color: PDFLib.rgb(1, 0.96, 0.72), borderColor: PDFLib.rgb(0.9, 0.7, 0.1), borderWidth: 1 });
        page.drawText((ann.text || "Comment").slice(0, 38), { x: x + 5, y: ph - ann.y * ph - 14, size: 9.5, font: helv, color: PDFLib.rgb(0.1, 0.1, 0.1) });
      } else if (ann.kind === "stamp") {
        page.drawRectangle({ x, y, width: 136, height: 36, borderColor: rgb, borderWidth: 2.2, color: rgb, opacity: 0.08 });
        page.drawText(ann.text || "APPROVED", { x: x + 12, y: y + 12, size: 13, font: helvBold, color: rgb });
      } else if (ann.kind === "pen" && ann.points && ann.points.length > 1) {
        for (let i = 1; i < ann.points.length; i++) {
          const p0 = ann.points[i - 1];
          const p1 = ann.points[i];
          page.drawLine({
            start: { x: p0.x * pw, y: ph - p0.y * ph },
            end: { x: p1.x * pw, y: ph - p1.y * ph },
            thickness: ann.strokeWidth || 2.5,
            color: rgb,
          });
        }
      } else if (ann.kind === "image" && ann.dataUrl) {
        try {
          const imgBytes = await fetch(ann.dataUrl).then((r) => r.arrayBuffer());
          const emb = ann.dataUrl.includes("image/png") ? await pdfDoc.embedPng(imgBytes) : await pdfDoc.embedJpg(imgBytes);
          page.drawImage(emb, { x, y, width: w, height: h });
        } catch (_) {}
      }
    }

    return await pdfDoc.save();
  }

  async function saveActiveTab(saveAs = false) {
    const t = activeTab();
    if (!t) return;
    try {
      setStatus("Saving PDF…");
      const outBytes = await compileEditedPdfBytes(t);
      const q = new URLSearchParams({
        path: t.path || "",
        saveAs: saveAs || !t.path ? "1" : "0",
        defaultName: t.title || "Document.pdf",
        token: TOKEN,
      });
      const res = await fetch("/api/file/save-bytes?" + q.toString(), {
        method: "POST",
        body: outBytes,
      }).then((r) => r.json());

      if (res && res.ok) {
        t.path = res.path;
        t.title = res.name;
        t.bytes = outBytes;
        t.annotations = []; // now baked into t.bytes!
        t.isModified = false;
        t.modTimeUnix = res.modTimeUnix || Date.now();
        t.pdfJsDoc = await pdfjsLib.getDocument({ data: t.bytes.slice() }).promise;
        await api("/recents/record", { method: "POST", json: { path: t.path, name: t.title, lastPage: t.currentPage, lastZoom: t.zoom, filter: t.filter } });
        renderShell();
        setStatus("Saved to " + t.title);
      } else {
        setStatus("Save cancelled");
      }
    } catch (err) {
      alert("Save failed: " + err.message);
    }
  }

  // Rendering Shell & Tabs
  function renderTabsBar() {
    const cont = document.getElementById("tabs-container");
    cont.innerHTML = "";
    App.tabs.forEach((t) => {
      const el = document.createElement("div");
      el.className = "doc-tab" + (!App.isHomeActive && t.id === App.activeTabId ? " active" : "");
      el.innerHTML = `
        <span>📄</span>
        <span style="overflow:hidden;text-overflow:ellipsis;">${escapeHtml(t.title)}</span>
        ${t.isModified ? '<span class="dirty-dot" title="Unsaved changes"></span>' : ""}
        <span class="close-x" title="Close Tab (Ctrl+W)">✕</span>
      `;
      el.onclick = (ev) => {
        if (ev.target.classList.contains("close-x")) {
          closeTab(t.id);
          return;
        }
        App.activeTabId = t.id;
        App.isHomeActive = false;
        renderShell();
      };
      cont.appendChild(el);
    });
  }

  function closeTab(id) {
    const idx = App.tabs.findIndex((t) => t.id === id);
    if (idx < 0) return;
    const tab = App.tabs[idx];
    if (tab.isModified && !confirm(`Close "${tab.title}" without saving changes?`)) return;
    if (tab.path) {
      App.recentlyClosedPaths = [tab.path, ...App.recentlyClosedPaths.filter((p) => p !== tab.path)].slice(0, 15);
    }
    App.tabs.splice(idx, 1);
    if (App.activeTabId === id) {
      if (App.tabs.length) App.activeTabId = App.tabs[Math.max(0, idx - 1)].id;
      else {
        App.activeTabId = null;
        App.isHomeActive = true;
      }
    }
    renderShell();
  }

  function reopenClosedTab() {
    const p = App.recentlyClosedPaths.shift();
    if (p) openDocumentFromPath(p);
    else showToast("No recently closed tabs to reopen");
  }

  function renderShell() {
    renderTabsBar();
    const homeEl = document.getElementById("home-view");
    const wsEl = document.getElementById("workstation-view");
    const t = activeTab();

    if (App.isHomeActive || !t) {
      homeEl.classList.remove("hidden");
      wsEl.classList.add("hidden");
      renderWindowsBanner();
      renderRecents();
      return;
    }

    homeEl.classList.add("hidden");
    wsEl.classList.remove("hidden");

    // Sync mode buttons
    document.querySelectorAll(".mode-seg button").forEach((b) => {
      b.classList.toggle("active", b.dataset.mode === t.mode);
    });
    document.getElementById("reading-filter-select").value = t.filter || "original";
    document.getElementById("page-jump-input").value = t.currentPage + 1;
    document.getElementById("page-total-label").textContent = "/ " + t.pageCount;
    document.getElementById("status-zoom").textContent = Math.round(t.zoom * 100) + "%";

    renderContextualModeControls(t);

    const canvasArea = document.getElementById("canvas-area");
    const orgArea = document.getElementById("organize-view");
    if (t.mode === "organize") {
      canvasArea.classList.add("hidden");
      orgArea.classList.remove("hidden");
      renderOrganizeGrid(t);
    } else {
      orgArea.classList.add("hidden");
      canvasArea.classList.remove("hidden");
      document.getElementById("secondary-viewport").classList.toggle("hidden", !App.isSplitView);
      renderDocumentCanvas(t);
      if (App.isSplitView) renderSecondarySplitCanvas(t);
    }

    renderThumbnails(t);
    renderToolDrawer(t);
    renderInspector();
  }

  function renderContextualModeControls(tab) {
    const box = document.getElementById("contextual-tool-controls");
    box.innerHTML = "";

    const addBtn = (label, active, onClick) => {
      const b = document.createElement("button");
      b.className = "icon-btn" + (active ? " active" : "");
      b.textContent = label;
      b.onclick = onClick;
      box.appendChild(b);
    };

    if (tab.mode === "annotate") {
      addBtn("↖ Pointer", tab.tool === "pointer", () => { tab.tool = "pointer"; renderContextualModeControls(tab); });
      addBtn("🖍 Highlight", tab.tool === "highlight", () => { tab.tool = "highlight"; tab.color = "#facc15"; renderContextualModeControls(tab); });
      addBtn("🖊 Pen Draw", tab.tool === "pen", () => { tab.tool = "pen"; tab.color = "#ef4444"; renderContextualModeControls(tab); });
      addBtn("▭ Box", tab.tool === "rect", () => { tab.tool = "rect"; tab.color = "#3b82f6"; renderContextualModeControls(tab); });
      addBtn("💬 Sticky Note", tab.tool === "note", () => { tab.tool = "note"; renderContextualModeControls(tab); });
      addBtn("✍ Sign", false, () => openSignatureModal());

      const clr = document.createElement("input");
      clr.type = "color";
      clr.value = tab.color || "#facc15";
      clr.style.cssText = "width:26px;height:26px;border:none;background:none;cursor:pointer;";
      clr.oninput = (e) => { tab.color = e.target.value; };
      box.appendChild(clr);
    } else if (tab.mode === "edit") {
      addBtn("🔤 Click-to-Add Text", tab.tool === "text", () => { tab.tool = "text"; tab.color = "#111827"; renderContextualModeControls(tab); });
      addBtn("🏷 Stamp", tab.tool === "stamp", () => { tab.tool = "stamp"; tab.color = "#16a34a"; renderContextualModeControls(tab); });
      addBtn("🔲 QR Stamp", false, () => openQrStampModal());
      addBtn("💧 Watermark", false, () => openWatermarkModal());
      addBtn("🔢 Bates #", false, () => openBatesModal());
    } else if (tab.mode === "forms") {
      addBtn("＋ Text Field", false, () => addInteractiveFormField(tab, "text"));
      addBtn("☑ Checkbox", false, () => addInteractiveFormField(tab, "checkbox"));
      addBtn("▾ Dropdown", false, () => addInteractiveFormField(tab, "dropdown"));
      addBtn("✍ Sign Field", false, () => addInteractiveFormField(tab, "signature"));
      addBtn("🔒 Flatten Forms", false, () => flattenAcroForms(tab));
    } else if (tab.mode === "measure") {
      addBtn("📏 Drag Ruler on Page", true, () => {});
      addBtn("⚙ Scale (" + App.measureScale.unit + ")", false, () => openMeasureScaleModal());
    } else if (tab.mode === "redact") {
      addBtn("⬛ Drag Blackout Box", true, () => { tab.tool = "redact"; });
      addBtn("🔥 Export Burned-In Redacted Copy…", false, () => exportBurnedInRedactedCopy(tab));
      addBtn("🔒 AES-256 Encrypt…", false, () => openEncryptModal());
      addBtn("🧹 Sanitize Metadata", false, () => sanitizeActivePdf());
    }
  }

  async function addInteractiveFormField(tab, fieldType) {
    const fname = prompt(`Enter unique field name for ${fieldType}:`, `Field_${Date.now().toString().slice(-4)}`);
    if (!fname) return;
    await mutatePdfStructure(tab, async (doc) => {
      const form = doc.getForm();
      const p = doc.getPage(tab.currentPage);
      const { width, height } = p.getSize();
      const yPos = Math.max(80, height - 160 - (form.getFields().length % 6) * 38);
      if (fieldType === "text") {
        const tf = form.createTextField(fname);
        tf.setText("");
        tf.addToPage(p, { x: 72, y: yPos, width: 200, height: 24 });
      } else if (fieldType === "checkbox") {
        const cb = form.createCheckBox(fname);
        cb.addToPage(p, { x: 72, y: yPos, width: 18, height: 18 });
      } else if (fieldType === "dropdown") {
        const opts = (prompt("Comma-separated dropdown choices:", "Approved,Pending,Rejected") || "Option 1,Option 2")
          .split(",").map((s) => s.trim()).filter(Boolean);
        const dd = form.createDropdown(fname);
        dd.addOptions(opts);
        if (opts[0]) dd.select(opts[0]);
        dd.addToPage(p, { x: 72, y: yPos, width: 190, height: 24 });
      } else {
        const tf = form.createTextField(fname + "_Signature");
        tf.setText("Sign Here");
        tf.addToPage(p, { x: 72, y: yPos, width: 220, height: 36 });
      }
    }, `Added ${fieldType} form field "${fname}"`);
  }

  async function flattenAcroForms(tab) {
    await mutatePdfStructure(tab, async (doc) => {
      doc.getForm().flatten();
    }, "Flattened all interactive form fields into static content");
  }

  async function exportBurnedInRedactedCopy(tab) {
    showToast("Generating 220 DPI burned-in verified redacted PDF…");
    const compiled = await compileEditedPdfBytes(tab);
    const tempJsDoc = await pdfjsLib.getDocument({ data: compiled.slice() }).promise;
    const redactedPages = new Set(tab.annotations.filter((a) => a.kind === "redact").map((a) => a.pageIndex));
    const srcLibDoc = await PDFLib.PDFDocument.load(compiled, { ignoreEncryption: true });
    const outDoc = await PDFLib.PDFDocument.create();

    for (let i = 1; i <= tempJsDoc.numPages; i++) {
      const idx = i - 1;
      if (redactedPages.has(idx) || redactedPages.size === 0) {
        const p = await tempJsDoc.getPage(i);
        const rawVp = p.getViewport({ scale: 1.0 });
        const vp = p.getViewport({ scale: 220 / 72 });
        const c = document.createElement("canvas");
        c.width = Math.round(vp.width);
        c.height = Math.round(vp.height);
        await p.render({ canvasContext: c.getContext("2d"), viewport: vp }).promise;
        const jpgBytes = await fetch(c.toDataURL("image/jpeg", 0.90)).then((r) => r.arrayBuffer());
        const emb = await outDoc.embedJpg(jpgBytes);
        const np = outDoc.addPage([rawVp.width, rawVp.height]);
        np.drawImage(emb, { x: 0, y: 0, width: rawVp.width, height: rawVp.height });
      } else {
        const [copied] = await outDoc.copyPages(srcLibDoc, [idx]);
        outDoc.addPage(copied);
      }
    }
    outDoc.setTitle(""); outDoc.setAuthor(""); outDoc.setSubject(""); outDoc.setKeywords([]);
    outDoc.setCreator("EmDoc 2.0 Verified Redactor");
    const burnedBytes = await outDoc.save();
    const defName = (tab.title || "Document.pdf").replace(/\.pdf$/i, "") + "_Redacted_Verified.pdf";
    const res = await fetch(`/api/file/save-bytes?saveAs=1&defaultName=${encodeURIComponent(defName)}&token=${encodeURIComponent(TOKEN)}`, {
      method: "POST",
      body: burnedBytes,
    }).then((r) => r.json());
    if (res && res.ok) showToast("Exported verified burned-in redacted PDF → " + res.name);
  }

  // Virtualized Lazy PDF Page Rendering via IntersectionObserver (Instant 500+ Page Load!)
  async function renderDocumentCanvas(tab) {
    const vp = document.getElementById("primary-viewport");
    if (App.pageObserver) {
      App.pageObserver.disconnect();
      App.pageObserver = null;
    }
    vp.innerHTML = "";
    vp.className = "canvas-viewport filter-" + (tab.filter || "original");

    const firstPage = await tab.pdfJsDoc.getPage(1);
    const defaultVp = firstPage.getViewport({ scale: tab.zoom * 1.35 });
    const rawFirst = firstPage.getViewport({ scale: 1.0 });
    document.getElementById("status-page-dims").textContent =
      `${(rawFirst.width / 72).toFixed(1)} × ${(rawFirst.height / 72).toFixed(1)} in`;

    const renderSinglePageWrap = async (wrap) => {
      if (wrap.dataset.rendered === "1" || wrap.dataset.rendering === "1") return;
      wrap.dataset.rendering = "1";
      const pageIdx = Number(wrap.dataset.pageIndex);
      try {
        const page = await tab.pdfJsDoc.getPage(pageIdx + 1);
        const viewport = page.getViewport({ scale: tab.zoom * 1.35 });
        const wPx = Math.round(viewport.width);
        const hPx = Math.round(viewport.height);
        wrap.style.width = wPx + "px";
        wrap.style.height = hPx + "px";
        const canvas = wrap.querySelector("canvas.pdf-render-canvas");
        const overlay = wrap.querySelector("canvas.overlay-canvas");
        canvas.width = wPx;
        canvas.height = hPx;
        overlay.width = wPx;
        overlay.height = hPx;
        await page.render({ canvasContext: canvas.getContext("2d"), viewport }).promise;
        wrap.dataset.rendered = "1";
        drawOverlayForPage(tab, pageIdx, overlay, null, null, null);
      } finally {
        wrap.dataset.rendering = "0";
      }
    };

    for (let i = 1; i <= tab.pageCount; i++) {
      const pageIdx = i - 1;
      const wrap = document.createElement("div");
      wrap.className = "page-wrapper";
      wrap.dataset.pageIndex = pageIdx;
      wrap.style.width = Math.round(defaultVp.width) + "px";
      wrap.style.height = Math.round(defaultVp.height) + "px";

      const canvas = document.createElement("canvas");
      canvas.className = "pdf-render-canvas";
      canvas.width = Math.round(defaultVp.width);
      canvas.height = Math.round(defaultVp.height);
      wrap.appendChild(canvas);

      const overlay = document.createElement("canvas");
      overlay.className = "overlay-canvas";
      overlay.width = canvas.width;
      overlay.height = canvas.height;
      wrap.appendChild(overlay);

      attachInteractiveOverlayEvents(tab, pageIdx, overlay);
      vp.appendChild(wrap);
    }

    App.pageObserver = new IntersectionObserver(
      (entries) => {
        entries.forEach((entry) => {
          if (entry.isIntersecting) {
            renderSinglePageWrap(entry.target);
            if (entry.intersectionRatio > 0.35) {
              const pIdx = Number(entry.target.dataset.pageIndex);
              if (tab.currentPage !== pIdx) {
                tab.currentPage = pIdx;
                document.getElementById("page-jump-input").value = pIdx + 1;
                document.querySelectorAll(".thumb-card").forEach((el, idx) => el.classList.toggle("active", idx === pIdx));
              }
            }
          }
        });
      },
      { root: vp, rootMargin: "700px 0px" }
    );

    vp.querySelectorAll(".page-wrapper").forEach((w) => App.pageObserver.observe(w));
    // Immediately render target page + neighbors
    const targetWrap = vp.querySelector(`.page-wrapper[data-page-index="${tab.currentPage}"]`);
    if (targetWrap) await renderSinglePageWrap(targetWrap);
    scrollToPage(tab.currentPage);
  }

  async function renderSecondarySplitCanvas(tab) {
    const vp = document.getElementById("secondary-viewport");
    vp.innerHTML = "";
    vp.className = "canvas-viewport filter-" + (tab.filter || "original");
    const header = document.createElement("div");
    header.style.cssText = "position:sticky;top:0;z-index:10;background:var(--panel);padding:6px 12px;border-radius:6px;border:1px solid var(--border);font-size:11.5px;";
    header.textContent = `Reference Split Pane — ${tab.title}`;
    vp.appendChild(header);

    for (let i = 1; i <= tab.pageCount; i++) {
      const page = await tab.pdfJsDoc.getPage(i);
      const viewport = page.getViewport({ scale: tab.zoom * 1.15 });
      const canvas = document.createElement("canvas");
      canvas.className = "pdf-render-canvas";
      canvas.width = Math.round(viewport.width);
      canvas.height = Math.round(viewport.height);
      canvas.style.background = "#fff";
      canvas.style.boxShadow = "0 6px 20px rgba(0,0,0,0.3)";
      vp.appendChild(canvas);
      page.render({ canvasContext: canvas.getContext("2d"), viewport });
    }
  }

  function attachInteractiveOverlayEvents(tab, pageIdx, overlay) {
    let dragging = false;
    let startPt = null;
    let penPts = [];

    const normPt = (ev) => {
      const r = overlay.getBoundingClientRect();
      return {
        x: Math.max(0, Math.min(1, (ev.clientX - r.left) / r.width)),
        y: Math.max(0, Math.min(1, (ev.clientY - r.top) / r.height)),
      };
    };

    overlay.onmousedown = (ev) => {
      tab.currentPage = pageIdx;
      document.getElementById("page-jump-input").value = pageIdx + 1;
      const p = normPt(ev);

      if (tab.mode === "edit" && tab.tool === "text") {
        const txt = prompt("Enter text to place on Page " + (pageIdx + 1) + ":");
        if (txt) {
          pushUndoSnapshot(tab, "Add Text");
          tab.annotations.push({ id: uid(), pageIndex: pageIdx, kind: "text", x: p.x, y: p.y, text: txt, color: tab.color || "#111827" });
          renderAllOverlays(tab);
        }
        return;
      }
      if (tab.mode === "edit" && tab.tool === "stamp") {
        pushUndoSnapshot(tab, "Add Stamp");
        tab.annotations.push({ id: uid(), pageIndex: pageIdx, kind: "stamp", x: p.x, y: p.y, w: 0.22, h: 0.05, text: tab.stampLabel || "APPROVED", color: "#16a34a" });
        renderAllOverlays(tab);
        return;
      }
      if (tab.mode === "annotate" && tab.tool === "note") {
        const note = prompt("Add Sticky Note Comment:");
        if (note) {
          pushUndoSnapshot(tab, "Add Comment");
          tab.annotations.push({ id: uid(), pageIndex: pageIdx, kind: "note", x: p.x, y: p.y, text: note, author: App.persisted.authorName || "Reviewer", status: "open" });
          renderAllOverlays(tab);
          renderInspector();
        }
        return;
      }

      if (tab.mode === "measure" || tab.mode === "redact" || (tab.mode === "annotate" && ["highlight", "pen", "rect"].includes(tab.tool))) {
        dragging = true;
        startPt = p;
        penPts = [p];
      }
    };

    overlay.onmousemove = (ev) => {
      if (!dragging) return;
      const cur = normPt(ev);
      if (tab.mode === "annotate" && tab.tool === "pen") {
        penPts.push(cur);
      }
      drawOverlayForPage(tab, pageIdx, overlay, startPt, cur, penPts);
    };

    overlay.onmouseup = (ev) => {
      if (!dragging) return;
      dragging = false;
      const endPt = normPt(ev);
      const minX = Math.min(startPt.x, endPt.x);
      const minY = Math.min(startPt.y, endPt.y);
      const w = Math.abs(endPt.x - startPt.x);
      const h = Math.abs(endPt.y - startPt.y);

      if (tab.mode === "measure" && Math.hypot(w, h) > 0.01) {
        const dxPt = (endPt.x - startPt.x) * 612;
        const dyPt = (endPt.y - startPt.y) * 792;
        const distPt = Math.hypot(dxPt, dyPt);
        const val = distPt * (UNIT_FACTORS[App.measureScale.unit] || 1 / 72) * App.measureScale.ratio;
        const label = `${val.toFixed(2)} ${App.measureScale.unit}`;
        pushUndoSnapshot(tab, "Measurement");
        tab.measurements.push({ id: uid(), pageIndex: pageIdx, x1: startPt.x, y1: startPt.y, x2: endPt.x, y2: endPt.y, label });
        setStatus("Measured " + label);
      } else if (tab.mode === "redact" && w > 0.01 && h > 0.008) {
        pushUndoSnapshot(tab, "Redaction Area");
        tab.annotations.push({ id: uid(), pageIndex: pageIdx, kind: "redact", x: minX, y: minY, w, h, color: "#000000" });
      } else if (tab.mode === "annotate") {
        if (tab.tool === "pen" && penPts.length > 1) {
          pushUndoSnapshot(tab, "Pen Drawing");
          tab.annotations.push({ id: uid(), pageIndex: pageIdx, kind: "pen", points: penPts, color: tab.color, strokeWidth: 2.5 });
        } else if ((tab.tool === "highlight" || tab.tool === "rect") && w > 0.01 && h > 0.006) {
          pushUndoSnapshot(tab, tab.tool === "highlight" ? "Highlight" : "Rectangle");
          tab.annotations.push({ id: uid(), pageIndex: pageIdx, kind: tab.tool, x: minX, y: minY, w, h, color: tab.color });
        }
      }
      renderAllOverlays(tab);
      renderInspector();
    };
  }

  function renderAllOverlays(tab) {
    document.querySelectorAll("#primary-viewport .page-wrapper").forEach((wrap) => {
      const pIdx = Number(wrap.dataset.pageIndex);
      const ov = wrap.querySelector(".overlay-canvas");
      if (ov) drawOverlayForPage(tab, pIdx, ov, null, null, null);
    });
  }

  function drawOverlayForPage(tab, pageIdx, canvas, dragStart, dragCur, draftPen) {
    const ctx = canvas.getContext("2d");
    const W = canvas.width;
    const H = canvas.height;
    ctx.clearRect(0, 0, W, H);

    // Committed annotations
    tab.annotations
      .filter((a) => a.pageIndex === pageIdx)
      .forEach((a) => {
        const x = (a.x || 0) * W;
        const y = (a.y || 0) * H;
        const w = (a.w || 0.16) * W;
        const h = (a.h || 0.04) * H;

        if (a.kind === "highlight") {
          ctx.fillStyle = "rgba(250, 204, 21, 0.38)";
          ctx.fillRect(x, y, w, h);
        } else if (a.kind === "redact") {
          ctx.fillStyle = "#000000";
          ctx.fillRect(x, y, w, h);
          ctx.strokeStyle = "#ef4444";
          ctx.strokeRect(x, y, w, h);
        } else if (a.kind === "rect") {
          ctx.strokeStyle = a.color || "#3b82f6";
          ctx.lineWidth = 2.2;
          ctx.strokeRect(x, y, w, h);
        } else if (a.kind === "text" || a.kind === "signature") {
          ctx.fillStyle = a.color || "#111827";
          ctx.font = a.kind === "signature" ? "italic bold 22px Georgia, serif" : "15px Segoe UI, sans-serif";
          ctx.fillText(a.text || "", x, y + 16);
        } else if (a.kind === "note") {
          ctx.fillStyle = "#fef08a";
          ctx.strokeStyle = "#ca8a04";
          ctx.lineWidth = 1.2;
          ctx.fillRect(x, y, 165, 28);
          ctx.strokeRect(x, y, 165, 28);
          ctx.fillStyle = "#1e293b";
          ctx.font = "11px Segoe UI, sans-serif";
          ctx.fillText("💬 " + (a.text || "").slice(0, 22), x + 6, y + 18);
        } else if (a.kind === "stamp") {
          ctx.strokeStyle = a.color || "#16a34a";
          ctx.lineWidth = 2.5;
          ctx.strokeRect(x, y, 140, 36);
          ctx.fillStyle = a.color || "#16a34a";
          ctx.font = "bold 14px Consolas, monospace";
          ctx.fillText(a.text || "APPROVED", x + 12, y + 23);
        } else if (a.kind === "pen" && a.points && a.points.length > 1) {
          ctx.strokeStyle = a.color || "#ef4444";
          ctx.lineWidth = a.strokeWidth || 2.5;
          ctx.beginPath();
          ctx.moveTo(a.points[0].x * W, a.points[0].y * H);
          for (let i = 1; i < a.points.length; i++) ctx.lineTo(a.points[i].x * W, a.points[i].y * H);
          ctx.stroke();
        } else if (a.kind === "image" && a.imgEl) {
          ctx.drawImage(a.imgEl, x, y, w, h);
        }
      });

    // Measurements
    tab.measurements
      .filter((m) => m.pageIndex === pageIdx)
      .forEach((m) => {
        ctx.strokeStyle = "#ec4899";
        ctx.lineWidth = 2;
        ctx.beginPath();
        ctx.moveTo(m.x1 * W, m.y1 * H);
        ctx.lineTo(m.x2 * W, m.y2 * H);
        ctx.stroke();
        const mx = ((m.x1 + m.x2) / 2) * W;
        const my = ((m.y1 + m.y2) / 2) * H;
        ctx.fillStyle = "#ec4899";
        ctx.fillRect(mx - 36, my - 18, 76, 18);
        ctx.fillStyle = "#ffffff";
        ctx.font = "bold 10.5px Consolas, monospace";
        ctx.fillText(m.label, mx - 30, my - 5);
      });

    // Search Match Bounding Boxes on this Page
    App.searchState.matches.forEach((m, mIdx) => {
      if (m.pageIndex !== pageIdx || m.nx === undefined) return;
      const isCur = mIdx === App.searchState.currentIdx;
      ctx.fillStyle = isCur ? "rgba(249, 115, 22, 0.55)" : "rgba(250, 204, 21, 0.40)";
      ctx.strokeStyle = isCur ? "#ef4444" : "rgba(234, 179, 8, 0.9)";
      ctx.lineWidth = isCur ? 2 : 1;
      ctx.fillRect(m.nx * W, m.ny * H, m.nw * W, m.nh * H);
      ctx.strokeRect(m.nx * W, m.ny * H, m.nw * W, m.nh * H);
    });

    // Live drag preview
    if (dragStart && dragCur) {
      if (tab.mode === "annotate" && tab.tool === "pen" && draftPen && draftPen.length > 1) {
        ctx.strokeStyle = tab.color || "#ef4444";
        ctx.lineWidth = 2.5;
        ctx.beginPath();
        ctx.moveTo(draftPen[0].x * W, draftPen[0].y * H);
        for (let i = 1; i < draftPen.length; i++) ctx.lineTo(draftPen[i].x * W, draftPen[i].y * H);
        ctx.stroke();
      } else if (tab.mode === "measure") {
        ctx.strokeStyle = "#ec4899";
        ctx.setLineDash([5, 3]);
        ctx.beginPath();
        ctx.moveTo(dragStart.x * W, dragStart.y * H);
        ctx.lineTo(dragCur.x * W, dragCur.y * H);
        ctx.stroke();
        ctx.setLineDash([]);
      } else {
        ctx.strokeStyle = tab.mode === "redact" ? "#ef4444" : tab.color || "#3b82f6";
        ctx.strokeRect(
          Math.min(dragStart.x, dragCur.x) * W,
          Math.min(dragStart.y, dragCur.y) * H,
          Math.abs(dragCur.x - dragStart.x) * W,
          Math.abs(dragCur.y - dragStart.y) * H
        );
      }
    }
  }

  // Thumbnails Sidebar
  async function renderThumbnails(tab) {
    const sb = document.getElementById("thumb-sidebar");
    sb.innerHTML = "";
    for (let i = 1; i <= tab.pageCount; i++) {
      const idx = i - 1;
      const card = document.createElement("div");
      card.className = "thumb-card" + (idx === tab.currentPage ? " active" : "");
      const c = document.createElement("canvas");
      const lbl = document.createElement("span");
      lbl.style.fontSize = "11px";
      const isBm = tab.bookmarks.some((b) => b.pageIndex === idx);
      lbl.textContent = (isBm ? "🔖 " : "") + i;
      card.appendChild(c);
      card.appendChild(lbl);
      card.onclick = () => jumpToPage(idx);
      sb.appendChild(card);

      tab.pdfJsDoc.getPage(i).then((p) => {
        const vp = p.getViewport({ scale: 0.22 });
        c.width = Math.round(vp.width);
        c.height = Math.round(vp.height);
        p.render({ canvasContext: c.getContext("2d"), viewport: vp });
      });
    }
  }

  // Page Navigation + History
  function jumpToPage(targetIdx, fromHistory = false) {
    const t = activeTab();
    if (!t) return;
    const clamped = Math.max(0, Math.min(t.pageCount - 1, targetIdx));
    if (!fromHistory && clamped !== t.currentPage) {
      t.backStack.push(t.currentPage);
      t.fwdStack = [];
    }
    t.currentPage = clamped;
    document.getElementById("page-jump-input").value = clamped + 1;
    scrollToPage(clamped);
    document.querySelectorAll(".thumb-card").forEach((el, idx) => el.classList.toggle("active", idx === clamped));
    if (t.path) {
      api("/recents/update-session", { method: "POST", json: { path: t.path, page: clamped, zoom: t.zoom, filter: t.filter } });
    }
  }

  function scrollToPage(idx) {
    const el = document.querySelector(`#primary-viewport .page-wrapper[data-page-index="${idx}"]`);
    if (el) el.scrollIntoView({ behavior: "smooth", block: "start" });
  }

  // Page Organizer Grid (Rotate, Delete, Duplicate, Halve Spreads, Remove Blank Pages)
  async function renderOrganizeGrid(tab) {
    const grid = document.getElementById("organize-view");
    grid.innerHTML = `
      <div style="grid-column: 1 / -1; display:flex; gap:8px; flex-wrap:wrap; background:var(--panel); padding:10px 14px; border-radius:9px; border:1px solid var(--border); align-items:center;">
        <strong>Page Organizer (${tab.pageCount} pages)</strong>
        <button class="pill-btn" id="org-rot-ccw">⟲ Rotate Left</button>
        <button class="pill-btn" id="org-rot-cw">⟳ Rotate Right</button>
        <button class="pill-btn" id="org-dup">⧉ Duplicate</button>
        <button class="pill-btn" id="org-blank">＋ Insert Blank</button>
        <button class="pill-btn" id="org-halve">📖 Halve Double-Page Spreads</button>
        <button class="pill-btn" id="org-autocrop">✂ Auto-Crop Margins</button>
        <button class="pill-btn" id="org-rm-blanks">🧹 Remove Blank Pages</button>
        <button class="pill-btn" id="org-split">✂ Split PDF…</button>
        <button class="danger-btn" id="org-del">🗑 Delete Selected</button>
        <button class="primary-btn" id="org-done" style="margin-left:auto;">Done</button>
      </div>
    `;

    for (let i = 1; i <= tab.pageCount; i++) {
      const idx = i - 1;
      const card = document.createElement("div");
      card.className = "org-card" + (tab.selectedOrgPages.has(idx) ? " selected" : "");
      const c = document.createElement("canvas");
      const lbl = document.createElement("strong");
      lbl.textContent = "Page " + i;
      card.appendChild(c);
      card.appendChild(lbl);
      card.onclick = (ev) => {
        if (ev.ctrlKey || ev.metaKey) {
          if (tab.selectedOrgPages.has(idx)) tab.selectedOrgPages.delete(idx);
          else tab.selectedOrgPages.add(idx);
        } else {
          tab.selectedOrgPages = new Set([idx]);
        }
        renderOrganizeGrid(tab);
      };
      grid.appendChild(card);

      tab.pdfJsDoc.getPage(i).then((p) => {
        const vp = p.getViewport({ scale: 0.28 });
        c.width = Math.round(vp.width);
        c.height = Math.round(vp.height);
        c.style.background = "#fff";
        p.render({ canvasContext: c.getContext("2d"), viewport: vp });
      });
    }

    document.getElementById("org-done").onclick = () => { tab.mode = "view"; renderShell(); };
    document.getElementById("org-rot-cw").onclick = () => mutatePdfStructure(tab, async (doc) => {
      for (const idx of tab.selectedOrgPages) {
        const p = doc.getPage(idx);
        p.setRotation(PDFLib.degrees((p.getRotation().angle + 90) % 360));
      }
    }, "Rotated page(s) CW");
    document.getElementById("org-rot-ccw").onclick = () => mutatePdfStructure(tab, async (doc) => {
      for (const idx of tab.selectedOrgPages) {
        const p = doc.getPage(idx);
        p.setRotation(PDFLib.degrees((p.getRotation().angle + 270) % 360));
      }
    }, "Rotated page(s) CCW");
    document.getElementById("org-blank").onclick = () => mutatePdfStructure(tab, async (doc) => {
      const at = Math.min(doc.getPageCount(), Math.max(...Array.from(tab.selectedOrgPages)) + 1);
      doc.insertPage(at, [612, 792]);
    }, "Inserted blank page");
    document.getElementById("org-dup").onclick = () => mutatePdfStructure(tab, async (doc) => {
      const sorted = Array.from(tab.selectedOrgPages).sort((a, b) => b - a);
      for (const idx of sorted) {
        const [copied] = await doc.copyPages(doc, [idx]);
        doc.insertPage(idx + 1, copied);
      }
    }, "Duplicated page(s)");
    document.getElementById("org-del").onclick = () => {
      if (tab.selectedOrgPages.size >= tab.pageCount) return alert("Cannot delete every page in the document.");
      mutatePdfStructure(tab, async (doc) => {
        const sorted = Array.from(tab.selectedOrgPages).sort((a, b) => b - a);
        for (const idx of sorted) doc.removePage(idx);
        tab.selectedOrgPages = new Set([0]);
      }, "Deleted selected page(s)");
    };
    document.getElementById("org-halve").onclick = () => mutatePdfStructure(tab, async (doc) => {
      const newDoc = await PDFLib.PDFDocument.create();
      for (let i = 0; i < doc.getPageCount(); i++) {
        const [leftCopy] = await newDoc.copyPages(doc, [i]);
        const [rightCopy] = await newDoc.copyPages(doc, [i]);
        const { width, height } = leftCopy.getSize();
        leftCopy.setCropBox(0, 0, width / 2, height);
        rightCopy.setCropBox(width / 2, 0, width / 2, height);
        newDoc.addPage(leftCopy);
        newDoc.addPage(rightCopy);
      }
      return await newDoc.save();
    }, "Split double-page spreads into single pages");
    document.getElementById("org-rm-blanks").onclick = () => removeBlankPagesClient(tab);
    document.getElementById("org-autocrop").onclick = () => autoCropMarginsClient(tab);
    document.getElementById("org-split").onclick = () => openSplitModal();
  }

  async function mutatePdfStructure(tab, mutatorFn, statusText) {
    pushUndoSnapshot(tab, statusText, true);
    const doc = await PDFLib.PDFDocument.load(tab.bytes, { ignoreEncryption: true });
    const customBytes = await mutatorFn(doc);
    tab.bytes = customBytes || (await doc.save());
    tab.pdfJsDoc = await pdfjsLib.getDocument({ data: tab.bytes.slice() }).promise;
    tab.pageCount = tab.pdfJsDoc.numPages;
    tab.currentPage = Math.min(tab.currentPage, tab.pageCount - 1);
    tab.isModified = true;
    extractAllPageTexts(tab);
    renderShell();
    showToast(statusText);
  }

  async function autoCropMarginsClient(tab) {
    await mutatePdfStructure(tab, async (doc) => {
      for (let i = 0; i < doc.getPageCount(); i++) {
        const p = await tab.pdfJsDoc.getPage(i + 1);
        const vp = p.getViewport({ scale: 0.35 });
        const c = document.createElement("canvas");
        c.width = Math.max(1, Math.round(vp.width));
        c.height = Math.max(1, Math.round(vp.height));
        const ctx = c.getContext("2d");
        ctx.fillStyle = "#fff";
        ctx.fillRect(0, 0, c.width, c.height);
        await p.render({ canvasContext: ctx, viewport: vp }).promise;
        const d = ctx.getImageData(0, 0, c.width, c.height).data;
        let minX = c.width, maxX = -1, minY = c.height, maxY = -1;
        for (let y = 0; y < c.height; y++) {
          for (let x = 0; x < c.width; x++) {
            const off = (y * c.width + x) * 4;
            if (d[off] < 246 || d[off + 1] < 246 || d[off + 2] < 246) {
              if (x < minX) minX = x;
              if (x > maxX) maxX = x;
              if (y < minY) minY = y;
              if (y > maxY) maxY = y;
            }
          }
        }
        if (maxX >= minX && maxY >= minY) {
          const libPage = doc.getPage(i);
          const { width, height } = libPage.getSize();
          const pad = 12;
          const cx = Math.max(0, (minX / c.width) * width - pad);
          const cyTop = Math.max(0, (minY / c.height) * height - pad);
          const cw = Math.min(width - cx, ((maxX - minX + 1) / c.width) * width + pad * 2);
          const ch = Math.min(height - cyTop, ((maxY - minY + 1) / c.height) * height + pad * 2);
          if (cw >= 72 && ch >= 72) {
            libPage.setCropBox(cx, Math.max(0, height - cyTop - ch), cw, ch);
          }
        }
      }
    }, "Auto-cropped outer white margins across all pages");
  }

  async function removeBlankPagesClient(tab) {
    const blanks = [];
    for (let i = 1; i <= tab.pageCount; i++) {
      const txt = (tab.pageTexts[i - 1] || "").trim();
      if (txt.length > 0) continue;
      const p = await tab.pdfJsDoc.getPage(i);
      const vp = p.getViewport({ scale: 0.25 });
      const c = document.createElement("canvas");
      c.width = Math.max(1, Math.round(vp.width));
      c.height = Math.max(1, Math.round(vp.height));
      const ctx = c.getContext("2d");
      await p.render({ canvasContext: ctx, viewport: vp }).promise;
      const data = ctx.getImageData(0, 0, c.width, c.height).data;
      let white = 0;
      const total = data.length / 4;
      for (let k = 0; k < data.length; k += 4) {
        if (data[k] > 246 && data[k + 1] > 246 && data[k + 2] > 246) white++;
      }
      if (white / total >= 0.994) blanks.push(i - 1);
    }
    if (!blanks.length) return alert("No blank pages detected.");
    if (blanks.length >= tab.pageCount) blanks.shift();
    await mutatePdfStructure(tab, async (doc) => {
      for (const idx of blanks.sort((a, b) => b - a)) doc.removePage(idx);
    }, `Removed ${blanks.length} blank page(s)`);
  }

  // Left All-Tools Drawer & Right Inspector
  function renderToolDrawer(tab) {
    const dr = document.getElementById("tool-drawer");
    dr.innerHTML = `<strong style="font-size:13px;">All Workstation Tools</strong>`;
    HOME_TOOLS.forEach((tl) => {
      const btn = document.createElement("button");
      btn.className = "pill-btn";
      btn.style.justifyContent = "flex-start";
      btn.textContent = tl.title;
      btn.onclick = tl.act;
      dr.appendChild(btn);
    });
  }

  function renderInspector() {
    const insp = document.getElementById("inspector-panel");
    const t = activeTab();
    if (!t) return;
    insp.innerHTML = `
      <strong style="font-size:12px;color:var(--muted);">BOOKMARKS (${t.bookmarks.length})</strong>
      <div style="display:flex;gap:5px;">
        <input id="bm-title-in" placeholder="Bookmark Page ${t.currentPage + 1}…" style="flex:1;background:var(--bg);border:1px solid var(--border);border-radius:5px;padding:4px 7px;" />
        <button class="pill-btn" id="bm-add-btn">Add</button>
      </div>
      <div id="bm-list" style="display:flex;flex-direction:column;gap:4px;"></div>
      <hr style="border:none;border-top:1px solid var(--border);margin:6px 0;" />
      <strong style="font-size:12px;color:var(--muted);">COMMENTS &amp; LAYERS (${t.annotations.length})</strong>
      <div id="ann-list" style="display:flex;flex-direction:column;gap:5px;"></div>
    `;

    document.getElementById("bm-add-btn").onclick = () => {
      const val = document.getElementById("bm-title-in").value.trim() || "Page " + (t.currentPage + 1);
      pushUndoSnapshot(t, "Add Bookmark");
      t.bookmarks.push({ id: uid(), pageIndex: t.currentPage, title: val });
      renderInspector();
      renderThumbnails(t);
    };

    const bmList = document.getElementById("bm-list");
    t.bookmarks.forEach((bm) => {
      const row = document.createElement("div");
      row.style.cssText = "display:flex;align-items:center;justify-content:space-between;padding:5px 7px;background:var(--panel-alt);border-radius:5px;cursor:pointer;";
      row.innerHTML = `<span>🔖 ${escapeHtml(bm.title)} <small style="color:var(--muted);">p.${bm.pageIndex + 1}</small></span><span class="rm-bm">✕</span>`;
      row.onclick = (ev) => {
        if (ev.target.classList.contains("rm-bm")) {
          t.bookmarks = t.bookmarks.filter((x) => x.id !== bm.id);
          renderInspector();
          renderThumbnails(t);
          return;
        }
        jumpToPage(bm.pageIndex);
      };
      bmList.appendChild(row);
    });

    const annList = document.getElementById("ann-list");
    t.annotations.forEach((a) => {
      const row = document.createElement("div");
      row.style.cssText = "display:flex;align-items:center;justify-content:space-between;padding:5px 7px;background:var(--panel-alt);border-radius:5px;font-size:11.5px;";
      row.innerHTML = `<span style="cursor:pointer;">[${a.kind}] p.${a.pageIndex + 1} ${escapeHtml((a.text || "").slice(0, 18))}</span><span style="cursor:pointer;color:var(--danger);" class="rm-ann">🗑</span>`;
      row.onclick = (ev) => {
        if (ev.target.classList.contains("rm-ann")) {
          pushUndoSnapshot(t, "Delete Layer");
          t.annotations = t.annotations.filter((x) => x.id !== a.id);
          renderAllOverlays(t);
          renderInspector();
          return;
        }
        jumpToPage(a.pageIndex);
      };
      annList.appendChild(row);
    });
  }

  // Modals: Signature, QR Stamp, Watermark, Bates, Merge, Split, N-Up/Booklet, Enhance Scan, Compare, Encrypt, Sessions, Settings, Command Palette
  function openSignatureModal() {
    const t = activeTab();
    if (!t) return;
    showModal(
      "Add Signature to Page " + (t.currentPage + 1),
      `
      <div class="field-row">
        <label>Type Cursive Signature:</label>
        <input id="sig-text" value="John Appleseed" style="font-family:Georgia,serif;font-style:italic;font-size:20px;" />
      </div>
      <div class="field-row">
        <label>Or Draw Signature Below:</label>
        <canvas id="sig-pad" width="480" height="130" style="background:#fff;border-radius:7px;border:1px solid var(--border);cursor:crosshair;"></canvas>
      </div>
      `,
      [
        { label: "Clear Pad", onClick: () => { const c = document.getElementById("sig-pad"); c.getContext("2d").clearRect(0, 0, c.width, c.height); } },
        { label: "Cancel", onClick: (close) => close() },
        {
          label: "Place Signature",
          primary: true,
          onClick: (close) => {
            const c = document.getElementById("sig-pad");
            const blank = document.createElement("canvas");
            blank.width = c.width; blank.height = c.height;
            pushUndoSnapshot(t, "Add Signature");
            if (c.toDataURL() !== blank.toDataURL()) {
              const dataUrl = c.toDataURL("image/png");
              const img = new Image();
              img.onload = () => renderAllOverlays(t);
              img.src = dataUrl;
              t.annotations.push({ id: uid(), pageIndex: t.currentPage, kind: "image", x: 0.55, y: 0.78, w: 0.28, h: 0.08, dataUrl, imgEl: img });
            } else {
              const txt = document.getElementById("sig-text").value.trim() || "Signed";
              t.annotations.push({ id: uid(), pageIndex: t.currentPage, kind: "signature", x: 0.55, y: 0.80, text: txt, color: "#1d4ed8" });
            }
            renderAllOverlays(t);
            renderInspector();
            close();
          },
        },
      ]
    );

    const pad = document.getElementById("sig-pad");
    const pctx = pad.getContext("2d");
    pctx.strokeStyle = "#0f172a";
    pctx.lineWidth = 2.4;
    pctx.lineCap = "round";
    let drawing = false;
    pad.onmousedown = (e) => { drawing = true; pctx.beginPath(); pctx.moveTo(e.offsetX, e.offsetY); };
    pad.onmousemove = (e) => { if (drawing) { pctx.lineTo(e.offsetX, e.offsetY); pctx.stroke(); } };
    pad.onmouseup = () => { drawing = false; };
  }

  function openQrStampModal() {
    const t = activeTab();
    if (!t) return alert("Open a PDF first to stamp a QR code.");
    showModal(
      "Stamp Offline QR Code on PDF",
      `
      <div class="field-row">
        <label>QR URL, Document Hash, or Text:</label>
        <input id="qr-input" value="https://cogify.me/emdoc" />
      </div>
      <div style="text-align:center;padding:8px;">
        <img id="qr-img-prev" src="/api/qr-preview?text=${encodeURIComponent("https://cogify.me/emdoc")}&token=${TOKEN}" style="width:140px;height:140px;background:#fff;padding:8px;border-radius:8px;" />
      </div>
      `,
      [
        { label: "Cancel", onClick: (c) => c() },
        {
          label: "Place QR Stamp",
          primary: true,
          onClick: async (close) => {
            const val = document.getElementById("qr-input").value.trim() || "https://cogify.me/emdoc";
            const resp = await fetch(`/api/qr-preview?text=${encodeURIComponent(val)}&token=${TOKEN}`);
            const blob = await resp.blob();
            const reader = new FileReader();
            reader.onload = () => {
              const img = new Image();
              img.onload = () => renderAllOverlays(t);
              img.src = reader.result;
              pushUndoSnapshot(t, "Place QR Code");
              t.annotations.push({ id: uid(), pageIndex: t.currentPage, kind: "image", x: 0.74, y: 0.80, w: 0.16, h: 0.12, dataUrl: reader.result, imgEl: img });
              renderInspector();
            };
            reader.readAsDataURL(blob);
            close();
          },
        },
      ]
    );
    document.getElementById("qr-input").oninput = (e) => {
      document.getElementById("qr-img-prev").src = `/api/qr-preview?text=${encodeURIComponent(e.target.value)}&token=${TOKEN}`;
    };
  }

  function openWatermarkModal() {
    const t = activeTab();
    if (!t) return;
    showModal(
      "Add Watermark Across All Pages",
      `<div class="field-row"><label>Watermark Text:</label><input id="wm-txt" value="CONFIDENTIAL" /></div>`,
      [
        { label: "Cancel", onClick: (c) => c() },
        {
          label: "Apply Watermark",
          primary: true,
          onClick: async (close) => {
            const text = document.getElementById("wm-txt").value || "CONFIDENTIAL";
            await mutatePdfStructure(t, async (doc) => {
              const font = await doc.embedFont(PDFLib.StandardFonts.HelveticaBold);
              for (const p of doc.getPages()) {
                const { width, height } = p.getSize();
                p.drawText(text, { x: width * 0.18, y: height * 0.45, size: 48, font, color: PDFLib.rgb(0.85, 0.12, 0.12), opacity: 0.22, rotate: PDFLib.degrees(35) });
              }
            }, "Applied watermark across all pages");
            close();
          },
        },
      ]
    );
  }

  function openBatesModal() {
    const t = activeTab();
    if (!t) return;
    showModal(
      "Apply Sequential Bates Numbering",
      `
      <div class="field-row"><label>Prefix:</label><input id="bates-pref" value="CASE-" /></div>
      <div class="field-row"><label>Starting Number:</label><input id="bates-start" type="number" value="1" /></div>
      `,
      [
        { label: "Cancel", onClick: (c) => c() },
        {
          label: "Apply Bates Numbers",
          primary: true,
          onClick: async (close) => {
            const pref = document.getElementById("bates-pref").value || "DOC-";
            const start = parseInt(document.getElementById("bates-start").value || "1", 10);
            await mutatePdfStructure(t, async (doc) => {
              const font = await doc.embedFont(PDFLib.StandardFonts.CourierBold);
              doc.getPages().forEach((p, idx) => {
                const { width } = p.getSize();
                const label = pref + String(start + idx).padStart(6, "0");
                p.drawText(label, { x: width - 140, y: 18, size: 10, font, color: PDFLib.rgb(0.1, 0.1, 0.15) });
              });
            }, "Applied Bates numbering");
            close();
          },
        },
      ]
    );
  }

  function openMergeModal() {
    showModal(
      "Combine / Duplex Interleave PDFs",
      `
      <p style="font-size:12px;color:var(--muted);">Select two or more PDF files from Windows Explorer to merge into one document.</p>
      <label style="display:flex;align-items:center;gap:8px;margin-top:6px;">
        <input type="checkbox" id="merge-interleave" />
        <span>Duplex Scan Interleave (alternate pages of 2 scanned files)</span>
      </label>
      `,
      [
        { label: "Cancel", onClick: (c) => c() },
        {
          label: "Choose PDFs & Merge…",
          primary: true,
          onClick: async (close) => {
            const interleave = document.getElementById("merge-interleave").checked;
            const picked = await api("/dialog/open", { method: "POST", json: { title: "Select PDFs to Merge", multiSelect: true } });
            if (!picked.paths || picked.paths.length < 2) return alert("Please select at least 2 PDF files.");
            const res = await api("/pdf/merge", { method: "POST", json: { files: picked.paths, interleave } });
            close();
            if (res && res.ok && res.path) await openDocumentFromPath(res.path);
          },
        },
      ]
    );
  }

  function openSplitModal() {
    const t = activeTab();
    if (!t) return alert("Open a PDF first before splitting.");
    showModal(
      "Split PDF Document",
      `<div class="field-row"><label>Pages per split file:</label><input id="split-span" type="number" min="1" value="1" /></div>`,
      [
        { label: "Cancel", onClick: (c) => c() },
        {
          label: "Split & Show in Explorer",
          primary: true,
          onClick: async (close) => {
            const span = parseInt(document.getElementById("split-span").value || "1", 10);
            const diskPath = await ensureSyncedDiskPath(t);
            const res = await api("/pdf/split", { method: "POST", json: { path: diskPath, span } });
            close();
            if (res && res.ok) showToast(`Split into ${res.count} files in ${res.outDir}`);
          },
        },
      ]
    );
  }

  function openImpositionModal() {
    const t = activeTab();
    if (!t) return alert("Open a PDF document first.");
    showModal(
      "N-Up Handout & Saddle-Stitch Booklet Imposition",
      `
      <div class="field-row">
        <label>Imposition Mode:</label>
        <select id="imp-mode">
          <option value="2">2-Up Per Sheet</option>
          <option value="4" selected>4-Up Per Sheet (2×2)</option>
          <option value="9">9-Up Per Sheet (3×3)</option>
          <option value="booklet">Saddle-Stitch Fold &amp; Staple Booklet</option>
        </select>
      </div>
      <label style="display:flex;align-items:center;gap:8px;"><input type="checkbox" id="imp-border" checked /> Draw page cell borders</label>
      `,
      [
        { label: "Cancel", onClick: (c) => c() },
        {
          label: "Generate PDF…",
          primary: true,
          onClick: async (close) => {
            const mode = document.getElementById("imp-mode").value;
            const border = document.getElementById("imp-border").checked;
            const diskPath = await ensureSyncedDiskPath(t);
            let res;
            if (mode === "booklet") res = await api("/pdf/booklet", { method: "POST", json: { path: diskPath, border } });
            else res = await api("/pdf/nup", { method: "POST", json: { path: diskPath, n: parseInt(mode, 10), border } });
            close();
            if (res && res.ok && res.path) await openDocumentFromPath(res.path);
          },
        },
      ]
    );
  }

  function openEnhanceScanModal() {
    const t = activeTab();
    if (!t) return alert("Open a scanned PDF first.");
    showModal(
      "Enhance Scanned Document",
      `
      <p style="font-size:12px;color:var(--muted);">Whiten gray backgrounds, boost contrast, and convert camera scans into crisp clean pages.</p>
      <div class="field-row">
        <label>Cleanup Filter:</label>
        <select id="scan-mode">
          <option value="bw">Crisp High-Contrast B&amp;W Document</option>
          <option value="gray">Clean Whitened Grayscale</option>
        </select>
      </div>
      `,
      [
        { label: "Cancel", onClick: (c) => c() },
        {
          label: "Enhance All Pages",
          primary: true,
          onClick: async (close) => {
            const mode = document.getElementById("scan-mode").value;
            setStatus("Enhancing scanned pages…");
            const outDoc = await PDFLib.PDFDocument.create();
            for (let i = 1; i <= t.pageCount; i++) {
              const p = await t.pdfJsDoc.getPage(i);
              const vp = p.getViewport({ scale: 2.0 });
              const c = document.createElement("canvas");
              c.width = Math.round(vp.width); c.height = Math.round(vp.height);
              const ctx = c.getContext("2d");
              await p.render({ canvasContext: ctx, viewport: vp }).promise;
              const imgData = ctx.getImageData(0, 0, c.width, c.height);
              const d = imgData.data;
              for (let k = 0; k < d.length; k += 4) {
                const lum = 0.299 * d[k] + 0.587 * d[k + 1] + 0.114 * d[k + 2];
                const v = mode === "bw" ? (lum > 188 ? 255 : Math.max(0, (lum - 50) * 0.7)) : Math.min(255, Math.max(0, (lum - 30) * 1.22));
                d[k] = d[k + 1] = d[k + 2] = v;
              }
              ctx.putImageData(imgData, 0, 0);
              const jpgBytes = await fetch(c.toDataURL("image/jpeg", 0.86)).then((r) => r.arrayBuffer());
              const emb = await outDoc.embedJpg(jpgBytes);
              const rawVp = p.getViewport({ scale: 1.0 });
              const np = outDoc.addPage([rawVp.width, rawVp.height]);
              np.drawImage(emb, { x: 0, y: 0, width: rawVp.width, height: rawVp.height });
            }
            t.bytes = await outDoc.save();
            t.pdfJsDoc = await pdfjsLib.getDocument({ data: t.bytes.slice() }).promise;
            t.isModified = true;
            close();
            renderShell();
            setStatus("Enhanced scan quality across all pages");
          },
        },
      ]
    );
  }

  async function openCompareModal() {
    const t = activeTab();
    if (!t) return alert("Open the base PDF first, then click Compare Two PDFs.");
    const picked = await api("/dialog/open", { method: "POST", json: { title: "Select Second PDF to Compare Against " + t.title, multiSelect: false } });
    if (!picked.paths || !picked.paths.length) return;
    const resp = await fetch(`/api/file/bytes?path=${encodeURIComponent(picked.paths[0])}&token=${TOKEN}`);
    const bytesB = new Uint8Array(await resp.arrayBuffer());
    const docB = await pdfjsLib.getDocument({ data: bytesB }).promise;

    const renderPageCanvas = async (doc, idx) => {
      const c = document.createElement("canvas");
      c.width = 300; c.height = 390;
      const ctx = c.getContext("2d");
      ctx.fillStyle = "#fff"; ctx.fillRect(0, 0, c.width, c.height);
      if (idx <= doc.numPages) {
        const p = await doc.getPage(idx);
        const vp = p.getViewport({ scale: 300 / p.getViewport({ scale: 1 }).width });
        c.height = Math.round(vp.height);
        await p.render({ canvasContext: ctx, viewport: vp }).promise;
      }
      return c;
    };

    const cA = await renderPageCanvas(t.pdfJsDoc, t.currentPage + 1);
    const cB = await renderPageCanvas(docB, t.currentPage + 1);
    const diffC = document.createElement("canvas");
    diffC.width = cA.width; diffC.height = Math.min(cA.height, cB.height);
    const dCtx = diffC.getContext("2d");
    const dA = cA.getContext("2d").getImageData(0, 0, diffC.width, diffC.height).data;
    const dB = cB.getContext("2d").getImageData(0, 0, diffC.width, diffC.height).data;
    const out = dCtx.createImageData(diffC.width, diffC.height);
    let diffCount = 0;
    for (let k = 0; k < out.data.length; k += 4) {
      const delta = Math.abs(dA[k] - dB[k]) + Math.abs(dA[k + 1] - dB[k + 1]) + Math.abs(dA[k + 2] - dB[k + 2]);
      if (delta > 38) {
        diffCount++;
        out.data[k] = 235; out.data[k + 1] = 28; out.data[k + 2] = 96; out.data[k + 3] = 255;
      } else {
        const g = Math.min(255, Math.round((dB[k] + 510) / 3));
        out.data[k] = out.data[k + 1] = out.data[k + 2] = g; out.data[k + 3] = 255;
      }
    }
    dCtx.putImageData(out, 0, 0);
    const pct = ((diffCount / (diffC.width * diffC.height)) * 100).toFixed(2);

    showModal(
      `Visual Pixel-Diff Compare — Page ${t.currentPage + 1} (${pct}% pixels changed)`,
      `
      <div style="display:grid;grid-template-columns:1fr 1fr 1fr;gap:8px;text-align:center;font-size:11px;">
        <div><strong>Base (${t.pageCount}p)</strong><img src="${cA.toDataURL()}" style="max-width:100%;border-radius:5px;margin-top:4px;" /></div>
        <div><strong>Compared (${docB.numPages}p)</strong><img src="${cB.toDataURL()}" style="max-width:100%;border-radius:5px;margin-top:4px;" /></div>
        <div><strong style="color:#ec4899;">Pixel Diff</strong><img src="${diffC.toDataURL()}" style="max-width:100%;border-radius:5px;margin-top:4px;" /></div>
      </div>
      `,
      [{ label: "Close", primary: true, onClick: (c) => c() }]
    );
  }

  function openEncryptModal() {
    const t = activeTab();
    if (!t) return alert("Open a PDF first before encrypting.");
    showModal(
      "Protect PDF with FIPS AES-256 Encryption",
      `
      <div class="field-row"><label>Document Password:</label><input type="password" id="enc-pw" placeholder="Enter strong password…" /></div>
      <label style="display:flex;gap:8px;align-items:center;"><input type="checkbox" id="enc-print" checked /> Allow Printing</label>
      <label style="display:flex;gap:8px;align-items:center;"><input type="checkbox" id="enc-copy" /> Allow Copying Text</label>
      `,
      [
        { label: "Cancel", onClick: (c) => c() },
        {
          label: "Encrypt & Save Copy…",
          primary: true,
          onClick: async (close) => {
            const pw = document.getElementById("enc-pw").value;
            if (!pw) return alert("Enter a password.");
            const diskPath = await ensureSyncedDiskPath(t);
            const res = await api("/pdf/encrypt", {
              method: "POST",
              json: {
                path: diskPath,
                password: pw,
                allowPrint: document.getElementById("enc-print").checked,
                allowCopy: document.getElementById("enc-copy").checked,
              },
            });
            close();
            if (res && res.ok) showToast("Saved AES-256 encrypted PDF: " + res.path);
          },
        },
      ]
    );
  }

  function openMeasureScaleModal() {
    showModal(
      "Calibrate Measurement Unit & Drawing Scale",
      `
      <div class="field-row">
        <label>Display Unit:</label>
        <select id="ms-unit">
          <option value="in">Inches (in)</option>
          <option value="mm">Millimeters (mm)</option>
          <option value="cm">Centimeters (cm)</option>
          <option value="ft">Feet (ft)</option>
          <option value="m">Meters (m)</option>
          <option value="pt">PDF Points (pt)</option>
        </select>
      </div>
      <div class="field-row">
        <label>Scale Multiplier (e.g. 1.0 = 1:1 Paper, 48 = 1/4" = 1 ft, 100 = 1:100 Plan):</label>
        <input type="number" step="0.1" id="ms-ratio" value="${App.measureScale.ratio}" />
      </div>
      `,
      [
        { label: "Cancel", onClick: (c) => c() },
        {
          label: "Apply Calibration",
          primary: true,
          onClick: (close) => {
            App.measureScale.unit = document.getElementById("ms-unit").value;
            App.measureScale.ratio = Math.max(0.01, parseFloat(document.getElementById("ms-ratio").value || "1"));
            close();
            renderShell();
          },
        },
      ]
    );
    document.getElementById("ms-unit").value = App.measureScale.unit;
  }

  async function compressActiveOrPick() {
    let targetPath;
    const t = activeTab();
    if (t) {
      targetPath = await ensureSyncedDiskPath(t);
    } else {
      const picked = await api("/dialog/open", { method: "POST", json: { title: "Select PDF to Compress", multiSelect: false } });
      targetPath = picked.paths?.[0];
    }
    if (!targetPath) return;
    const res = await api("/pdf/compress", { method: "POST", json: { path: targetPath } });
    if (res && res.ok) showToast(`Compressed PDF saved (${formatBytes(res.sizeBytes)}) → ${res.path}`);
  }

  async function sanitizeActivePdf() {
    const t = activeTab();
    if (!t) return;
    await mutatePdfStructure(t, async (doc) => {
      doc.setTitle(""); doc.setAuthor(""); doc.setSubject(""); doc.setKeywords([]); doc.setCreator("EmDoc Sanitizer");
    }, "Sanitized hidden PDF metadata");
  }

  async function exportMarkdownFlow() {
    const t = activeTab();
    if (!t) return alert("Open a PDF first to export Markdown.");
    const mdParts = [`# ${t.title}\n`];
    t.pageTexts.forEach((txt, idx) => {
      mdParts.push(`---\n*Page ${idx + 1}*\n\n` + (dehyphenateText(txt) || "_[Scanned / Image Page]_"));
    });
    const res = await api("/export/write-text", {
      method: "POST",
      json: {
        defaultName: t.title.replace(/\.pdf$/i, "") + ".md",
        ext: "md",
        filterLabel: "Markdown Document (*.md)",
        content: mdParts.join("\n\n"),
      },
    });
    if (res && res.ok) setStatus("Exported Markdown to " + res.path);
  }

  // Sessions Modal
  function openSessionsModal() {
    const rows = (App.persisted.sessions || [])
      .map(
        (s, idx) => `
      <div style="display:flex;align-items:center;justify-content:space-between;padding:8px 10px;background:var(--panel-alt);border-radius:7px;">
        <div><strong>${escapeHtml(s.name)}</strong> <small style="color:var(--muted);">(${s.tabs.length} tabs)</small></div>
        <div style="display:flex;gap:6px;">
          <button class="pill-btn" data-restore="${idx}">Restore</button>
          <button class="danger-btn" data-del="${idx}">✕</button>
        </div>
      </div>`
      )
      .join("");

    showModal(
      "Saved Multi-Tab Workspace Sessions",
      `
      <div style="display:flex;gap:8px;">
        <input id="sess-name" placeholder="Session name (e.g. Tax Return 2026)…" style="flex:1;background:var(--bg);border:1px solid var(--border);border-radius:6px;padding:6px 10px;" />
        <button class="primary-btn" id="sess-save-btn">Save Open Tabs</button>
      </div>
      <div style="display:flex;flex-direction:column;gap:6px;margin-top:8px;">${rows || '<span style="color:var(--muted);">No saved sessions yet.</span>'}</div>
      `,
      [{ label: "Done", onClick: (c) => c() }]
    );

    document.getElementById("sess-save-btn").onclick = async () => {
      const name = document.getElementById("sess-name").value.trim();
      const validTabs = App.tabs.filter((t) => t.path).map((t) => ({ path: t.path, page: t.currentPage, zoom: t.zoom, filter: t.filter }));
      if (!name || !validTabs.length) return alert("Enter a name and have at least 1 saved PDF tab open.");
      App.persisted.sessions = App.persisted.sessions || [];
      App.persisted.sessions.unshift({ id: uid(), name, createdAt: new Date().toISOString(), tabs: validTabs });
      await api("/state", { method: "POST", json: App.persisted });
      openSessionsModal();
    };
    document.querySelectorAll("[data-restore]").forEach((btn) => {
      btn.onclick = async () => {
        const s = App.persisted.sessions[Number(btn.dataset.restore)];
        closeModal();
        for (const entry of s.tabs) await openDocumentFromPath(entry.path);
      };
    });
    document.querySelectorAll("[data-del]").forEach((btn) => {
      btn.onclick = async () => {
        App.persisted.sessions.splice(Number(btn.dataset.del), 1);
        await api("/state", { method: "POST", json: App.persisted });
        openSessionsModal();
      };
    });
  }

  // Settings & Windows Integration Modal
  function openSettingsModal() {
    showModal(
      "EmDoc 2.0 Settings & Windows Integration",
      `
      <div class="field-row">
        <strong>Windows 10 &amp; Windows 11 Shell Integration</strong>
        <div style="display:flex;gap:8px;margin-top:4px;">
          <button class="primary-btn" id="set-win-default">Set as Default PDF App</button>
          <button class="pill-btn" id="set-win-ctx">Register Explorer Right-Click Menu</button>
        </div>
      </div>
      <div class="field-row">
        <label>Default Zoom When Opening PDFs:</label>
        <select id="pref-zoom">
          <option value="remember">Remember Per File (Recommended)</option>
          <option value="1">Actual Size (100%)</option>
          <option value="1.25">125% Comfortable Zoom</option>
          <option value="1.5">150% Large Print Zoom</option>
        </select>
      </div>
      <label style="display:flex;gap:8px;align-items:center;"><input type="checkbox" id="pref-remember" ${App.persisted.rememberPerFile ? "checked" : ""} /> Remember last read page, zoom &amp; reading filter per file</label>
      <label style="display:flex;gap:8px;align-items:center;"><input type="checkbox" id="pref-watch" ${App.persisted.watchExternalFiles ? "checked" : ""} /> Watch open PDFs for external rebuilds (LaTeX / Typst / Scanners)</label>
      <div class="field-row">
        <label>Reviewer / Comment Author Name:</label>
        <input id="pref-author" value="${escapeHtml(App.persisted.authorName || "Reviewer")}" />
      </div>
      `,
      [
        { label: "Cancel", onClick: (c) => c() },
        {
          label: "Save Preferences",
          primary: true,
          onClick: async (close) => {
            App.persisted.defaultInitialZoom = document.getElementById("pref-zoom").value;
            App.persisted.rememberPerFile = document.getElementById("pref-remember").checked;
            App.persisted.watchExternalFiles = document.getElementById("pref-watch").checked;
            App.persisted.authorName = document.getElementById("pref-author").value.trim() || "Reviewer";
            await api("/state", { method: "POST", json: App.persisted });
            close();
            setStatus("Preferences saved");
          },
        },
      ]
    );
    document.getElementById("pref-zoom").value = App.persisted.defaultInitialZoom || "remember";
    document.getElementById("set-win-default").onclick = async () => {
      const r = await api("/win/set-default", { method: "POST" });
      if (r.status) App.winStatus = r.status;
      renderWindowsBanner();
    };
    document.getElementById("set-win-ctx").onclick = async () => {
      const r = await api("/win/register-context-menu", { method: "POST" });
      if (r.status) App.winStatus = r.status;
      renderWindowsBanner();
      alert("Added 'Open in EmDoc', 'Compress PDF with EmDoc', 'Convert PDF to Markdown' & 'Convert Image to PDF' to Windows Explorer right-click menu!");
    };
  }

  // Command Palette (Ctrl+K)
  function openCommandPalette() {
    const cmds = [
      { name: "Open PDF File…", kbd: "Ctrl+O", run: () => promptAndOpenPDF(true) },
      { name: "New Blank PDF Document", kbd: "Ctrl+N", run: () => createNewBlankTab() },
      { name: "Save PDF Document", kbd: "Ctrl+S", run: () => saveActiveTab(false) },
      { name: "Toggle Smart Dark / Night Reading Mode", kbd: "Ctrl+Alt+D", run: () => cycleReadingFilter() },
      { name: "Toggle Dual-Pane Split View", kbd: "Ctrl+Alt+S", run: () => toggleSplitView() },
      { name: "Copy Current Page as Clean Markdown", kbd: "Ctrl+Shift+M", run: () => copyPageMarkdown() },
      { name: "Export Entire PDF to Markdown (.md)…", kbd: "", run: () => exportMarkdownFlow() },
      { name: "Merge / Duplex Interleave PDFs…", kbd: "", run: () => openMergeModal() },
      { name: "N-Up & Saddle-Stitch Booklet Imposition…", kbd: "", run: () => openImpositionModal() },
      { name: "Enhance Scanned PDF…", kbd: "", run: () => openEnhanceScanModal() },
      { name: "Visual Pixel-Diff Compare Two PDFs…", kbd: "", run: () => openCompareModal() },
      { name: "Stamp Offline QR Code…", kbd: "", run: () => openQrStampModal() },
      { name: "Compress / Optimize PDF…", kbd: "", run: () => compressActiveOrPick() },
      { name: "Set EmDoc as Default Windows PDF App", kbd: "", run: () => api("/win/set-default", { method: "POST" }) },
      { name: "Enable Windows Explorer Right-Click Menu", kbd: "", run: () => api("/win/register-context-menu", { method: "POST" }) },
    ];

    showModal(
      "Command Palette",
      `<input id="cmd-filter" placeholder="Type a command (e.g. Dark, Split, Booklet, QR, Default, Merge)…" style="background:var(--bg);border:1px solid var(--border);border-radius:7px;padding:8px 12px;width:100%;" /><div id="cmd-results" style="display:flex;flex-direction:column;gap:4px;max-height:310px;overflow-y:auto;"></div>`,
      [{ label: "Close (Esc)", onClick: (c) => c() }]
    );

    const input = document.getElementById("cmd-filter");
    const list = document.getElementById("cmd-results");
    const draw = () => {
      const q = input.value.trim().toLowerCase();
      list.innerHTML = "";
      cmds
        .filter((c) => !q || c.name.toLowerCase().includes(q))
        .forEach((c) => {
          const item = document.createElement("div");
          item.className = "cmd-item";
          item.innerHTML = `<span>${escapeHtml(c.name)}</span>${c.kbd ? `<span class="kbd">${c.kbd}</span>` : ""}`;
          item.onclick = () => { closeModal(); c.run(); };
          list.appendChild(item);
        });
    };
    input.oninput = draw;
    draw();
    setTimeout(() => input.focus(), 30);
  }

  // Search Engine (Case, Whole-Word, Regex, Accent-Insensitive + Exact Word Bounding Rects!)
  function runDocumentSearch() {
    const t = activeTab();
    if (!t) return;
    const rawQ = document.getElementById("find-input").value.trim();
    App.searchState.matches = [];
    App.searchState.currentIdx = 0;
    if (!rawQ) {
      document.getElementById("find-count-label").textContent = "0 matches";
      renderAllOverlays(t);
      return;
    }

    const norm = (s) => (App.searchState.accentInsensitive ? s.normalize("NFD").replace(/[\u0300-\u036f]/g, "") : s);
    const flags = App.searchState.matchCase ? "g" : "gi";
    let pattern = App.searchState.regex ? rawQ : rawQ.replace(/[.*+?^${}()|[\]\\]/g, "\\$&");
    if (!App.searchState.regex && App.searchState.wholeWord) pattern = `\\b${pattern}\\b`;
    let re;
    try {
      re = new RegExp(norm(pattern), flags);
    } catch (_) {
      return;
    }

    (t.textItemsByPage || []).forEach((items, pIdx) => {
      items.forEach((it) => {
        const hay = norm(it.str || "");
        re.lastIndex = 0;
        let m;
        while ((m = re.exec(hay)) !== null) {
          const fracStart = m.index / Math.max(1, hay.length);
          const fracWidth = Math.max(0.08, m[0].length / Math.max(1, hay.length));
          App.searchState.matches.push({
            pageIndex: pIdx,
            snippet: it.str,
            nx: it.nx + it.nw * fracStart,
            ny: it.ny,
            nw: Math.max(0.015, it.nw * fracWidth),
            nh: it.nh,
          });
          if (m[0].length === 0) re.lastIndex++;
        }
      });
    });

    const total = App.searchState.matches.length;
    document.getElementById("find-count-label").textContent = total ? `1 of ${total}` : "No matches";
    renderAllOverlays(t);
    if (total > 0) jumpToPage(App.searchState.matches[0].pageIndex);
  }

  function cycleReadingFilter() {
    const t = activeTab();
    if (!t) return;
    const order = ["original", "dark_night", "warm_sepia", "e_ink", "eye_comfort"];
    t.filter = order[(order.indexOf(t.filter) + 1) % order.length];
    renderShell();
  }

  function toggleSplitView() {
    App.isSplitView = !App.isSplitView;
    renderShell();
  }

  function copyPageMarkdown() {
    const t = activeTab();
    if (!t) return;
    const md = dehyphenateText(t.pageTexts[t.currentPage] || "");
    navigator.clipboard?.writeText(md);
    setStatus(`Copied Page ${t.currentPage + 1} as clean Markdown!`);
  }

  function handleDeepLink(uri) {
    try {
      const u = new URL(uri);
      const p = u.searchParams.get("path");
      if (p) openDocumentFromPath(p);
      if (u.hostname === "new") createNewBlankTab();
    } catch (_) {}
  }

  // Event Wiring
  function bindEvents() {
    document.getElementById("btn-home-logo").onclick = () => { App.isHomeActive = true; renderShell(); };
    document.getElementById("btn-home-tab").onclick = () => { App.isHomeActive = true; renderShell(); };
    document.getElementById("btn-open-new-tab").onclick = () => promptAndOpenPDF(true);
    document.getElementById("hero-open-file").onclick = () => promptAndOpenPDF(true);
    document.getElementById("nav-open-pc").onclick = () => promptAndOpenPDF(true);
    document.getElementById("hero-new-blank").onclick = () => createNewBlankTab();
    document.getElementById("hero-merge").onclick = () => openMergeModal();
    document.getElementById("hero-img2pdf").onclick = async () => {
      const r = await api("/pdf/images-to-pdf", { method: "POST" });
      if (r && r.ok && r.path) openDocumentFromPath(r.path);
    };
    document.getElementById("btn-sessions").onclick = openSessionsModal;
    document.getElementById("btn-settings").onclick = openSettingsModal;
    document.getElementById("btn-cmd-palette").onclick = openCommandPalette;
    document.getElementById("btn-theme-toggle").onclick = () => {
      applyTheme(App.persisted.theme === "dark" ? "light" : "dark");
      api("/state", { method: "POST", json: App.persisted });
    };

    document.querySelectorAll(".home-sidebar .nav-item[data-sec]").forEach((el) => {
      el.onclick = () => {
        document.querySelectorAll(".home-sidebar .nav-item[data-sec]").forEach((n) => n.classList.remove("active"));
        el.classList.add("active");
        App.homeSection = el.dataset.sec;
        renderRecents();
      };
    });
    document.getElementById("recent-search").oninput = renderRecents;

    document.getElementById("btn-set-default-pdf").onclick = async () => {
      const r = await api("/win/set-default", { method: "POST" });
      if (r.status) App.winStatus = r.status;
      renderWindowsBanner();
    };
    document.getElementById("btn-enable-context-menu").onclick = async () => {
      const r = await api("/win/register-context-menu", { method: "POST" });
      if (r.status) App.winStatus = r.status;
      renderWindowsBanner();
      setStatus("Enabled Windows Explorer right-click menu!");
    };

    document.getElementById("nav-whats-new").onclick = () => {
      showModal(
        "What's New in EmDoc 2.0 for Windows",
        `
        <p>• <strong>Windows 10 &amp; 11 Explorer Integration</strong>: Right-click any PDF or Image to Open, Compress, or Convert to Markdown, plus 1-click Default PDF App setup.</p>
        <p>• <strong>Smart Dark Night, Sepia &amp; E-Ink Modes</strong>: Read comfortably without inverting embedded photo hues (Ctrl+Alt+D).</p>
        <p>• <strong>Dual-Pane Split View &amp; Visual Pixel-Diff Compare</strong>: Reference two sections simultaneously (Ctrl+Alt+S) or highlight exact pixel changes.</p>
        <p>• <strong>N-Up, Booklet Imposition, Halve Spreads &amp; Remove Blanks</strong>: Built-in high-speed native PDF engine.</p>
        <p>• <strong>Offline QR Code Stamps, Calibrated Measurement &amp; AES-256 Security</strong>.</p>
        `,
        [{ label: "Close", primary: true, onClick: (c) => c() }]
      );
    };

    // Workstation Toolbar
    document.getElementById("btn-toggle-thumbs").onclick = (e) => {
      const sb = document.getElementById("thumb-sidebar");
      sb.classList.toggle("hidden");
      e.currentTarget.classList.toggle("active", !sb.classList.contains("hidden"));
    };
    document.getElementById("btn-toggle-drawer").onclick = (e) => {
      const dr = document.getElementById("tool-drawer");
      dr.classList.toggle("hidden");
      e.currentTarget.classList.toggle("active", !dr.classList.contains("hidden"));
    };
    document.getElementById("btn-toggle-inspector").onclick = (e) => {
      const ip = document.getElementById("inspector-panel");
      ip.classList.toggle("hidden");
      e.currentTarget.classList.toggle("active", !ip.classList.contains("hidden"));
    };

    document.getElementById("ws-save").onclick = () => saveActiveTab(false);
    document.getElementById("ws-save-as").onclick = () => saveActiveTab(true);
    document.getElementById("ws-undo").onclick = performUndo;
    document.getElementById("ws-redo").onclick = performRedo;
    document.getElementById("ws-print-btn").onclick = async () => {
      const t = activeTab();
      if (!t) return;
      showToast("Preparing all pages for crisp print output…");
      const wraps = Array.from(document.querySelectorAll("#primary-viewport .page-wrapper"));
      for (const w of wraps) {
        if (w.dataset.rendered !== "1") {
          const pIdx = Number(w.dataset.pageIndex);
          const p = await t.pdfJsDoc.getPage(pIdx + 1);
          const vp = p.getViewport({ scale: t.zoom * 1.35 });
          const c = w.querySelector("canvas.pdf-render-canvas");
          const ov = w.querySelector("canvas.overlay-canvas");
          c.width = Math.round(vp.width);
          c.height = Math.round(vp.height);
          ov.width = c.width;
          ov.height = c.height;
          await p.render({ canvasContext: c.getContext("2d"), viewport: vp }).promise;
          w.dataset.rendered = "1";
          drawOverlayForPage(t, pIdx, ov, null, null, null);
        }
      }
      setTimeout(() => window.print(), 100);
    };

    const togglePresentation = (forceVal) => {
      App.isPresentationMode = typeof forceVal === "boolean" ? forceVal : !App.isPresentationMode;
      document.body.classList.toggle("presentation-mode", App.isPresentationMode);
      document.getElementById("exit-fs-btn").classList.toggle("hidden", !App.isPresentationMode);
    };
    document.getElementById("ws-fullscreen-btn").onclick = () => togglePresentation();
    document.getElementById("exit-fs-btn").onclick = () => togglePresentation(false);

    document.querySelectorAll(".mode-seg button").forEach((b) => {
      b.onclick = () => {
        const t = activeTab();
        if (!t) return;
        t.mode = b.dataset.mode;
        if (t.mode === "edit") t.tool = "text";
        else if (t.mode === "annotate") t.tool = "highlight";
        else if (t.mode === "redact") t.tool = "redact";
        renderShell();
      };
    });

    document.getElementById("nav-back").onclick = () => {
      const t = activeTab();
      if (t && t.backStack.length) {
        const prev = t.backStack.pop();
        t.fwdStack.push(t.currentPage);
        jumpToPage(prev, true);
      }
    };
    document.getElementById("nav-fwd").onclick = () => {
      const t = activeTab();
      if (t && t.fwdStack.length) {
        const nxt = t.fwdStack.pop();
        t.backStack.push(t.currentPage);
        jumpToPage(nxt, true);
      }
    };
    document.getElementById("page-prev").onclick = () => { const t = activeTab(); if (t) jumpToPage(t.currentPage - 1); };
    document.getElementById("page-next").onclick = () => { const t = activeTab(); if (t) jumpToPage(t.currentPage + 1); };
    document.getElementById("page-jump-input").onchange = (e) => jumpToPage(parseInt(e.target.value || "1", 10) - 1);
    document.getElementById("btn-bookmark-page").onclick = () => {
      const t = activeTab();
      if (!t) return;
      const exists = t.bookmarks.find((b) => b.pageIndex === t.currentPage);
      if (exists) t.bookmarks = t.bookmarks.filter((b) => b.pageIndex !== t.currentPage);
      else t.bookmarks.push({ id: uid(), pageIndex: t.currentPage, title: "Page " + (t.currentPage + 1) });
      renderThumbnails(t);
      renderInspector();
    };

    document.getElementById("zoom-in").onclick = () => { const t = activeTab(); if (t) { t.zoom = Math.min(3.5, t.zoom + 0.25); renderShell(); } };
    document.getElementById("zoom-out").onclick = () => { const t = activeTab(); if (t) { t.zoom = Math.max(0.35, t.zoom - 0.25); renderShell(); } };
    document.getElementById("zoom-select").onchange = (e) => {
      const t = activeTab();
      if (!t) return;
      const v = e.target.value;
      if (v === "fit_width") t.zoom = Math.max(0.4, (document.getElementById("primary-viewport").clientWidth - 80) / (612 * 1.35));
      else if (v === "fit_page") t.zoom = Math.max(0.4, (document.getElementById("primary-viewport").clientHeight - 60) / (792 * 1.35));
      else t.zoom = parseFloat(v);
      renderShell();
    };

    document.getElementById("reading-filter-select").onchange = (e) => {
      const t = activeTab();
      if (t) { t.filter = e.target.value; renderShell(); }
    };
    document.getElementById("btn-split-view").onclick = toggleSplitView;
    document.getElementById("btn-copy-md").onclick = copyPageMarkdown;
    document.getElementById("btn-read-aloud").onclick = () => {
      const t = activeTab();
      if (!t || !window.speechSynthesis) return;
      if (App.isSpeaking) {
        window.speechSynthesis.cancel();
        App.isSpeaking = false;
        setStatus("Stopped Read Aloud");
      } else {
        const txt = t.pageTexts[t.currentPage] || "Page has no selectable text.";
        const utt = new SpeechSynthesisUtterance(txt);
        utt.onend = () => { App.isSpeaking = false; };
        App.isSpeaking = true;
        window.speechSynthesis.speak(utt);
        setStatus(`Reading Page ${t.currentPage + 1} aloud…`);
      }
    };

    // Search Bar
    document.getElementById("ws-find-btn").onclick = () => {
      const sb = document.getElementById("search-banner");
      sb.classList.toggle("hidden");
      if (!sb.classList.contains("hidden")) document.getElementById("find-input").focus();
    };
    document.getElementById("find-close").onclick = () => document.getElementById("search-banner").classList.add("hidden");
    document.getElementById("find-input").oninput = runDocumentSearch;
    document.getElementById("find-case").onclick = (e) => { App.searchState.matchCase = !App.searchState.matchCase; e.currentTarget.classList.toggle("active", App.searchState.matchCase); runDocumentSearch(); };
    document.getElementById("find-word").onclick = (e) => { App.searchState.wholeWord = !App.searchState.wholeWord; e.currentTarget.classList.toggle("active", App.searchState.wholeWord); runDocumentSearch(); };
    document.getElementById("find-regex").onclick = (e) => { App.searchState.regex = !App.searchState.regex; e.currentTarget.classList.toggle("active", App.searchState.regex); runDocumentSearch(); };
    document.getElementById("find-accent").onclick = (e) => { App.searchState.accentInsensitive = !App.searchState.accentInsensitive; e.currentTarget.classList.toggle("active", App.searchState.accentInsensitive); runDocumentSearch(); };
    document.getElementById("find-next").onclick = () => {
      const m = App.searchState.matches;
      if (!m.length) return;
      App.searchState.currentIdx = (App.searchState.currentIdx + 1) % m.length;
      document.getElementById("find-count-label").textContent = `${App.searchState.currentIdx + 1} of ${m.length}`;
      jumpToPage(m[App.searchState.currentIdx].pageIndex);
    };
    document.getElementById("find-prev").onclick = () => {
      const m = App.searchState.matches;
      if (!m.length) return;
      App.searchState.currentIdx = (App.searchState.currentIdx - 1 + m.length) % m.length;
      document.getElementById("find-count-label").textContent = `${App.searchState.currentIdx + 1} of ${m.length}`;
      jumpToPage(m[App.searchState.currentIdx].pageIndex);
    };
    document.getElementById("find-highlight-all").onclick = () => {
      const t = activeTab();
      if (!t || !App.searchState.matches.length) return;
      pushUndoSnapshot(t, "Highlight All Search Matches");
      App.searchState.matches.forEach((m) => {
        t.annotations.push({
          id: uid(),
          pageIndex: m.pageIndex,
          kind: "highlight",
          x: m.nx,
          y: m.ny,
          w: m.nw,
          h: m.nh,
          color: "#facc15",
        });
      });
      renderAllOverlays(t);
      renderInspector();
      showToast(`Highlighted ${App.searchState.matches.length} search match(es)`);
    };

    // Word Count & Stats
    document.getElementById("status-stats").onclick = () => {
      const t = activeTab();
      if (!t) return;
      const allText = t.pageTexts.join("\n\n");
      const words = allText.trim() ? allText.trim().split(/\s+/).length : 0;
      const chars = allText.length;
      const mins = Math.max(1, Math.ceil(words / 200));
      showModal(
        "Word Count & Document Statistics",
        `
        <p><strong>Document:</strong> ${escapeHtml(t.title)}</p>
        <p><strong>Total Pages:</strong> ${t.pageCount}</p>
        <p><strong>Total Words:</strong> ${words.toLocaleString()}</p>
        <p><strong>Characters:</strong> ${chars.toLocaleString()}</p>
        <p><strong>Estimated Reading Time:</strong> ~${mins} min</p>
        <p><strong>Annotations &amp; Bookmarks:</strong> ${t.annotations.length + t.bookmarks.length}</p>
        `,
        [{ label: "Done", primary: true, onClick: (c) => c() }]
      );
    };

    // External Change Reload
    document.getElementById("btn-reload-keep-pos").onclick = async () => {
      const t = activeTab();
      if (!t || !t.path) return;
      document.getElementById("external-change-banner").classList.add("hidden");
      const resp = await fetch(`/api/file/bytes?path=${encodeURIComponent(t.path)}&token=${TOKEN}`);
      t.modTimeUnix = Number(resp.headers.get("X-EmDoc-ModTime") || "0");
      t.bytes = new Uint8Array(await resp.arrayBuffer());
      t.pdfJsDoc = await pdfjsLib.getDocument({ data: t.bytes.slice() }).promise;
      t.pageCount = t.pdfJsDoc.numPages;
      t.currentPage = Math.min(t.currentPage, t.pageCount - 1);
      extractAllPageTexts(t);
      renderShell();
      setStatus(`Reloaded updated file at Page ${t.currentPage + 1} (${Math.round(t.zoom * 100)}%)`);
    };
    document.getElementById("btn-ignore-ext").onclick = () => document.getElementById("external-change-banner").classList.add("hidden");

    // Drag & Drop PDF Files Anywhere
    window.addEventListener("dragover", (e) => {
      e.preventDefault();
      document.getElementById("home-dropzone")?.classList.add("dragover");
    });
    window.addEventListener("dragleave", () => {
      document.getElementById("home-dropzone")?.classList.remove("dragover");
    });
    window.addEventListener("drop", async (e) => {
      e.preventDefault();
      document.getElementById("home-dropzone")?.classList.remove("dragover");
      const files = Array.from(e.dataTransfer?.files || []);
      for (const f of files) {
        if (f.name.toLowerCase().endsWith(".pdf")) {
          const buf = new Uint8Array(await f.arrayBuffer());
          await loadTabFromBytes(f.path || "", f.name, buf, 0);
        }
      }
    });

    // Ctrl + MouseWheel Smooth Zoom
    window.addEventListener(
      "wheel",
      (e) => {
        if (e.ctrlKey || e.metaKey) {
          const t = activeTab();
          if (!t || App.isHomeActive) return;
          e.preventDefault();
          const delta = e.deltaY < 0 ? 0.15 : -0.15;
          t.zoom = Math.max(0.35, Math.min(3.5, Math.round((t.zoom + delta) * 100) / 100));
          renderShell();
        }
      },
      { passive: false }
    );

    // Windows Keyboard Shortcuts
    window.addEventListener("keydown", (e) => {
      const ctrl = e.ctrlKey || e.metaKey;
      const key = e.key.toLowerCase();
      if (e.key === "Escape") {
        closeModal();
        if (App.isPresentationMode) {
          App.isPresentationMode = false;
          document.body.classList.remove("presentation-mode");
          document.getElementById("exit-fs-btn").classList.add("hidden");
        }
      }
      if (e.key === "F11" || (ctrl && key === "l")) {
        e.preventDefault();
        document.getElementById("ws-fullscreen-btn")?.click();
      } else if (e.key === "F1") {
        e.preventDefault();
        openCommandPalette();
      } else if (ctrl && key === "k") { e.preventDefault(); openCommandPalette(); }
      else if (ctrl && e.shiftKey && key === "t") { e.preventDefault(); reopenClosedTab(); }
      else if (ctrl && key === "o") { e.preventDefault(); promptAndOpenPDF(true); }
      else if (ctrl && key === "n") { e.preventDefault(); createNewBlankTab(); }
      else if (ctrl && e.shiftKey && key === "s") { e.preventDefault(); saveActiveTab(true); }
      else if (ctrl && key === "s") { e.preventDefault(); saveActiveTab(false); }
      else if (ctrl && key === "w") { const t = activeTab(); if (t) { e.preventDefault(); closeTab(t.id); } }
      else if (ctrl && key === "f") { e.preventDefault(); document.getElementById("ws-find-btn").click(); }
      else if (ctrl && key === "z") { e.preventDefault(); performUndo(); }
      else if (ctrl && key === "y") { e.preventDefault(); performRedo(); }
      else if (ctrl && (key === "=" || key === "+")) { e.preventDefault(); document.getElementById("zoom-in").click(); }
      else if (ctrl && key === "-") { e.preventDefault(); document.getElementById("zoom-out").click(); }
      else if (ctrl && key === "0") { const t = activeTab(); if (t) { e.preventDefault(); t.zoom = 1.0; renderShell(); } }
      else if (ctrl && e.altKey && key === "d") { e.preventDefault(); cycleReadingFilter(); }
      else if (ctrl && e.altKey && key === "s") { e.preventDefault(); toggleSplitView(); }
      else if (ctrl && e.shiftKey && key === "m") { e.preventDefault(); copyPageMarkdown(); }
      else if (e.altKey && e.key === "ArrowLeft") { e.preventDefault(); document.getElementById("nav-back").click(); }
      else if (e.altKey && e.key === "ArrowRight") { e.preventDefault(); document.getElementById("nav-fwd").click(); }
    });
  }

  // Background Poller: Single-Instance Tabbed IPC + External File Watcher
  function startBackgroundLoops() {
    setInterval(async () => {
      try {
        const res = await api("/ipc/poll");
        if (res && res.files && res.files.length) {
          for (const f of res.files) await openDocumentFromPath(f);
        }
      } catch (_) {}
    }, 450);

    setInterval(async () => {
      if (!App.persisted.watchExternalFiles) return;
      const t = activeTab();
      if (!t || !t.path || !t.modTimeUnix) return;
      try {
        const st = await api("/file/stat?path=" + encodeURIComponent(t.path));
        if (st && st.modTimeUnix && st.modTimeUnix > t.modTimeUnix + 500) {
          t.modTimeUnix = st.modTimeUnix;
          document.getElementById("external-change-banner").classList.remove("hidden");
        }
      } catch (_) {}
    }, 2500);
  }

  async function init() {
    renderHomeTools();
    bindEvents();
    try {
      App.persisted = await api("/state");
      applyTheme(App.persisted.theme || "dark");
      App.winStatus = await api("/win/status");
    } catch (_) {}
    renderShell();
    startBackgroundLoops();
  }

  init();
})();
