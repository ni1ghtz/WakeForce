"""Deterministic Xcode project generator; no third-party dependencies."""
from pathlib import Path
import hashlib
ROOT = Path(__file__).resolve().parents[1]
def ident(name): return hashlib.sha256(name.encode()).hexdigest()[:24].upper()
objects = {}
def obj(name, content):
    objects[ident(name)] = content
    return ident(name)
def quoted(value): return '"' + value.replace('\\', '\\\\').replace('"', '\\"') + '"'
def array(values): return '(' + ', '.join(values) + (',)' if values else ')')
def file(path, kind):
    return obj('file:'+path, '{isa = PBXFileReference; lastKnownFileType = '+kind+'; path = '+quoted(path)+'; sourceTree = "<group>"; }')
sources = sorted((ROOT/'WakeForce').glob('*.swift'))
apprefs = [file(str(p.relative_to(ROOT)).replace('\\','/'), 'sourcecode.swift') for p in sources]
testrefs = [file('WakeForceTests/WakeForceTests.swift','sourcecode.swift')]
uirefs = [file('WakeForceUITests/WakeForceUITests.swift','sourcecode.swift')]
resources = [file('WakeForce/Assets.xcassets','folder.assetcatalog'), file('WakeForce/PrivacyInfo.xcprivacy','text.xml')]
resources += [file('WakeForce/Resources/'+name+'.wav','audio.wav') for name in ['Siren','Reveille','Ignition','Pulse','Daybreak']]
for name in ['Localizable.strings','InfoPlist.strings']:
    children = []
    for language in ['en','ar']:
        children.append(obj('locale:'+language+name, '{isa = PBXFileReference; lastKnownFileType = text.plist.strings; name = '+language+'; path = '+quoted('WakeForce/'+language+'.lproj/'+name)+'; sourceTree = "<group>"; }'))
    resources.append(obj('variant:'+name,'{isa = PBXVariantGroup; children = '+array(children)+'; name = '+quoted(name)+'; sourceTree = "<group>"; }'))
def phase(name, isa, refs):
    builds = [obj('build:'+name+r, '{isa = PBXBuildFile; fileRef = '+r+'; }') for r in refs]
    return obj('phase:'+name, '{isa = '+isa+'; buildActionMask = 2147483647; files = '+array(builds)+'; runOnlyForDeploymentPostprocessing = 0; }')
products=[]; targets=[]
project_settings = {'IPHONEOS_DEPLOYMENT_TARGET':'18.0','SWIFT_VERSION':'5.0','CLANG_ENABLE_MODULES':'YES','SDKROOT':'iphoneos','TARGETED_DEVICE_FAMILY':'1','ENABLE_USER_SCRIPT_SANDBOXING':'YES','SWIFT_STRICT_CONCURRENCY':'targeted','SWIFT_EMIT_LOC_STRINGS':'YES'}
def config_list(name, settings):
    configs=[]
    for mode in ['Debug','Release']:
        values = {**settings, 'SWIFT_OPTIMIZATION_LEVEL':'-Onone' if mode=='Debug' else '-O', 'DEBUG_INFORMATION_FORMAT':'dwarf' if mode=='Debug' else 'dwarf-with-dsym'}
        if mode=='Debug': values['ENABLE_TESTABILITY']='YES'; values['SWIFT_ACTIVE_COMPILATION_CONDITIONS']='DEBUG'
        configs.append(obj('config:'+name+mode, '{isa = XCBuildConfiguration; name = '+mode+'; buildSettings = {'+' '.join(k+' = '+quoted(v)+';' for k,v in values.items())+'}; }'))
    return obj('configs:'+name, '{isa = XCConfigurationList; buildConfigurations = '+array(configs)+'; defaultConfigurationIsVisible = 0; defaultConfigurationName = Release; }')
for name, refs, producttype in [('WakeForce',apprefs,'application'), ('WakeForceTests',testrefs,'bundle.unit-test'), ('WakeForceUITests',uirefs,'bundle.ui-testing')]:
    product = obj('product:'+name,'{isa = PBXFileReference; explicitFileType = '+('wrapper.application' if name=='WakeForce' else 'wrapper.cfbundle')+'; includeInIndex = 0; path = '+name+('.app' if name=='WakeForce' else '.xctest')+'; sourceTree = BUILT_PRODUCTS_DIR; }')
    products.append(product)
    settings = {'PRODUCT_NAME':'$(TARGET_NAME)', 'PRODUCT_BUNDLE_IDENTIFIER':'com.wakeforce.'+name.lower(), 'CODE_SIGN_STYLE':'Automatic','GENERATE_INFOPLIST_FILE':'YES'}
    if name=='WakeForce': settings.update({'GENERATE_INFOPLIST_FILE':'NO','INFOPLIST_FILE':'WakeForce/Info.plist','ASSETCATALOG_COMPILER_APPICON_NAME':'AppIcon'})
    elif name=='WakeForceTests': settings.update({'TEST_HOST':'$(BUILT_PRODUCTS_DIR)/WakeForce.app/WakeForce','BUNDLE_LOADER':'$(TEST_HOST)'})
    else: settings['TEST_TARGET_NAME']='WakeForce'
    phases = [phase(name+'sources','PBXSourcesBuildPhase',refs),phase(name+'frameworks','PBXFrameworksBuildPhase',[])]
    if name=='WakeForce': phases.append(phase(name+'resources','PBXResourcesBuildPhase',resources))
    deps=[]
    if name!='WakeForce':
        proxy=obj('proxy:'+name,'{isa = PBXContainerItemProxy; containerPortal = '+ident('project')+'; proxyType = 1; remoteGlobalIDString = '+ident('target:WakeForce')+'; remoteInfo = WakeForce; }')
        deps=[obj('dependency:'+name,'{isa = PBXTargetDependency; target = '+ident('target:WakeForce')+'; targetProxy = '+proxy+'; }')]
    targets.append(obj('target:'+name,'{isa = PBXNativeTarget; buildConfigurationList = '+config_list(name,settings)+'; buildPhases = '+array(phases)+'; buildRules = (); dependencies = '+array(deps)+'; name = '+name+'; productName = '+name+'; productReference = '+product+'; productType = "com.apple.product-type.'+producttype+'"; }'))
productgroup=obj('products','{isa = PBXGroup; children = '+array(products)+'; name = Products; sourceTree = "<group>"; }')
main=obj('main','{isa = PBXGroup; children = '+array(apprefs+testrefs+uirefs+resources+[file('WakeForce/Info.plist','text.plist.xml'),productgroup])+'; sourceTree = "<group>"; }')
obj('project','{isa = PBXProject; attributes = {BuildIndependentTargetsInParallel = YES; LastUpgradeCheck = 2600; }; buildConfigurationList = '+config_list('project',project_settings)+'; compatibilityVersion = "Xcode 14.0"; developmentRegion = en; hasScannedForEncodings = 0; knownRegions = (en, ar, Base); mainGroup = '+main+'; productRefGroup = '+productgroup+'; projectDirPath = ""; projectRoot = ""; targets = '+array(targets)+'; }')
project=ROOT/'WakeForce.xcodeproj'; project.mkdir(exist_ok=True)
(project/'project.pbxproj').write_text('// !$*UTF8*$!\n{archiveVersion = 1; classes = {}; objectVersion = 56; objects = {\n'+'\n'.join(k+' = '+v+';' for k,v in objects.items())+'\n}; rootObject = '+ident('project')+'; }\n',encoding='utf-8')
scheme=project/'xcshareddata/xcschemes'; scheme.mkdir(parents=True,exist_ok=True)
def ref(name): return '<BuildableReference BuildableIdentifier="primary" BlueprintIdentifier="'+ident('target:'+name)+'" BuildableName="'+name+('.app' if name=='WakeForce' else '.xctest')+'" BlueprintName="'+name+'" ReferencedContainer="container:WakeForce.xcodeproj"/>'
(scheme/'WakeForce.xcscheme').write_text('<?xml version="1.0" encoding="UTF-8"?><Scheme LastUpgradeVersion="2600" version="1.7"><BuildAction parallelizeBuildables="YES" buildImplicitDependencies="YES"><BuildActionEntries><BuildActionEntry buildForTesting="YES" buildForRunning="YES" buildForProfiling="YES" buildForArchiving="YES" buildForAnalyzing="YES">'+ref('WakeForce')+'</BuildActionEntry></BuildActionEntries></BuildAction><TestAction buildConfiguration="Debug" selectedDebuggerIdentifier="Xcode.DebuggerFoundation.Debugger.LLDB" selectedLauncherIdentifier="Xcode.IDEFoundation.Launcher.LLDB" shouldUseLaunchSchemeArgsEnv="YES"><Testables>'+''.join('<TestableReference skipped="NO">'+ref(n)+'</TestableReference>' for n in ['WakeForceTests','WakeForceUITests'])+'</Testables></TestAction><LaunchAction buildConfiguration="Debug" selectedDebuggerIdentifier="Xcode.DebuggerFoundation.Debugger.LLDB" selectedLauncherIdentifier="Xcode.IDEFoundation.Launcher.LLDB" launchStyle="0" useCustomWorkingDirectory="NO" ignoresPersistentStateOnLaunch="NO" debugServiceExtension="internal" allowLocationSimulation="YES"><BuildableProductRunnable runnableDebuggingMode="0">'+ref('WakeForce')+'</BuildableProductRunnable></LaunchAction><ProfileAction buildConfiguration="Release" shouldUseLaunchSchemeArgsEnv="YES" savedToolIdentifier="" useCustomWorkingDirectory="NO" debugDocumentVersioning="YES"><BuildableProductRunnable runnableDebuggingMode="0">'+ref('WakeForce')+'</BuildableProductRunnable></ProfileAction><AnalyzeAction buildConfiguration="Debug"/><ArchiveAction buildConfiguration="Release" revealArchiveInOrganizer="YES"/></Scheme>',encoding='utf-8')
print('Generated WakeForce.xcodeproj')
