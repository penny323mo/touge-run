"""Specialise existing browser drivers for this route. No changes to the game or site."""
import os
import sys
from pathlib import Path


def using(source, name, *pairs):
    script=Path(source).read_text()
    for a,b,count in pairs:
        assert script.count(a)==count,(a,script.count(a))
        script=script.replace(a,b)
    with (out/name).open("x") as f:
        f.write(script)


if __name__=="__main__":
    out=Path(sys.argv[1])
    assert out.is_relative_to(Path(os.environ["TMPDIR"]))
    out.mkdir()
    using("tests/web/pages_handoff.cjs","handoff.cjs",
          ("data-launch=macau","data-launch=twisk",2),("course_trk15.pck","course_trk17.pck",3),
          ("TRK-15","TRK-17",1))
    using("evidence/web/evolution-20261231/r38/recipe/restart.cjs","restart.cjs",
          ("published Tokyo track","published Route Twisk",1),
          ("data-launch=tokyo","data-launch=twisk",1),("TRK-18","TRK-17",1))
    trace="evidence/web/evolution-20270101/r39/recipe/trace.cjs"
    # The grid is already on a tight left turn. For WebKit hold the
    # keyboard briefly as speed rises. Chromium exercises two real fingers.
    approach=("     } else await input(point)", """     } else {
       await input(point)
       if(wk && choice==='17' && name==='ArrowUp'){
         await p.waitForFunction(()=>window.__tougeRun.telemetry.speed_kmh>=25,null,{timeout:15000})
         await p.keyboard.down('ArrowLeft')
         try {
           await p.waitForFunction(()=>window.__tougeRun.telemetry.speed_kmh>=33,null,{timeout:7000})
         } finally {await p.keyboard.up('ArrowLeft')}
       }
     }""",1)
    stamp=("if(turn)result.turnLeftPx=turn",
           "if(turn)result.turnLeftPx=turn; if(wk && choice==='17')result.leftFromToKmh=[25,33]",1)
    using(trace,"rain.cjs",approach,stamp)
    using(trace,"day.cjs",approach,stamp,("&time=night&weather=rain","&time=day&weather=clear",1),
        ("assert.equal(start.rain,entrance==='link')","assert.equal(start.rain,false);assert.equal(start.time,'day')",1))
