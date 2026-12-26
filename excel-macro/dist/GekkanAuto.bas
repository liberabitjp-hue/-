Attribute VB_Name = "GekkanAuto"
'==============================================================================
' 月案（月学習予定表）自動作成マクロ
'
' 使い方（くわしくは「使い方.md」）
'   1) 「設定シートを作る」を1回だけ実行し、設定シートを学級に合わせて直す（年1回）
'   2) 相手の学級（例: 5年1組）の月シートを、このブックにコピーする（シート名の例「1組_２月」）
'   3) 「自動作成_月入力」で作る月と相手のシート名を選び、「相手学級から読み込む」
'   4) 外国語の枠など、自分で決める枠を入力し、下校時刻と備考を確かめる
'   5) 「月案を自動作成」→ 月シートに初期案が入り、「自動作成_点検」に点検結果が出る
'   6) 手で直したら「点検だけする」
'
' 月シートの決まり: 日 d の教科行は 2d+2 行目、単元行は 2d+3 行目。
'   1～6校時の教科＝E・G・I・K・M・O列、進度＝その右の列（F・H・J・L・N・P）、備考＝Q列、下校時刻＝AL列。
' 月シートには値だけを書き込む（罫線・塗りなどの書式は変えない）。
'==============================================================================
Option Explicit

Private Const SH_SET As String = "自動作成_設定"
Private Const SH_IN As String = "自動作成_月入力"
Private Const SH_UNIT As String = "自動作成_単元表"
Private Const SH_CHK As String = "自動作成_点検"

Private Const MAXD As Integer = 31
Private Const MAXP As Integer = 6
Private Const MAXS As Integer = 40

' 試験用: True のときは確認のメッセージを出さない
Public gSilent As Boolean

' ---- 設定 ----
Private sName(1 To MAXS) As String      ' 教科名
Private sKind(1 To MAXS) As String      ' 担任 / 分科 / 交換 / 行事
Private sFixedText(1 To MAXS) As String ' 下段の決まり文句
Private sFree(1 To MAXS) As Boolean     ' 残りの枠に自由に置ける
Private sMulti(1 To MAXS) As Boolean    ' 同じ日に2時間以上置いてよい
Private sProg(1 To MAXS) As String      ' 単元 / 通し / なし
Private sTotal(1 To MAXS) As Integer    ' 通しで数えるときの分母
Private nSubj As Integer

Private gBase(1 To 5, 1 To MAXP) As String     ' 基本パターン（月～金 × 校時）
Private gFixed(1 To 5, 1 To MAXP) As String    ' 分科の固定枠
Private gTsukyu(1 To 5, 1 To MAXP) As String   ' 通級の枠
Private gPrefer(1 To 5, 1 To MAXP) As String   ' 優先する枠（特別教室など）
Private gForbid(1 To 5, 1 To MAXP) As String   ' 置かない教科（先生の都合など。,区切り）
Private gColors(1 To 3) As Long                ' 合わせる枠の色の見本
Private gAdjustSubj As String                  ' 時数の差を調整する教科
Private gKateiOk As String                     ' 相手がこの教科のとき家庭を置ける（,区切り）
Private gKateiText1 As String                  ' 家庭の下段（相手が図工）
Private gKateiText2 As String                  ' 家庭の下段（それ以外）
Private gCopyWords As String                   ' 相手の下段をそのまま写す語（,区切り）
Private gEventSubj As String                   ' 相手に合わせる行事の教科（,区切り）
Private gCopyKeep As String                    ' 相手の下段を写し、進度は続けて数える語（,区切り）
Private gNoOverlap As String                   ' 相手と同じ時間に置かない教科（先生・教室が重なる。,区切り）

' ---- 月のデータ ----
Private dPeriods(1 To MAXD) As Integer
Private dDow(1 To MAXD) As Integer           ' 1=月 … 5=金、0=その他
Private dDis(1 To MAXD) As String
Private dNote(1 To MAXD) As String
Private gTrip As String                       ' 担任の出張日（,区切り）

Private pSub(1 To MAXD, 1 To MAXP) As String   ' 相手の教科
Private pUnit(1 To MAXD, 1 To MAXP) As String  ' 相手の下段
Private pProg(1 To MAXD, 1 To MAXP) As String  ' 相手の進度
Private pAlign(1 To MAXD, 1 To MAXP) As Boolean ' 相手の合わせる色の枠

Private oSub(1 To MAXD, 1 To MAXP) As String   ' 自分の教科
Private oUnit(1 To MAXD, 1 To MAXP) As String
Private oProg(1 To MAXD, 1 To MAXP) As String
Private oOrigin(1 To MAXD, 1 To MAXP) As String ' 指定 / 行事 / 学年 / 交換 / 分科 / 自動

Private tgt(1 To MAXS) As Integer               ' 目標時数
Private gReport As Collection
Private curP As Integer                         ' FillPass で今埋めている校時

'==============================================================================
' 公開するマクロ
'==============================================================================

' 設定シート・月入力シート・単元表シートを作る（1回だけ）
Public Sub 設定シートを作る()
    Dim made As String
    If Not SheetExists(SH_SET) Then MakeSettingsSheet: made = made & "「" & SH_SET & "」"
    If Not SheetExists(SH_IN) Then MakeInputSheet: made = made & "「" & SH_IN & "」"
    If Not SheetExists(SH_UNIT) Then MakeUnitSheet: made = made & "「" & SH_UNIT & "」"
    If Not gSilent Then
        If made = "" Then
            MsgBox "設定シートはもうあります。作り直すときは、シートを削除してから実行してください。", vbInformation
        Else
            MsgBox made & " を作りました。設定シートを学級に合わせて直してください。", vbInformation
        End If
    End If
End Sub

' 相手学級の月シートから、授業日・時数・下校時刻・備考・時数を読み込む
Public Sub 相手学級から読み込む()
    Dim wsIn As Object, wsP As Object, d As Integer, p As Integer, n As Integer
    If Not ReadSettings() Then Exit Sub
    Set wsIn = ThisWorkbook.Worksheets(SH_IN)
    If Not SheetExists(CStr(wsIn.Range("B4").Value)) Then
        Msg "相手の学級のシート「" & wsIn.Range("B4").Value & "」がありません。相手の月シートをこのブックにコピーし、B4にその名前を入れてください。"
        Exit Sub
    End If
    Set wsP = ThisWorkbook.Worksheets(CStr(wsIn.Range("B4").Value))
    ReadPartner wsP
    For d = 1 To MAXD
        n = 0
        For p = 1 To MAXP
            If pSub(d, p) <> "" Then n = p
        Next p
        wsIn.Cells(7 + d, 1).Value = d
        wsIn.Cells(7 + d, 2).Value = DowChar(DowOfRow(wsP, d))
        If n > 0 Then
            wsIn.Cells(7 + d, 3).Value = n
            If Trim(CStr(wsP.Cells(2 * d + 2, 38).Text)) <> "" Then
                wsIn.Cells(7 + d, 4).Value = "'" & Trim(CStr(wsP.Cells(2 * d + 2, 38).Text))
            Else
                wsIn.Cells(7 + d, 4).Value = "'" & DefaultDismissal(DowOfRow(wsP, d), n)
            End If
            wsIn.Cells(7 + d, 5).Value = CStr(wsP.Cells(2 * d + 2, 17).Text)
        Else
            wsIn.Cells(7 + d, 3).Value = ""
            wsIn.Cells(7 + d, 4).Value = ""
            wsIn.Cells(7 + d, 5).Value = ""
        End If
    Next d
    ' 相手の時数（教科ごと）
    Dim i As Integer, cnt As Integer
    For i = 1 To nSubj
        cnt = 0
        For d = 1 To MAXD
            For p = 1 To MAXP
                If pSub(d, p) = sName(i) Then cnt = cnt + 1
            Next p
        Next d
        wsIn.Cells(7 + i, 15).Value = sName(i)
        wsIn.Cells(7 + i, 16).Value = cnt
    Next i
    Msg "相手の学級から読み込みました。下校時刻（短縮日など）と備考を確かめ、外国語の枠を入力してから「月案を自動作成」を実行してください。"
End Sub

' 月案の初期案を作り、月シートに書き込み、点検する
Public Sub 月案を自動作成()
    Dim wsIn As Object, wsOwn As Object, wsP As Object
    If Not ReadSettings() Then Exit Sub
    Set wsIn = ThisWorkbook.Worksheets(SH_IN)
    If Not CheckInputSheets(wsIn) Then Exit Sub
    Set wsOwn = ThisWorkbook.Worksheets(CStr(wsIn.Range("B3").Value))
    Set wsP = ThisWorkbook.Worksheets(CStr(wsIn.Range("B4").Value))
    ReadPartner wsP
    ReadMonthInput wsIn
    If HasContent(wsOwn) And Not gSilent Then
        If MsgBox("「" & wsOwn.Name & "」にはもう教科が入っています。消して書き直しますか？", vbYesNo + vbExclamation) <> vbYes Then Exit Sub
    End If
    Set gReport = New Collection
    ComputeTargets wsIn
    BuildPlan
    AssignUnits wsOwn
    WritePlan wsOwn
    RunChecks wsIn, "月案を自動作成"
    Msg "「" & wsOwn.Name & "」に初期案を書き込みました。点検結果は「" & SH_CHK & "」を見てください。"
End Sub

' 月シートを手で直したあとの点検
Public Sub 点検だけする()
    Dim wsIn As Object, wsOwn As Object, wsP As Object
    If Not ReadSettings() Then Exit Sub
    Set wsIn = ThisWorkbook.Worksheets(SH_IN)
    If Not CheckInputSheets(wsIn) Then Exit Sub
    Set wsOwn = ThisWorkbook.Worksheets(CStr(wsIn.Range("B3").Value))
    Set wsP = ThisWorkbook.Worksheets(CStr(wsIn.Range("B4").Value))
    ReadPartner wsP
    ReadMonthInput wsIn
    ReadOwn wsOwn
    Set gReport = New Collection
    ComputeTargets wsIn
    RunChecks wsIn, "点検だけする"
    Msg "点検しました。結果は「" & SH_CHK & "」を見てください。"
End Sub

'==============================================================================
' 設定の読み込み
'==============================================================================

Private Function ReadSettings() As Boolean
    Dim ws As Object, r As Integer, c As Integer, i As Integer
    If Not SheetExists(SH_SET) Or Not SheetExists(SH_IN) Or Not SheetExists(SH_UNIT) Then
        Msg "設定シートがありません。先に「設定シートを作る」を実行してください。"
        Exit Function
    End If
    Set ws = ThisWorkbook.Worksheets(SH_SET)
    For i = 1 To 3
        gColors(i) = -2
        If Not IsNoFill(ws.Cells(5, 1 + i).Interior.Color) Then gColors(i) = ws.Cells(5, 1 + i).Interior.Color
    Next i
    gAdjustSubj = Trim(CStr(ws.Range("B6").Value))
    gKateiOk = NormList(CStr(ws.Range("B7").Value))
    gKateiText1 = Trim(CStr(ws.Range("B8").Value))
    gKateiText2 = Trim(CStr(ws.Range("B9").Value))
    gCopyWords = NormList(CStr(ws.Range("B10").Value))
    gEventSubj = NormList(CStr(ws.Range("B11").Value))
    gNoOverlap = NormList(CStr(ws.Range("B12").Value))
    gCopyKeep = NormList(CStr(ws.Range("B13").Value))
    For r = 1 To 5
        For c = 1 To MAXP
            gBase(r, c) = Trim(CStr(ws.Cells(14 + r, 1 + c).Value))
            gFixed(r, c) = Trim(CStr(ws.Cells(22 + r, 1 + c).Value))
            gTsukyu(r, c) = Trim(CStr(ws.Cells(30 + r, 1 + c).Value))
            gPrefer(r, c) = Trim(CStr(ws.Cells(38 + r, 1 + c).Value))
            gForbid(r, c) = NormList(CStr(ws.Cells(54 + r, 1 + c).Value))
        Next c
    Next r
    nSubj = 0
    r = 15
    Do While Trim(CStr(ws.Cells(r, 9).Value)) <> "" And nSubj < MAXS
        nSubj = nSubj + 1
        sName(nSubj) = Trim(CStr(ws.Cells(r, 9).Value))
        sKind(nSubj) = Trim(CStr(ws.Cells(r, 10).Value))
        sFixedText(nSubj) = Trim(CStr(ws.Cells(r, 11).Value))
        sFree(nSubj) = (Trim(CStr(ws.Cells(r, 12).Value)) <> "")
        sMulti(nSubj) = (Trim(CStr(ws.Cells(r, 13).Value)) <> "")
        sProg(nSubj) = Trim(CStr(ws.Cells(r, 14).Value))
        If sProg(nSubj) = "" Then sProg(nSubj) = "なし"
        sTotal(nSubj) = Val(CStr(ws.Cells(r, 15).Value))
        r = r + 1
    Loop
    ReadSettings = True
End Function

Private Function CheckInputSheets(wsIn As Object) As Boolean
    If Trim(CStr(wsIn.Range("B3").Value)) = "" Or Not SheetExists(CStr(wsIn.Range("B3").Value)) Then
        Msg "「" & SH_IN & "」のB3に、作る月のシート名（例: ２月）を入れてください。"
        Exit Function
    End If
    If Trim(CStr(wsIn.Range("B4").Value)) = "" Or Not SheetExists(CStr(wsIn.Range("B4").Value)) Then
        Msg "「" & SH_IN & "」のB4に、相手の学級のシート名を入れてください（相手の月シートをこのブックにコピーしておく）。"
        Exit Function
    End If
    CheckInputSheets = True
End Function

Private Sub ReadPartner(wsP As Object)
    Dim d As Integer, p As Integer, col As Integer, clr As Long
    For d = 1 To MAXD
        For p = 1 To MAXP
            col = 3 + 2 * p
            pSub(d, p) = Trim(CStr(wsP.Cells(2 * d + 2, col).Value))
            pProg(d, p) = Trim(CStr(wsP.Cells(2 * d + 2, col + 1).Text))
            pUnit(d, p) = Trim(CStr(wsP.Cells(2 * d + 3, col).Value))
            clr = wsP.Cells(2 * d + 2, col).Interior.Color
            pAlign(d, p) = (pSub(d, p) <> "") And IsAlignColor(clr)
        Next p
    Next d
End Sub

Private Sub ReadMonthInput(wsIn As Object)
    Dim d As Integer
    For d = 1 To MAXD
        dPeriods(d) = Val(CStr(wsIn.Cells(7 + d, 3).Value))
        dDow(d) = DowOf(CStr(wsIn.Cells(7 + d, 2).Value))
        dDis(d) = Trim(CStr(wsIn.Cells(7 + d, 4).Text))
        dNote(d) = Trim(CStr(wsIn.Cells(7 + d, 5).Value))
    Next d
    gTrip = NormList(CStr(wsIn.Range("B5").Value))
End Sub

Private Sub ReadOwn(wsOwn As Object)
    Dim d As Integer, p As Integer, col As Integer
    For d = 1 To MAXD
        For p = 1 To MAXP
            col = 3 + 2 * p
            oSub(d, p) = Trim(CStr(wsOwn.Cells(2 * d + 2, col).Value))
            oProg(d, p) = Trim(CStr(wsOwn.Cells(2 * d + 2, col + 1).Text))
            oUnit(d, p) = Trim(CStr(wsOwn.Cells(2 * d + 3, col).Value))
            oOrigin(d, p) = ""
        Next p
    Next d
End Sub

' 目標時数: 月入力の上書き欄 → 無ければ相手の時数。外国語は自分の枠の数に合わせ、差を調整する教科で吸収する
Private Sub ComputeTargets(wsIn As Object)
    Dim i As Integer, d As Integer, p As Integer, cnt As Integer, ov As String
    Dim gaiP As Integer, gaiO As Integer, iGai As Integer, iAdj As Integer
    For i = 1 To nSubj
        cnt = 0
        For d = 1 To MAXD
            For p = 1 To MAXP
                If pSub(d, p) = sName(i) Then cnt = cnt + 1
            Next p
        Next d
        tgt(i) = cnt
    Next i
    iGai = SubjIndex("外国語")
    iAdj = SubjIndex(gAdjustSubj)
    If iGai > 0 Then
        gaiO = 0
        For d = 1 To MAXD
            For p = 1 To MAXP
                If FixedInput(wsIn, d, p) = "外国語" Then gaiO = gaiO + 1
            Next p
        Next d
        gaiP = tgt(iGai)
        If gaiO <> gaiP Then
            tgt(iGai) = gaiO
            If iAdj > 0 Then
                tgt(iAdj) = tgt(iAdj) + (gaiP - gaiO)
                Report "目標時数: 外国語は自分の枠が" & gaiO & "時間（相手は" & gaiP & "時間）。差を" & gAdjustSubj & "で調整した（" & gAdjustSubj & " " & tgt(iAdj) & "時間）"
            End If
        End If
    End If
    ' 上書き欄（Q列）
    For i = 1 To MAXS
        If Trim(CStr(wsIn.Cells(7 + i, 15).Value)) = "" Then Exit For
        ov = Trim(CStr(wsIn.Cells(7 + i, 17).Value))
        If ov <> "" Then
            d = SubjIndex(Trim(CStr(wsIn.Cells(7 + i, 15).Value)))
            If d > 0 Then tgt(d) = Val(ov)
        End If
    Next i
End Sub

'==============================================================================
' 配置（上の層ほど優先）
'==============================================================================

Private Sub BuildPlan()
    Dim wsIn As Object, d As Integer, p As Integer, s As String, i As Integer, need As Integer
    Set wsIn = ThisWorkbook.Worksheets(SH_IN)
    For d = 1 To MAXD
        For p = 1 To MAXP
            oSub(d, p) = "": oUnit(d, p) = "": oProg(d, p) = "": oOrigin(d, p) = ""
        Next p
    Next d

    ' 1) 自分で決める枠（外国語の枠・利用者指定）
    For d = 1 To MAXD
        For p = 1 To dPeriods(d)
            s = FixedInput(wsIn, d, p)
            If s <> "" Then oSub(d, p) = s: oOrigin(d, p) = "指定"
        Next p
    Next d
    ' 2) 相手の行事・児童会・クラブ、3) 相手の合わせる色の枠
    For d = 1 To MAXD
        For p = 1 To dPeriods(d)
            If oSub(d, p) = "" And pSub(d, p) <> "" Then
                If InList(pSub(d, p), gEventSubj) Then
                    oSub(d, p) = pSub(d, p): oOrigin(d, p) = "行事"
                ElseIf pAlign(d, p) Then
                    oSub(d, p) = pSub(d, p): oOrigin(d, p) = "学年"
                End If
            End If
        Next p
    Next d
    ' 4) 家庭（交換授業）: 相手が図工の枠を先に、足りなければ相手が分科の枠
    i = SubjIndex("家庭")
    If i > 0 Then
        need = tgt(i) - CountSubj("家庭")
        need = PlaceKatei(need, "図工")
        If need > 0 Then need = PlaceKatei(need, "")
        If need > 0 Then Report "家庭: あと" & need & "時間置けなかった（相手が図工・分科の枠が足りない）"
    End If
    ' 5) 分科の固定枠（理科・書写など）。目標に達するまで、時間の多い日から（短い日の枠は国語・算数などに残す）
    Dim nLen As Integer
    For nLen = MAXP To 1 Step -1
        For d = 1 To MAXD
            If dPeriods(d) = nLen And dDow(d) > 0 Then
                For p = 1 To dPeriods(d)
                    If oSub(d, p) = "" Then
                        s = gFixed(dDow(d), p)
                        If s <> "" Then
                            i = SubjIndex(s)
                            If i > 0 Then
                                If CountSubj(s) < tgt(i) And Not OnDay(d, s, 0) Then oSub(d, p) = s: oOrigin(d, p) = "分科"
                            End If
                        End If
                    End If
                Next p
            End If
        Next d
    Next nLen
    For i = 1 To nSubj
        If sKind(i) = "分科" Then
            need = tgt(i) - CountSubj(sName(i))
            If need > 0 Then Report sName(i) & ": 固定枠だけでは" & need & "時間足りない。担当の先生の空き時間に置いてください"
        End If
    Next i
    ' 6) 残りの枠（通級の枠 → 優先する枠 → そのほか、の順に埋める）
    For i = 1 To 5
        FillPass i
    Next i
    RepairSameDay
    For i = 1 To nSubj
        need = tgt(i) - CountSubj(sName(i))
        If need > 0 Then Report sName(i) & ": あと" & need & "時間置けなかった"
        If need < 0 Then Report sName(i) & ": 目標より" & (-need) & "時間多い（上の層で決まった枠）"
    Next i
End Sub

Private Function PlaceKatei(ByVal need As Integer, onlySubj As String) As Integer
    Dim d As Integer, p As Integer, ps As String
    For d = 1 To MAXD
        For p = 1 To dPeriods(d)
            If need <= 0 Then PlaceKatei = 0: Exit Function
            ps = pSub(d, p)
            If oSub(d, p) = "" And ps <> "" Then
                If (onlySubj <> "" And ps = onlySubj) Or (onlySubj = "" And ps <> "図工" And InList(ps, gKateiOk)) Then
                    oSub(d, p) = "家庭": oOrigin(d, p) = "交換"
                    need = need - 1
                End If
            End If
        Next p
    Next d
    PlaceKatei = need
End Function

' 残りの枠を埋める。pass 1=通級の枠、2=優先する枠（特別教室など）、3=基本パターンが使える枠、
'   4=相手の学級と同じ担任教科、5=残り（残りの時数が多い教科）
' 1～3で決めた枠は「同じ日に同じ教科」の解消で動かさない
Private Sub FillPass(pass As Integer)
    Dim d As Integer, p As Integer, w As Integer, s As String, i As Integer, k As Integer
    For k = 1 To MAXD
        d = DayOrder(k, pass = 2)
        w = dDow(d)
        For p = 1 To dPeriods(d)
            If oSub(d, p) = "" Then
                s = ""
                curP = p
                Select Case pass
                    Case 1: If w > 0 Then s = Fits(d, gTsukyu(w, p))
                    Case 2: If w > 0 Then s = Fits(d, gPrefer(w, p))
                    Case 3: If w > 0 Then s = Fits(d, gBase(w, p))
                    Case 4
                        If pSub(d, p) <> "" And Not InList(pSub(d, p), gNoOverlap) Then
                            i = SubjIndex(pSub(d, p))
                            If i > 0 Then
                                If sKind(i) = "担任" Then s = Fits(d, pSub(d, p))
                            End If
                        End If
                    Case 5: s = MostNeeded(d, p)
                End Select
                If s <> "" Then
                    oSub(d, p) = s
                    oOrigin(d, p) = Choose(pass, "通級", "優先", "基本", "相手", "自動")
                End If
            End If
        Next p
    Next k
End Sub

' k 番目に扱う日。longFirst のときは時間の多い日から（同じなら日付順）、そうでなければ日付順
Private Function DayOrder(k As Integer, longFirst As Boolean) As Integer
    Dim nLen As Integer, d As Integer, c As Integer
    If Not longFirst Then DayOrder = k: Exit Function
    For nLen = MAXP To 0 Step -1
        For d = 1 To MAXD
            If dPeriods(d) = nLen Then
                c = c + 1
                If c = k Then DayOrder = d: Exit Function
            End If
        Next d
    Next nLen
    DayOrder = k
End Function

' 教科 s をその日に置けるなら s を返す（残りの枠に置ける教科で、残りの時数があり、その日にまだ無い）
Private Function Fits(d As Integer, s As String) As String
    ' curP: 今埋めている校時（FillPass が設定する）
    Dim i As Integer
    If s = "" Then Exit Function
    i = SubjIndex(s)
    If i = 0 Then Exit Function
    If sFree(i) And Remaining(i) > 0 And (sMulti(i) Or Not OnDay(d, s, 0)) And Not Forbidden(d, curP, s) Then Fits = s
End Function

' 設定の「置かない枠」に入っている教科か
Private Function Forbidden(d As Integer, p As Integer, s As String) As Boolean
    If dDow(d) < 1 Or p < 1 Or s = "" Then Exit Function
    Forbidden = InList(s, gForbid(dDow(d), p))
End Function

Private Function MostNeeded(d As Integer, p As Integer) As String
    Dim i As Integer, best As Integer, bestNeed As Integer, nd As Integer
    For i = 1 To nSubj
        If sFree(i) Then
            nd = Remaining(i)
            If nd > bestNeed And (sMulti(i) Or Not OnDay(d, sName(i), 0)) And Not Forbidden(d, p, sName(i)) Then best = i: bestNeed = nd
        End If
    Next i
    If best = 0 Then
        ' どうしても置けないときは、その日に重なってもよいことにする（点検で知らせる）
        For i = 1 To nSubj
            If sFree(i) Then
                nd = Remaining(i)
                If nd > bestNeed And Not Forbidden(d, p, sName(i)) Then best = i: bestNeed = nd
            End If
        Next i
    End If
    If best > 0 Then MostNeeded = sName(best)
End Function

' tier 1: 残り・相手と同じ教科の枠だけ動かす。tier 2: 基本パターンの枠も動かす。
' tier 3: それでも直らないときは、通級・優先の枠も動かす（点検の「通級の枠」で知らせる）
Private Function Movable(d As Integer, p As Integer, tier As Integer) As Boolean
    Movable = (oOrigin(d, p) = "自動" Or oOrigin(d, p) = "相手")
    If tier >= 2 And oOrigin(d, p) = "基本" Then Movable = True
    If tier >= 3 And (oOrigin(d, p) = "通級" Or oOrigin(d, p) = "優先") Then Movable = True
End Function

' 同じ日に同じ教科が重なった枠を、別の日の動かせる枠と入れ替えて解消する
Private Sub RepairSameDay()
    RepairTier 1
    RepairTier 2
    RepairTier 3
End Sub

Private Sub RepairTier(tier As Integer)
    Dim d As Integer, p As Integer, d2 As Integer, p2 As Integer, s As String, s2 As String
    Dim guard As Integer, fixedOne As Boolean
    For guard = 1 To 200
        fixedOne = False
        For d = 1 To MAXD
            For p = 1 To dPeriods(d)
                s = oSub(d, p)
                If Movable(d, p, tier) And s <> "" Then
                    If Not MultiOk(s) And OnDay(d, s, p) Then
                        For d2 = 1 To MAXD
                            If d2 <> d Then
                                For p2 = 1 To dPeriods(d2)
                                    s2 = oSub(d2, p2)
                                    ' 図工など2時間続きでよい教科は、続きの枠を崩さないよう入れ替えの相手にしない
                                    If Movable(d2, p2, tier) And s2 <> s And s2 <> "" And Not MultiOk(s2) Then
                                        If Not OnDay(d2, s, 0) And (MultiOk(s2) Or Not OnDay(d, s2, p)) _
                                           And Not Forbidden(d, p, s2) And Not Forbidden(d2, p2, s) Then
                                            oSub(d, p) = s2: oSub(d2, p2) = s
                                            fixedOne = True
                                            Exit For
                                        End If
                                    End If
                                Next p2
                            End If
                            If fixedOne Then Exit For
                        Next d2
                        ' 2か所の入れ替えで直らないときは、3か所を順に回す
                        If Not fixedOne Then fixedOne = TryCycle(d, p, tier)
                    End If
                End If
                If fixedOne Then Exit For
            Next p
            If fixedOne Then Exit For
        Next d
        If Not fixedOne Then Exit For
    Next guard
End Sub

' 枠A（日d、教科s が重なっている）・枠B（日d2、教科t）・枠C（日d3、教科u）を A←u、B←s、C←t と回す
Private Function TryCycle(d As Integer, p As Integer, tier As Integer) As Boolean
    Dim s As String, t As String, u As String, d2 As Integer, q As Integer, d3 As Integer, r As Integer
    s = oSub(d, p)
    For d2 = 1 To MAXD
        If d2 <> d And Not OnDay(d2, s, 0) Then
            For q = 1 To dPeriods(d2)
                t = oSub(d2, q)
                If Movable(d2, q, tier) And t <> "" And t <> s And Not MultiOk(t) Then
                    For d3 = 1 To MAXD
                        If d3 <> d And d3 <> d2 And Not OnDay(d3, t, 0) Then
                            For r = 1 To dPeriods(d3)
                                u = oSub(d3, r)
                                If Movable(d3, r, tier) And u <> "" And u <> s And u <> t And Not MultiOk(u) Then
                                    If Not OnDay(d, u, p) And Not Forbidden(d, p, u) And Not Forbidden(d2, q, s) _
                                       And Not Forbidden(d3, r, t) Then
                                        oSub(d, p) = u: oSub(d2, q) = s: oSub(d3, r) = t
                                        TryCycle = True
                                        Exit Function
                                    End If
                                End If
                            Next r
                        End If
                    Next d3
                End If
            Next q
        End If
    Next d2
End Function

'==============================================================================
' 単元・進度
'==============================================================================

Private Sub AssignUnits(wsOwn As Object)
    Dim i As Integer, d As Integer, p As Integer, s As String
    Dim uName() As String, uHours() As Integer, nU As Integer
    Dim curRow As Integer, curN As Integer, cnt As Integer
    Dim w As String, k As Integer
    For i = 1 To nSubj
        s = sName(i)
        If sProg(i) = "なし" Then
            For d = 1 To MAXD
                For p = 1 To dPeriods(d)
                    If oSub(d, p) = s Then
                        If (oOrigin(d, p) = "学年" Or oOrigin(d, p) = "行事") And pUnit(d, p) <> "" Then
                            oUnit(d, p) = pUnit(d, p)     ' 相手と合わせる枠は、相手の下段のとおり
                        ElseIf s = "家庭" Then
                            If pSub(d, p) = "図工" Then oUnit(d, p) = gKateiText1 Else oUnit(d, p) = gKateiText2
                        Else
                            oUnit(d, p) = sFixedText(i)
                        End If
                    End If
                Next p
            Next d
        Else
            LoadUnits s, uName, uHours, nU
            StartPosition wsOwn, i, uName, uHours, nU, curRow, curN
            For d = 1 To MAXD
                For p = 1 To dPeriods(d)
                    If oSub(d, p) = s Then
                        w = CopyWordOf(pUnit(d, p))
                        If (oOrigin(d, p) = "学年" Or oOrigin(d, p) = "行事") And w <> "" Then
                            ' 相手の下段をそのまま写す（進度なし）。単元表に同じ名前の単元があれば、それを使ったことにする
                            oUnit(d, p) = pUnit(d, p)
                            For k = curRow To nU
                                If uName(k) = pUnit(d, p) Then
                                    RemoveUnit uName, uHours, nU, k
                                    Exit For
                                End If
                            Next k
                        ElseIf curRow > nU Then
                            oUnit(d, p) = ""
                            Report s & ": 単元表の単元が足りない（" & d & "日" & p & "校時）"
                        ElseIf sProg(i) = "通し" Then
                            curN = curN + 1
                            oUnit(d, p) = uName(curRow)
                            oProg(d, p) = curN & "/" & sTotal(i)
                            curRow = curRow + 1
                        ElseIf uHours(curRow) = 0 Then
                            oUnit(d, p) = uName(curRow)
                            curRow = curRow + 1: curN = 0
                        Else
                            curN = curN + 1
                            oUnit(d, p) = uName(curRow)
                            oProg(d, p) = curN & "/" & uHours(curRow)
                            If curN >= uHours(curRow) Then curRow = curRow + 1: curN = 0
                        End If
                        ' 下段は相手のとおりに書き、進度は続けて数える語（例: お米贈呈式）
                        If (oOrigin(d, p) = "学年" Or oOrigin(d, p) = "行事") And pUnit(d, p) <> "" And oProg(d, p) <> "" Then
                            If ListWordIn(pUnit(d, p), gCopyKeep) Then oUnit(d, p) = pUnit(d, p)
                        End If
                    End If
                Next p
            Next d
        End If
    Next i
End Sub

Private Function ListWordIn(t As String, lst As String) As Boolean
    Dim a() As String, i As Integer
    If lst = "" Or t = "" Then Exit Function
    a = Split(lst, ",")
    For i = 0 To UBound(a)
        If a(i) <> "" Then
            If InStr(t, a(i)) > 0 Then ListWordIn = True: Exit Function
        End If
    Next i
End Function

Private Function CopyWordOf(t As String) As String
    Dim a() As String, i As Integer
    If gCopyWords = "" Or t = "" Then Exit Function
    a = Split(gCopyWords, ",")
    For i = 0 To UBound(a)
        If a(i) <> "" Then
            If InStr(t, a(i)) > 0 Then CopyWordOf = a(i): Exit Function
        End If
    Next i
End Function

Private Sub RemoveUnit(uName() As String, uHours() As Integer, nU As Integer, k As Integer)
    Dim j As Integer
    For j = k To nU - 1
        uName(j) = uName(j + 1): uHours(j) = uHours(j + 1)
    Next j
    nU = nU - 1
End Sub

Private Sub LoadUnits(s As String, uName() As String, uHours() As Integer, nU As Integer)
    Dim ws As Object, r As Long, n As Integer
    Set ws = ThisWorkbook.Worksheets(SH_UNIT)
    n = 0
    r = 3
    Do While Trim(CStr(ws.Cells(r, 1).Value)) <> "" Or Trim(CStr(ws.Cells(r, 2).Value)) <> ""
        If Trim(CStr(ws.Cells(r, 1).Value)) = s Then n = n + 1
        r = r + 1
    Loop
    nU = n
    If n = 0 Then
        ReDim uName(1 To 1): ReDim uHours(1 To 1)
        Exit Sub
    End If
    ReDim uName(1 To n): ReDim uHours(1 To n)
    n = 0
    r = 3
    Do While Trim(CStr(ws.Cells(r, 1).Value)) <> "" Or Trim(CStr(ws.Cells(r, 2).Value)) <> ""
        If Trim(CStr(ws.Cells(r, 1).Value)) = s Then
            n = n + 1
            uName(n) = Trim(CStr(ws.Cells(r, 2).Value))
            uHours(n) = Val(CStr(ws.Cells(r, 3).Value))   ' 0（空欄）は進度を付けない1時間の単元
            If uHours(n) < 0 Then uHours(n) = 0
        End If
        r = r + 1
    Loop
End Sub

' 前の月までの月シートから、その教科の最後の単元・進度を探し、続きの位置を返す
Private Sub StartPosition(wsOwn As Object, si As Integer, uName() As String, uHours() As Integer, nU As Integer, _
                          curRow As Integer, curN As Integer)
    Dim prevName As String, lastUnit As String, lastProg As String, k As Integer, n As Integer, m As Integer
    Dim months As Variant, idx As Integer, j As Integer
    months = Array("４月", "５月", "６月", "７月", "８月", "９月", "10月", "11月", "12月", "１月", "２月", "３月")
    curRow = 1: curN = 0
    idx = -1
    For j = 0 To 11
        If months(j) = wsOwn.Name Then idx = j
    Next j
    For j = idx - 1 To 0 Step -1
        If SheetExists(CStr(months(j))) Then
            If LastProgress(ThisWorkbook.Worksheets(CStr(months(j))), sName(si), lastUnit, lastProg) Then
                prevName = CStr(months(j))
                Exit For
            End If
        End If
    Next j
    If prevName = "" Then
        Report sName(si) & ": 前の月の進度が見つからないため、単元表の最初から振った"
        Exit Sub
    End If
    n = Val(Split(lastProg & "/", "/")(0))
    m = Val(Split(lastProg & "/0", "/")(1))
    For k = 1 To nU
        If uName(k) = lastUnit Then
            If sProg(si) = "通し" Then
                curRow = k + 1: curN = n
            ElseIf n > 0 And n < m Then
                curRow = k: curN = n
            Else
                curRow = k + 1: curN = 0
            End If
            Exit Sub
        End If
    Next k
    ' 単元表に無い単元名で終わっている場合
    If sProg(si) = "通し" Then curN = n
    Report sName(si) & ": " & prevName & "の最後の単元「" & lastUnit & "」が単元表に無いため、単元表の最初から振った（進度を確かめてください）"
End Sub

Private Function LastProgress(ws As Object, s As String, lastUnit As String, lastProg As String) As Boolean
    Dim d As Integer, p As Integer, col As Integer, pr As String
    For d = MAXD To 1 Step -1
        For p = MAXP To 1 Step -1
            col = 3 + 2 * p
            If Trim(CStr(ws.Cells(2 * d + 2, col).Value)) = s Then
                pr = Trim(CStr(ws.Cells(2 * d + 2, col + 1).Text))
                If pr <> "" And InStr(pr, "/") > 0 Then
                    lastUnit = Trim(CStr(ws.Cells(2 * d + 3, col).Value))
                    lastProg = pr
                    LastProgress = True
                    Exit Function
                End If
            End If
        Next p
    Next d
End Function

'==============================================================================
' 書き込み
'==============================================================================

Private Function HasContent(ws As Object) As Boolean
    Dim d As Integer, p As Integer
    For d = 1 To MAXD
        For p = 1 To MAXP
            If Trim(CStr(ws.Cells(2 * d + 2, 3 + 2 * p).Value)) <> "" Then HasContent = True: Exit Function
        Next p
    Next d
End Function

Private Sub WritePlan(ws As Object)
    Dim d As Integer, p As Integer, col As Integer
    For d = 1 To MAXD
        For p = 1 To MAXP
            col = 3 + 2 * p
            SetText ws.Cells(2 * d + 2, col), oSub(d, p)
            SetText ws.Cells(2 * d + 2, col + 1), oProg(d, p)
            SetText ws.Cells(2 * d + 3, col), oUnit(d, p)
        Next p
        If dPeriods(d) > 0 Then
            SetText ws.Cells(2 * d + 2, 17), dNote(d)
            SetText ws.Cells(2 * d + 2, 38), dDis(d)
        End If
    Next d
End Sub

' 値だけを書く（書式は変えない）。文字列のまま入るよう、先頭に ' を付ける
Private Sub SetText(cell As Object, v As String)
    If v = "" Then
        If Trim(CStr(cell.Value)) <> "" Then cell.ClearContents
    Else
        cell.Value = "'" & v
    End If
End Sub

'==============================================================================
' 点検
'==============================================================================

Private Sub RunChecks(wsIn As Object, title As String)
    Dim i As Integer, d As Integer, p As Integer, s As String, cnt As Integer, n As Integer
    Dim lines As New Collection, ws As Object, r As Long, item As Variant, okAll As Boolean
    Dim ps As String

    lines.Add "■ 時数（目標と配置）"
    okAll = True
    For i = 1 To nSubj
        cnt = CountSubj(sName(i))
        If cnt <> 0 Or tgt(i) <> 0 Then
            lines.Add "   " & sName(i) & "  目標 " & tgt(i) & "  配置 " & cnt & IIf(cnt <> tgt(i), "  ★差 " & (cnt - tgt(i)), "")
            If cnt <> tgt(i) Then okAll = False
        End If
    Next i
    lines.Add "   → " & IIf(okAll, "すべて目標どおり", "★目標と違う教科がある")

    lines.Add "■ 同じ日に同じ教科（図工・家庭など、2時間以上よい教科と、行事・学年で合わせる枠は除く）"
    n = 0
    For d = 1 To MAXD
        For i = 1 To nSubj
            If Not sMulti(i) Then
                cnt = 0
                s = ""
                For p = 1 To MAXP
                    If oSub(d, p) = sName(i) And Not IsPartnerFixed(d, p) Then cnt = cnt + 1: s = s & p & "・"
                Next p
                If cnt >= 2 Then lines.Add "   ★" & d & "日 " & sName(i) & "が" & cnt & "時間（" & Left(s, Len(s) - 1) & "校時）": n = n + 1
            End If
        Next i
    Next d
    If n = 0 Then lines.Add "   なし"

    lines.Add "■ 分科（同じ分科の教科は1日1時間まで）"
    n = 0
    For d = 1 To MAXD
        For i = 1 To nSubj
            If sKind(i) = "分科" Then
                cnt = 0
                For p = 1 To MAXP
                    If oSub(d, p) = sName(i) Then cnt = cnt + 1
                Next p
                If cnt >= 2 Then lines.Add "   ★" & d & "日 " & sName(i) & "が" & cnt & "時間": n = n + 1
            End If
        Next i
    Next d
    If n = 0 Then lines.Add "   なし"

    lines.Add "■ 相手の学級との突き合わせ"
    n = 0
    For d = 1 To MAXD
        For p = 1 To MAXP
            ps = pSub(d, p): s = oSub(d, p)
            If ps <> "" And (pAlign(d, p) Or InList(ps, gEventSubj)) And s <> ps Then
                lines.Add "   ★" & d & "日" & p & "校時: 相手は " & ps & "（合わせる枠）、自分は " & IIf(s = "", "空き", s): n = n + 1
            End If
            If s <> "" And s = ps And Not pAlign(d, p) And Not InList(ps, gEventSubj) Then
                i = SubjIndex(s)
                If i > 0 Then
                    If sKind(i) = "分科" Or sKind(i) = "交換" Then
                        lines.Add "   ★" & d & "日" & p & "校時: 両方の学級が " & s & "（先生か教室が重なる）": n = n + 1
                    End If
                End If
            End If
            If s = "家庭" And Not pAlign(d, p) Then
                If Not InList(ps, gKateiOk) Then
                    lines.Add "   ★" & d & "日" & p & "校時: 家庭だが、相手は " & IIf(ps = "", "空き", ps) & "（相手の担任の手が空かない）": n = n + 1
                End If
            End If
            If d <= MAXD And s <> "" And s = ps And pAlign(d, p) Then
                If pUnit(d, p) <> "" And oUnit(d, p) <> "" And pUnit(d, p) <> oUnit(d, p) Then
                    lines.Add "   （参考）" & d & "日" & p & "校時 " & s & ": 下段が違う（相手「" & pUnit(d, p) & "」、自分「" & oUnit(d, p) & "」）"
                End If
            End If
        Next p
    Next d
    If n = 0 Then lines.Add "   重なり・ずれ なし"

    lines.Add "■ 置かない枠（設定）"
    n = 0
    For d = 1 To MAXD
        For p = 1 To MAXP
            If Forbidden(d, p, oSub(d, p)) Then lines.Add "   ★" & d & "日" & p & "校時: " & oSub(d, p) & "は置かない枠": n = n + 1
        Next p
    Next d
    If n = 0 Then lines.Add "   なし"

    lines.Add "■ 通級の枠"
    n = 0
    For d = 1 To MAXD
        If dDow(d) > 0 Then
            For p = 1 To dPeriods(d)
                s = gTsukyu(dDow(d), p)
                If s <> "" And oSub(d, p) <> s Then lines.Add "   " & d & "日" & p & "校時: " & IIf(oSub(d, p) = "", "空き", oSub(d, p)) & "（通級は" & s & "を想定）": n = n + 1
            Next p
        End If
    Next d
    If n = 0 Then lines.Add "   すべて想定どおり"

    If gTrip <> "" Then
        lines.Add "■ 担任の出張日（" & gTrip & "日）"
        n = 0
        For d = 1 To MAXD
            If InList(CStr(d), gTrip) Then
                For p = 1 To dPeriods(d)
                    s = oSub(d, p)
                    i = SubjIndex(s)
                    If i > 0 And s <> "" Then
                        If sKind(i) = "担任" And Not pAlign(d, p) Then
                            lines.Add "   ★" & d & "日" & p & "校時: " & s & "（担任の教科。補教か、相手の担任が受け持てる時間か確かめる）": n = n + 1
                        End If
                    End If
                Next p
            End If
        Next d
        If n = 0 Then lines.Add "   担任の教科なし"
    End If

    lines.Add "■ 空いている枠"
    n = 0
    For d = 1 To MAXD
        For p = 1 To dPeriods(d)
            If oSub(d, p) = "" Then lines.Add "   ★" & d & "日" & p & "校時が空いている": n = n + 1
        Next p
    Next d
    If n = 0 Then lines.Add "   なし"

    If Not gReport Is Nothing Then
        If gReport.Count > 0 Then
            lines.Add "■ 作成時のお知らせ（確かめてください）"
            For Each item In gReport
                lines.Add "   " & item
            Next item
        End If
    End If

    If Not SheetExists(SH_CHK) Then
        ThisWorkbook.Worksheets.Add After:=ThisWorkbook.Worksheets(ThisWorkbook.Worksheets.Count)
        ThisWorkbook.Worksheets(ThisWorkbook.Worksheets.Count).Name = SH_CHK
    End If
    Set ws = ThisWorkbook.Worksheets(SH_CHK)
    ws.Cells.ClearContents
    ws.Cells(1, 1).Value = "点検結果（" & title & "、" & CStr(wsIn.Range("B3").Value) & "、" & Year(Now) & "/" & Month(Now) & "/" & Day(Now) & " " & Hour(Now) & ":" & Right("0" & Minute(Now), 2) & "）"
    r = 3
    For Each item In lines
        ws.Cells(r, 1).Value = "'" & CStr(item)
        r = r + 1
    Next item
End Sub

Private Function IsPartnerFixed(d As Integer, p As Integer) As Boolean
    If pSub(d, p) = "" Then Exit Function
    If oSub(d, p) <> pSub(d, p) Then Exit Function
    IsPartnerFixed = pAlign(d, p) Or InList(pSub(d, p), gEventSubj)
End Function

'==============================================================================
' 小さな道具
'==============================================================================

Private Function FixedInput(wsIn As Object, d As Integer, p As Integer) As String
    Dim v As String
    v = Trim(CStr(wsIn.Cells(7 + d, 7 + p).Value))
    If v = "外" Or v = "○" Or v = "〇" Then v = "外国語"
    FixedInput = v
End Function

Private Function SubjIndex(s As String) As Integer
    Dim i As Integer
    For i = 1 To nSubj
        If sName(i) = s Then SubjIndex = i: Exit Function
    Next i
End Function

Private Function CountSubj(s As String) As Integer
    Dim d As Integer, p As Integer, n As Integer
    For d = 1 To MAXD
        For p = 1 To MAXP
            If oSub(d, p) = s Then n = n + 1
        Next p
    Next d
    CountSubj = n
End Function

Private Function Remaining(i As Integer) As Integer
    Remaining = tgt(i) - CountSubj(sName(i))
End Function

' その日に教科 s があるか（exceptP の校時は除く。0なら除かない）
Private Function OnDay(d As Integer, s As String, exceptP As Integer) As Boolean
    Dim p As Integer
    For p = 1 To MAXP
        If p <> exceptP And oSub(d, p) = s Then OnDay = True: Exit Function
    Next p
End Function

Private Function MultiOk(s As String) As Boolean
    Dim i As Integer
    i = SubjIndex(s)
    If i > 0 Then MultiOk = sMulti(i)
End Function

Private Function DowOf(t As String) As Integer
    Select Case Left(Trim(t), 1)
        Case "月", "M": DowOf = 1
        Case "火": DowOf = 2
        Case "水", "W": DowOf = 3
        Case "木": DowOf = 4
        Case "金", "F": DowOf = 5
        Case "T"
            If LCase(Left(Trim(t), 2)) = "tu" Then DowOf = 2 Else DowOf = 4
        Case Else: DowOf = 0
    End Select
End Function

' 月シートの日 d の行の曜日（1=月 … 5=金、土日は0）。B列の日付から計算し、無ければD列の文字で判断する
Private Function DowOfRow(ws As Object, d As Integer) As Integer
    Dim v As Variant, w As Integer
    v = ws.Cells(2 * d + 2, 2).Value
    If IsDate(v) Or (IsNumeric(v) And Not IsEmpty(v)) Then
        If Val(CStr(CDbl(v))) > 30000 Then
            w = Weekday(CDate(v), vbMonday)
            If w <= 5 Then DowOfRow = w
            Exit Function
        End If
    End If
    DowOfRow = DowOf(CStr(ws.Cells(2 * d + 2, 4).Text))
End Function

Private Function DowChar(w As Integer) As String
    If w >= 1 And w <= 5 Then DowChar = Mid("月火水木金", w, 1)
End Function

Private Function DefaultDismissal(w As Integer, n As Integer) As String
    Dim ws As Object
    If w < 1 Or w > 5 Or n < 4 Or n > 6 Then Exit Function
    Set ws = ThisWorkbook.Worksheets(SH_SET)
    DefaultDismissal = Trim(CStr(ws.Cells(46 + w, n - 2).Text))
End Function

Private Function IsNoFill(c As Long) As Boolean
    IsNoFill = (c = -1 Or c = 16777215 Or c = -4142)
End Function

Private Function IsAlignColor(c As Long) As Boolean
    Dim i As Integer
    If IsNoFill(c) Then Exit Function
    For i = 1 To 3
        If gColors(i) <> -2 And gColors(i) = c Then IsAlignColor = True: Exit Function
    Next i
End Function

' 「、」「，」や空白を「,」にそろえる
Private Function NormList(t As String) As String
    t = Replace(t, "、", ",")
    t = Replace(t, "，", ",")
    t = Replace(t, " ", "")
    t = Replace(t, "　", "")
    NormList = t
End Function

Private Function InList(s As String, lst As String) As Boolean
    If s = "" Or lst = "" Then Exit Function
    InList = (InStr("," & lst & ",", "," & s & ",") > 0)
End Function

Private Function SheetExists(nm As String) As Boolean
    Dim ws As Object
    For Each ws In ThisWorkbook.Worksheets
        If ws.Name = nm Then SheetExists = True: Exit Function
    Next ws
End Function

Private Sub Report(t As String)
    If gReport Is Nothing Then Set gReport = New Collection
    gReport.Add t
End Sub

Private Sub Msg(t As String)
    If gSilent Then
        Report "（メッセージ）" & t
    Else
        MsgBox t, vbInformation
    End If
End Sub

'==============================================================================
' 設定シート・月入力シート・単元表シートのひな形（5年2組の値を初期値として入れる）
'==============================================================================

Private Function NewSheet(nm As String) As Object
    ThisWorkbook.Worksheets.Add After:=ThisWorkbook.Worksheets(ThisWorkbook.Worksheets.Count)
    Set NewSheet = ThisWorkbook.Worksheets(ThisWorkbook.Worksheets.Count)
    NewSheet.Name = nm
End Function

Private Sub PutGrid(ws As Object, topRow As Integer, title As String, rowsText As Variant)
    Dim r As Integer, c As Integer, a() As String, days As Variant
    days = Array("月", "火", "水", "木", "金")
    ws.Cells(topRow, 1).Value = title
    For c = 1 To MAXP
        ws.Cells(topRow, 1 + c).Value = c & "校時"
    Next c
    For r = 0 To 4
        ws.Cells(topRow + 1 + r, 1).Value = days(r)
        a = Split(CStr(rowsText(r)), ",")
        For c = 0 To UBound(a)
            If c < MAXP Then ws.Cells(topRow + 1 + r, 2 + c).Value = a(c)
        Next c
    Next r
End Sub

Private Sub MakeSettingsSheet()
    Dim ws As Object, subj As Variant, r As Integer, a() As String, c As Integer
    Set ws = NewSheet(SH_SET)
    ws.Cells(1, 1).Value = "月案自動作成の設定（年度初めに1回。学級に合わせて直す）"
    ws.Cells(3, 1).Value = "自分の学級": ws.Cells(3, 2).Value = "5年2組"
    ws.Cells(4, 1).Value = "相手の学級": ws.Cells(4, 2).Value = "5年1組"
    ws.Cells(5, 1).Value = "合わせる枠の色（相手の表で学年で合わせる枠の色。B5～D5を同じ色で塗る）"
    ws.Cells(5, 2).Interior.Color = RGB(204, 204, 255)
    ws.Cells(6, 1).Value = "外国語の時数が相手と違うとき、差を調整する教科": ws.Cells(6, 2).Value = "算数"
    ws.Cells(7, 1).Value = "家庭（交換授業）を置ける、相手の教科": ws.Cells(7, 2).Value = "図工,外国語,理科,書写"
    ws.Cells(8, 1).Value = "家庭の下段（相手が図工のとき）": ws.Cells(8, 2).Value = "1組図工"
    ws.Cells(9, 1).Value = "家庭の下段（それ以外）": ws.Cells(9, 2).Value = "舞子先生の案による"
    ws.Cells(10, 1).Value = "相手の下段をそのまま写す語（進度なし）": ws.Cells(10, 2).Value = "鼓笛,けがの防止"
    ws.Cells(11, 1).Value = "相手に合わせる行事の教科": ws.Cells(11, 2).Value = "行事,児童会,クラブ"
    ws.Cells(12, 1).Value = "相手と同じ時間に置かない教科（先生・教室が重なる）": ws.Cells(12, 2).Value = "音楽,図工,家庭"
    ws.Cells(13, 1).Value = "相手の下段を写し、進度は続けて数える語": ws.Cells(13, 2).Value = "贈呈式"

    PutGrid ws, 14, "基本パターン", Array("図工,図工,国語,算数,学活,", "社会,国語,算数,理科,体育,総合", _
        "社会,理科,算数,算数,国語,総合", "理科,外国語,書写,音楽,体育,総合", "外国語,算数,家庭,家庭,道徳,")
    PutGrid ws, 22, "分科の固定枠（理科・書写など。外国語は月入力で）", Array(",,,,,", ",,,理科,,", ",理科,,,,", "理科,,書写,,,", ",,,,,")
    PutGrid ws, 30, "通級の枠（児童が抜ける校時に置きたい教科）", Array(",,,,算数,", ",国語,,,,", ",,算数,,国語,", ",,,,,", ",,,,,")
    PutGrid ws, 38, "優先する枠（特別教室の固定枠など）", Array(",,,音楽,,", ",,,,,", ",,,,,", ",,,音楽,,", ",,,,,")

    PutGrid ws, 54, "置かない枠（その校時に置けない教科。例: 金3は理科の先生が他学級の授業）", Array(",,,,,", ",,,,,", ",,,,,", ",,,,,", ",,理科,,,")

    ws.Cells(46, 1).Value = "下校時刻の初期値"
    ws.Cells(46, 2).Value = "4時間": ws.Cells(46, 3).Value = "5時間": ws.Cells(46, 4).Value = "6時間"
    a = Split("月,14:05,14:50,15:40;火,13:40,14:25,15:15;水,13:40,14:50,15:40;木,13:40,14:25,15:15;金,13:40,14:50,15:40", ";")
    For r = 0 To 4
        subj = Split(a(r), ",")
        For c = 0 To 3
            ws.Cells(47 + r, 1 + c).Value = "'" & subj(c)
        Next c
    Next r

    ws.Cells(14, 9).Value = "教科": ws.Cells(14, 10).Value = "区分": ws.Cells(14, 11).Value = "下段の決まり文句"
    ws.Cells(14, 12).Value = "残りの枠に置ける": ws.Cells(14, 13).Value = "同じ日に2時間以上よい"
    ws.Cells(14, 14).Value = "進度": ws.Cells(14, 15).Value = "通しの分母"
    ws.Cells(13, 9).Value = "教科の設定（区分: 担任・分科・交換・行事 ／ 進度: 単元＝単元ごとに n/単元時数、通し＝年間の通し番号、なし）"
    subj = Array("国語|担任||○||単元|", "書写|分科|大浦先生の案による|||なし|", "社会|担任||○||単元|", _
        "算数|担任||○||単元|", "理科|分科|佐藤（和）先生の案による|||なし|", "音楽|担任||○||単元|", _
        "図工|担任||○|○|単元|", "家庭|交換|||○|なし|", "体育|担任||○||単元|", "道徳|担任||○||通し|35", _
        "外国語|分科|渡部先生の案による|||なし|", "総合|担任||○||単元|", "学活|担任||○||通し|36", _
        "児童会|行事|委員会活動|||なし|", "クラブ|行事||||なし|", "行事|行事||||なし|")
    For r = 0 To UBound(subj)
        a = Split(CStr(subj(r)), "|")
        For c = 0 To 6
            If a(c) <> "" Then ws.Cells(15 + r, 9 + c).Value = a(c)
        Next c
    Next r
    ws.Columns(1).ColumnWidth = 44
End Sub

Private Sub MakeInputSheet()
    Dim ws As Object, d As Integer, p As Integer
    Set ws = NewSheet(SH_IN)
    ws.Cells(1, 1).Value = "月ごとの入力（毎月）"
    ws.Cells(3, 1).Value = "作る月（シート名）": ws.Cells(3, 2).Value = "２月"
    ws.Cells(4, 1).Value = "相手の学級のシート名（相手の月シートをコピーしておく）": ws.Cells(4, 2).Value = "1組_２月"
    ws.Cells(5, 1).Value = "担任の出張日（例: 5,19）"
    ws.Cells(7, 1).Value = "日": ws.Cells(7, 2).Value = "曜": ws.Cells(7, 3).Value = "時数"
    ws.Cells(7, 4).Value = "下校": ws.Cells(7, 5).Value = "備考"
    ws.Cells(6, 7).Value = "自分で決める枠（外国語は「外」、ほかは教科名）"
    ws.Cells(7, 7).Value = "日"
    For p = 1 To MAXP
        ws.Cells(7, 7 + p).Value = p & "校時"
    Next p
    For d = 1 To MAXD
        ws.Cells(7 + d, 1).Value = d
        ws.Cells(7 + d, 7).Value = d
    Next d
    ws.Cells(6, 15).Value = "目標時数（Q列に入れると上書き）"
    ws.Cells(7, 15).Value = "教科": ws.Cells(7, 16).Value = "相手の時数": ws.Cells(7, 17).Value = "目標（上書き）"
    ws.Columns(1).ColumnWidth = 22
    ws.Columns(5).ColumnWidth = 30
End Sub

Private Sub MakeUnitSheet()
    Dim ws As Object
    Set ws = NewSheet(SH_UNIT)
    ws.Cells(1, 1).Value = "単元表（年間指導計画の順に、教科・単元名・時数。時数が空欄の単元は進度を付けない。年度初めに1回）"
    ws.Cells(2, 1).Value = "教科": ws.Cells(2, 2).Value = "単元名": ws.Cells(2, 3).Value = "時数"
    ws.Columns(2).ColumnWidth = 40
End Sub
