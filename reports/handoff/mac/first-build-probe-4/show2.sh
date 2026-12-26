#!/bin/zsh
# show2.sh LOG [WIDTH]: the same, trees cut of what the list always has
/private/tmp/claude-501/s/599319929471/scratchpad/mac3/a4/show.sh $1 ${2:-190} | grep -v -e 'AXRadioButton' -e 'AXTextField Search' -e 'AXHeading [A-Z]$' -e 'AXStaticText Recent' -e 'AXButton \(Password health\|Get\|Unlock\|Scan\|Clear\)' -e ' ok   \(savekey\|waitfile\|wait\|press Lock\)' -e 'AXStaticText \(VULTI\|A private vault\|Version\)' -e AXImage -e 'AXWindow Vulti Blood' -e 'ok   tree'
