"""Tomas alternativas de ensayo para intercambiar a los pilotos ficticios.

Ambos papeles usan la misma voz sintética con dos afinaciones. Para probar el
reparto se cambia la afinación a duración constante y se vuelve a medir cada Ogg.
No se usa este proceso en el juego ni sobre grabaciones de intérpretes.
"""
import json
import subprocess
from locucion import ROOT, SR, measure, validate


def build():
    script = json.loads((ROOT/'data/campaign/trueno_voces.json').read_text())
    validate(script)
    dest = ROOT/'tests/personal/tomas'
    dest.mkdir(exist_ok=True)
    for slot, actor in [('uno','dos'), ('dos','uno')]:
        name = script['voces'][actor]
        ratio = script['actores'][actor][3]/script['actores'][slot][3]
        refs = ['[ext_resource type="Script" path="res://src/mission/dialogue_bank.gd" id="bank"]',
                '[ext_resource type="Script" path="res://src/mission/radio_cue.gd" id="cue"]']
        lines, keys = [], []
        for _, _, key, role, text, *_ in script['tomas']:
            if role != slot:
                continue
            original = ROOT/'assets/audio/radio'/(key+'.ogg')
            out = dest/(key+'.ogg')
            _,duration = measure(original)
            filters = f'rubberband=pitch={ratio}:tempo=1,apad,atrim=end_sample={round(duration*SR)}'
            subprocess.run(['ffmpeg','-loglevel','error','-y','-i',str(original),'-af',filters,
                            '-ar',str(SR),'-c:a','libvorbis','-q:a','5',str(out)],check=True)
            levels, length = measure(out)
            assert abs(length-duration)<.016, key
            lips = script['visemas'].get(key,'').replace(' ','')
            if lips:
                assert len(lips)==len(levels),key
            refs.append(f'[ext_resource type="AudioStream" path="res://tests/personal/tomas/{key}.ogg" id="{key}"]')
            lines.append(f'[sub_resource type="Resource" id="{key}"]\nscript = ExtResource("cue")\n'
                         f'id = &"{key}"\ntext = {json.dumps(text,ensure_ascii=False)}\n'
                         f'audio = ExtResource("{key}")\nlevels = "{levels}"\nvisemes = "{lips}"')
            keys.append(f'SubResource("{key}")')
        (dest/(name+'.tres')).write_text('[gd_resource type="Resource" script_class="DialogueBank" format=3]\n\n'
            +'\n'.join(refs)+'\n\n'+'\n\n'.join(lines)+'\n\n[resource]\nscript = ExtResource("bank")\n'
            +'cues = Array[ExtResource("cue")](['+', '.join(keys)+'])\n')


if __name__ == '__main__':
    build()
