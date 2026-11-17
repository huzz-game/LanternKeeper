from pathlib import Path
import hashlib,json,subprocess,sys
HERE=Path(__file__).resolve().parent;BASE=HERE.parent;ROOT=BASE.parents[2]
A=BASE/'minimal_equivalence_2c191ed1';B=BASE/'production_gate_11bdd400'
def read(p):return json.loads(p.read_text(encoding='utf-8-sig'))
tests=read(B/'combined_result_tests.json');validate=read(B/'full_validate.log')
strict={}
for state in ['victory','save_failed','revive']:
    command=[sys.executable,str(ROOT/'tools/visual_compare.py'),
        str(ROOT/f'docs/production/reference/result_{state}_landscape_proposal.png'),
        str(B/f'captures/controlled_full_{state}_1672.png'),'--config',str(ROOT/'build/result_landscape/compare_config.json'),
        '--out',str(B/f'compare_{state}')]
    result=subprocess.run(command,capture_output=True,text=True,encoding='utf-8')
    (B/f'compare_{state}.log').write_text(result.stdout+result.stderr,encoding='utf-8')
    assert result.returncode in (0,1),result.stderr
    r=read(B/f'compare_{state}/report.json');assert not r['thresholds_changed_from_default'] and r['excluded_fraction']==0
    strict[state]={'passed':r['passed'],'mae':r['global']['mae']}
manifest=read(HERE/'manifest.json')
assert all(hashlib.sha256((B/'source'/name).read_bytes()).hexdigest()==digest for name,digest in manifest['files'].items())
summary={'status':'A_EXACT_B_FUNCTIONAL_PASS_ROOT_VISUAL_REVIEW_PENDING','phase_a':read(A/'report.json')['status'],
    'phase_b':read(B/'report.json')['status'],'validate_counts':validate['counts'],'unique_result_tests':tests['unique_tests'],
    'test_scope_note':tests['selector_scope_note'],'candidate_file_count':27,'candidate_source_hashes_match':True,
    'generated_shader_uid':read(B/'report.json')['engine_generated_shader_uid'],
    'strict_original_reference':strict,'whole_page_status':'FAIL remains','production_modified':False,'engine_released':True,
    'evidence_kind':'Controlled result-page fixtures using real complete BloomField data, not natural victory or release proof',
    'remaining_visual_limitations':['Full-page differences remain versus approved references.',
        'Photo icon is still the unchanged placeholder; its candidate is separate.',
        'Long save-failed feedback can truncate within the preserved fixed feedback rectangle.',
        'PhotoStatus empty-focus cleanup is the independently accepted root GD change, not a frame exception.']}
(B/'gate_review.json').write_text(json.dumps(summary,indent=2),encoding='utf-8')
print(json.dumps(summary,indent=2))
