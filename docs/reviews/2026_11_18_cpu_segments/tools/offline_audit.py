"""Byte/assignment and reversible-instrumentation checks; never invokes Godot."""
from pathlib import Path
import json,re,hashlib
OUT=Path(__file__).resolve().parent
SEGMENTS=json.loads((OUT/'segments.json').read_text())
RUNTIME=sorted({s['path'] for s in SEGMENTS})
DRIVERS=['tools/'+n+'.gd' for n in ['cpu_segments','profile_cpu_segments','cpu_behavior_check','cpu_clock_calibration']]
def digest(data):return hashlib.sha256(data).hexdigest()
def normalize(data):return data.replace(b'\r\r\n',b'\n').replace(b'\r\n',b'\n')
def audit(work):
    rows=[]
    for variant in ['baseline','count_only','timed']:
        root=work/variant
        names=DRIVERS+(RUNTIME if variant!='baseline' else [])
        for name in names:
            data=(root/name).read_bytes()
            text=data.decode('utf-8',errors='strict')
            assert not data.startswith(b'\xef\xbb\xbf'),name+' has BOM'
            assert b'\r' not in data,name+' has CR'
            assert not re.search(r'\b(?:CPU_PROBE|PROBE)\.\w+(?:\[[^\]]+\])?\s*(?:=(?!=)|\+=|-=)',text),name+' external probe assignment'
            rows.append({'variant':variant,'path':name,'sha256':digest(data)})
    manifest=json.loads((OUT/'commit_source_manifest.json').read_text())
    for name,info in manifest.items():
        assert digest((work/'baseline'/name).read_bytes())==info['sha256'],'Baseline production changed: '+name
    for name in RUNTIME:
        assert (work/'count_only'/name).read_bytes()==(work/'timed'/name).read_bytes()
        text=(work/'timed'/name).read_text(encoding='utf-8')
        text=text.replace('const CPU_PROBE: Script = preload("res://tools/cpu_segments.gd")\n','')
        for segment in SEGMENTS:
            if segment['path']!=name or segment['kind']!='inclusive_function_wall_usec':continue
            func=segment['function']
            pattern=rf'^func {re.escape(func)}\([^\n]*\n.*?(?=^func _cpu_body_{re.escape(func)}\()'
            text,count=re.subn(pattern,'',text,count=1,flags=re.M|re.S)
            assert count==1,(name,func)
            text=text.replace('func _cpu_body_'+func+'(', 'func '+func+'(',1)
        text=re.sub(r'^\s*var _cpu_span_\d+: int = CPU_PROBE.begin\(\)\n','',text,flags=re.M)
        text=re.sub(r'^\s*CPU_PROBE.finish\(\d+, _cpu_span_\d+\)\n','',text,flags=re.M)
        original=(work/'baseline'/name).read_text(encoding='utf-8')
        nonempty=lambda s:'\n'.join(line for line in s.splitlines() if line.strip())
        assert nonempty(text)==nonempty(original),'Instrumentation altered original body: '+name
    for name in DRIVERS:
        assert (work/'baseline'/name).read_bytes()==(work/'count_only'/name).read_bytes()==(work/'timed'/name).read_bytes(),name+' observer differs'
    return {'ok':True,'files':rows,'baseline_committed_files_verified':len(manifest),'instrumented_bodies_reconstructed_identically':RUNTIME,'count_only_timed_identical':True}

if __name__=='__main__':
    work=Path(json.loads((OUT/'prepare_summary.json').read_text())['workspace'])
    # Archive every affected analysis byte stream before normalizing.
    archive=OUT/'newline_repair_originals';archive.mkdir(exist_ok=True)
    for variant in ['baseline','count_only','timed']:
        for name in DRIVERS+(RUNTIME if variant!='baseline' else []):
            path=work/variant/name;data=path.read_bytes()
            saved=archive/variant/name;saved.parent.mkdir(parents=True,exist_ok=True)
            if not saved.exists():saved.write_bytes(data)
            path.write_bytes(normalize(data))
    print(json.dumps(audit(work)))
