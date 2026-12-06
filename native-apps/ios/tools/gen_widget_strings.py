#!/usr/bin/env python3
"""Widget and Live Activity strings. Sources: docs/i18n/strings-widgets.json (owned here) plus every `widget_*` / `activity_*` key of
docs/i18n/strings.json (merged, the other file wins nothing: duplicates are an error). Writes
  FamilyHugWidgets/Localizable.xcstrings   (the extension's own catalog)
  FamilyHug/Widgets.xcstrings              (same content, table "Widgets": the app's DEBUG gallery resolves through `W`)
Usage: tools/gen_widget_strings.py [--check [--langs vi,en,ja,ko]]   (--check: report only, also verifies every key Swift uses exists)
ja/ko are added later: add the keys to strings-widgets.json; see docs/native-a11y.md."""
import json, re, sys, pathlib

root = pathlib.Path(__file__).resolve().parents[1]
docs = root.parents[1] / "docs" / "i18n"
KEY = re.compile(r"^[a-z0-9]+(_[a-z0-9]+)*$")
SPEC = re.compile(r"%(?:(\d+)\$)?(@|lld)")
USED = re.compile(r'"((?:widget|activity)_[a-z0-9_]+)"')


def merged():
    own = json.loads((docs / "strings-widgets.json").read_text())
    main = {k: v for k, v in json.loads((docs / "strings.json").read_text()).items() if k.startswith(("widget_", "activity_"))}
    dup = sorted(set(own) & set(main))
    if dup: sys.exit(f"ERROR keys in both files: {dup}")
    return {**main, **own}


def catalog(data):
    langs = sorted({l for v in data.values() for l in v}, key=lambda l: (["vi", "en"] + sorted(set(l for v in data.values() for l in v) - {"vi", "en"})).index(l))
    strings = {k: {"extractionState": "manual", "localizations": {l: {"stringUnit": {"state": "translated", "value": v[l]}} for l in langs if l in v}}
               for k, v in sorted(data.items())}
    return json.dumps({"sourceLanguage": "vi", "version": "1.0", "strings": strings}, ensure_ascii=False, indent=1) + "\n", langs


def types(s):
    out, n = {}, 0
    for m in SPEC.finditer(s):
        n += 1
        out[int(m.group(1)) if m.group(1) else n] = m.group(2)
    return out


def main():
    data = merged()
    text, present = catalog(data)
    if "--check" not in sys.argv:
        (root / "FamilyHugWidgets" / "Localizable.xcstrings").write_text(text)
        (root / "FamilyHug" / "Widgets.xcstrings").write_text(text)
        print(f"{len(data)} keys -> FamilyHugWidgets/Localizable.xcstrings, FamilyHug/Widgets.xcstrings ({', '.join(present)})")
        return 0
    langs = sys.argv[sys.argv.index("--langs") + 1].split(",") if "--langs" in sys.argv else ["vi", "en"]
    errors = []
    for k, v in data.items():
        if not KEY.match(k): errors.append(f"bad key {k}")
        for l in langs:
            if not v.get(l, "").strip(): errors.append(f"{k}: missing {l}")
        for l in langs[1:]:
            if l in v and types(v[l]) != types(v.get(langs[0], "")): errors.append(f"{k}: placeholders differ")
    used = set()
    for d in ("Shared", "FamilyHugWidgets", "FamilyHug"):
        for f in (root / d).rglob("*.swift"):
            used |= set(USED.findall(f.read_text()))
    for k in sorted(used - set(data)): errors.append(f"used in Swift but not defined: {k}")
    for k in sorted(set(data) - used): print("WARN unused key:", k)
    for e in errors: print("ERROR", e)
    print(f"{len(data)} keys, {len(errors)} errors")
    return 1 if errors else 0


sys.exit(main())
