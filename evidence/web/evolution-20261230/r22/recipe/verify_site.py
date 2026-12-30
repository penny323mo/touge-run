"""Compare HTTP bodies after transfer decoding. Include the manifest and sums."""
import argparse
from concurrent.futures import ThreadPoolExecutor
import hashlib
import json
from pathlib import Path
import subprocess
from urllib.parse import quote

parser = argparse.ArgumentParser()
parser.add_argument("folder", type=Path)
parser.add_argument("site", help="Site root with trailing slash")
parser.add_argument("receipt", type=Path)
args = parser.parse_args()
if not args.site.endswith("/"):
    parser.error("Missing project subdirectory slash")
manifest = json.loads((args.folder/"BUILD_MANIFEST.json").read_bytes())
expected = {f["path"]:f["sha256"] for f in manifest["files"]}
# GitHub's build switch is in the tree but is not served as public content.
del expected[".nojekyll"]
for key in ["BUILD_MANIFEST.json", "SHA256SUMS"]:
    expected[key] = hashlib.sha256((args.folder/key).read_bytes()).hexdigest()


def fetch(item):
    name, digest = item
    url = args.site + quote(name)
    command = ["curl", "--compressed", "-fsS", "--max-time", "120", url]
    computed = hashlib.sha256()
    with subprocess.Popen(command,stdout=subprocess.PIPE,stderr=subprocess.DEVNULL) as response:
        while data := response.stdout.read(131072):
            computed.update(data)
    return dict(path=name, expected=digest, observed=computed.hexdigest(), exit=response.returncode)


with ThreadPoolExecutor(4) as pool:
    checks = list(pool.map(fetch,expected.items()))
errors = [r["path"] for r in checks if r["exit"] or r["expected"]!=r["observed"]]
report = dict(url=args.site, sha=manifest["build_sha256"],count=len(checks), errors=errors, files=checks)
args.receipt.write_text(json.dumps(report,indent=2)+"\n")
print("HTTP",report["sha"],len(checks),"files",len(errors),"differences",errors[:12])
if errors:
    raise SystemExit(1)
