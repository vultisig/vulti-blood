. ./rehearse.sh
$A root >/dev/null; sleep 3; $A uninstall org.vulti.app; $A install r27/relmaker.apk | tail -1
maker make 2 4; maker check 2 6; $A shell am force-stop org.vulti.app; store r27/before.txt
