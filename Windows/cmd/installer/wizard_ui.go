package main

const installerWizardHTML = `<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="UTF-8" />
<title>EmDoc 2.0 Setup Wizard</title>
<style>
  :root {
    --bg: #0b0e16;
    --sidebar: #111623;
    --card: #161d2e;
    --card-alt: #1d263b;
    --border: rgba(255, 255, 255, 0.10);
    --text: #f8fafc;
    --muted: #94a3b8;
    --accent: #3b82f6;
    --accent-glow: rgba(59, 130, 246, 0.35);
    --green: #10b981;
  }
  * { box-sizing: border-box; margin: 0; padding: 0; user-select: none; }
  body {
    font-family: "Segoe UI Variable Display", "Segoe UI", -apple-system, sans-serif;
    background: radial-gradient(circle at 85% 15%, rgba(59,130,246,0.16), transparent 45%),
                radial-gradient(circle at 15% 85%, rgba(236,72,153,0.12), transparent 45%),
                var(--bg);
    color: var(--text);
    height: 100vh;
    overflow: hidden;
    display: flex;
  }

  /* Left Step Rail */
  .rail {
    width: 225px;
    background: var(--sidebar);
    border-right: 1px solid var(--border);
    padding: 22px 18px;
    display: flex;
    flex-direction: column;
    gap: 18px;
  }
  .brand-row {
    display: flex;
    align-items: center;
    gap: 11px;
  }
  .brand-row img {
    width: 42px;
    height: 42px;
    border-radius: 10px;
    box-shadow: 0 6px 18px rgba(239, 68, 68, 0.35);
  }
  .brand-row h2 { font-size: 16px; font-weight: 800; letter-spacing: -0.02em; }
  .ver-badge {
    display: inline-block;
    font-size: 10px;
    font-weight: 700;
    padding: 2px 7px;
    border-radius: 99px;
    background: rgba(59, 130, 246, 0.18);
    color: #60a5fa;
    border: 1px solid rgba(96, 165, 250, 0.35);
  }

  .steps-list {
    display: flex;
    flex-direction: column;
    gap: 8px;
    margin-top: 6px;
  }
  .step-pill {
    display: flex;
    align-items: center;
    gap: 10px;
    padding: 9px 11px;
    border-radius: 9px;
    font-size: 12.5px;
    color: var(--muted);
    border: 1px solid transparent;
    transition: all 0.18s ease;
  }
  .step-pill .num {
    width: 22px;
    height: 22px;
    border-radius: 50%;
    background: rgba(255,255,255,0.07);
    display: flex;
    align-items: center;
    justify-content: center;
    font-size: 11px;
    font-weight: 700;
  }
  .step-pill.active {
    background: rgba(59, 130, 246, 0.16);
    border-color: rgba(59, 130, 246, 0.4);
    color: #fff;
    font-weight: 600;
  }
  .step-pill.active .num { background: var(--accent); color: #fff; }
  .step-pill.done { color: #6ee7b7; }
  .step-pill.done .num { background: rgba(16, 185, 129, 0.22); color: #6ee7b7; }

  .rail-footer {
    margin-top: auto;
    padding: 11px;
    border-radius: 9px;
    background: rgba(16, 185, 129, 0.08);
    border: 1px solid rgba(16, 185, 129, 0.24);
    font-size: 10.5px;
    color: #a7f3d0;
    line-height: 1.5;
  }

  /* Main Wizard Content */
  .main {
    flex: 1;
    display: flex;
    flex-direction: column;
    justify-content: space-between;
    padding: 24px 28px;
  }
  .step-pane { display: none; flex-direction: column; gap: 14px; animation: fadeIn 0.2s ease; }
  .step-pane.visible { display: flex; }
  @keyframes fadeIn { from { opacity: 0; transform: translateY(4px); } to { opacity: 1; transform: translateY(0); } }

  h1 { font-size: 21px; font-weight: 700; letter-spacing: -0.01em; }
  .lead { font-size: 12.5px; color: var(--muted); line-height: 1.5; }

  /* Illustrated Hero Banner */
  .hero-art {
    border-radius: 12px;
    background: linear-gradient(135deg, #172036 0%, #1e1b38 100%);
    border: 1px solid var(--border);
    padding: 16px 18px;
    display: flex;
    align-items: center;
    gap: 18px;
  }
  .feature-grid {
    display: grid;
    grid-template-columns: 1fr 1fr;
    gap: 10px;
  }
  .feat-box {
    background: var(--card);
    border: 1px solid var(--border);
    border-radius: 9px;
    padding: 11px 13px;
  }
  .feat-box strong { font-size: 12.5px; display: block; margin-bottom: 3px; color: #e2e8f0; }
  .feat-box span { font-size: 11px; color: var(--muted); }

  /* Folder Picker & Size Bar */
  .folder-row {
    display: flex;
    gap: 8px;
    margin-top: 4px;
  }
  .folder-row input {
    flex: 1;
    background: #0d111b;
    border: 1px solid rgba(255,255,255,0.16);
    border-radius: 8px;
    padding: 9px 12px;
    color: #fff;
    font-size: 12.5px;
  }
  .size-compare {
    background: var(--card);
    border: 1px solid var(--border);
    border-radius: 10px;
    padding: 13px 15px;
    display: flex;
    flex-direction: column;
    gap: 8px;
  }
  .bar-track { height: 8px; background: rgba(255,255,255,0.08); border-radius: 99px; overflow: hidden; }
  .bar-fill-emdoc { width: 4%; height: 100%; background: var(--green); border-radius: 99px; }
  .bar-fill-legacy { width: 92%; height: 100%; background: #ef4444; border-radius: 99px; }

  /* Illustrated Integration Cards */
  .integ-grid {
    display: grid;
    grid-template-columns: 1fr 1fr;
    gap: 11px;
  }
  .integ-card {
    background: var(--card);
    border: 1px solid var(--border);
    border-radius: 10px;
    padding: 12px;
    display: flex;
    flex-direction: column;
    gap: 8px;
  }
  .mock-menu {
    background: #1f2937;
    border: 1px solid rgba(255,255,255,0.14);
    border-radius: 7px;
    padding: 6px;
    font-size: 10.5px;
    display: flex;
    flex-direction: column;
    gap: 3px;
  }
  .mock-menu div { padding: 4px 7px; border-radius: 4px; display: flex; align-items: center; gap: 6px; }
  .mock-menu div.hl { background: var(--accent); color: #fff; font-weight: 600; }

  .chk-row { display: flex; align-items: center; gap: 9px; font-size: 12.5px; cursor: pointer; }
  .chk-row input { width: 16px; height: 16px; accent-color: var(--accent); }

  /* Progress Bar */
  .prog-track {
    height: 11px;
    background: rgba(255,255,255,0.08);
    border-radius: 99px;
    overflow: hidden;
  }
  .prog-fill {
    height: 100%;
    width: 0%;
    background: linear-gradient(90deg, #3b82f6, #ec4899);
    transition: width 0.3s ease;
  }
  .log-box {
    background: #090c14;
    border: 1px solid var(--border);
    border-radius: 8px;
    padding: 10px 12px;
    font-family: Consolas, monospace;
    font-size: 11px;
    color: #93c5fd;
    height: 115px;
    overflow-y: auto;
    line-height: 1.55;
  }

  /* Footer Navigation */
  .wizard-footer {
    border-top: 1px solid var(--border);
    padding-top: 14px;
    display: flex;
    align-items: center;
    justify-content: space-between;
  }
  .btn {
    padding: 8px 18px;
    border-radius: 8px;
    font-size: 12.5px;
    font-weight: 600;
    cursor: pointer;
    background: var(--card-alt);
    color: var(--text);
    border: 1px solid var(--border);
  }
  .btn:hover { border-color: var(--accent); }
  .btn-primary {
    background: var(--accent);
    border-color: var(--accent);
    color: #fff;
    box-shadow: 0 4px 14px var(--accent-glow);
  }
  .btn-primary:hover { background: #2563eb; }
</style>
</head>
<body>
  <!-- Left Step Sidebar -->
  <aside class="rail">
    <div class="brand-row">
      <img src="/app-icon.png" alt="EmDoc" />
      <div>
        <h2>EmDoc</h2>
        <span class="ver-badge">Version 2.0</span>
      </div>
    </div>

    <div class="steps-list" id="rail-steps">
      <div class="step-pill active" data-step="1"><span class="num">1</span><span>Welcome</span></div>
      <div class="step-pill" data-step="2"><span class="num">2</span><span>Privacy &amp; License</span></div>
      <div class="step-pill" data-step="3"><span class="num">3</span><span>Install Location</span></div>
      <div class="step-pill" data-step="4"><span class="num">4</span><span>Explorer &amp; Default</span></div>
      <div class="step-pill" data-step="5"><span class="num">5</span><span>Install &amp; Finish</span></div>
    </div>

    <div class="rail-footer">
      <strong>🔒 100% Offline Guarantee</strong><br />
      Zero cloud uploads.<br />
      Zero subscriptions.<br />
      Zero telemetry.
    </div>
  </aside>

  <!-- Right Main Content -->
  <main class="main">
    <!-- STEP 1: WELCOME WITH ILLUSTRATION -->
    <section class="step-pane visible" id="step-1">
      <div>
        <h1>Welcome to EmDoc Workstation 2.0</h1>
        <p class="lead">The ultra-fast, native offline PDF Reader, Editor, Organizer, and Security Suite for Windows 10 &amp; 11.</p>
      </div>

      <div class="hero-art">
        <!-- Embedded Vector Workstation Illustration -->
        <svg width="128" height="92" viewBox="0 0 128 92" fill="none" xmlns="http://www.w3.org/2000/svg" style="flex-shrink:0;">
          <rect x="4" y="6" width="120" height="80" rx="8" fill="#0F172A" stroke="#3B82F6" stroke-width="1.5"/>
          <rect x="4" y="6" width="120" height="14" rx="4" fill="#1E293B"/>
          <circle cx="13" cy="13" r="2.5" fill="#EF4444"/><circle cx="21" cy="13" r="2.5" fill="#F59E0B"/><circle cx="29" cy="13" r="2.5" fill="#10B981"/>
          <rect x="10" y="25" width="22" height="54" rx="3" fill="#172036"/>
          <rect x="38" y="25" width="54" height="54" rx="3" fill="#FFFFFF"/>
          <rect x="44" y="32" width="32" height="4" rx="2" fill="#2563EB"/>
          <rect x="44" y="40" width="42" height="3" rx="1.5" fill="#CBD5E1"/>
          <rect x="44" y="46" width="38" height="5" rx="1.5" fill="#FEF08A"/>
          <rect x="44" y="54" width="40" height="3" rx="1.5" fill="#CBD5E1"/>
          <rect x="64" y="64" width="22" height="9" rx="2" stroke="#16A34A" stroke-width="1.5"/>
          <rect x="97" y="25" width="21" height="54" rx="3" fill="#172036"/>
        </svg>
        <div>
          <strong style="font-size:14px;color:#93c5fd;">Enterprise-Grade ISO 32000 PDF Workstation — Native Footprint</strong>
          <p style="font-size:11.5px;color:var(--muted);margin-top:4px;line-height:1.5;">
            Read in Smart Dark / Sepia modes, highlight &amp; annotate, edit text, sign documents, merge &amp; split, impose N-Up &amp; booklets, compare pixel diffs, stamp QR codes, and encrypt with FIPS AES-256.
          </p>
        </div>
      </div>

      <div class="feature-grid">
        <div class="feat-box"><strong>⚡ Self-Contained ~48 MB Suite</strong><span>Includes 4-language Offline Neural OCR, 168 CJK/CID CMaps, Office (.docx/.xlsx/.pptx) exporters &amp; X.509 crypto.</span></div>
        <div class="feat-box"><strong>🖱 Windows Explorer Native</strong><span>Right-click any PDF or Image in File Explorer to Open, Compress, or Convert to Markdown.</span></div>
        <div class="feat-box"><strong>🌙 Smart Dark &amp; Split View</strong><span>Content-aware Night mode preserves photo colors, plus Dual-Pane Split View &amp; Pixel-Diff Compare.</span></div>
        <div class="feat-box"><strong>🔐 Verified Burn-In Security</strong><span>220 DPI burn-in blackout redaction, metadata sanitizer &amp; AES-256 password encryption.</span></div>
      </div>
    </section>

    <!-- STEP 2: PRIVACY & LICENSE -->
    <section class="step-pane" id="step-2">
      <div>
        <h1>Zero-Cloud Privacy &amp; Software License</h1>
        <p class="lead">Your documents never leave your Windows PC. Review EmDoc's privacy architecture and license below.</p>
      </div>

      <div class="card" style="background:var(--card);border:1px solid var(--border);border-radius:10px;padding:14px;font-size:11.5px;color:#cbd5e1;line-height:1.65;max-height:255px;overflow-y:auto;">
        <strong style="color:#fff;">EmDoc Workstation v2.0 — End-User License &amp; Air-Gapped Guarantee</strong><br /><br />
        1. <strong>100% Local Processing:</strong> Every PDF render, annotation, signature, QR stamp, compression, booklet imposition, and AES-256 encryption operation runs locally in memory on your Windows processor.<br />
        2. <strong>Zero Telemetry &amp; Zero Accounts:</strong> EmDoc requires no login, no subscription, and transmits zero analytics or document data over the internet.<br />
        3. <strong>Safe User-Space Installation:</strong> Installs cleanly into your Windows user profile with a dedicated 1-click Uninstaller registered in Windows Settings → Installed Apps.<br />
        4. <strong>Copyright © 2026 EmDoc Enterprise Project. All rights reserved.</strong> Licensed under permissive MIT terms for internal, academic, and commercial enterprise deployment.
      </div>

      <label class="chk-row">
        <input type="checkbox" id="chk-accept" checked />
        <span>I accept the license terms and confirm 100% offline local installation.</span>
      </label>
    </section>

    <!-- STEP 3: DESTINATION FOLDER WITH NATIVE BROWSE DIALOG -->
    <section class="step-pane" id="step-3">
      <div>
        <h1>Choose Installation Folder</h1>
        <p class="lead">Select where EmDoc 2.0 will be installed. No Administrator elevation is required for your user profile folder.</p>
      </div>

      <div>
        <label style="font-size:11px;font-weight:700;color:var(--muted);">DESTINATION DIRECTORY</label>
        <div class="folder-row">
          <input id="input-dir" value="{{DEFAULT_DIR}}" />
          <button class="btn" id="btn-browse">📂 Browse…</button>
        </div>
      </div>

      <div class="size-compare">
        <div style="display:flex;justify-content:space-between;font-size:11.5px;">
          <strong style="color:#6ee7b7;">EmDoc 2.0 Enterprise Suite (+ Neural OCR &amp; CMap Pack)</strong>
          <span>~48 MB Disk Space</span>
        </div>
        <div class="bar-track"><div class="bar-fill-emdoc"></div></div>

        <div style="display:flex;justify-content:space-between;font-size:11.5px;margin-top:4px;">
          <span style="color:var(--muted);">Bundled Browser-Runtime Desktop Suites</span>
          <span style="color:var(--muted);">~850 MB – 2,350 MB</span>
        </div>
        <div class="bar-track"><div class="bar-fill-legacy"></div></div>
      </div>
    </section>

    <!-- STEP 4: WINDOWS EXPLORER & DEFAULT APP INTEGRATION (WITH VISUAL PREVIEWS) -->
    <section class="step-pane" id="step-4">
      <div>
        <h1>Windows 10 &amp; 11 Integration</h1>
        <p class="lead">Configure shortcuts, File Explorer right-click menus, and Default PDF handler registration.</p>
      </div>

      <div class="integ-grid">
        <!-- Visual Preview 1: Right-Click Context Menu -->
        <div class="integ-card">
          <strong style="font-size:12px;">🖱 Explorer Right-Click Menu Preview</strong>
          <div class="mock-menu">
            <div class="hl">📄 Open in EmDoc</div>
            <div>⇣ Compress PDF with EmDoc</div>
            <div>📋 Convert PDF to Markdown</div>
            <div>🖼 Convert Image to PDF</div>
          </div>
          <label class="chk-row"><input type="checkbox" id="c-ctx" checked /> Enable Right-Click Menus</label>
        </div>

        <!-- Visual Preview 2: Default PDF Handler & Shortcuts -->
        <div class="integ-card">
          <strong style="font-size:12px;">⭐ Default PDF App &amp; Shortcuts</strong>
          <div class="mock-menu">
            <div class="hl">✓ EmDoc PDF Workstation (.pdf)</div>
            <div>🖥 Desktop Shortcut (EmDoc.lnk)</div>
            <div>🪟 Start Menu Folder &amp; Uninstaller</div>
          </div>
          <label class="chk-row"><input type="checkbox" id="c-def" checked /> Register as Default PDF App</label>
          <label class="chk-row"><input type="checkbox" id="c-desk" checked /> Desktop &amp; Start Menu Shortcuts</label>
        </div>
      </div>
    </section>

    <!-- STEP 5: LIVE PROGRESS & VISUAL COMPLETION GUIDE -->
    <section class="step-pane" id="step-5">
      <div>
        <h1 id="s5-title">Installing EmDoc Workstation 2.0…</h1>
        <p class="lead" id="s5-sub">Extracting high-speed native PDF engine and configuring Windows shell integration.</p>
      </div>

      <div class="prog-track"><div class="prog-fill" id="prog-bar"></div></div>
      <div class="log-box" id="install-log"></div>

      <!-- Post-Install Illustrated Default PDF App Tip -->
      <div class="hero-art" id="finish-tip" style="display:none;padding:12px 15px;flex-direction:column;align-items:stretch;gap:10px;">
        <div style="display:flex;align-items:center;gap:12px;">
          <img src="/guide-default-pdf.png" style="width:210px;height:126px;object-fit:cover;border-radius:8px;border:1px solid rgba(255,255,255,0.16);flex-shrink:0;" alt="Set Default PDF Guide" />
          <div style="font-size:11.5px;line-height:1.5;">
            <strong style="color:#6ee7b7;font-size:12.5px;">Confirm Default .pdf App in Windows Settings:</strong><br />
            1. In the Windows <em>Default apps</em> window, type <strong>.pdf</strong> in the search box.<br />
            2. Select <strong>EmDoc PDF Workstation</strong> and click <strong>Set default</strong>.<br />
            <div style="margin-top:8px;">
              <label class="chk-row"><input type="checkbox" id="c-launch" checked /> <strong>Launch EmDoc 2.0 when I click Finish</strong></label>
            </div>
          </div>
        </div>
      </div>
    </section>

    <!-- Bottom Wizard Controls -->
    <footer class="wizard-footer">
      <button class="btn" id="btn-back" style="visibility:hidden;">← Back</button>
      <div style="display:flex;gap:10px;">
        <button class="btn" id="btn-cancel">Cancel</button>
        <button class="btn btn-primary" id="btn-next">Next Step →</button>
      </div>
    </footer>
  </main>

<script>
  let step = 1;
  let installed = false;

  const btnBack = document.getElementById("btn-back");
  const btnNext = document.getElementById("btn-next");
  const btnCancel = document.getElementById("btn-cancel");

  function showStep(n) {
    step = n;
    document.querySelectorAll(".step-pane").forEach((el, idx) => {
      el.classList.toggle("visible", idx + 1 === step);
    });
    document.querySelectorAll("#rail-steps .step-pill").forEach((el) => {
      const s = Number(el.dataset.step);
      el.classList.toggle("active", s === step);
      el.classList.toggle("done", s < step || installed);
    });
    btnBack.style.visibility = step > 1 && step < 5 ? "visible" : "hidden";
    if (step < 4) btnNext.textContent = "Next Step →";
    else if (step === 4) btnNext.textContent = "Install EmDoc 2.0 Now";
  }

  document.getElementById("btn-browse").onclick = async () => {
    const cur = document.getElementById("input-dir").value;
    const res = await fetch("/browse?initial=" + encodeURIComponent(cur)).then((r) => r.json());
    if (res && res.path) document.getElementById("input-dir").value = res.path;
  };

  btnBack.onclick = () => { if (step > 1 && step < 5) showStep(step - 1); };
  btnCancel.onclick = () => fetch("/close", { method: "POST" });

  function logLine(msg) {
    const box = document.getElementById("install-log");
    box.innerHTML += msg + "<br/>";
    box.scrollTop = box.scrollHeight;
  }

  async function runInstall() {
    showStep(5);
    btnNext.disabled = true;
    btnCancel.style.display = "none";
    const bar = document.getElementById("prog-bar");

    bar.style.width = "22%";
    logLine("▸ Preparing target directory & closing older EmDoc instances…");
    await new Promise((r) => setTimeout(r, 220));

    bar.style.width = "55%";
    logLine("▸ Extracting EmDoc.exe (v2.0.0), Uninstall-EmDoc.exe & EmDoc.ico…");

    const deskChecked = document.getElementById("c-desk").checked;
    const res = await fetch("/install", {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({
        installDir: document.getElementById("input-dir").value,
        desktopShortcut: deskChecked,
        startMenuShortcut: deskChecked,
        explorerContextMenu: document.getElementById("c-ctx").checked,
        setDefaultPdfApp: document.getElementById("c-def").checked,
        launchAfterInstall: false
      })
    }).then((r) => r.json());

    if (!res.ok) {
      document.getElementById("s5-title").textContent = "Installation Encountered an Issue";
      logLine("✕ ERROR: " + (res.error || "Unknown error"));
      btnCancel.style.display = "inline-block";
      btnCancel.textContent = "Close";
      return;
    }

    bar.style.width = "85%";
    logLine("▸ Registered EmDoc.PDF.2 ProgID, Default Programs Capabilities & Uninstaller…");
    if (document.getElementById("c-ctx").checked) {
      logLine("▸ Added 'Open in EmDoc', 'Compress PDF' & 'Image to PDF' to Explorer Right-Click Menu…");
    }
    await new Promise((r) => setTimeout(r, 220));

    bar.style.width = "100%";
    installed = true;
    logLine("✓ EmDoc Workstation v2.0 installed successfully!");
    document.getElementById("s5-title").textContent = "✓ EmDoc 2.0 Installed Successfully!";
    document.getElementById("s5-sub").textContent = "EmDoc is ready on your Desktop, Start Menu, and File Explorer.";
    document.getElementById("finish-tip").style.display = "flex";
    btnNext.disabled = false;
    btnNext.textContent = "Finish";
    showStep(5);
  }

  btnNext.onclick = async () => {
    if (step === 2 && !document.getElementById("chk-accept").checked) {
      alert("Please accept the license terms to continue.");
      return;
    }
    if (step < 4) {
      showStep(step + 1);
    } else if (step === 4) {
      await runInstall();
    } else if (installed) {
      const launch = document.getElementById("c-launch").checked;
      await fetch("/finish?launch=" + (launch ? "1" : "0") + "&dir=" + encodeURIComponent(document.getElementById("input-dir").value), { method: "POST" });
    }
  };
</script>
</body>
</html>`
