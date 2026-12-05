/* EmDoc Enterprise Browser Companion — Manifest V3 Service Worker (Chrome & Edge) */
const NATIVE_HOST = "com.emdoc.workstation";

chrome.runtime.onInstalled.addListener(() => {
  chrome.contextMenus.removeAll(() => {
    chrome.contextMenus.create({
      id: "emdoc-open-link",
      title: "Open PDF Link in EmDoc Workstation",
      contexts: ["link"],
    });
    chrome.contextMenus.create({
      id: "emdoc-open-page",
      title: "Open Current Tab in EmDoc Workstation",
      contexts: ["page"],
    });
    chrome.contextMenus.create({
      id: "emdoc-ocr-page",
      title: "Open & Run Offline Neural OCR in EmDoc",
      contexts: ["link", "page"],
    });
    chrome.contextMenus.create({
      id: "emdoc-selection-pdf",
      title: "Convert Selected Text to PDF in EmDoc",
      contexts: ["selection"],
    });
  });
});

function dispatchToEmDoc(payload, tabId) {
  return new Promise((resolve) => {
    try {
      chrome.runtime.sendNativeMessage(NATIVE_HOST, payload, (resp) => {
        if (!chrome.runtime.lastError && resp && resp.ok) {
          resolve({ ok: true, channel: "native" });
          return;
        }
        fallbackProtocolLaunch(payload, tabId).then(resolve);
      });
    } catch (_) {
      fallbackProtocolLaunch(payload, tabId).then(resolve);
    }
  });
}

async function fallbackProtocolLaunch(payload, tabId) {
  const params = new URLSearchParams();
  params.set("cmd", payload.cmd || "open");
  if (payload.url) params.set("url", payload.url);
  if (payload.title) params.set("title", payload.title);
  if (payload.text) params.set("text", payload.text.slice(0, 1800));
  const deepUri = "emdoc://browser?" + params.toString();

  if (tabId) {
    try {
      await chrome.scripting.executeScript({
        target: { tabId },
        func: (uri) => {
          const a = document.createElement("a");
          a.href = uri;
          a.style.display = "none";
          document.body.appendChild(a);
          a.click();
          setTimeout(() => a.remove(), 500);
        },
        args: [deepUri],
      });
      return { ok: true, channel: "protocol" };
    } catch (_) {}
  }
  await chrome.tabs.create({ url: deepUri, active: false });
  return { ok: true, channel: "protocol" };
}

chrome.contextMenus.onClicked.addListener((info, tab) => {
  const tabId = tab?.id;
  if (info.menuItemId === "emdoc-open-link" && info.linkUrl) {
    dispatchToEmDoc({ cmd: "open_url", url: info.linkUrl, title: tab?.title || "" }, tabId);
  } else if (info.menuItemId === "emdoc-open-page") {
    dispatchToEmDoc({ cmd: "open_url", url: info.pageUrl || tab?.url || "", title: tab?.title || "" }, tabId);
  } else if (info.menuItemId === "emdoc-ocr-page") {
    dispatchToEmDoc({ cmd: "ocr_url", url: info.linkUrl || info.pageUrl || tab?.url || "", title: tab?.title || "" }, tabId);
  } else if (info.menuItemId === "emdoc-selection-pdf" && info.selectionText) {
    dispatchToEmDoc({ cmd: "text_to_pdf", text: info.selectionText, title: tab?.title || "Web Selection" }, tabId);
  }
});

chrome.runtime.onMessage.addListener((msg, _sender, sendResponse) => {
  if (msg && msg.type === "EMDOC_DISPATCH") {
    dispatchToEmDoc(msg.payload, msg.tabId).then(sendResponse);
    return true;
  }
});
