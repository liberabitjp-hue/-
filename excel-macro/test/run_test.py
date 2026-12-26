# -*- coding: utf-8 -*-
"""GekkanAuto.bas を LibreOffice（VBA互換モード）で動かして試験する。

    python3 excel-macro/test/run_test.py 完成版.xlsm 出力.xlsx [単元表.tsv]
    MONTH=12 python3 excel-macro/test/run_test.py ...   （12月で試す）
    CHECKONLY=1 python3 excel-macro/test/run_test.py ...  （完成版の2組を「点検だけする」で点検する）

完成版（4月〜1月入り）のコピーに、5年1組の1月シート（tools/data/class1-1月.txt の書き起こし）を
「1組_１月」として作り、2組の「１月」を空にしてから、マクロで1月の初期案を作らせる。
Excel そのものではないので、最後の確認は Windows 版 Excel で行う。
"""
import os
import re
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.join(HERE, '..', '..')
sys.path.insert(0, HERE)
import lo_harness  # noqa: E402

# 試験用の単元表（12月の最後の単元から2月の初めまで。名前は完成版と同じ）
UNITS = [
    ('国語', 'あなたは、どう考える', 6), ('国語', '冬の朝', 1), ('国語', '好きな詩のよさを伝えよう', 2),
    ('国語', '言葉でスケッチ', 2), ('国語', '熟語の読み方', 2), ('国語', '漢字の広場⑤', 1),
    ('国語', '想像力のスイッチを入れよう', 6), ('国語', '複合語', 2), ('国語', '言葉を使い分けよう', 3),
    ('社会', '情報を生かす産業', 5), ('社会', '情報を生かすわたしたち', 2), ('社会', 'いかす', 1),
    ('社会', '導入（オリエンテーション）', 1), ('社会', '自然災害を防ぐ', 6),
    ('算数', '比べ方を考えよう(2)', 10), ('算数', '割合をグラフに表して調べよう', 9), ('算数', '変わり方を調べよう(2)', 4),
    ('音楽', 'にっぽんのうた みんなのうた', 2), ('音楽', '音楽のききどころ', 3), ('音楽', '思いをこめた表現', 3),
    ('図工', '地球まるごと たからばこ', 2), ('図工', 'あったらいい町　どんな町', 4),
    ('体育', 'マット運動', 6), ('体育', 'けがの防止（事故やけがの原因と防止２）', 0), ('体育', 'バスケットボール', 5),
    ('体育', 'けがの防止（交通事故の防止）', 0), ('体育', 'なわとび', 1),
    ('道徳', 'そういうものにわたしはなりたい――宮沢賢治', 1), ('道徳', '「折り紙大使」', 1), ('道徳', '正月料理', 1),
    ('道徳', '最後のおくり物', 1), ('道徳', 'くずれ落ちただんボール箱', 1),
    ('道徳', '感動したこと、それがぼくの作品――パブロ・ピカソ', 1), ('道徳', 'コースチャぼうやを救え', 1),
    ('総合', '本宮の米を全国に発信しよう', 42),
    ('学活', '学級会', 1), ('学活', '学級会（お米・学年）', 1), ('学活', '二学期の反省と冬休みの過ごし方', 1),
    ('学活', '３学期を迎えて', 1), ('学活', '気持ちよい言葉づかいとあいさつ', 1), ('学活', '学級会', 1),
    ('学活', '防災について考えよう', 1),
]
# 1組の表の下段（写す語の試験用）と備考（1組の表どおり）
P_UNIT = {(12, 5): 'けがの防止（事故やけがの原因と防止２）', (19, 5): 'けがの防止（交通事故の防止）',
          (27, 6): '鼓笛', (18, 5): 'お米贈呈式', (8, 1): '第3学期始業式'}
P_NOTE = {8: '【短】第3学期始業式', 13: '身体測定', 18: '児童会活動', 19: 'クラブ活動', 20: '【短】', 21: '【短】', 26: 'クラブ活動'}
GAIKOKUGO = [(14, 2), (15, 1), (20, 3), (21, 2), (22, 1), (27, 3), (29, 1)]
DISMISSAL = {8: '12:00', 20: '14:00', 21: '13:00'}   # 初期値と違う日（一覧表の5学年）

# 月ごとの試験データ: シート名、1組の書き起こし、外国語の枠、初期値と違う下校時刻、1組の下段、1組の備考
MONTH = {
    '1': dict(sheet='１月', data='class1-1月.txt', gai=GAIKOKUGO, dis=DISMISSAL, unit=P_UNIT, note=P_NOTE),
    '12': dict(sheet='12月', data='class1-12月.txt',
               gai=[(3, 2), (4, 1), (10, 2), (11, 1), (17, 2), (18, 1), (22, 1)],
               dis={1: '14:00', 11: '14:00', 23: '12:00'},
               unit={(4, 3): '2組家庭科', (4, 4): '2組家庭科', (18, 3): '2組家庭科', (18, 4): '2組家庭科'}, note={}),
}


def vb(s):
    return '"' + s.replace('"', '""') + '"'


def test_code(units=None, month='1'):
    units = units or UNITS
    M = MONTH[month]
    sh = M['sheet']
    rows = []
    for line in open(os.path.join(ROOT, 'tools', 'data', M['data']), encoding='utf-8'):
        line = line.strip()
        if not line or line.startswith('#'):
            continue
        a = line.split()
        rows.append((int(a[0]), a[1:]))
    L = ['Function TestJanuary() As String',
         '    Dim wsP As Object, wsO As Object, wsU As Object, wsI As Object, d As Integer, p As Integer, r As Integer',
         '    gSilent = True',
         '    Call SetupSheets',
         '    ThisWorkbook.Worksheets("%s").Copy After:=ThisWorkbook.Worksheets(ThisWorkbook.Worksheets.Count)',
         '    Set wsP = ThisWorkbook.Worksheets(ThisWorkbook.Worksheets.Count)',
         '    wsP.Name = "1組_%s"',
         '    Set wsO = ThisWorkbook.Worksheets("%s")',
         '    For d = 1 To 31',
         '        For p = 1 To 6',
         '            wsP.Cells(2 * d + 2, 3 + 2 * p).ClearContents: wsP.Cells(2 * d + 2, 4 + 2 * p).ClearContents',
         '            wsP.Cells(2 * d + 3, 3 + 2 * p).ClearContents',
         '            wsP.Cells(2 * d + 2, 3 + 2 * p).Interior.ColorIndex = -4142',
         '            wsO.Cells(2 * d + 2, 3 + 2 * p).ClearContents: wsO.Cells(2 * d + 2, 4 + 2 * p).ClearContents',
         '            wsO.Cells(2 * d + 3, 3 + 2 * p).ClearContents',
         '        Next p',
         '        wsP.Cells(2 * d + 2, 17).ClearContents: wsP.Cells(2 * d + 2, 38).ClearContents',
         '        wsO.Cells(2 * d + 2, 17).ClearContents: wsO.Cells(2 * d + 2, 38).ClearContents',
         '    Next d']
    L = [x.replace('%s', sh) for x in L]
    if os.environ.get('CHECKONLY'):   # 完成版の2組をそのまま点検する（2組の表は消さない）
        L = [x for x in L if 'wsO.Cells' not in x]
    for d, subs in rows:
        for p, s in enumerate(subs, 1):
            purple = s.endswith('*')
            s = s.rstrip('*')
            if s == '?':
                continue
            L.append('    wsP.Cells(%d, %d).Value = %s' % (2 * d + 2, 3 + 2 * p, vb(s)))
            if purple:
                L.append('    wsP.Cells(%d, %d).Interior.Color = RGB(204, 204, 255)' % (2 * d + 2, 3 + 2 * p))
    for (d, p), u in M['unit'].items():
        L.append('    wsP.Cells(%d, %d).Value = %s' % (2 * d + 3, 3 + 2 * p, vb(u)))
    for d, n in M['note'].items():
        L.append('    wsP.Cells(%d, 17).Value = %s' % (2 * d + 2, vb(n)))
    L.append('    Set wsU = ThisWorkbook.Worksheets("自動作成_単元表")')
    for i, (s, u, h) in enumerate(units):
        L.append('    wsU.Cells(%d, 1).Value = %s: wsU.Cells(%d, 2).Value = %s' % (3 + i, vb(s), 3 + i, vb(u)))
        if h:
            L.append('    wsU.Cells(%d, 3).Value = %d' % (3 + i, h))
    L += ['    Set wsI = ThisWorkbook.Worksheets("自動作成_月入力")',
          '    wsI.Range("B3").Value = "%s": wsI.Range("B4").Value = "1組_%s"' % (sh, sh),
          '    Call LoadPartner']
    for d, p in M['gai']:
        L.append('    wsI.Cells(%d, %d).Value = "外"' % (7 + d, 7 + p))
    for d, t in M['dis'].items():
        L.append('    wsI.Cells(%d, 4).Value = "\'%s"' % (7 + d, t))
    L += ['    Call ' + ('CheckOnly' if os.environ.get('CHECKONLY') else 'BuildMonth'),
          '    Dim out As String',
          '    r = 1',
          '    Do While r < 400',
          '        If CStr(ThisWorkbook.Worksheets("自動作成_点検").Cells(r, 1).Value) <> "" Then out = out & ThisWorkbook.Worksheets("自動作成_点検").Cells(r, 1).Value & Chr(10)',
          '        r = r + 1',
          '    Loop',
          '    TestJanuary = out',
          'End Function']
    return '\n'.join(L)


def macro_source(units=None, month='1'):
    src = open(os.path.join(HERE, '..', 'GekkanAuto.bas'), encoding='utf-8').read()
    src = re.sub(r'^Attribute .*\n', '', src, flags=re.M)
    # LibreOffice Basic は日本語の手続き名を受け付けないことがあるため、試験では英字の名前に置き換える
    for ja, en in [('設定シートを作る', 'SetupSheets'), ('相手学級から読み込む', 'LoadPartner'),
                   ('月案を自動作成', 'BuildMonth'), ('点検だけする', 'CheckOnly')]:
        src = src.replace('Public Sub %s()' % ja, 'Public Sub %s()' % en)
    return 'Option VBASupport 1\n' + src + '\n\n' + test_code(units, month) + '\n'


if __name__ == '__main__':
    book, out = sys.argv[1], sys.argv[2]
    units = None
    if len(sys.argv) > 3:   # make-unit-table.cjs の出力（タブ区切り）を使う
        units = []
        for line in open(sys.argv[3], encoding='utf-8'):
            a = line.rstrip('\n').split('\t')
            if len(a) >= 2:
                units.append((a[0], a[1], int(a[2]) if len(a) > 2 and a[2] else 0))
    res = lo_harness.run(book, macro_source(units, os.environ.get('MONTH', '1')), 'TestJanuary', out)
    print(res[0] if isinstance(res, tuple) else res)
