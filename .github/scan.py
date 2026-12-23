"""Tiny stand-in scanner: reports shell commands built from request input, one language at a time."""
import json, pathlib, re, sys
lang, out = sys.argv[1:]
glob, pattern = {"javascript-typescript": ("**/*.js", r"exec\("), "python": ("**/*.py", r"os\.system\(")}[lang]
results = []
for f in sorted(pathlib.Path(".").glob(glob)):
    if f.parts[0] == ".github": continue
    for n, line in enumerate(f.read_text().splitlines(), 1):
        if re.search(pattern, line):
            results.append({"ruleId": "shell", "level": "error", "message": {"text": "Shell command from request input"},
                            "locations": [{"physicalLocation": {"artifactLocation": {"uri": str(f)}, "region": {"startLine": n}}}]})
json.dump({"version": "2.1.0", "$schema": "https://json.schemastore.org/sarif-2.1.0.json", "runs": [{
    "tool": {"driver": {"name": "scan-test", "semanticVersion": "1.0.0", "rules": [{"id": "shell", "shortDescription": {"text": "Shell command from request input"}, "properties": {"security-severity": "9.0", "tags": ["security"]}}]}},
    "automationDetails": {"id": f"/language:{lang}/"}, "results": results}]}, open(out, "w"))
print(lang, len(results), "results")
# changed
