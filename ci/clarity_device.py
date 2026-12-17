"""Release worksheet cross-checks; this program never fills in playtest results."""
from pathlib import Path
import csv
import sys

def check(sheet, build='8'):
    with sheet.open(encoding='utf8') as f:
        rows=list(csv.DictReader(f))
    if [r.get('step') for r in rows] != [str(i) for i in range(1,10)]:
        sys.exit('D59 purchase sheet is incomplete')
    for row in rows:
        if (row.get('pass_fail','').strip().lower()!='pass' or row.get('build')!=build or
                not all(row.get(k,'').strip() for k in ['device','tester','ios_version','date'])):
            sys.exit('D59 purchase step '+row['step']+' needs a recorded result for this build.')
    print('D59 nine recorded sandbox results.')
