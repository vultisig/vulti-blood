# Sourced by resets.sh (saved): a login is saved and the phone reset at the very moment its form has closed, which is how ours says that it is saved. It has to be there then.
# One row of pixels tells the form from the list behind it: it is learnt from two saves without a reset, and looked at on the phone itself, so that nothing lies between look and reset.
raws=$(mktemp -d); raw() { "$ADB" exec-out screencap < /dev/null > "$raws/$1"; }
put ours; local_only; ours_opens 0 'first test vault'; ours_opens 1 'second test vault'
filled() { # NUMBER: the form, filled in, and where its Save is
    keep=1 ours_opens 0 'first test vault'; owner_comes
    printf '%s\n' 'shell input swipe 360 500 360 1400 300' 'wait 2' 'at 634 1258' 'wait 1' 'tap Login' "field Site = save$1.example" 'field Username = zoe' 'field Password = Test-of-save' | walk > "$S/form" 2>&1 || { wrong "the form"; tail -12 "$S/form" | masked; }
    xy=$(place Save); [ -n "$xy" ] || { wrong "no Save"; exit 1; }; }
for i in 1 2; do
    filled $i; raw form$i; sh_ "input tap $xy"; printf '%s\n' "see save$i.example* 40" 'wait 5' "shot saved-$i" | walk > "$S/closed" 2>&1 || wrong "save $i"; raw closed$i; owner_goes
done
line=$(python3 "$here/saved_row.py" "$raws") || { wrong "no row tells the form from the list"; exit 1; }
read -r y from size shut <<< "$line"; row="tail -c +$from | head -c $size | md5sum | cut -c1-32"; say "the row that tells: $y; when the form has closed it is $shut"
sh_ "am force-stop $P; sync"; sleep 3; store files-0; theirs files-0; prefs prefs-0; keyrows keys-0; lost=0 said=0 kept="1 2"
up='cut -d" " -f1 /proc/uptime'
for d in closed closed 0.5 closed closed 1.5 closed; do
    i=$((i + 1)); say "save $i, a reset: $d (closed: once its form has closed; a number: so many seconds after Save)"; filled $i
    if [ $d = closed ]; then c="n=0; y=; while [ \$n -lt 300 ]; do n=\$((n+1)); x=\$(screencap | $row); [ \$x = $shut ] && break; [ \"\$x\" = \"\$y\" ] || echo \"\$($up) \$x\"; y=\$x; done"
    else c="sleep $d; x=\$(screencap | $row)"; fi
    timeout 90 "$ADB" shell "echo 1 > /proc/sys/kernel/sysrq; echo \"\$($up) Save\"; input tap $xy; $c; echo \"\$($up) \$x at the reset\"; sleep 0.03; echo b > /proc/sysrq-trigger" < /dev/null 2> /dev/null | tr -d '\r' > "$S/page"
    sed "s/$shut/FORM CLOSED/; s/^/      /" "$S/page"; owner_goes; back_up; ours_opens 0 'first test vault'
    is='NOT there'; ! grep -q "save$i.example" "$S/open-0" || is=there
    closed=no; ! grep -q "$shut at the reset" "$S/page" || closed=yes
    [ "$closed" != yes ] || { said=$((said + 1)); [ "$is" = there ] || lost=$((lost + 1)); }
    say "  the form had closed: $closed; the login is $is; those before: $(for j in $kept; do grep -q "save$j.example" "$S/open-0" && printf '%s ' $j || printf '%s-GONE ' $j; done)"; [ "$is" != there ] || kept="$kept $i"
done
say "the page said it $said times, and $lost of those were lost"; red=$lost; [ $said -ge 4 ] || wrong "too few looks at a closed form"
