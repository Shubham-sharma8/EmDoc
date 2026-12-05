(async function () {
  const [activeTab] = await chrome.tabs.query({ active: true, currentWindow: true });
  const url = activeTab?.url || "";
  const title = activeTab?.title || "Document";
  const isPdf = /\.pdf($|\?|#)/i.test(url) || url.toLowerCase().includes("application/pdf");

  const tabBox = document.getElementById("active-tab-box");
  const kindLbl = document.getElementById("tab-kind-label");
  const urlTxt = document.getElementById("tab-url-text");
  urlTxt.textContent = url || "New Tab";
  if (isPdf) {
    tabBox.classList.add("is-pdf");
    kindLbl.textContent = "✓ PDF DOCUMENT DETECTED IN CHROME / EDGE";
  }

  function sendCmd(cmd, extra = {}) {
    chrome.runtime.sendMessage(
      {
        type: "EMDOC_DISPATCH",
        tabId: activeTab?.id,
        payload: Object.assign({ cmd, url, title }, extra),
      },
      (res) => {
        const b = document.getElementById("bridge-badge");
        if (b && res?.ok) b.textContent = res.channel === "native" ? "Native Host ✓" : "Launched ✓";
      }
    );
  }

  document.getElementById("btn-open-emdoc").onclick = () => sendCmd("open_url");
  document.getElementById("btn-ocr-emdoc").onclick = () => sendCmd("ocr_url");
  document.getElementById("btn-sign-emdoc").onclick = () => sendCmd("sign_url");
  document.getElementById("btn-redact-emdoc").onclick = () => sendCmd("redact_url");
  document.getElementById("btn-capture-page").onclick = async () => {
    let bodyText = "";
    if (activeTab?.id && /^https?:/i.test(url)) {
      try {
        const [{ result }] = await chrome.scripting.executeScript({
          target: { tabId: activeTab.id },
          func: () => document.body?.innerText?.slice(0, 12000) || "",
        });
        bodyText = result || "";
      } catch (_) {}
    }
    sendCmd("webpage_to_pdf", { text: bodyText });
  };

  // Local Air-Gapped PDF SHA-256 & Page Count Inspector
  const dropBox = document.getElementById("hash-drop");
  const fileIn = document.getElementById("file-in");
  const hashRes = document.getElementById("hash-result");

  async function inspectLocalPdf(file) {
    if (!file) return;
    const buf = await file.arrayBuffer();
    const hashBuf = await crypto.subtle.digest("SHA-256", buf);
    const shaHex = Array.from(new Uint8Array(hashBuf)).map((b) => b.toString(16).padStart(2, "0")).join("");
    const latin = new TextDecoder("latin1").decode(buf.slice(0, Math.min(buf.byteLength, 250000)));
    const verMatch = latin.match(/^%PDF-(\d\.\d)/);
    const pageMatches = latin.match(/\/Type\s*\/Page\b/g);
    const sizeKB = (file.size / 1024).toFixed(1);
    hashRes.classList.remove("hidden");
    hashRes.textContent = `File: ${file.name} (${sizeKB} KB) • PDF ${verMatch ? verMatch[1] : "1.x"}${pageMatches ? ` • ~${pageMatches.length}p` : ""}\nSHA-256: ${shaHex}`;
  }

  dropBox.onclick = () => fileIn.click();
  fileIn.onchange = () => inspectLocalPdf(fileIn.files?.[0]);
  dropBox.ondragover = (e) => { e.preventDefault(); dropBox.style.borderColor = "#3b82f6"; };
  dropBox.ondrop = (e) => { e.preventDefault(); inspectLocalPdf(e.dataTransfer?.files?.[0]); };

  document.getElementById("ext-id-copy").onclick = () => {
    navigator.clipboard?.writeText(chrome.runtime.id || "");
    document.getElementById("ext-id-copy").textContent = "Copied!";
  };
})();
