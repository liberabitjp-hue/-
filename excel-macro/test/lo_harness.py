# LibreOffice上でVBA互換モードのモジュールを文書に入れて実行する試験用ハーネス（Excelそのものではない）
import subprocess, time, sys, os, uno
from com.sun.star.beans import PropertyValue
def pv(n,v):
    p=PropertyValue(); p.Name=n; p.Value=v; return p
def start():
    proc=subprocess.Popen(['soffice','--headless','--invisible','--norestore','--accept=socket,host=localhost,port=2002;urp;'],stdout=subprocess.DEVNULL,stderr=subprocess.DEVNULL)
    local=uno.getComponentContext()
    res=local.ServiceManager.createInstanceWithContext('com.sun.star.bridge.UnoUrlResolver',local)
    for _ in range(60):
        try:
            ctx=res.resolve('uno:socket,host=localhost,port=2002;urp;StarOffice.ComponentContext'); break
        except Exception: time.sleep(0.5)
    smgr=ctx.ServiceManager
    desk=smgr.createInstanceWithContext('com.sun.star.frame.Desktop',ctx)
    return proc,desk
def run(doc_path, code, macro, out_path=None):
    proc,desk=start()
    try:
        doc=desk.loadComponentFromURL(uno.systemPathToFileUrl(os.path.abspath(doc_path)),'_blank',0,(pv('Hidden',True),pv('MacroExecutionMode',4)))
        libs=doc.BasicLibraries
        if not libs.hasByName('Gen'): libs.createLibrary('Gen')
        lib=libs.getByName('Gen')
        if lib.hasByName('M'): lib.removeByName('M')
        lib.insertByName('M',code)
        sp=doc.getScriptProvider()
        s=sp.getScript('vnd.sun.star.script:Gen.M.%s?language=Basic&location=document'%macro)
        r=s.invoke((),(),())
        if out_path:
            flt='Calc MS Excel 2007 VBA XML' if out_path.endswith('.xlsm') else 'Calc MS Excel 2007 XML'
            doc.storeToURL(uno.systemPathToFileUrl(os.path.abspath(out_path)),(pv('FilterName',flt),))
        doc.close(True)
        return r
    finally:
        try: desk.terminate()
        except Exception: pass
        proc.wait(timeout=30)
if __name__=='__main__':
    code=open(sys.argv[2],encoding='utf-8').read()
    print(run(sys.argv[1],code,sys.argv[3],sys.argv[4] if len(sys.argv)>4 else None))
