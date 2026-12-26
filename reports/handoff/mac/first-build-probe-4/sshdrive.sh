#!/bin/zsh
# sshdrive.sh SOCKET: when the probe says its test agent is up: list, sign once, declined, allowed, again. Reads no key file but the public line the agent lists.
X=/private/tmp/claude-501/s/599319929471/scratchpad/mac3/a4/xfer; export SSH_AUTH_SOCK=$1; W=$X/ssh.$$; mkdir -p $W
for i in {1..300}; do [ -e $X/sshready ] && break; sleep 0.2; done
/usr/bin/ssh-add -l; echo "list exit $?"; /usr/bin/ssh-add -L > $W/k.pub; echo "test message" > $W/m; echo "probe $(cat $W/k.pub)" > $W/allowed
one(){ rm -f $W/m.sig; s=$(date +%s); /usr/bin/ssh-keygen -Y sign -f $W/k.pub -n file $W/m > $W/o 2>&1; echo "$1: sign exit $?, $(($(date +%s)-s)) s, $(tail -1 $W/o | cut -c1-90)"
 [ -f $W/m.sig ] && { /usr/bin/ssh-keygen -Y verify -f $W/allowed -I probe -n file -s $W/m.sig < $W/m; echo "$1: verify exit $?"; }; sleep 1.5; }
one "sign once"; one declined; one "allowed for 15 minutes"; one "again, no question"
echo "other message" > $W/n; /usr/bin/ssh-keygen -Y verify -f $W/allowed -I probe -n file -s $W/m.sig < $W/n > /dev/null 2>&1; echo "another message with that signature: verify exit $?"
touch $X/sshdone; rm -rf $W
