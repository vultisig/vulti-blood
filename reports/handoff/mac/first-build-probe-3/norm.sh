#!/bin/zsh
# norm.sh A B: what two runs of one script showed, without times, pointers, sizes and the made passwords
n(){ grep -v -e '^\[vulti\]' -e ApplePersistence -e '^RESULT' -e AXScroll -e AXValueInd -e DateTimeArea $1 | sed -E 's/^ *[0-9]+  //; s/ +[0-9]+ ms / /; s/0x[0-9a-f]+/PTR/g; s/[0-9]+ seconds left/N seconds left/; s/at [0-9]+ started/started/; s/today [0-9:]+/today T/g; s/at [0-9]+:[0-9]+/at T/g; s/[0-9]+ bytes/N bytes/; s/AXStaticText [0-9]{3} [0-9]{3}$/AXStaticText CODE/; s/windows .*elements/elements/; s/AXMenuButton.*|AXPopUpButton more.*|AXButton (Inbox|Settings)|AXTextField Search|AXButton Search//; s/AX(TextField|StaticText) [A-Z][a-z]+[A-Z][a-z]+[A-Z][A-Za-z0-9*!%&@#]+$/MADE/; s/about [0-9]+ [a-z]+ to guess/G/'; }
diff <(n $1) <(n $2)
