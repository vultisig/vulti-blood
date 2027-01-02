# reh1.sh: 26.9's own code makes two vaults under org.vulti.app; its preferences as it writes them; what lies there is noted
export KGS=${KGS:-look/kg.sh}; . ./rehearse.sh; E=${EMU:-emulator-5560}; adb="/opt/vt/android-sdk/platform-tools/adb -s $E"
timeout 200 $adb uninstall org.vulti.app; timeout 400 $adb install -r r27/relmaker.apk | tail -1
LONG=90 maker make 2 4 | cut -c1-200
U=$($A shell stat -c %u $R | tr -d '\r'); N=$($A shell 'cut -d. -f1 /proc/uptime' | tr -d '\r')
$A shell "am force-stop org.vulti.app; cd $R; mkdir -p shared_prefs; H='<?xml version=\"1.0\" encoding=\"utf-8\" standalone=\"yes\" ?>'
echo \"\$H<map><string name=\\\"get\\\">0.25 7.5 $N.5</string></map>\" > shared_prefs/throttle.xml
echo \"\$H<map><boolean name=\\\"breach_check\\\" value=\\\"true\\\" /><boolean name=\\\"remind_unsynced\\\" value=\\\"false\\\" /></map>\" > shared_prefs/settings.xml
echo \"\$H<map><int name=\\\"words\\\" value=\\\"5\\\" /><boolean name=\\\"digits\\\" value=\\\"false\\\" /></map>\" > shared_prefs/generator.xml
echo \"\$H<map><boolean name=\\\"seen.HowItWorks\\\" value=\\\"true\\\" /><boolean name=\\\"seen.Autofill\\\" value=\\\"true\\\" /></map>\" > shared_prefs/help.xml
chown -R $U:$U shared_prefs; chmod 771 shared_prefs; chmod 660 shared_prefs/*.xml; restorecon -R shared_prefs; cat shared_prefs/throttle.xml; ls $R/shared_prefs; echo; echo > no_backup/vulti/local-only; chown $U:$U no_backup/vulti/local-only"
store r27/store-${TAG:-14}-a; $A shell "cd $R/shared_prefs; sha256sum *.xml" > r27/prefs-${TAG:-14}-a; $A shell "ls $R/no_backup/vulti $R/no_backup/vulti/homes/*"; echo REH1DONE
