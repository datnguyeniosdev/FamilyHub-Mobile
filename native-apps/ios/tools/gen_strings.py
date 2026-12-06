#!/usr/bin/env python3
"""FamilyHug strings: ONE source, docs/i18n/strings.json = {"english_snake_key": {"vi": "...", "en": "...", "ja": "...", "ko": "..."}}.
Usage: tools/gen_strings.py                       write FamilyHug/Localizable.xcstrings (every language present in the file)
       tools/gen_strings.py --check [--langs vi,en,ja,ko]   report only; exit 1 when a key is missing/incomplete or Swift has a leftover Vietnamese literal
Placeholders: %@ for text, %lld for integers (%1$@ when the order differs between languages). Same placeholders in every language."""
import json, re, sys, pathlib

root = pathlib.Path(__file__).resolve().parents[1]
src = root.parents[1] / "docs" / "i18n" / "strings.json"
cat_file = root / "FamilyHug" / "Localizable.xcstrings"
KEY = re.compile(r"^[a-z0-9]+(_[a-z0-9]+)*$")
VI = re.compile(r"[ăâđêôơưĂÂĐÊÔƠƯàáảãạằắẳẵặầấẩẫậèéẻẽẹềếểễệìíỉĩịòóỏõọồốổỗộờớởỡợùúủũụừứửữựỳýỷỹỵ]")
SPEC = re.compile(r"%(?:(\d+)\$)?(@|lld)")
# Where a string literal is a key reference.
REF = re.compile(r"(?<![\w.])(?:tr|L|Text|Button|Label|SectionTitle|Toggle|Picker|DatePicker|TextField|SecureField|Link|EmptyState)\(\s*(?:title:\s*|message:\s*)?$"
                 r"|\.(?:navigationTitle|confirmationDialog|alert|accessibilityLabel|accessibilityHint|accessibilityValue)\($"
                 r"|(?<![\w.])A11y\.announce\($")
LABELLED = re.compile(r"\b(?:title|subtitle|message|label|hint|value|text|prompt|placeholder|button|help|error|spoken|detail|question|caption)\s*:\s*$")


def scan(code, line0=1):
    """Top-level string tokens of `code` (comments skipped): dicts with start,end,parts [('t',text)|('e',expr)]."""
    i, n, out = 0, len(code), []
    while i < n:
        if code.startswith("//", i):
            j = code.find("\n", i); i = n if j < 0 else j; continue
        if code.startswith("/*", i):
            j = code.find("*/", i); i = n if j < 0 else j + 2; continue
        if code.startswith('"""', i):
            j = code.find('"""', i + 3); i = n if j < 0 else j + 3; continue
        if code[i] == '"':
            tok, i = string(code, i); out.append(tok); continue
        i += 1
    return out


def string(code, i):
    start, parts, buf = i, [], ""
    i += 1
    while True:
        c = code[i]
        if c == "\\":
            if code[i + 1] == "(":
                if buf: parts.append(("t", buf)); buf = ""
                j, depth = i + 2, 1
                while depth:
                    ch = code[j]
                    if ch == '"': _, j = string(code, j); continue
                    depth += (ch == "(") - (ch == ")")
                    j += 1
                parts.append(("e", code[i + 2:j - 1])); i = j; continue
            buf += code[i:i + 2]; i += 2; continue
        if c == '"':
            if buf: parts.append(("t", buf))
            return {"start": start, "end": i + 1, "parts": parts}, i + 1
        buf += c; i += 1


def swift_files():
    for f in sorted(root.glob("Family*/**/*.swift")):
        s = str(f)
        if "Tests/" in s or "UITests/" in s or "FamilyHugTests" in s or "FamilyHugUITests" in s: continue
        yield f


def spec_types(s):
    out, n = {}, 0
    for m in SPEC.finditer(s):
        n += 1
        out[int(m.group(1)) if m.group(1) else n] = m.group(2)
    return out


def main():
    check = "--check" in sys.argv
    langs = ["vi", "en", "ja", "ko"]
    if "--langs" in sys.argv: langs = sys.argv[sys.argv.index("--langs") + 1].split(",")
    data = json.loads(src.read_text())
    if not check:
        present = sorted({l for v in data.values() for l in v}, key=lambda l: (["vi", "en"] + sorted(l for v in data.values() for l in v if l not in ("vi", "en"))).index(l))
        strings = {k: {"extractionState": "manual", "localizations": {l: {"stringUnit": {"state": "translated", "value": v[l]}} for l in present if l in v}}
                   for k, v in sorted(data.items())}
        cat_file.write_text(json.dumps({"sourceLanguage": "vi", "version": "1.0", "strings": strings}, ensure_ascii=False, indent=1) + "\n")
        print(f"{len(data)} keys -> {cat_file.relative_to(root)} ({', '.join(present)})")
        return 0
    errors = []
    # (b) every key complete, same placeholders
    for k, v in data.items():
        if not KEY.match(k): errors.append(f"bad key (lowercase ascii words joined by _): {k}")
        for l in langs:
            if not v.get(l, "").strip(): errors.append(f"{k}: missing {l}")
        ref = spec_types(v.get(langs[0], ""))
        for l in langs[1:]:
            if l in v and spec_types(v[l]) != ref: errors.append(f"{k}: placeholders differ {langs[0]}={v.get(langs[0])!r} {l}={v[l]!r}")
        if " " in k or "%" in k: errors.append(f"key has spaces or placeholders: {k}")
    # (a) referenced keys, (c) leftover Vietnamese
    used, literals = set(), set()
    for f in swift_files():
        code = f.read_text()
        rel = f.relative_to(root)
        def walk(code, first_line=1):
            for t in scan(code):
                text = "".join(v for kk, v in t["parts"] if kk == "t")
                has_expr = any(kk == "e" for kk, _ in t["parts"])
                ls = code.rfind("\n", 0, t["start"]) + 1
                le = code.find("\n", t["end"]); le = len(code) if le < 0 else le
                line_no = first_line + code.count("\n", 0, t["start"])
                pre = code[:t["start"]]
                if not has_expr:
                    literals.add(text)
                    if KEY.match(text) and (REF.search(pre) or (LABELLED.search(pre) and "_" in text)):
                        used.add(text)
                        if text not in data: errors.append(f"{rel}:{line_no}: key not in strings.json: {text}")
                if VI.search(text) and "i18n:" not in code[ls:le] and "/Features/Debug/" not in str(f):
                    errors.append(f"{rel}:{line_no}: Vietnamese literal: {text[:60]}")
                for kk, v in t["parts"]:
                    if kk == "e": walk(v, line_no)
        walk(code)
    used |= {k for k in data if k in literals}
    unused = sorted(k for k in data if k not in used)
    for e in errors: print("ERROR", e)
    for k in unused: print("WARN unused key:", k)
    print(f"{len(data)} keys, {len(errors)} errors, {len(unused)} unused (langs: {','.join(langs)})")
    return 1 if errors else 0


sys.exit(main())
