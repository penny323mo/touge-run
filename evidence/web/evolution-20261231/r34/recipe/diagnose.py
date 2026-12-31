"""Generate the same measured lap script plus rAF phases for an independent diagnostic."""
from pathlib import Path
import sys
base,root=map(Path,sys.argv[1:])
body=base.read_text()
for old,new in [
    ('  const query =',"""  await p.addInitScript(require('./sizes.js'))
  await p.addInitScript(require('./raf.js'))
  const query ="""),
    ('      startedUtcMs: performance.timeOrigin + t0,',"""      phaseProbe: window.phaseProbe(),
      startedUtcMs: performance.timeOrigin + t0,""")]:
    assert body.count(old)==1
    body=body.replace(old,new)
(root/'drive-probe.cjs').write_text(body)
