from pathlib import Path
HERE=Path(__file__).resolve().parent
text=(HERE.parent/'layout_mode_fix/run_layout_trial.py').read_text(encoding='utf-8')
text=text.replace("'layout_trial_'","'direct_trial_'")
text=text.replace('2 preserved-scene trace frames, then8 fixed frames; original baseline reused',
                  '8 direct-prefab frames; original baseline reused; geometry and all stored StyleBox properties checked')
text=text.replace("HERE/'capture_with_overlay_geometry.gd'","HERE/'capture_with_style_geometry.gd'")
text=text.replace('2 old traces then8 repaired frames','8 direct-prefab frames')
start=text.index('    restore(OLD/\'phases/rim_only/source_scene.tscn\'',text.index('\ntry:\n'))
end=text.index('\nexcept Exception as error:',start)
body='''    restore(HERE/'rim_only/host.tscn',HERE/'rim_only/frame_overlay.tscn')
    step('lint',[sys.executable,str(SRC/'.agents/skills/godot/scripts/debug/lint_project.py'),str(SRC),'--path',PREFIX,'--pretty'],30)
    step('import',headless+['--import'],90)
    inspect('direct_rim');capture('direct_rim')
    restore(HERE/'rim_shadow/host.tscn',HERE/'rim_shadow/frame_overlay.tscn')
    inspect('direct_shadow');capture('direct_shadow')
    step('runtime_geometry_gate',[sys.executable,str(BASE/'layout_mode_fix/check_overlay_geometry.py'),
        str(RUN/'direct_rim/capture_manifest.json'),str(RUN/'direct_shadow/capture_manifest.json')],30)
    step('runtime_style_gate',[sys.executable,str(HERE/'check_style_properties.py'),
        str(RUN/'direct_rim/capture_manifest.json'),str(RUN/'direct_shadow/capture_manifest.json')],30)
    report['status']='captured_8_geometry_style_pass_pending_visual_review'
'''
text=text[:start]+body+text[end:]
(HERE/'run_direct_trial.py').write_text(text,encoding='utf-8')
print('Prepared offline-only runner; no dispatcher mutation calls in execution body')
