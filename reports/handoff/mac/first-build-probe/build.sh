#!/bin/zsh
# The probe app: a COPY of the app's sources at 3f6bfc16, the timing agent's cuts (patch_app.py), the Blood library and drop-in of the branch.
set -eu
O=/private/tmp/claude-501/s/599319929471/scratchpad/mac3/first/probe-out; rm -rf $O; mkdir -p $O/work-app/bindings $O/bin
git -C /Users/dev/Dev/Vulti/worktrees/mac/first-mac-build archive 3f6bfc16 apple i18n | tar -xf - -C $O/work-app
cp -R /Users/dev/Dev/Vulti/worktrees/mac/first-mac-build/bindings/ios /Users/dev/Dev/Vulti/worktrees/mac/first-mac-build/bindings/swift $O/work-app/bindings/
cd $O/work-app/apple && python3 /Users/dev/Dev/Vulti/vulti-blood/reports/handoff/mac/baseline-time/patch_app.py
python3 - <<'P'
def r(p,a,b):
    s=open(p).read(); assert s.count(a)==1,(p,a,s.count(a)); open(p,'w').write(s.replace(a,b))
r('Mac/VultiMacApp.swift','    var body: some Scene {\n        Window(Baseline','    init() { Baseline.guardRun() }\n\n    var body: some Scene {\n        Window(Baseline')
r('Shared/UI/AppModel.swift','            guard let own = try? ownIdentity(identity: id), let r','            guard Baseline.mode == "pure", let own = try? ownIdentity(identity: id), let r')
P
cp /private/tmp/claude-501/s/599319929471/scratchpad/mac3/first/probe/FirstDriver.swift Shared/UI/
sed "s/ -lvulti_net//; s/macOS: \"14.0\"/macOS: \"14.4\"/; s/@NAME@/Vulti Blood/; s/@ID@/org.vulti.blood/" /Users/dev/Dev/Vulti/vulti-blood/reports/handoff/mac/baseline-time/project.yml > project.yml
xcodegen generate --spec project.yml >/dev/null
xcodebuild -project VultiBaseline.xcodeproj -scheme VultiBaseline -configuration Release -derivedDataPath $O/dd -jobs 6 CODE_SIGNING_ALLOWED=NO ARCHS=arm64 VULTI_BENCH_CONDITION=VULTI_RUST build -quiet > $O/build.log 2>&1 || { grep error: $O/build.log | sort -u | head -20; exit 1; }
b="$O/dd/Build/Products/Release/Vulti Blood.app"; [ "$(plutil -extract CFBundleIdentifier raw "$b/Contents/Info.plist")" = org.vulti.blood ]
cp -R "$b" $O/bin/
l=/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister
$l -u "$b" || true; $l -u "$O/bin/Vulti Blood.app" 2>/dev/null || true
swiftc -O /Users/dev/Dev/Vulti/vulti-blood/reports/handoff/mac/baseline-time/launch.swift -o $O/bin/launch
echo built
