"""Reject dummy archives, simulator binaries and missing privacy/resources."""
import argparse, json, plistlib, struct, zipfile, hashlib
from pathlib import Path
def verify(path):
    with zipfile.ZipFile(path) as archive:
        assert archive.testzip() is None, 'Corrupt zip'
        names=set(archive.namelist()); prefix='Payload/WakeForce.app/'
        assert prefix+'Info.plist' in names, 'Missing app plist'
        info=plistlib.loads(archive.read(prefix+'Info.plist'))
        executable=prefix+info['CFBundleExecutable']; binary=archive.read(executable)
        assert binary[:4]==b'\xcf\xfa\xed\xfe', 'Expected thin little-endian 64-bit Mach-O'
        _,cpu,_,kind,ncmds,_,_,_=struct.unpack_from('<8I',binary)
        assert cpu==0x0100000c, f'Not arm64: {cpu:#x}'
        assert kind==2, 'Not an executable'
        offset=32; platform=None
        for _ in range(ncmds):
            cmd,size=struct.unpack_from('<II',binary,offset)
            assert size>=8 and offset+size<=len(binary), 'Invalid load command'
            if cmd==0x32: platform=struct.unpack_from('<I',binary,offset+8)[0]
            offset+=size
        assert platform==2, f'Not physical iOS platform: {platform}'
        for key in ['NSAlarmKitUsageDescription','NSCameraUsageDescription','NSMotionUsageDescription']:
            assert info.get(key), 'Missing '+key
        assert 'UIBackgroundModes' not in info, 'Unexpected background claim'
        for name in ['Ignition.wav','Pulse.wav','Daybreak.wav','PrivacyInfo.xcprivacy','en.lproj/Localizable.strings','ar.lproj/Localizable.strings']:
            assert prefix+name in names, 'Missing '+name
        assert archive.getinfo(executable).file_size > 10000, 'Suspiciously small binary'
        result={'ipa':str(path),'sha256':hashlib.sha256(Path(path).read_bytes()).hexdigest(),'architecture':'arm64','platform':'iOS device','bundleIdentifier':info['CFBundleIdentifier'],'executableBytes':len(binary),'permissions':'AlarmKit, camera, motion','signaturePresent':any(n.startswith(prefix+'_CodeSignature/') for n in names)}
        return result
if __name__=='__main__':
    parser=argparse.ArgumentParser(); parser.add_argument('ipa'); parser.add_argument('--report'); args=parser.parse_args()
    result=verify(args.ipa); output=json.dumps(result,indent=2); print(output)
    if args.report: Path(args.report).write_text(output+'\n')
