#!/usr/bin/env python3
"""E1 checks the short contributor guide for required evidence references. Human review judges intent."""
import json
import sys
from pathlib import Path

root = Path(__file__).resolve().parents[1]
guide = (root / 'AGENTS.md').read_text(encoding='utf-8')
cases = json.loads((root / 'docs/evals/cases.json').read_text(encoding='utf-8'))
if len(guide.splitlines()) > 40 or len(cases) < 7:
    sys.exit('Keep AGENTS.md within 40 lines and all seven evaluation cases.')
for case in cases:
    missing = [word for word in case['evidence'] if word not in guide]
    if missing or not case['evidence']:
        sys.exit(f"{case['prompt']} Missing guidance {missing}")
print(f'E1 passed {len(cases)} contributor guide reference checks.')
