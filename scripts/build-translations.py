#!/usr/bin/env python3
"""Rebuild NeoPaste/Localizable.xcstrings from packaging/translations.txt.

The text file is the source: one block per string, the English text after "= ",
then German, French, Spanish and Turkish, one per line. Edit it, then run

    python3 scripts/build-translations.py

The script refuses a translation whose placeholders (%@, %lld) differ from the English.
"""
import json
import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
SOURCE = ROOT / "packaging" / "translations.txt"
CATALOG = ROOT / "NeoPaste" / "Localizable.xcstrings"
LANGUAGES = ["de", "fr", "es", "tr"]


def placeholders(text):
    return sorted(re.sub(r"\d+\$", "", match) for match in re.findall(r"%(?:\d+\$)?(?:lld|@|lf|%)", text))


def main():
    strings = {}
    lines = SOURCE.read_text(encoding="utf-8").splitlines()
    index = 0
    problems = []
    while index < len(lines):
        line = lines[index]
        if not line.startswith("= "):
            index += 1
            continue
        key = line[2:]
        block = lines[index + 1:index + 1 + len(LANGUAGES)]
        index += 1 + len(LANGUAGES)
        if len(block) < len(LANGUAGES) or any(not text or text.startswith("= ") for text in block):
            problems.append(f"incomplete block: {key}")
            continue
        entry = {}
        for language, text in zip(LANGUAGES, block):
            if placeholders(text) != placeholders(key):
                problems.append(f"{language}: placeholders differ in: {key}")
            entry[language] = {"stringUnit": {"state": "translated", "value": text}}
        strings[key] = {"localizations": entry}
    if problems:
        sys.exit("\n".join(problems))
    catalog = {"sourceLanguage": "en", "strings": dict(sorted(strings.items())), "version": "1.0"}
    CATALOG.write_text(json.dumps(catalog, ensure_ascii=False, indent=2, sort_keys=True) + "\n", encoding="utf-8")
    print(f"{len(strings)} strings, {len(LANGUAGES)} languages -> {CATALOG.relative_to(ROOT)}")


if __name__ == "__main__":
    main()
