// quickAdapt: report the active tab to quickadaptd via native messaging,
// and run commands the shell sends back.
"use strict";

const HOST = "quickadapt";
let port = null;
let lastSent = null;

function connect() {
  port = browser.runtime.connectNative(HOST);
  port.onMessage.addListener(onHostMessage);
  port.onDisconnect.addListener((p) => {
    console.warn("quickAdapt: native host disconnected", p.error);
    port = null;
    lastSent = null;
    setTimeout(connect, 5000);
  });
  report();
}

async function activeTab() {
  try {
    const win = await browser.windows.getLastFocused();
    const [tab] = await browser.tabs.query({ active: true, windowId: win.id });
    return tab;
  } catch {
    return undefined;
  }
}

async function report() {
  if (!port) return;
  const tab = await activeTab();
  // Never report private-browsing tabs.
  const msg =
    tab && !tab.incognito
      ? {
          type: "tab",
          url: tab.url,
          title: tab.title,
          audible: !!tab.audible,
          muted: !!(tab.mutedInfo && tab.mutedInfo.muted),
        }
      : { type: "tab" };
  const s = JSON.stringify(msg);
  if (s === lastSent) return;
  lastSent = s;
  port.postMessage(msg);
}

const TOGGLE_MEDIA = `(() => {
  const all = [...document.querySelectorAll("video, audio")];
  const m = all.find((e) => !e.paused) || all[0];
  if (m) m.paused ? m.play() : m.pause();
})()`;

async function runCommand(msg) {
  switch (msg.command) {
    case "toggle-media": {
      const [playing] = await browser.tabs.query({ audible: true });
      const tab = playing || (await activeTab());
      if (tab) await browser.tabs.executeScript(tab.id, { code: TOGGLE_MEDIA });
      break;
    }
    case "toggle-mute": {
      const tab = (await browser.tabs.query({ audible: true }))[0] || (await activeTab());
      if (tab) await browser.tabs.update(tab.id, { muted: !(tab.mutedInfo && tab.mutedInfo.muted) });
      break;
    }
    case "focus-url": {
      // { command: "focus-url", match: "mail.google.com", open: "https://mail.google.com" }
      const tabs = await browser.tabs.query({});
      const tab = tabs.find((t) => t.url && t.url.includes(msg.match));
      if (tab) {
        await browser.tabs.update(tab.id, { active: true });
        await browser.windows.update(tab.windowId, { focused: true });
      } else if (msg.open) {
        await browser.tabs.create({ url: msg.open });
      }
      break;
    }
    default:
      console.warn("quickAdapt: unknown command", msg);
  }
}

function onHostMessage(msg) {
  if (msg.type === "resync") {
    lastSent = null;
    report();
  } else if (msg.type === "browser-command") {
    runCommand(msg).catch((e) => console.error("quickAdapt:", e));
  }
}

browser.tabs.onActivated.addListener(report);
browser.tabs.onRemoved.addListener(report);
browser.windows.onFocusChanged.addListener(report);
browser.tabs.onUpdated.addListener(report, {
  properties: ["url", "title", "audible", "mutedInfo"],
});

connect();
