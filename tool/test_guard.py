"""Mỗi ràng buộc trong guard.py phải thật sự bắt được vi phạm."""
import pathlib
import shutil
import tempfile
import unittest

import guard

GOC = pathlib.Path(__file__).resolve().parent.parent
KOTLIN = "android/app/src/main/kotlin/vn/thanh/chandauso/RuleStore.kt"
MANIFEST = "android/app/src/main/AndroidManifest.xml"


class TestGuard(unittest.TestCase):
    def setUp(self):
        tam = tempfile.TemporaryDirectory()
        self.addCleanup(tam.cleanup)
        self.root = pathlib.Path(tam.name)
        shutil.copytree(GOC / "android/app/src", self.root / "android/app/src")
        for f in ("pubspec.yaml", "firebase.json", "firestore.rules", "lib/services/report.dart"):
            (self.root / f).parent.mkdir(parents=True, exist_ok=True)
            shutil.copy(GOC / f, self.root / f)

    def sua(self, file, cu, moi):
        p = self.root / file
        s = p.read_text(encoding="utf-8")
        self.assertIn(cu, s)
        p.write_text(s.replace(cu, moi, 1), encoding="utf-8")

    def bat_duoc(self, chu):
        loi = guard.kiem(self.root)
        self.assertEqual(len(loi), 1, loi)
        self.assertIn(chu, loi[0])

    def test_repo_hien_tai_dat(self):
        self.assertEqual(guard.kiem(self.root), [])

    def test_quyen_danh_ba(self):
        self.sua(MANIFEST, "<application",
                 '<uses-permission android:name="android.permission.READ_CONTACTS" />\n<application')
        self.bat_duoc("READ_CONTACTS")

    def test_firebase_sdk(self):
        self.sua("pubspec.yaml", "dependencies:\n", "dependencies:\n  firebase_auth: ^6.0.0\n")
        self.bat_duoc("firebase_auth")

    def test_cloud_functions(self):
        self.sua("firebase.json", "{", '{"functions": {},')
        self.bat_duoc("functions")

    def test_goi_mang_trong_kotlin(self):
        self.sua(KOTLIN, "import android.util.Log", "import android.util.Log\nimport java.net.URL")
        self.bat_duoc("RuleStore.kt")

    def test_han_muc_lech(self):
        self.sua("lib/services/report.dart", "toiDaMoiNgay = 10", "toiDaMoiNgay = 20")
        self.bat_duoc("Hạn mức")


if __name__ == "__main__":
    unittest.main(verbosity=2)
