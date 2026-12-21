// 完成版のxlsm（利用者が実際に使った月学習予定表）から、指定した月の月末の進度を教科ごとに表示する。
// 翌月の書き出し位置は、配置スクリプト（progress-end.py）より、こちらを優先する。
//   node tools/progress-from-book.cjs R8月案５年２組.xlsm １月
// 行の位置: 日 d の教科行は 2d+2、単元行は 2d+3。1〜6校時＝E・G・I・K・M・O、進度はその右の列。
const path = require('path');
const X = require(path.join(__dirname, '..', 'app', 'node_modules', 'xlsx'));
const COLS = ['E', 'G', 'I', 'K', 'M', 'O'], PCOLS = ['F', 'H', 'J', 'L', 'N', 'P'];
const val = (ws, a) => { const c = ws[a]; return c ? String(c.t === 's' || c.t === 'str' ? c.v : (c.w ?? c.v)).trim() : ''; };

function main(file, sheet) {
  const ws = X.readFile(file).Sheets[sheet];
  if (!ws) { console.log(`シート「${sheet}」がありません`); return 1; }
  const last = {}, count = {};
  for (let d = 1; d <= 31; d++) {
    for (let i = 0; i < 6; i++) {
      const sub = val(ws, COLS[i] + (2 * d + 2));
      if (!sub) continue;
      count[sub] = (count[sub] || 0) + 1;
      last[sub] = { at: `${d}日${i + 1}校時`, prog: val(ws, PCOLS[i] + (2 * d + 2)), unit: val(ws, COLS[i] + (2 * d + 3)) };
    }
  }
  let total = 0;
  for (const [sub, v] of Object.entries(last)) {
    total += count[sub];
    console.log(`${sub.padEnd(4, '　')} ${v.at.padEnd(8)} ${v.unit} ${v.prog || '（進度なし）'}  （この月${count[sub]}時間）`);
  }
  console.log(`総コマ数 = ${total}`);
  return 0;
}

if (process.argv.length !== 4) {
  console.log('使い方: node tools/progress-from-book.cjs 完成版.xlsm １月');
  process.exit(2);
}
process.exit(main(process.argv[2], process.argv[3]));
