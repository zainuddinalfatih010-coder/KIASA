"""Draws the people, the first weeks, the bud and the calendar with lukis.html in local Chrome.

    python -X utf8 scripts/gambar/lukis.py [folder for previews] [numbers]
"""
import base64,io,json,pathlib,subprocess,sys,tempfile,time,urllib.request
import websocket
from PIL import Image
here=pathlib.Path(__file__).resolve().parent;out=here.parents[1]/'app/assets/hangat'
names={1:'ibu',2:'dimas',3:'anak_7thn',4:'anak_10thn',5:'minggu_00',6:'minggu_02',7:'minggu_03',8:'kuncup',9:'kalender'}
args=sys.argv[1:];preview=pathlib.Path(args.pop(0)) if args and not args[0].isdigit() else None
only=[int(x) for x in args] or list(names)
with tempfile.TemporaryDirectory(ignore_cleanup_errors=True) as prof:
    chrome=subprocess.Popen([r'C:\Program Files\Google\Chrome\Application\chrome.exe','--headless=new','--no-first-run','--use-angle=d3d11','--ignore-gpu-blocklist','--remote-debugging-port=0','--user-data-dir='+prof,(here/'lukis.html').as_uri()],stderr=subprocess.DEVNULL)
    try:
        port=pathlib.Path(prof)/'DevToolsActivePort'
        for _ in range(200):
            try:
                n=int(port.read_text().splitlines()[0]);page=next(t for t in json.load(urllib.request.urlopen(f'http://127.0.0.1:{n}/json/list',timeout=2)) if t['type']=='page');break
            except (OSError,ValueError,IndexError,StopIteration):time.sleep(.1)
        w=websocket.create_connection(page['webSocketDebuggerUrl'],suppress_origin=True,timeout=120);time.sleep(.5)
        for k in only:
            w.send(json.dumps({'id':k,'method':'Runtime.evaluate','params':{'expression':f'draw({k},{270 if preview else 540},{1 if preview else 2})','returnByValue':True}}))
            while (r:=json.loads(w.recv())).get('id')!=k:pass
            r=r['result']
            if 'exceptionDetails' in r:raise SystemExit(r['exceptionDetails']['exception'].get('description'))
            im=Image.open(io.BytesIO(base64.b64decode(r['result']['value'].split(',')[1]))).convert('RGBA')
            if preview:im.save(preview/(names[k]+'.png'));continue
            for scale,folder in((1,out),(2,out/'2.0x'),(3,out/'3.0x')):im.resize((180*scale,)*2,Image.LANCZOS).save(folder/(names[k]+'.webp'),quality=88,method=6)
    finally:chrome.kill();chrome.wait()
