# -*- coding: utf-8 -*-
"""書き出したxlsmが、元のブックから書き込んだ月シート以外変わっていないかを確かめる。

    python3 tools/compare-template.py [--base 元のブック.xlsm] 出力.xlsm

--base を省くと app/test-fixtures/output-template.xlsm と比べる。write-plan.py に --base を渡したときは同じものを渡す。
"""
import os
import sys
import zipfile

SRC = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'app', 'test-fixtures',
                   'output-template.xlsm')


def main(out, src=SRC):
    a, b = zipfile.ZipFile(src), zipfile.ZipFile(out)
    names_a, names_b = set(a.namelist()), set(b.namelist())
    if names_a != names_b:
        print('パートの増減:', sorted(names_a ^ names_b))
        return 1
    changed = [n for n in a.namelist() if a.read(n) != b.read(n)]
    print('元のブックから変わったパート:', changed)
    vba = a.read('xl/vbaProject.bin') == b.read('xl/vbaProject.bin')
    print('VBAマクロ:', '元のまま' if vba else '★変わっている')
    return 0 if vba else 1


if __name__ == '__main__':
    args = sys.argv[1:]
    base = SRC
    if args[:1] == ['--base'] and len(args) == 3:
        base, args = args[1], args[2:]
    if len(args) != 1:
        raise SystemExit(__doc__)
    sys.exit(main(args[0], base))
