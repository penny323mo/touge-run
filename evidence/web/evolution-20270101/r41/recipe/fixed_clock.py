"""Make a deterministic version of the existing camera driver, external to the game."""
from pathlib import Path
import sys

src = Path(__file__).resolve().parents[3]/'evolution-20261231/r31/recipe/views.gd'
code = src.read_text()
entry = '\troot.add_child(main)'
done = '\tawait create_timer(.32, true).timeout'
assert code.count(entry) == code.count(done) == 1
code = code.replace(entry, '''\tseed(4100)
\troot.add_child(main)''')
# With fixed FPS the game clock can reach .32 seconds before the actual
# mixer buffer drains. Give the driver real time *after* all captures.
code = code.replace(done, '''\tawait process_frame
\tvar until := Time.get_ticks_msec()+600
\twhile Time.get_ticks_msec()<until:
\t\tOS.delay_msec(20)
\t\tawait process_frame''')
with Path(sys.argv[1]).open('x') as out:
    out.write(code)
