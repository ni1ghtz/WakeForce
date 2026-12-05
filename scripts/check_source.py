from pathlib import Path
import json, plistlib, re, wave
root=Path(__file__).resolve().parents[1]
info=plistlib.loads((root/'WakeForce/Info.plist').read_bytes())
assert info['NSAlarmKitUsageDescription']
assert 'UIBackgroundModes' not in info
assert 'NSAppTransportSecurity' not in info
for name in ['Siren','Reveille','Ignition','Pulse','Daybreak']:
    with wave.open(str(root/'WakeForce/Resources'/f'{name}.wav')) as sound:
        assert 0<sound.getnframes()/sound.getframerate()<30
        assert sound.getsampwidth()==2 and sound.getnchannels()==1
for lang in ['en','ar']:
    path=root/'WakeForce'/f'{lang}.lproj/Localizable.strings'
    lines=path.read_text(encoding='utf-8').splitlines()
    assert len(lines)>150
    keys=[]
    for line in lines:
        match=re.fullmatch(r'("(?:[^"\\]|\\.)*") = ("(?:[^"\\]|\\.)*");',line)
        assert match, line
        keys.append(json.loads(match[1])); assert json.loads(match[2])
    assert len(keys)==len(set(keys)), 'Duplicate translations'
assert (root/'WakeForce.xcodeproj/xcshareddata/xcschemes/WakeForce.xcscheme').exists()
print('PASS: privacy plist, PCM sounds, 2 localization tables, shared scheme')
