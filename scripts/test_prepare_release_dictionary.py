import unittest
import json
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from prepare_release_dictionary import filter_entries


class ReleaseDictionaryFilterTests(unittest.TestCase):
    def test_removes_service_text_even_when_definition_is_nonempty(self):
        entries = [
            {"word": "слово", "definition": "толкование", "author": "В. И. Даль"},
            {"word": "список", "definition": "словарь гитхаба", "author": "нет"},
        ]
        self.assertEqual(filter_entries(entries), entries[:1])

    def test_keeps_three_supported_sources_and_combined_signatures(self):
        entries = [
            {"word": "ожегов", "definition": "смысл", "author": "С. И. Ожегов"},
            {"word": "евгеньева", "definition": "смысл", "author": "А. П. Евгеньева"},
            {"word": "даль", "definition": "смысл", "author": "В. И. Даль"},
            {"word": "общее", "definition": "смысл\n/В. И. Даль/", "author": "А. П. Евгеньева, В. И. Даль"},
        ]
        self.assertEqual(filter_entries(entries), entries)

    def test_refuses_unrecognized_source_and_empty_definition(self):
        with self.assertRaises(ValueError):
            filter_entries([{"word": "x", "definition": "y", "author": "неизвестен"}])
        with self.assertRaises(ValueError):
            filter_entries([{"word": "x", "definition": "  ", "author": "В. И. Даль"}])
        with self.assertRaises(ValueError):
            filter_entries([{"word": "x", "definition": "y", "author": "В. И. Даль, неизвестен"}])

    def test_release_dictionary_keeps_real_seven_and_nine_letter_targets_reachable(self):
        source = Path(__file__).resolve().parents[1] / "Word Star" / "dictionary.json"
        self.assertTrue(source.is_file(), "Prepare the ignored Release dictionary before this integration check")
        entries = json.loads(source.read_text(encoding="utf-8"))
        words = {item["word"].lower() for item in entries}
        self.assertEqual(len(entries), 111_312)
        self.assertEqual(len(words), 111_312)
        stars = {2: 5, 3: 5, 4: 10, 5: 20}
        for seed, target in [("простак", 200), ("обскурант", 350)]:
            self.assertIn(seed, words)
            playable = {word for word in words if len(word) >= 2 and set(word).issubset(set(seed))}
            short_medium = {word for word in playable if 2 <= len(word) <= 5 and word != seed}
            points = sum(stars[len(word)] for word in short_medium)
            self.assertGreaterEqual(len(playable), len(seed))
            self.assertGreaterEqual(points, target, f"{seed}: {points} available, target {target}")


if __name__ == "__main__":
    unittest.main()
