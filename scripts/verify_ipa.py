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
        offset=32; platform=None; signature=None; entitlements={}
        for _ in range(ncmds):
            cmd,size=struct.unpack_from('<II',binary,offset)
            assert size>=8 and offset+size<=len(binary), 'Invalid load command'
            if cmd==0x32: platform=struct.unpack_from('<I',binary,offset+8)[0]
            if cmd==0x1d: signature=struct.unpack_from('<II',binary,offset+8)
            offset+=size
        assert platform==2, f'Not physical iOS platform: {platform}'
        if signature:
            start,length=signature
            assert start+length<=len(binary), 'Truncated code signature'
            magic,total,count=struct.unpack_from('>III',binary,start)
            assert magic==0xfade0cc0 and total<=length, 'Invalid code-signature superblob'
            for index in range(count):
                slot,relative=struct.unpack_from('>II',binary,start+12+index*8)
                if slot==5:
                    blobmagic,blobsize=struct.unpack_from('>II',binary,start+relative)
                    assert blobmagic==0xfade7171 and relative+blobsize<=total, 'Invalid entitlement blob'
                    entitlements=plistlib.loads(binary[start+relative+8:start+relative+blobsize])
            assert 'com.apple.developer.alarmkit' not in entitlements, 'Invented AlarmKit entitlement'
            assert 'com.apple.developer.usernotifications.critical-alerts' not in entitlements, 'Unexpected critical-alert entitlement'
        for key in ['NSAlarmKitUsageDescription','NSCameraUsageDescription','NSMotionUsageDescription']:
            assert info.get(key), 'Missing '+key
        assert 'UIBackgroundModes' not in info, 'Unexpected background claim'
        for name in ['Siren.wav','Reveille.wav','Ignition.wav','Pulse.wav','Daybreak.wav','PrivacyInfo.xcprivacy','en.lproj/Localizable.strings','ar.lproj/Localizable.strings']:
            assert prefix+name in names, 'Missing '+name
        assert archive.getinfo(executable).file_size > 10000, 'Suspiciously small binary'
        result={'ipa':str(path),'sha256':hashlib.sha256(Path(path).read_bytes()).hexdigest(),'architecture':'arm64','platform':'iOS device','bundleIdentifier':info['CFBundleIdentifier'],'minimumOSVersion':info.get('MinimumOSVersion'),'executableBytes':len(binary),'permissions':{key:info[key] for key in ['NSAlarmKitUsageDescription','NSCameraUsageDescription','NSMotionUsageDescription']},'codeSignatureLoadCommand':signature is not None,'signatureResourcesPresent':any(n.startswith(prefix+'_CodeSignature/') for n in names),'entitlements':entitlements,'provisioningProfilePresent':prefix+'embedded.mobileprovision' in names}
        return result
if __name__=='__main__':
    parser=argparse.ArgumentParser(); parser.add_argument('ipa'); parser.add_argument('--report'); args=parser.parse_args()
    result=verify(args.ipa); output=json.dumps(result,indent=2); print(output)
    if args.report: Path(args.report).write_text(output+'\n')
