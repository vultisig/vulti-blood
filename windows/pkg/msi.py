#!/usr/bin/env python3
"""msi.py STAGE OUT.msi NAME ID VERSION x64|arm64      the same app as an MSI, beside installer.sh's EXE, as the released app has both. UNSIGNED: signing is the owner's.

STAGE is the folder that installer.sh laid (STAGE there). One account, no administrator, into the EXE's own folder; so each of the two refuses where the other
has put the app on. VULTI_WINDOWS_UPGRADE_CODE: a GUID of the app's own, for ever the same (release/README.md); a test build has one of its own. The code of
the version and of each part come from it by name: the same stage gives the same MSI. Needs wixl and msitools 0.103 and faketime 0.9.10 of Ubuntu 24.04 (reports/windows/tools.md)."""
import hashlib, os, subprocess, sys, tempfile, time, uuid
from pathlib import Path
from xml.sax.saxutils import quoteattr as q
from msi_version import inside

stage, out, name, ident, version, arch = sys.argv[1:]
stage = Path(stage)
if arch not in ("x64", "arm64"): sys.exit("x64 or arm64")
code = os.environ.get("VULTI_WINDOWS_UPGRADE_CODE")
if not code:
    if os.environ.get("VB_KIND") == "release": sys.exit("VULTI_WINDOWS_UPGRADE_CODE: a GUID of the app's own, which only the owner gives")
    code = "9c0c64f4-6d2c-4c1e-9f6b-3b1f1c0f7a11"   # the experiment's
code = uuid.UUID(code)
of = lambda what: "{%s}" % str(uuid.uuid5(code, what)).upper()
try: number = inside(version)   # 26.256 is 26.255.256 in here
except ValueError as e: sys.exit(str(e))

# The time that lies in an MSI is the commit's (SOURCE_DATE_EPOCH, as for the EXE); without it, now.
when = os.environ.get("SOURCE_DATE_EPOCH")
clock = ["faketime", "-f", time.strftime("%Y-%m-%d %H:%M:%S", time.gmtime(int(when)))] if when else []
HOSTS = [r"Software\Google\Chrome", r"Software\BraveSoftware\Brave-Browser", r"Software\Microsoft\Edge", r"Software\Chromium", r"Software\Mozilla"]
host = os.environ["HOST"]
mine = "Software\\" + ident
parts, ids = [], {}
def key(p):
    ids.setdefault(p, "f%d" % len(ids)); return ids[p]
def reg(part): return f'<RegistryValue Root="HKCU" Key={q(mine)} Name={q(part)} Type="integer" Value="1" KeyPath="yes"/>'
def folder(d, depth):
    """Each folder: what lies in it, and that it goes at the end. A part of one account is known by a value of the registry, not by its file."""
    rel = d.relative_to(stage).as_posix(); me = "INSTALLDIR" if rel == "." else "d" + key(rel + "/")
    said = "" if rel == "." else f'<Directory Id="{me}" Name={q(d.name)}>'
    files = sorted(f for f in d.iterdir() if f.is_file())
    parts.append(c := "c" + me)
    said += f'<Component Id="{c}" Guid="{of("folder " + rel)}">{reg("folder " + rel)}<RemoveFolder Id="r{me}" On="uninstall"/></Component>'
    for f in files:
        r = f.relative_to(stage).as_posix(); parts.append(c := "c" + key(r))
        said += f'<Component Id="{c}" Guid="{of("file " + r)}"><File Id="{key(r)}" Name={q(f.name)} Source={q(str(f))}/>{reg("file " + r)}</Component>'
    for x in sorted(x for x in d.iterdir() if x.is_dir()): said += folder(x, depth + 1)
    return said + ("" if rel == "." else "</Directory>")
tree = folder(stage, 0)
def link(where, c):
    parts.append(c)
    return f'<Component Id="{c}" Guid="{of("link " + where)}">{reg("link " + where)}<Shortcut Id="s{c}" Directory="{where}" Name={q(name)} Target="[INSTALLDIR]vulti.exe" WorkingDirectory="INSTALLDIR" Icon="vulti.ico"/></Component>'
links = link("ProgramMenuFolder", "cmenu") + link("DesktopFolder", "cdesk")
# What the app told the browsers goes with it ("-": the key, when the part goes).
parts.append("cmark"); mark = f'<Component Id="cmark" Guid="{of("mark")}"><RegistryValue Root="HKCU" Key={q(mine)} Name="Msi" Type="integer" Value="1" KeyPath="yes"/>' + "".join(f'<RegistryValue Root="HKCU" Key={q(h + chr(92) + "NativeMessagingHosts" + chr(92) + host)} Name="-" Type="string" Value=""/>' for h in HOSTS) + "</Component>"
# Windows lists the number from the inside, in a place that only an administrator may write. Where a person's is another, that line is hidden and the app has one of its own, as its EXE has.
product = of(f"product {version} {arch}"); hidden = ""
if number != version:
    line = {"DisplayName": name, "DisplayVersion": version, "Publisher": "The Vulti contributors", "DisplayIcon": "[INSTALLDIR]vulti.ico", "InstallLocation": "[INSTALLDIR]", "UninstallString": f"MsiExec.exe /X{product}"}
    parts.append("clist"); hidden = '<Property Id="ARPSYSTEMCOMPONENT" Value="1"/>'; at = f"Software\\Microsoft\\Windows\\CurrentVersion\\Uninstall\\{ident}.msi"
    mark += f'<Component Id="clist" Guid="{of("list")}">' + "".join(f'<RegistryValue Root="HKCU" Key={q(at)} Name="{k}" Type="string" Value={q(v)}{" KeyPath=" + chr(34) + "yes" + chr(34) if k == "DisplayVersion" else ""}/>' for k, v in line.items()) + "".join(f'<RegistryValue Root="HKCU" Key={q(at)} Name="{k}" Type="integer" Value="1"/>' for k in ("NoModify", "NoRepair")) + "</Component>"
wxs = f'''<?xml version="1.0" encoding="utf-8"?>
<Wix xmlns="http://schemas.microsoft.com/wix/2006/wi">
<Product Id="{product}" Name={q(name)} Language="1033" Version="{number}" Manufacturer="The Vulti contributors" UpgradeCode="{{{str(code).upper()}}}">
<Package Id="{of(f"package {version} {arch}")}" Description={q(name)} Manufacturer="The Vulti contributors" InstallerVersion="{500 if arch == "arm64" else 200}" Compressed="yes" InstallScope="perUser"/>
<MajorUpgrade DowngradeErrorMessage={q(f"A newer {name} is installed.")}/>
<!-- An update puts the new version on before the old one goes: what both have, the word to the browsers among it, then stays. -->
<InstallExecuteSequence><InstallExecute Sequence="6500"/><RemoveExistingProducts Sequence="6550"/></InstallExecuteSequence>
<Media Id="1" Cabinet="vulti.cab" EmbedCab="yes"/>
<Icon Id="vulti.ico" SourceFile={q(str(stage / "vulti.ico"))}/>
<Property Id="ARPPRODUCTICON" Value="vulti.ico"/><Property Id="ARPNOMODIFY" Value="1"/><Property Id="ARPNOREPAIR" Value="1"/>{hidden}
<Property Id="MSIRESTARTMANAGERCONTROL" Value="Disable"/><Property Id="REINSTALLMODE" Value="amus"/><!-- a: every file is laid anew. wixl says no file's version, and Windows would keep the old program, which has one -->
<Property Id="BYEXE"><RegistrySearch Id="byexe" Root="HKCU" Key={q("Software\\Microsoft\\Windows\\CurrentVersion\\Uninstall\\" + ident)} Name="UninstallString" Type="raw"/></Property>
<Property Id="BUILD" Value="0"><RegistrySearch Id="build" Root="HKLM" Key="SOFTWARE\\Microsoft\\Windows NT\\CurrentVersion" Name="CurrentBuildNumber" Type="raw"/></Property>
<Condition Message={q(f"{name} is installed already, by its EXE. Uninstall it in Settings, Apps first: the vaults stay.")}>Installed OR NOT BYEXE</Condition>
<Condition Message={q(f"{name} needs 64-bit Windows 10, version 1803, or newer.")}>Installed OR (VersionNT64 AND BUILD &gt;= 17134)</Condition>
<Directory Id="TARGETDIR" Name="SourceDir"><Directory Id="ProgramMenuFolder"/><Directory Id="DesktopFolder"/><Directory Id="LocalAppDataFolder"><Directory Id="Programs" Name="Programs"><Directory Id="INSTALLDIR" Name={q(name)}>{tree}{links}{mark}</Directory></Directory></Directory></Directory>
<Feature Id="Main" Level="1">{"".join(f'<ComponentRef Id="{c}"/>' for c in parts)}</Feature>
</Product></Wix>
'''
with tempfile.TemporaryDirectory() as t:
    src = Path(t) / "vulti.wxs"; src.write_text(wxs)
    if os.environ.get("KEEP_WXS"): Path(os.environ["KEEP_WXS"]).write_text(wxs)
    subprocess.run(clock + ["wixl", "-a", "x64", "-o", out, str(src)], check=True)
# No row is put in afterwards: Windows wants each table in the order of its strings' numbers, and refuses the package otherwise (2211).
# wixl knows no arm64, though nothing but this word differs; and it draws the package's code by chance: here it is of what the package holds.
held = hashlib.sha256(wxs.replace(str(stage), "").encode())
for f in sorted(x for x in stage.rglob("*") if x.is_file()): held.update(f.relative_to(stage).as_posix().encode() + b"\0" + hashlib.sha256(f.read_bytes()).digest())
subprocess.run(clock + ["msibuild", out, "-s", name, "The Vulti contributors", {"x64": "x64;1033", "arm64": "Arm64;1033"}[arch], of("package " + held.hexdigest())], check=True)
