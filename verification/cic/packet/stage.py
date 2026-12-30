"""Read the local implementation and its bound, keeping the original signatures."""
from pathlib import Path
import sys

quic = Path(sys.argv[1]) / 'blood/net/iroh/quic'
dst = Path(sys.argv[2]) / 'apps/vproof'
limit, = [line for line in (quic/'varint.blood').read_text().splitlines()
          if line.startswith('pub const MAX_VARINT:')]
src = (quic/'packet_number.blood').read_text()
start = src.index('@inline(always)\npriv fn packet_number_len(')
end = src.index('\n}', start) + 2
(dst / 'body.blood').write_text(f'namespace vproof\n\n{limit}\n\n{src[start:end]}\n')
