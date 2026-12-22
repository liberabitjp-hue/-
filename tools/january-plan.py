# -*- coding: utf-8 -*-
"""令和8年度1月（令和9年1月）「月学習予定表」（5年2組）の初期案を組み立てる作業用スクリプト。

12月と同じく、上の層ほど優先して枠を確定させる:
  1) 利用可能な日・校時        授業時数･下校予定時刻一覧表 1月（12/7版。22日の下校時刻修正済み）
  2) 行事枠                    同上の行事欄（8日①始業式、18日⑥児童会、19日⑥・26日⑥クラブ）
  3) 分科の確定枠              1月 学習予定表 外国語（渡部先生）の5-2（蛍光ペン）
  4) 学年で合わせる枠          5年1組の1月学習予定表の紫色のセル（体育7・総合5・学活2）
                               5-2の家庭科は1組担任の手が空く時間（15日・22日の1組図工）
  5) 分科の固定枠              理科 火4・水2・木1（28日①は利用者指示で算数にし8時間）、書写 木3
  6) 前月までの曜日・校時パターン
  7) 残りの枠の調整            時数を1組の表の数字に合わせる（理由つき）
1月の通級は利用者指示で12月改訂版の5-2の枠（月5算・火2国・水3算・水5国）を流用する。
スキー教室（1/29）は2/24に移動し、29日は通常日程（一覧表の留意点）。
"""

# --- 1) 利用可能な日・校時（5学年列） ---
DAYS = [
    (8, '金', 4),
    (12, '火', 6), (13, '水', 6), (14, '木', 6), (15, '金', 5),
    (18, '月', 6), (19, '火', 6), (20, '水', 5), (21, '木', 4), (22, '金', 5),
    (25, '月', 5), (26, '火', 6), (27, '水', 6), (28, '木', 6), (29, '金', 5),
]
AVAILABLE = 81   # 一覧表の1月 実施時数予定（5年）

# 下校予定時刻（5学年列）。月シートのAL列「下校時刻」へ書き込む
DISMISSAL = {
    8: '12:00', 12: '15:15', 13: '15:40', 14: '15:15', 15: '14:50',
    18: '15:40', 19: '15:15', 20: '14:00', 21: '13:00', 22: '14:50',
    25: '14:50', 26: '15:15', 27: '15:40', 28: '15:15', 29: '14:50',
}

# --- 2) 行事枠 ---
EVENTS = {
    (8, 1): ('行事', '第3学期始業式'),      # 1組の表も①
    (18, 6): ('児童会', '委員会活動'),      # 児童会活動日（1組も⑥）
    (19, 6): ('クラブ', ''),                # クラブ活動（上：ク1）
    (26, 6): ('クラブ', ''),                # クラブ活動（上：ク1）
}

# --- 利用者指定の枠 ---
# 2026年12月、完成版の受領後に利用者指示: 28日①の理科を算数に（理科9→8、算数11→12）
USER_FIXED = {(28, 1): '算数'}
HOKYO = set()

# --- 3) 分科の確定枠（外国語・渡部先生の1月予定表で5-2に蛍光ペンの枠。7時間） ---
BUNKA_FIXED = {
    (14, 2): '外国語', (15, 1): '外国語', (20, 3): '外国語', (21, 2): '外国語',
    (22, 1): '外国語', (27, 3): '外国語', (29, 1): '外国語',
}

# --- 4) 学年で合わせる枠（5年1組の紫色のセル） ---
GRADE_ALIGN = {
    # 体育（7）。19日⑤は1組「けがの防止」（利用者の赤丸）
    (12, 5): '体育', (14, 5): '体育', (18, 3): '体育', (19, 5): '体育',
    (25, 3): '体育', (26, 5): '体育', (28, 5): '体育',
    # 総合（5）: 18日⑤お米贈呈式、27日⑥鼓笛（利用者の赤丸）
    (13, 6): '総合', (15, 5): '総合', (18, 5): '総合', (27, 6): '総合', (29, 3): '総合',
    # 学活（2）
    (14, 6): '学活', (28, 6): '学活',
}
PRESENTATION_DAY = {}

# 5-2の家庭科（1組担任が受け持つ）。下段に書く内容
KATEI = {
    (15, 3): '1組図工', (15, 4): '1組図工',
    (22, 3): '1組図工', (22, 4): '1組図工',
}
KATEI_ALIGN = set()

# 総合の下段と、本宮の米の系列の進度を数えるか
SOGO = {
    (13, 6): ('本宮の米を全国に発信しよう', True),
    (15, 5): ('本宮の米を全国に発信しよう', True),
    (18, 5): ('お米贈呈式', True),             # 1組の表の下段も「お米贈呈式」
    (27, 6): ('鼓笛', False),                  # 鼓笛は進度なし（1組の表は30/42）
    (29, 3): ('本宮の米を全国に発信しよう', True),
}
KOME_START, KOME_TOTAL = 27, 42      # 12月末で26/42

# --- 5) 分科の振替（1月はなし。理科は火4・水2・木1の固定枠で9時間） ---
RIKA_MOVE = set()
NO_BASE = set()

# --- 6) 曜日・校時の基本パターン（9～12月と同じ） ---
BASE = {
    '月': ['図工', '図工', '国語', '算数', '学活', None],
    '火': ['社会', '国語', '算数', '理科', '体育', '総合'],
    '水': ['社会', '理科', '算数', '算数', '国語', '総合'],
    '木': ['理科', '外国語', '書写', '音楽', '体育', '総合'],
    '金': ['外国語', '算数', '家庭', '家庭', '道徳', None],
}

# --- 7) 残りの枠の調整 ---
ADJUST = {
    (8, 2):  ('学活', '3学期を迎えて（1組も②学活）'),
    (8, 3):  ('国語', '始業式の日（4時間）。言葉でスケッチ2/2（1組も③国語）'),
    (8, 4):  ('算数', '始業式の日（4時間）。比べ方(2)の残り（1組も④算数）'),
    (12, 6): ('音楽', '総合は1組と合わせる5時間のみ。火曜は国語・算数・社会が入っているため。音楽室の火6は空き（利用者確認）'),
    (13, 4): ('道徳', '③が通級の算数のため④に算数を置かない。金5は15日が総合（学年）のため'),
    (18, 4): ('音楽', '音楽室の月4。③が学年の体育、⑤が学年の総合'),
    (21, 3): ('国語', '短縮日（4時間）。書写は2時間のため14日・28日の木3'),
    (21, 4): ('算数', '短縮日（4時間）'),
    (25, 4): ('国語', '③が学年の体育。音楽は4時間（12日・14日・18日・28日）'),
    (25, 5): ('算数', '通級の算数枠（月5）'),
    (28, 2): ('国語', '外国語は5-1の枠（5-2は28日なし）'),
    (29, 2): ('社会', '③が学年の総合。算数は11時間のため'),
    (29, 4): ('国語', '金3・4は1組が総合・算数で家庭を置けない'),
}

# 1組の表の「計画」欄に合わせる。ただし外国語は渡部先生の予定表で5-2が7時間（1組は8時間）
# のため、合計81を保つよう算数を1組の10から11にした。
# さらに利用者指示で28日①の理科を算数にし、理科8・算数12（予定表と同じ数）
# （完成版の予定表との過不足: 外国語+1、行事（時）−2、合計81（予定82））
TARGET = {
    '国語': 11, '書写': 2, '社会': 7, '算数': 12, '理科': 8, '音楽': 4,
    '図工': 4, '家庭': 4, '体育': 7, '道徳': 3, '外国語': 7, '総合': 5,
    '学活': 3, '児童会': 1, 'クラブ': 2, '行事': 1,
}

UPPER_LAYER_SUBJECTS = ('外国語', '家庭', '総合', '体育')


def build():
    """(日, 校時) -> (教科, 由来) の割当てを返す。"""
    slots = {}
    for day, dow, periods in DAYS:
        for p in range(1, periods + 1):
            k = (day, p)
            if k in EVENTS:
                slots[k] = (EVENTS[k][0], '行事')
            elif k in USER_FIXED:
                slots[k] = (USER_FIXED[k], '利用者指定')
            elif k in BUNKA_FIXED:
                slots[k] = (BUNKA_FIXED[k], '分科確定')
            elif k in GRADE_ALIGN:
                slots[k] = (GRADE_ALIGN[k], '学年合わせ')
            elif k in PRESENTATION_DAY:
                slots[k] = (PRESENTATION_DAY[k], '学年合わせ')
            elif k in KATEI:
                slots[k] = ('家庭', '学年合わせ' if k in KATEI_ALIGN else '交換授業')
            elif k in RIKA_MOVE:
                slots[k] = ('理科', '分科振替')
            elif k in ADJUST:
                slots[k] = (ADJUST[k][0], '調整')
            elif k in NO_BASE:
                raise AssertionError('%d日%d校時は基本パターンを使えない。調整表で埋めること' % k)
            else:
                sub = BASE[dow][p - 1]
                if sub is None or sub in UPPER_LAYER_SUBJECTS:
                    raise AssertionError(
                        '%d日%d校時: 基本パターン(%s)は使えない。調整表で埋めること' % (day, p, sub))
                slots[k] = (sub, '分科' if sub in ('理科', '書写') else '前月パターン')
    return slots


def tally(slots):
    counts = {}
    for sub, _ in slots.values():
        counts[sub] = counts.get(sub, 0) + 1
    return counts


# =====================================================================
# 単元名・進度（年間指導計画の1月配当 + 12月の確定版の進度の続き）
# =====================================================================

def seq(unit, start, total, n):
    return [(unit, '%d/%d' % (start + i, total)) for i in range(n)]


def fixed(unit, n):
    return [(unit, '')] * n


UNITS = {
    # 12月は「言葉でスケッチ」1/2まで。年間計画の1月配当（繰越1+2+1+6+複合語1）どおり。1組と同じ順
    '国語': (seq('言葉でスケッチ', 2, 2, 1)
           + seq('熟語の読み方', 1, 2, 2)
           + seq('漢字の広場⑤', 1, 1, 1)
           + seq('想像力のスイッチを入れよう', 1, 6, 6)
           + seq('複合語', 1, 2, 1)),
    '書写': fixed('大浦先生の案による', 2),
    # 12月は「情報を生かす産業」5/5まで（1組より1時間先行）。年間計画の1月配当7時間より1時間先行
    '社会': (seq('情報を生かすわたしたち', 1, 2, 2)
           + seq('いかす', 1, 1, 1)
           + seq('導入（オリエンテーション）', 1, 1, 1)
           + seq('自然災害を防ぐ', 1, 6, 3)),
    # 12月は「比べ方(2)」8/10まで
    # 28日①（利用者指示で理科→算数）は、年間計画で次の単元「変わり方を調べよう(2)」（2月配当4時間）の1/4
    '算数': (seq('比べ方を考えよう(2)', 9, 10, 2)
           + seq('割合をグラフに表して調べよう', 1, 9, 9)
           + seq('変わり方を調べよう(2)', 1, 4, 1)),
    '理科': fixed('佐藤（和）先生の案による', 8),
    '音楽': (seq('音楽のききどころ', 1, 3, 3)
           + seq('思いをこめた表現', 1, 3, 1)),
    # 選択題材は利用者指示で「あったらいい町　どんな町」（「学校おすすめガイド」との選択）
    '図工': seq('あったらいい町　どんな町', 1, 4, 4),
    # 12月でマット運動6/6まで（1組より2時間先行）。保健は UNIT_AT で別に指定
    '体育': seq('バスケットボール', 1, 5, 5),
    # 12月は「最後のおくり物」を扱わず「折り紙大使」25/35・「正月料理」26/35
    '道徳': [('最後のおくり物', '27/35'), ('くずれ落ちただんボール箱', '28/35'),
             ('感動したこと、それがぼくの作品――パブロ・ピカソ', '29/35')],
    '外国語': fixed('渡部先生の案による', 7),
    '学活': [('３学期を迎えて', '28/36'), ('気持ちよい言葉づかいとあいさつ', '29/36'),
             ('学級会', '30/36')],
}

# 特定の枠に決まった単元（キューより優先）
UNIT_AT = {
    # 保健。12月に入れられなかった「防止２」を、1組がマット運動の12日⑤に
    (12, 5): ('けがの防止（事故やけがの原因と防止２）', ''),
    # 1組も⑤体育「けがの防止」（利用者の赤丸）。年間計画の1月配当
    (19, 5): ('けがの防止（交通事故の防止）', ''),
}

EVENT_UNITS = {k: (v[1], '') for k, v in EVENTS.items()}

# 備考は利用者の完成版（R8月案５年２組.xlsm）どおり。5年2組の学級に関わることだけを短く書く
NOTES = {
    8: '【短】始業式',
    13: '身体測定',
    18: '児童会活動日⑥ 、お米贈呈式',
    19: 'クラブ活動⑥',
    20: '【短】',
    21: '【短】',
    26: 'クラブ活動⑥',
}


def assign_units(slots):
    """(日, 校時) -> (教科, 単元名, 進度, 由来)"""
    queues = {k: list(v) for k, v in UNITS.items()}
    kome = iter(range(KOME_START, KOME_TOTAL + 1))
    out = {}
    for k in sorted(slots):
        sub, origin = slots[k]
        if k in EVENT_UNITS:
            unit, prog = EVENT_UNITS[k]
        elif k in UNIT_AT:
            unit, prog = UNIT_AT[k]
        elif sub == '総合':
            unit, counts = SOGO[k]
            prog = ('%d/%d' % (next(kome), KOME_TOTAL)) if counts else ''
        elif sub == '家庭':
            unit, prog = KATEI[k], ''
        else:
            q = queues.get(sub)
            if not q:
                raise AssertionError('%s の単元が足りません（%d日%d校時）' % (sub, k[0], k[1]))
            unit, prog = q.pop(0)
        out[k] = (sub, unit, prog, origin)
    left = {k: len(v) for k, v in queues.items() if v}
    if left:
        raise AssertionError('割り当てきれなかった単元があります: %s' % left)
    return out


# 1月は利用者指示で12月改訂版の枠を流用する
TSUKYU = {('月', 5): '算数', ('火', 2): '国語', ('水', 3): '算数', ('水', 5): '国語'}

# 担任が出張の日。2組担任の教科（音楽・道徳など）は置けない。置けるのは分科（外国語・理科・書写）、
# 学年合同の枠、1組が分科の時間に1組担任が受け持つ授業だけ
TRIP_DAYS = set()
# 1組が分科（外国語・理科・書写）の時間 = 1組担任が2組を受け持てる時間（1組の1月学習予定表）
CLASS1_BUNKA = set()
TEACHER_FREE_OK = ('外国語', '理科', '書写')


BUNKA_SUBJECTS = ('外国語', '理科', '書写')


def check_bunka_runs(slots):
    """分科（外国語・理科・書写）の点検（利用者指示）。
    同じ分科の教科は1日1時間まで（理科②理科③も、理科①理科④も不可）。
    教科が違えば続けてよい（理科①外国語②は可）。
    """
    per_day = {}
    for (d, p), (s, _) in sorted(slots.items()):
        if s in ('外国語', '理科', '書写'):
            per_day.setdefault((d, s), []).append(p)
    return ['%d日 %sが%d時間（%s校時）' % (d, s, len(ps), '・'.join(map(str, ps)))
            for (d, s), ps in sorted(per_day.items()) if len(ps) > 1]


SAME_DAY_EXEMPT = ('図工', '家庭')     # 利用者指示: 図工・家庭は同日に重なってよい
SAME_DAY_FIXED = ('行事', '学年合わせ')  # 行事・1組と合わせる枠は動かせないため点検から外す


def check_same_day(slots):
    """同じ日に同じ教科が2時間以上入っている日を返す（図工・家庭、行事・学年合わせの枠は除く）。"""
    per = {}
    for (d, p), (s, o) in sorted(slots.items()):
        if s in SAME_DAY_EXEMPT or o in SAME_DAY_FIXED:
            continue
        per.setdefault((d, s), []).append(p)
    return ['%d日 %sが%d時間（%s校時）' % (d, s, len(ps), '・'.join(map(str, ps)))
            for (d, s), ps in sorted(per.items()) if len(ps) > 1]


def check_trip(plan):
    ng = []
    for (day, period), (sub, _u, _p, origin) in sorted(plan.items()):
        if day not in TRIP_DAYS or sub in TEACHER_FREE_OK or origin == '学年合わせ':
            continue
        if (day, period) in CLASS1_BUNKA or (day, period) in HOKYO:
            continue
        ng.append('%d日%d校時: %s（担任出張の日に担任の教科）' % (day, period, sub))
    return ng


def check_tsukyu(plan):
    ng = []
    for day, w, n in DAYS:
        for (tw, tp), want in TSUKYU.items():
            if tw != w or tp > n:
                continue
            sub, _u, _p, origin = plan[(day, tp)]
            if sub != want:
                ng.append('%d日(%s)%d校時: %s［%s］（通級は%sを想定）' % (day, w, tp, sub, origin, want))
    return ng


def main():
    slots = build()
    counts = tally(slots)
    print('総コマ数 = %d （実施できる時数 %d）\n' % (len(slots), AVAILABLE))
    print('教科     目標  配置  差')
    ok = True
    for sub in TARGET:
        got = counts.get(sub, 0)
        ok &= got == TARGET[sub]
        print('%-6s %4d %5d %4s' % (sub, TARGET[sub], got, got - TARGET[sub] or '0'))
    extra = set(counts) - set(TARGET)
    if extra:
        ok = False
        print('目標にない教科:', extra)
    print('\n判定:', '1組の表の数字と一致' if ok else '不一致あり')

    plan = assign_units(slots)
    print('\n===== 令和9年1月　月学習予定表（5年2組）初期案 =====')
    for day, w, periods in DAYS:
        print('\n%2d日(%s)  %d時間   %s' % (day, w, periods, NOTES.get(day, '')))
        for p in range(1, periods + 1):
            sub, unit, prog, origin = plan[(day, p)]
            print('   %d校時  %-4s %-7s %-26s [%s]' % (p, sub, prog or '', unit, origin))
    same = check_same_day(slots)
    print('\n--- 同じ日に同じ教科（図工・家庭を除く）の点検 ---')
    print('\n'.join('   ' + x for x in same) if same else '   なし')
    runs = check_bunka_runs(slots)
    print('\n--- 分科の点検（同じ教科は1日1時間まで） ---')
    print('\n'.join('   ' + x for x in runs) if runs else '   なし')
    trip = check_trip(plan)
    print('\n--- 担任出張の日（%s）の点検 ---' % ('・'.join(map(str, sorted(TRIP_DAYS))) + '日' if TRIP_DAYS else 'なし'))
    print('\n'.join('   ' + x for x in trip) if trip else '   担任の教科なし（補教の枠を除く）')
    print('   補教の枠: ' + '、'.join('%d日%d校時 %s' % (k[0], k[1], plan[k][0]) for k in sorted(HOKYO)))
    banned = [k for k in plan if k[0] in TRIP_DAYS and plan[k][0] in ('音楽', '道徳')]
    print('   音楽・道徳: ' + ('あり %s' % banned if banned else 'なし'))
    ng = check_tsukyu(plan)
    print('\n--- 通級（12月改訂版を流用: 月5算数・火2国語・水3算数・水5国語）の点検 ---')
    print('\n'.join('   ' + x for x in ng) if ng else '   すべて想定どおり')


if __name__ == '__main__':
    main()
