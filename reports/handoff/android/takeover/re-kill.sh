# the first starts after the update, ended early: the released app's files stay as they were, and no key is made in the place of another
. ./rehearse.sh; keys() { $A shell "sqlite3 /data/misc/keystore/persistent.sqlite \"select id,alias from keyentry where namespace=$1 and alias is not null order by id\"" | tr '\n' ' '; echo; }
$A shell am force-stop org.vulti.blood.try; $A uninstall org.vulti.app >/dev/null; $A install r27/relmaker.apk | tail -1; maker make ${1:-2} $((2*${1:-2})) | grep -E 'logins|DONE|FAILED'; $A shell am force-stop org.vulti.app; store r27/k-before.txt
U=$($A shell "stat -c %u $R/no_backup/vulti" | tr -d '\r'); keys $U
$A install -r r27/over-held.apk | tail -1; $A shell "echo > $R/no_backup/vulti/local-only; chown $U:$U $R/no_backup/vulti/local-only; chmod 600 $R/no_backup/vulti/local-only; restorecon $R/no_backup/vulti/local-only 2>/dev/null"; bash ${KGS:-look/kg.sh}
for d in 0.2 0.6 1.0 1.5 2.0 3.0 4.0 6.0; do $A shell "am start -n org.vulti.app/com.vulti.app.MainActivity > /dev/null; sleep $d; kill -9 \$(pidof org.vulti.app); sleep 1"
store r27/k-now.txt > /dev/null; echo "killed after $d s: $(grep -vxFf r27/k-now.txt r27/k-before.txt | wc -l) of the released files changed or gone, $(grep -vxFf r27/k-before.txt r27/k-now.txt | wc -l) new"; done; keys $U
