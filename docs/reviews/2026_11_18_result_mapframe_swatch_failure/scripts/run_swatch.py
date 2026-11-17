from pathlib import Path
import argparse, hashlib, json, os, subprocess, sys, tarfile, time, uuid
from PIL import Image
import numpy as np

HERE=Path(__file__).resolve().parent
ROOT=HERE.parents[2]
ENGINE='D:/software/Godot_v4.7.2-stable_win64/Godot_v4.7.2-stable_win64_console.exe'
PREFIX='ui/run_end/reference_result/frame_candidate'
parser=argparse.ArgumentParser()
parser.add_argument('--released-window',action='store_true')
parser.add_argument('--freeze',default='HEAD')
args=parser.parse_args()
if not args.released_window:
    print('PLAN ONLY: freeze isolated source; lint/import/inspect; rendered swatch; pixel audit; stop on any failure.')
    raise SystemExit(0)
freeze=subprocess.check_output(['git','rev-parse',args.freeze],cwd=ROOT,text=True).strip()
RUN=HERE/('runtime_'+uuid.uuid4().hex[:8]);SRC=RUN/'source';SRC.mkdir(parents=True)
report={'status':'preparing','freeze':freeze,'source':str(SRC),'steps':[],
        'thresholds':{'opaque_rgb_max_delta':0,'rgba_max_delta':1,'filter_max_delta':1},
        'scope':'Swatch only; no production edits, full-screen comparisons or natural play'}
def persist():
    (RUN/'report.json').write_text(json.dumps(report,indent=2),encoding='utf-8')
    (HERE/'active_runtime.json').write_text(json.dumps({'run':str(RUN),'freeze':freeze},indent=2),encoding='utf-8')
persist()
owned=json.loads((HERE/'snapshot_manifest.json').read_text())['production_unchanged_vs_cf90342']
before={x['file']:hashlib.sha256((ROOT/x['file']).read_bytes()).hexdigest() for x in owned}
directories=subprocess.check_output(['git','ls-tree','--name-only',freeze],cwd=ROOT,text=True).splitlines()
excluded={'docs','build','.agents','.github','.codex'}
paths=[p for p in directories if p not in excluded]+['.agents/skills/godot/scripts']
archive=RUN/'frozen_source.tar'
with archive.open('wb') as output:
    subprocess.run(['git','archive',freeze,'--',*paths],cwd=ROOT,stdout=output,check=True,timeout=60)
with tarfile.open(archive) as data:
    data.extractall(SRC,filter='data')
dest=SRC/PREFIX;dest.mkdir(parents=True,exist_ok=True)
for path in (HERE/'candidate').rglob('*'):
    if path.is_file() and path.name!='project.godot':
        relative=path.relative_to(HERE/'candidate');output=dest/relative;output.parent.mkdir(parents=True,exist_ok=True)
        data=path.read_bytes()
        if path.suffix=='.tres': data=data.replace(b'res://',('res://'+PREFIX+'/').encode())
        output.write_bytes(data)
for name in ['swatch.tscn','swatch_capture.gd']:
    (dest/name).write_bytes((HERE/name).read_bytes())
# Known analytic filtering fixture: white covered pixels, hidden magenta at alpha0.
rgb=np.full((2,2,3),255,dtype='uint8');rgb[0,1]=[255,0,255]
mask=np.array([[255,0],[128,255]],dtype='uint8')
Image.fromarray(rgb).save(dest/'art/filter_source.png');Image.fromarray(mask).save(dest/'art/filter_mask.png')
expected=np.zeros((32,32,3),dtype='uint8')
for y in range(32):
    for x in range(32):
        px=(x+0.5)/16-0.5;py=(y+0.5)/16-0.5
        ix=int(np.floor(px));iy=int(np.floor(py));fx=px-ix;fy=py-iy
        alpha=0.0
        for dx,dy,w in [(0,0,(1-fx)*(1-fy)),(1,0,fx*(1-fy)),(0,1,(1-fx)*fy),(1,1,fx*fy)]:
            alpha+=float(mask[min(1,max(0,iy+dy)),min(1,max(0,ix+dx))])*w
        expected[y,x]=int(round(alpha))
Image.fromarray(expected).save(dest/'art/filter_expected.png')
material=(dest/'materials/top_left.tres').read_text().replace('top_left_rgb','filter_source').replace('top_left_coverage','filter_mask')
(dest/'materials/filter.tres').write_text(material,encoding='utf-8')
env=os.environ.copy();env.update(GODOT_BIN=ENGINE,PYTHONUTF8='1',LANTERN_FRAME_OUTPUT=str(RUN))
for key,folder in [('APPDATA','roaming'),('TEMP','temp'),('TMP','temp')]:
    path=RUN/'isolated'/folder;path.mkdir(parents=True,exist_ok=True);env[key]=str(path)

def step(name,command,limit):
    logfile=RUN/(name+'.log');print('START '+name,flush=True)
    with logfile.open('w',encoding='utf-8') as out:
        process=subprocess.Popen(command,cwd=SRC,env=env,stdout=out,stderr=subprocess.STDOUT)
        deadline=time.monotonic()+limit
        while process.poll() is None:
            time.sleep(0.25)
            content=logfile.read_text(encoding='utf-8',errors='replace')
            if time.monotonic()>deadline or any(k in content for k in ['SCRIPT ERROR:','SHADER ERROR:','\nERROR:']):
                subprocess.run(['taskkill','/PID',str(process.pid),'/T','/F'],capture_output=True)
                process.wait(timeout=10)
                raise RuntimeError(name+' timed out or emitted error; stopped own process tree')
    content=logfile.read_text(encoding='utf-8',errors='replace')
    bad=[line for line in content.splitlines() if any(k in line for k in ['SCRIPT ERROR:','SHADER ERROR:']) or line.startswith('ERROR:')]
    report['steps'].append({'name':name,'exit':process.returncode,'diagnostic_errors':bad,'log':str(logfile)})
    persist()
    if process.returncode or bad:raise RuntimeError(name+' failed')
    print('PASS '+name,flush=True)

try:
    step('lint',[sys.executable,str(SRC/'.agents/skills/godot/scripts/debug/lint_project.py'),str(SRC),'--path',PREFIX,'--pretty'],30)
    step('import',[ENGINE,'--headless','--path',str(SRC),'--import'],120)
    step('inspect',[ENGINE,'--headless','--path',str(SRC),'--script',str(SRC/'.agents/skills/godot/scripts/core/dispatcher.gd'),
        'inspect_scene',json.dumps({'scene_path':'res://'+PREFIX+'/swatch.tscn'})],45)
    step('swatch',[ENGINE,'--path',str(SRC),'--audio-driver','Dummy','--rendering-driver','opengl3_angle',
        '--resolution','640x360','--script','res://'+PREFIX+'/swatch_capture.gd'],45)
    image=np.asarray(Image.open(RUN/'swatch.png').convert('RGBA')).astype(int)
    pairs=[('top_left',0,0,70,0,60,60),('top_right',160,0,230,0,60,60),
        ('bottom_left',320,0,390,0,60,60),('bottom_right',480,0,550,0,60,60),
        ('top',0,80,130,80,110,14),('bottom',0,110,130,110,120,15),
        ('left',300,80,330,80,15,240),('right',380,80,410,80,15,240)]
    rows=[]
    for name,rx,ry,sx,sy,w,h in pairs:
        ref=image[ry:ry+h,rx:rx+w];actual=image[sy:sy+h,sx:sx+w]
        delta=np.abs(actual-ref);opaque=ref[:,:,3]==255
        row={'part':name,'rgba_max_delta':int(delta.max()),'alpha_max_delta':int(delta[:,:,3].max()),
             'opaque_rgb_max_delta':int(delta[:,:,:3][opaque].max())}
        row['passed']=row['rgba_max_delta']<=1 and row['opaque_rgb_max_delta']==0
        rows.append(row)
    filter_delta=np.abs(image[160:192,0:32,:3]-image[160:192,48:80,:3])
    audit={'parts':rows,'filter_max_delta':int(filter_delta.max()),
        'passed':all(x['passed'] for x in rows) and int(filter_delta.max())<=1,
        'reference':'Independent direct RGBA cutouts at 1:1; analytic white-alpha-on-black filtering fixture',
        'threshold_scope':'Swatch quantization only; full-image visual gate is unchanged'}
    (RUN/'swatch_audit.json').write_text(json.dumps(audit,indent=2),encoding='utf-8')
    report['swatch_audit']=audit
    if not audit['passed']:raise RuntimeError('Swatch pixel gate failed; do not capture result phases')
    report['status']='swatch_passed_ready_for_12_frame_phase'
except Exception as error:
    report.update(status='failed_stop_no_result_capture',failure=str(error))
    raise
finally:
    after={x['file']:hashlib.sha256((ROOT/x['file']).read_bytes()).hexdigest() for x in owned}
    report['production_owned_unchanged']=before==after;report['source_hashes']=before
    persist()
    print(json.dumps({'status':report['status'],'run':str(RUN),'production_unchanged':before==after}),flush=True)
