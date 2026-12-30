"""Check recorded frames, not frame pacing. Exclude three intentional edits.
Detect severe visible field flashes, then inspect the largest transition.
Local shimmering and sub-frame stalls require separate checks.
"""
import json
from pathlib import Path
from statistics import mean
from subprocess import check_output
import sys


def motion(path):
    raw = check_output(["ffmpeg","-loglevel","error","-nostdin","-i",str(path),
                        "-vf","crop=640:148:102:74,scale=16:4:flags=area,format=gray",
                        "-fps_mode","passthrough","-f","rawvideo","pipe:1"])
    frames = [raw[i:i+64] for i in range(0,len(raw),64)]
    assert len(raw)%64 == 0 and len(frames)%4==0 and len(frames)>=948
    count = len(frames)//4
    shifts, extremes = [], []
    for i,row in enumerate(frames):
        if max(row)<6 or min(row)>248:
            extremes.append(i)
        if i%count:
            before = frames[i-1]
            delta = [abs(x-y) for x,y in zip(row,before)]
            shifts.append((round(mean(delta),2),i))
    shifts.sort(reverse=True)
    return dict(frames=len(frames),compared=len(shifts),near_black_or_white=extremes,
                largest_change=shifts[0][0],at_frame=shifts[0][1],seconds=shifts[0][1]/25,
                mean_abs_change=round(mean(row[0] for row in shifts),2))


if __name__ == "__main__":
    root=Path(__file__).resolve().parents[1]
    result={name:motion(root/name/"drive.mp4") for name in sys.argv[1:]}
    print(json.dumps(result,indent=2))
    assert len(result)==2 and all(not res["near_black_or_white"] for res in result.values())
