"""Small, offline tests for two successive releases, including truncated fallback packs."""
import json
from pathlib import Path
import sys
from tempfile import TemporaryDirectory
import unittest

sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "tools"))
from package_update import PARTS, SHELL, assemble, inspect, inventory, manifest_digest, verify
from still_gallery import ICONS, PAGES, gallery_rows


def seal(root, meta):
    rows, sums, sha = inventory(root)
    data = dict(meta, files=rows, total_bytes=sum(r["bytes"] for r in rows), build_sha256=sha)
    (root / "BUILD_MANIFEST.json").write_text(json.dumps(data))
    (root / "SHA256SUMS").write_bytes(sums)


def runtime(root, i):
    tag = f"g_acdc{i}_123"
    for part in PARTS:
        (root / (tag + "." + part)).write_text(tag)
    packs = root / "packs" / tag
    packs.mkdir(parents=True)
    (packs / "packs.json").write_text('{"trk_15":3}')
    (packs / "trk_15.pck").write_text("abc")
    return tag


def build(root, i, previous=False):
    root.mkdir()
    tag = runtime(root, i)
    for name in SHELL - {".nojekyll"}:
        (root / name).write_text(name)
    (root / "index.html").write_text('{"executable":"' + tag + '"} showroom_0000000000000000.jpg')
    (root / "showroom_0000000000000000.jpg").write_text("cover")
    meta = dict(built_utc=f"2026-12-0{i}T00:00:00Z", export_mode="release",
                dirty_tracked_files=0, untracked_input_files=0)
    if previous:
        (root / ".nojekyll").touch()
        core = inventory(root)[2]
        old = runtime(root, i - 1)
        for path in PAGES | ICONS:
            (root / path).write_text("still")
        keep = gallery_rows(inventory(root)[0])
        sha = manifest_digest(keep)
        meta.update(previous_runtime=old, game_sha256=core, archive_sha256=sha,
                    r28_gallery=dict(archive_sha256=sha, count=len(keep)))
    else:
        (root / "vercel.json").write_text("{}")
    seal(root, meta)


class Rotation(unittest.TestCase):
    def setUp(self):
        tmp = TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        p = Path(tmp.name)
        self.site, self.raw, self.out = p / "old", p / "raw", p / "out"
        build(self.site, 2, True)
        build(self.raw, 3)

    def test_rotate_twice(self):
        assemble(self.site, self.raw, self.out)
        last = self.out.with_name("last")
        next_game = self.raw.with_name("next")
        build(next_game, 4)
        assemble(self.out, next_game, last)
        self.assertEqual(inspect(last, True)[1], inspect(self.site, True)[1])
        tags = {"g_acdc3_123", "g_acdc4_123"}
        self.assertEqual({p.stem for p in last.glob("*.wasm")}, tags)
        self.assertEqual({p.name for p in (last / "packs").iterdir()}, tags)
        self.assertFalse((last / "vercel.json").exists())

    def test_reject_foreign_or_truncated_files_even_after_manifest_update(self):
        for root, path in ((self.site, "g_acdc0_123.js"), (self.site, "movie.mp4"),
                           (self.site, "packs/g_acdc1_123/trk_15.pck"), (self.raw, "other.jpg"),
                           (self.raw, "packs/g_acdc3_123/trk_15.pck"), (self.site, "light.html"),
                           (self.raw, "showroom_0000000000000000.jpg")):
            with self.subTest(path=path):
                meta = verify(root)
                f = root / path
                before = f.read_bytes() if f.exists() else None
                f.write_bytes(b"x")
                seal(root, meta)
                with self.assertRaises(ValueError):
                    assemble(self.site, self.raw, self.out)
                self.assertFalse(self.out.exists())
                if before is None:
                    f.unlink()
                else:
                    f.write_bytes(before)
                seal(root, meta)

    def test_roadbook_refresh_requires_the_survey_imagery(self):
        with self.assertRaisesRegex(ValueError, "Roadbook imagery"):
            assemble(self.site, self.raw, self.out, refresh_hong_kong=True)
        self.assertFalse(self.out.exists())

    def test_never_stage_in_a_source_tree(self):
        for source in (self.raw, self.site):
            with self.assertRaisesRegex(ValueError, "outside both inputs"):
                assemble(self.site, self.raw, source / "release")
            self.assertFalse((source / "release").exists())

    def test_no_clobber_or_duplicate(self):
        copy = self.out.with_name("same")
        build(copy, 2)
        with self.assertRaises(ValueError):
            assemble(self.site, copy, self.out)
        self.out.mkdir()
        (self.out / "existing").write_text("safe")
        with self.assertRaises(ValueError):
            assemble(self.site, self.raw, self.out)
        self.assertEqual((self.out / "existing").read_text(), "safe")


if __name__ == "__main__":
    unittest.main()
