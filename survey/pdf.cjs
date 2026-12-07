// 使い方: node survey/pdf.cjs  （先に build.cjs を実行しておく）
// スライド.html を 1280×720 の1枚1ページの PDF にし、はみ出しを点検する
const path = require("path");
const { chromium } = require("playwright");
(async () => {
  const b = await chromium.launch();
  const p = await b.newPage({ viewport: { width: 1280, height: 720 } });
  await p.goto("file://" + path.join(__dirname, "スライド.html"));
  await p.evaluate(() => document.fonts.ready);
  await p.emulateMedia({ media: "print" });
  const over = await p.evaluate(() => [...document.querySelectorAll(".slide")].map((s, i) => {
    const r = s.getBoundingClientRect(); let bad = [];
    s.querySelectorAll(".body *, h2, .lead").forEach((e) => { const q = e.getBoundingClientRect(); if (q.bottom > r.bottom - 52 + 1 || q.right > r.right - 60) bad.push(e.className || e.tagName); });
    return bad.length ? `${i + 1}: ${[...new Set(bad)].slice(0, 4).join(",")}` : null;
  }).filter(Boolean));
  console.log(over.length ? "はみ出し: " + over.join(" | ") : "はみ出しなし");
  await p.pdf({ path: path.join(__dirname, "震災学習アンケート整理_スライド.pdf"), width: "1280px", height: "720px", printBackground: true });
  for (const n of process.argv.slice(2)) { await p.locator("#s" + n).screenshot({ path: `/tmp/claude-0/s/128745497169/scratchpad/s${n}.png` }); }
  await b.close();
})();
