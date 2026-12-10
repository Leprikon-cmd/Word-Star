#!/usr/bin/env python3
"""Read-only feasibility audit for WS-007 against the active dictionary."""
import argparse
import itertools
import json
import re
from collections import defaultdict
from pathlib import Path


def stars(length):
    if 2 <= length <= 3:
        return 5
    if length == 4:
        return 10
    if length == 5:
        return 20
    if length == 6:
        return 30
    if length == 7:
        return 50
    return 50 + (length - 7) * 10 if length > 7 else 0


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--dictionary", required=True, type=Path)
    parser.add_argument("--source", type=Path, default=Path(__file__).parents[1])
    args = parser.parse_args()

    allowed_authors = {"С. И. Ожегов", "А. П. Евгеньева", "В. И. Даль", "нет"}
    words = set()
    for item in json.loads(args.dictionary.read_text(encoding="utf-8")):
        author = item.get("author", "")
        definition = item.get("definition", "").strip()
        if (not definition or author == "нет") and "нет" not in allowed_authors:
            continue
        if {part.strip() for part in author.split(",")} & allowed_authors:
            words.add(item["word"].lower())

    source = (args.source / "Word Star/Managers/GameProgressManager.swift").read_text(encoding="utf-8")
    goals_match = re.search(r"campaignStarGoals:\s*\[Int:\s*Int\]\s*=\s*\[([^]]+)\]", source)
    assert goals_match, "Campaign star goals must be declared in AtlasJourney.campaignStarGoals"
    campaign_goals = {int(k): int(v) for k, v in re.findall(r"(\d+)\s*:\s*(\d+)", goals_match.group(1))}
    pattern = re.compile(r'^\s*row\((\d+), "([^"]+)", \[([^\]]+)\], "([^"]*)", "([^"]+)", (\d+)(?:, answer: "([^"]+)")?\)', re.M)
    missions = []
    for match in pattern.finditer(source):
        mission_id, letters, core, _clue, _title, chapter, answer = match.groups()
        core_words = set(re.findall(r'"([^"]+)"', core))
        missions.append((int(mission_id), letters, core_words, answer or next(iter(core_words)), int(chapter)))
    assert len(missions) == 35, f"Expected 35 authored missions, found {len(missions)}"

    by_symbols = defaultdict(list)
    for word in words:
        if 2 <= len(word) <= 5:
            by_symbols[frozenset(word)].append(word)
    for letter_count, target in ((7, 200), (9, 350)):
        viable = 0
        required_finds = []
        bases = [word for word in words if len(word) == letter_count]
        for seed in bases:
            symbols = tuple(set(seed))
            pool = set()
            for size in range(1, len(symbols) + 1):
                for subset in itertools.combinations(symbols, size):
                    pool.update(by_symbols[frozenset(subset)])
            pool.discard(seed)
            short_points = sum(stars(len(word)) for word in pool)
            if len(pool) >= letter_count and short_points >= target:
                viable += 1
                point_values = sorted((stars(len(word)) for word in pool), reverse=True)
                required_finds.append(next(index for index in range(1, len(point_values) + 1)
                                           if sum(point_values[:index]) >= target))
        assert viable, f"No {letter_count}-letter board can reach {target} base stars"
        middle = sorted(required_finds)[len(required_finds) // 2]
        print(f"ordinary {letter_count}-letter: {target}★ without seed or >5-letter words; viable bases {viable}/{len(bases)}; best-value finds needed {min(required_finds)}–{max(required_finds)}, median {middle}")

    mission_counts = defaultdict(int)
    for mission_id, letters, core_words, answer, chapter in missions:
        mission_counts[chapter] += 1
        symbols = set(letters)
        valid = {word for word in words if len(word) >= 2 and set(word) <= symbols}
        assert core_words <= valid, f"Mission {mission_id} missing authored words: {core_words - valid}"
        if mission_id == 1:
            assert core_words == {"сон", "нос"}
            continue
        letter_count = len(letters)
        word_goal = letter_count if letter_count in (5, 7, 9) else 3
        star_goal = campaign_goals[letter_count]
        assert answer in valid, f"Mission {mission_id} answer is not accepted"
        assert len(valid) >= word_goal, f"Mission {mission_id} has only {len(valid)} valid words"
        assert sum(stars(len(word)) for word in valid) >= star_goal, f"Mission {mission_id} cannot reach {star_goal} stars"
        assert stars(len(answer)) < star_goal and word_goal > 1, f"Mission {mission_id} can finish on the answer alone"
    assert [mission_counts[index] for index in range(1, 5)] == [5, 10, 10, 10]
    print(f"campaign: all 35 missions checked; playable groups {[mission_counts[i] for i in range(1, 5)]}; mission 1 SON unchanged")


if __name__ == "__main__":
    main()
