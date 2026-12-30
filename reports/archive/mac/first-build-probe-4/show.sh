#!/bin/zsh
# show.sh LOG [WIDTH]: a run's log without the noise
grep -v -e '^\[vulti\]' -e 'AXScroll' -e AXValueInd -e ' ok   \(sleep\|nav\|axout\|press Unlock\|type\) ' -e AXMenuButton -e 'AXButton \(Inbox\|Settings\|Lock\)$' -e SegmentControl -e 'No backup yet' -e RESULT -e ApplePers -e 'AXRadioG' -e 'AXStaticText software key' -e 'AXButton Help' /private/tmp/claude-501/s/599319929471/scratchpad/mac3/a4/runs/$1.log | sed 's/^ *//' | cut -c1-${2:-200} | tail -n +3
