// 使い方: node survey/build.cjs <事前.xlsx> <事後.xlsx> [事後の追加回答.xlsx ...]
// 出力: survey/震災学習アンケート整理.xlsx, survey/報告ページ.html（template.html にデータを埋め込む）
const fs = require("fs");
const path = require("path");
const X = require(path.join(__dirname, "../app/node_modules/xlsx"));
const C = require("./分類データ.cjs");

const [preFile, ...postFiles] = process.argv.slice(2); // 事後は追加回答のファイルを続けて渡せる
const load = (f) => {
  const wb = X.readFile(f);
  return X.utils.sheet_to_json(wb.Sheets[wb.SheetNames[0]], { header: 1, defval: "" })
    .slice(1).filter((r) => r.some((v) => v !== ""));
};
const pre = load(preFile), post = postFiles.flatMap(load);
const pct = (a, n) => Math.round((a / n) * 1000) / 10;
const date = (v) => X.SSF.format("yyyy/m/d", v);
const range = (d) => { const t = d.map((r) => r[0]).sort((a, b) => a - b); return `${date(t[0])}〜${date(t[t.length - 1])}`; };

// ---- 問1〜8
const LK = ["よく知っている", "少し知っている", "あまり知らない", "ほとんど知らない"];
const LS = ["とても思う", "思う", "あまり思わない", "思わない"];
const QS = [
  [1, "東日本大震災について知っている", LK],
  [2, "福島県が受けた影響について知っている", LK],
  [3, "復興には多くの人の仕事が関わっている", LS],
  [4, "福島県や地域を支える仕事について知っている", LK],
  [5, "地域や社会のために働くことは大切だ", LS],
  [6, "将来、自分も地域や社会の役に立ちたい", LS],
  [7, "学んだことを人に伝えることは大切だ", LS],
  [8, "学んだことを学校のみんなに伝えたい", LS],
];
const likert = (d, i, L) => {
  const c = L.map((l) => d.filter((r) => r[i] === l).length);
  const n = c.reduce((a, b) => a + b, 0);
  if (n !== d.length) throw new Error(`問${i}: 想定外の選択肢があります`);
  return { c, n, pos: pct(c[0] + c[1], n), mean: Math.round((c.reduce((s, v, k) => s + v * (4 - k), 0) / n) * 100) / 100 };
};
const likertRows = QS.map(([i, label, L]) => ({ q: i, label, levels: L, pre: likert(pre, i, L), post: likert(post, i, L) }));

// ---- 問9
const Q9 = ["福島県の被害", "避難生活", "原子力災害", "地域を支える人々", "復興を支えた仕事", "復興の取組"];
const multi = (d) => {
  const c = {};
  d.forEach((r) => String(r[9]).split(/,\s*/).filter(Boolean).forEach((v) => (c[v] = (c[v] || 0) + 1)));
  return c;
};
const m9pre = multi(pre), m9post = multi(post);
const q9Rows = Q9.map((k) => ({ label: k, pre: m9pre[k] || 0, prePct: pct(m9pre[k] || 0, pre.length), post: m9post[k] || 0, postPct: pct(m9post[k] || 0, post.length) }));
const q9Other = { pre: m9pre["その他"] || 0, postFree: Object.keys(m9post).filter((k) => !Q9.includes(k)).map((k) => `${k}（${m9post[k]}人）`) };

// ---- 事後 問10・問12
const single = (i, L) => L.map((l) => ({ label: l, n: post.filter((r) => r[i] === l).length, pct: pct(post.filter((r) => r[i] === l).length, post.length) }));
const q10 = single(10, ["よくわかった", "少しわかった", "あまりわからなかった", "わからなかった"]);
const q12 = single(12, ["とても変わった", "少し変わった", "あまり変わらなかった", "変わらなかった"]);
[q10, q12].forEach((a, k) => { if (a.reduce((s, x) => s + x.n, 0) !== post.length) throw new Error(`事後問${k ? 12 : 10}: 想定外の選択肢`); });

// ---- 自由記述
const tidy = (s) => {
  s = String(s).replace(/\s+/g, " ").trim();
  return /[。！？!?」）]$/.test(s) ? s : s + "。";
};
const free = (def, data, col) => {
  if (def.items.length !== data.length) throw new Error(`${def.title}: 分類 ${def.items.length} 件と回答 ${data.length} 件が合いません`);
  const rows = def.items.map(([cat, rep, text], k) => ({ no: k + 1, cat: String(cat), catName: def.cats[cat], rep: !!rep, text: text || tidy(data[k][col]), orig: String(data[k][col]).trim() }));
  const cats = Object.entries(def.cats).map(([key, name]) => {
    const n = rows.filter((r) => r.cat === key).length;
    return { key, name, n, pct: pct(n, rows.length), reps: rows.filter((r) => r.cat === key && r.rep).map((r) => r.text) };
  });
  return { title: def.title, total: rows.length, cats, rows };
};
const F = {
  pre10: free(C.事前Q10, pre, 10),
  post11: free(C.事後Q11, post, 11),
  post13: free(C.事後Q13, post, 13),
  post14: free(C.事後Q14, post, 14),
  post15: free(C.事後Q15, post, 15),
};

// ---- 事前の疑問 → 事後のわかったこと の対応
const sumCats = (f, keys) => keys.reduce((s, k) => s + f.cats.find((c) => c.key === k).n, 0);
const bridge = [
  ["被害の様子・規模", ["A", "B", "C"], ["1"]],
  ["原子力災害・放射線", ["D"], ["2"]],
  ["避難生活・暮らし", ["E"], ["3"]],
  ["復興・支えた人や仕事", ["F"], ["4"]],
].map(([label, a, b]) => {
  const p = sumCats(F.pre10, a), q = sumCats(F.post11, b);
  return { label, pre: p, prePct: pct(p, pre.length), post: q, postPct: pct(q, post.length) };
});

const meta = { preN: pre.length, postN: post.length, preRange: range(pre), postRange: range(post) };
const DATA = { meta, likertRows, q9Rows, q9Other, q10, q12, F, bridge };

// ---- Excel
const wb = X.utils.book_new();
const add = (name, aoa, widths) => {
  const ws = X.utils.aoa_to_sheet(aoa);
  ws["!cols"] = widths.map((w) => ({ wch: w }));
  X.utils.book_append_sheet(wb, ws, name);
};
add("概要", [
  ["5年 総合的な学習の時間「震災学習・キャリア教育」 事前・事後アンケート整理"],
  [],
  ["対象", "5年 学年全体"],
  ["事前アンケート", `${meta.preRange}　回答 ${meta.preN} 人`],
  ["事後アンケート", `${meta.postRange}　回答 ${meta.postN} 人`],
  ["比較の方法", "無記名のため個人の変化は追えない。事前の集団と事後の集団の割合（%）を比べている。"],
  ["肯定的な回答の割合", "4段階のうち上位2つ（よく知っている＋少し知っている／とても思う＋思う）の割合。"],
  ["平均点", "4段階を4・3・2・1点として計算。"],
  ["自由記述の扱い", "誤字を直し、意味が通じにくい記述は趣旨を変えずに書き直した。原文は各シートの「原文」列に残している。学習内容と関係のない回答は「その他」に入れた。"],
  [],
  ["シート", "内容"],
  ["比較_問1-8", "事前・事後で共通の4段階の設問"],
  ["比較_問9", "事前「知りたいこと」と事後「心に残ったこと」（複数選択）"],
  ["事後_問10・12", "疑問はわかったか／考えは変わったか"],
  ["テーマ別集計", "自由記述5問のテーマ別件数と割合"],
  ["事前疑問→事後学び", "事前の疑問のテーマと、事後にわかったことのテーマの対応"],
  ["事前_問10", "知りたいこと・疑問（分類と整えた文）"],
  ["事後_問11", "わかったこと・新しく知ったこと"],
  ["事後_問13", "考えや気持ちの変化とその理由"],
  ["事後_問14", "一番伝えたいこと"],
  ["事後_問15", "これからできること・やってみたいこと"],
], [22, 90]);

const lk = [["問", "設問", "時期", "回答数", "段階1", "段階2", "段階3", "段階4", "肯定的な回答の割合(%)", "平均点", "選択肢（段階1→4）"]];
likertRows.forEach((r) => ["pre", "post"].forEach((t) => {
  const s = r[t];
  lk.push([r.q, r.label, t === "pre" ? "事前" : "事後", s.n, ...s.c, s.pos, s.mean, r.levels.join("／")]);
}));
lk.push([]);
lk.push(["問", "設問", "肯定的な回答の割合の差(ポイント)", "平均点の差"]);
likertRows.forEach((r) => lk.push([r.q, r.label, Math.round((r.post.pos - r.pre.pos) * 10) / 10, Math.round((r.post.mean - r.pre.mean) * 100) / 100]));
add("比較_問1-8", lk, [4, 40, 6, 7, 7, 7, 7, 7, 14, 8, 50]);

const q9 = [["項目", "事前 知りたい(人)", "事前(%)", "事後 心に残った(人)", "事後(%)"]];
q9Rows.forEach((r) => q9.push([r.label, r.pre, r.prePct, r.post, r.postPct]));
q9.push([]);
q9.push(["事前「その他」", q9Other.pre]);
q9.push(["事後の自由入力", q9Other.postFree.join("、")]);
q9.push(["※複数選択のため合計は100%を超える。割合は回答者数（事前" + meta.preN + "人、事後" + meta.postN + "人）に対する割合。"]);
add("比較_問9", q9, [22, 16, 9, 18, 9]);

const s10 = [["事後 問10 学習の前に知りたかったことや疑問は、学習を通してわかりましたか", "人", "%"]];
q10.forEach((x) => s10.push([x.label, x.n, x.pct]));
s10.push([]);
s10.push(["事後 問12 学習の前と比べて、自分の考えや気持ちは変わりましたか", "人", "%"]);
q12.forEach((x) => s10.push([x.label, x.n, x.pct]));
add("事後_問10・12", s10, [60, 6, 8]);

const tc = [["設問", "テーマ", "件数", "割合(%)", "代表的な記述"]];
Object.values(F).forEach((f) => {
  f.cats.forEach((c) => tc.push([f.title, c.name, c.n, c.pct, c.reps.join("／")]));
  tc.push([f.title, "合計", f.total, 100]);
  tc.push([]);
});
add("テーマ別集計", tc, [34, 30, 6, 8, 120]);

const br = [["テーマ", "事前 疑問に挙げた(人)", "事前(%)", "事後 わかったことに挙げた(人)", "事後(%)"]];
bridge.forEach((b) => br.push([b.label, b.pre, b.prePct, b.post, b.postPct]));
br.push([]);
br.push(["※事前は問10（A〜C を「被害の様子・規模」にまとめた）、事後は問11。自由記述1件を1テーマに分類している。"]);
add("事前疑問→事後学び", br, [24, 20, 9, 26, 9]);

const sheetOf = (name, f) => {
  const a = [["No.", "テーマ", "代表例", "記述（表記を整えた文）", "原文"]];
  f.rows.forEach((r) => a.push([r.no, r.catName, r.rep ? "○" : "", r.text, r.orig]));
  add(name, a, [5, 28, 7, 80, 80]);
};
sheetOf("事前_問10", F.pre10);
sheetOf("事後_問11", F.post11);
sheetOf("事後_問13", F.post13);
sheetOf("事後_問14", F.post14);
sheetOf("事後_問15", F.post15);

X.writeFile(wb, path.join(__dirname, "震災学習アンケート整理.xlsx"));

// ---- 報告ページ
const tpl = fs.readFileSync(path.join(__dirname, "template.html"), "utf8");
const json = JSON.stringify(DATA).replace(/</g, "\\u003c");
fs.writeFileSync(path.join(__dirname, "報告ページ.html"), tpl.replace("/*DATA*/null", json));
console.log("OK", meta, bridge);

// ---- スライド（HTML）
const stpl = fs.readFileSync(path.join(__dirname, "slides-template.html"), "utf8");
fs.writeFileSync(path.join(__dirname, "スライド.html"), stpl.replace("/*DATA*/null", json));
