// 完成版のxlsm（4月からの月シート入り）から、マクロ用の「単元表」（教科・単元名・時数）を作る。
// まだ入っていない月は、年間指導計画（annual-plan.xlsx）から単元名と時数を足す（学活・総合は除く。手で足す）。
//   node excel-macro/make-unit-table.cjs 完成版.xlsm 出力.tsv [年間指導計画.xlsx]
// 出力はタブ区切り。Excel で開いて「自動作成_単元表」の3行目から貼り付ける。
'use strict';
const path = require('path');
const fs = require('fs');
const X = require(path.join(__dirname, '..', 'app', 'node_modules', 'xlsx'));
const MONTHS = ['４月', '５月', '６月', '７月', '８月', '９月', '10月', '11月', '12月', '１月', '２月', '３月'];
const NUM = [4, 5, 6, 7, 8, 9, 10, 11, 12, 1, 2, 3];
const TOSHI = ['道徳', '学活'];                    // 年間の通し番号で数える教科
const SKIP = ['理科', '外国語', '書写', '家庭', '行事', '児童会', 'クラブ'];   // 進度を付けない教科
const COLS = ['E', 'G', 'I', 'K', 'M', 'O'], PCOLS = ['F', 'H', 'J', 'L', 'N', 'P'];
const val = (ws, a) => { const c = ws && ws[a]; return c ? String(c.t === 's' || c.t === 'str' ? c.v : (c.w ?? c.v)).trim() : ''; };

function fromBook(file) {
  const wb = X.readFile(file);
  const rows = {};
  let lastMonth = -1;
  MONTHS.forEach((m, mi) => {
    const ws = wb.Sheets[m];
    if (!ws) return;
    for (let d = 1; d <= 31; d++) for (let i = 0; i < 6; i++) {
      const s = val(ws, COLS[i] + (2 * d + 2));
      if (!s || SKIP.includes(s)) continue;
      const pr = val(ws, PCOLS[i] + (2 * d + 2)), u = val(ws, COLS[i] + (2 * d + 3));
      if (!u) continue;
      lastMonth = Math.max(lastMonth, mi);
      const m2 = /^(\d+)\/(\d+)$/.exec(pr);
      const hours = m2 ? (TOSHI.includes(s) ? 1 : Number(m2[2])) : 0;
      (rows[s] = rows[s] || []);
      // 進度の無い下段（行事・学調・鼓笛など）は単元表に入れない。マクロは「写す語」で相手の下段を写す
      if (!m2) continue;
      // 通しの教科は1時間ごとに1行。そのほかは単元名ごとに1行（2回目以降は飛ばす）
      if (TOSHI.includes(s)) rows[s].push([u, 1]);
      else if (!rows[s].some(r => r[0] === u)) rows[s].push([u, hours]);
    }
  });
  return { rows, lastMonth };
}

function fromAnnual(file, months) {
  const wb = X.readFile(file);
  const out = {};
  for (const name of wb.SheetNames) {
    const subj = name.replace(/\s*\d+年.*$|５年|\s/g, '').replace('家庭科', '家庭');
    if (['学活', '総合'].includes(subj)) continue;
    const ws = wb.Sheets[name];
    const range = X.utils.decode_range(ws['!ref']);
    let cur = '';
    for (let r = 8; r <= range.e.r; r++) {
      const a = val(ws, 'A' + (r + 1));
      if (/^\d+$/.test(a)) cur = Number(a);
      if (!months.includes(cur)) continue;
      let u = val(ws, 'B' + (r + 1)).replace(/^[○〇・\s]+/, '').replace(/^\d+[．.]\s*/, '').replace(/[（(][^）)]*時間[）)]/, '').trim();
      const h = Number(val(ws, 'D' + (r + 1))) || 0;
      if (!u || u.startsWith('※')) continue;
      (out[subj] = out[subj] || []).push([u, subj === '道徳' ? 1 : h]);
    }
  }
  return out;
}

const [book, outFile, annual] = process.argv.slice(2);
if (!book || !outFile) { console.log('使い方: node excel-macro/make-unit-table.cjs 完成版.xlsm 出力.tsv [年間指導計画.xlsx]'); process.exit(2); }
const { rows, lastMonth } = fromBook(book);
if (annual && lastMonth < 11) {
  const rest = fromAnnual(annual, NUM.slice(lastMonth + 1));
  for (const [s, list] of Object.entries(rest)) {
    if (SKIP.includes(s)) continue;
    rows[s] = rows[s] || [];
    for (const r of list) if (TOSHI.includes(s) || !rows[s].some(x => x[0] === r[0])) rows[s].push(r);
  }
}
const order = ['国語', '社会', '算数', '音楽', '図工', '体育', '道徳', '総合', '学活'];
const subjects = Object.keys(rows).sort((a, b) => (order.indexOf(a) + 99) % 99 - (order.indexOf(b) + 99) % 99);
const lines = [];
for (const s of subjects) for (const [u, h] of rows[s]) lines.push([s, u, h || ''].join('\t'));
fs.writeFileSync(outFile, lines.join('\n') + '\n');
console.log(`${outFile}: ${lines.length}行（${subjects.map(s => s + rows[s].length).join(' ')}）`);
