"""Compares the strings the compiler found in the code with a string catalog. Run it through check-localization.sh."""

import json
import re
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

LANGUAGE = "es"
SPECIFIER = re.compile(r"%(?:(\d+)\$)?(@|lld|lf|d|f|arg)")


def extracted_files(derived_data):
    """The compiler's string files, skipping leftovers of deleted sources."""
    found = {}
    for path in Path(derived_data, "Build/Intermediates.noindex").rglob("*.stringsdata"):
        source = json.loads(path.read_text())["source"]
        is_ours = "/TahitiKit/Sources/" in source or "/App/" in source
        if is_ours and Path(source).exists():
            found[source] = path
    return found


def synced_strings(catalog, files):
    """What the catalog would hold after Xcode's own sync with the code."""
    with tempfile.TemporaryDirectory() as directory:
        copy = Path(directory, Path(catalog).name)
        shutil.copy(catalog, copy)
        sync(copy, files)
        return json.loads(copy.read_text())["strings"]


def sync(catalog, files):
    arguments = [part for file in files for part in ("--stringsdata", str(file))]
    subprocess.run(["xcrun", "xcstringstool", "sync", str(catalog), *arguments], check=True)


def units(node):
    """Every translated text under a localization, including plural variations."""
    if "stringUnit" in node:
        yield node["stringUnit"]
    for value in node.values():
        if isinstance(value, dict):
            yield from units(value)


def specifiers(text):
    """Argument types by position, so reordered arguments still compare equal."""
    text = text.replace("%%", "")
    return {int(position or index): kind for index, (position, kind) in enumerate(SPECIFIER.findall(text), 1)}


def problem(key, entry):
    localization = entry.get("localizations", {}).get(LANGUAGE)
    if localization is None:
        return "has no translation"
    if any(unit["state"] != "translated" or not unit["value"] for unit in units(localization)):
        return "is not fully translated"
    if "stringUnit" in localization and "substitutions" not in localization:
        if specifiers(localization["stringUnit"]["value"]) != specifiers(key):
            return "has different placeholders in its translation"
    return None


def main():
    catalog, derived_data, *options = sys.argv[1:]
    files = extracted_files(derived_data).values()
    if not files:
        sys.exit("No extracted strings. Build with SWIFT_EMIT_LOC_STRINGS=YES first.")
    if "--sync" in options:
        sync(catalog, files)

    known = json.loads(Path(catalog).read_text())["strings"]
    current = synced_strings(catalog, files)
    problems = [
        f"{key!r} {issue}"
        for key, entry in sorted(current.items())
        if entry.get("shouldTranslate", True) and (issue := problem(key, entry))
    ]
    unused = [key for key in known if current.get(key, {"extractionState": "stale"}).get("extractionState") == "stale"]
    problems += [f"{key!r} is no longer used in the code" for key in unused]
    if problems:
        print(f"{catalog}:", *problems, sep="\n  ", file=sys.stderr)
        sys.exit(1)
    print(f"{len(current)} strings, all translated")


main()
