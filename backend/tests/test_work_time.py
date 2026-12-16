"""PC-15 の期間境界、担当者、完了時間の検証。実運用DBには接続しない。"""

import sys
import unittest
from datetime import date
from pathlib import Path
from tempfile import TemporaryDirectory

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))

from app.android.db import AndroidInspectionDB  # noqa: E402


class WorkTimeTest(unittest.TestCase):
    day = date(2026, 11, 13)

    def setUp(self):
        directory = TemporaryDirectory()
        self.addCleanup(directory.cleanup)
        self.db = AndroidInspectionDB(Path(directory.name) / "work.sqlite3")
        with self.db.connect() as conn:
            conn.execute("INSERT INTO received_devices(id, received_by, received_at) VALUES(1,1,?)",
                         ("2026-11-12T14:00:00.000000Z",))
            conn.executemany("""
                INSERT INTO stage_runs(device_id, staff_id, stage_code, started_at, finished_at)
                VALUES(1, ?, ?, ?, ?)
            """, [
                (1, "RECEPTION", "2026-11-12T14:59:59.000000Z", "2026-11-12T15:00:00.000000Z"),
                (1, "RECEPTION", "2026-11-12T15:00:00.000000Z", "2026-11-12T15:00:40.000000Z"),
                (2, "RECEPTION", "2026-11-13T10:00:00.000000Z", "2026-11-13T10:01:00.000000Z"),
                (1, "INTERNAL", "2026-11-13T14:59:59.000000Z", None),
                (2, "APPEARANCE", "2026-11-13T15:00:00.000000Z", "2026-11-13T15:03:00.000000Z"),
            ])

    def test_jst_boundaries_and_unfinished_stage(self):
        result = self.db.work_time(self.day, self.day)
        self.assertEqual(result["summary"], [{"stage": "受付", "count": 2, "average": 50, "total": 100}])
        self.assertEqual([r["seconds"] for r in result["records"]], [None, 60, 40])
        self.assertIsNone(result["records"][0]["inventory_code"])

    def test_combined_filters(self):
        result = self.db.work_time(self.day, self.day, staff_id=2, stage="RECEPTION")
        self.assertEqual(len(result["records"]), 1)
        self.assertEqual(result["summary"][0]["total"], 60)
        self.assertEqual(self.db.work_time(self.day, self.day, staff_id=2, stage="INTERNAL")["records"], [])
