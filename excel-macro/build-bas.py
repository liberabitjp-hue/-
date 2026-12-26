# GekkanAuto.bas（UTF-8で編集する元のファイル）から、Windows版Excelに取り込める形
# （シフトJIS＝CP932、改行CRLF）の dist/GekkanAuto.bas を作る。
#   python3 excel-macro/build-bas.py
import os
HERE = os.path.dirname(os.path.abspath(__file__))
src = open(os.path.join(HERE, 'GekkanAuto.bas'), encoding='utf-8').read().replace('\r\n', '\n')
os.makedirs(os.path.join(HERE, 'dist'), exist_ok=True)
out = os.path.join(HERE, 'dist', 'GekkanAuto.bas')
with open(out, 'wb') as f:
    f.write(src.replace('\n', '\r\n').encode('cp932'))
print(out, os.path.getsize(out), 'bytes')
