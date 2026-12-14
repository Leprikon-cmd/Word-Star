import hashlib
import plistlib
import sys
import tempfile
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from verify_release_app import verify_app


class ReleaseAppVerificationTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.app = Path(self.temp.name) / "Word Star.app"
        self.app.mkdir()
        with (self.app / "Info.plist").open("wb") as stream:
            plistlib.dump({
                "CFBundleShortVersionString": "1.5",
                "CFBundleVersion": "19",
                "CFBundleIdentifier": "CorlasnbIe.Word-Star",
                "CFBundleExecutable": "Word Star",
            }, stream)
        (self.app / "Word Star").write_bytes(b"executable fixture")
        self.dictionary = self.app / "dictionary.json"
        self.dictionary_bytes = b'[{"word":"test"}]\n'
        self.dictionary.write_bytes(self.dictionary_bytes)
        self.expected_hash = hashlib.sha256(self.dictionary_bytes).hexdigest()

    def tearDown(self):
        self.temp.cleanup()

    def test_accepts_expected_metadata_and_dictionary(self):
        values = verify_app(self.app, self.expected_hash)
        self.assertEqual(values["version"], "1.5")
        self.assertEqual(values["build"], "19")
        self.assertEqual(values["bundle_id"], "CorlasnbIe.Word-Star")
        self.assertEqual(values["dictionary_sha256"], self.expected_hash)

    def test_rejects_missing_dictionary(self):
        self.dictionary.unlink()
        with self.assertRaisesRegex(ValueError, "Missing bundled dictionary"):
            verify_app(self.app, self.expected_hash)

    def test_rejects_substituted_dictionary(self):
        self.dictionary.write_bytes(b'[{"word":"changed"}]\n')
        with self.assertRaisesRegex(ValueError, "dictionary_sha256"):
            verify_app(self.app, self.expected_hash)

    def test_rejects_partial_app_without_executable(self):
        (self.app / "Word Star").unlink()
        with self.assertRaisesRegex(ValueError, "Missing app executable"):
            verify_app(self.app, self.expected_hash)


if __name__ == "__main__":
    unittest.main()
