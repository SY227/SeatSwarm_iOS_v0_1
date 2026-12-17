"""D47. Prefer the original bundle whenever an unedited input cannot ship."""
ID, EDITS, RUNTIME = 'A', 0, 0

def choose(stats, rows, acceptable):
    choices = {i:'v1' for i in rows}
    for i, raw in stats['input'].items():
        # An unedited take must have its own signed hash. A pass for a separate edit cannot transfer.
        if ('FAIL' not in raw['gates'].values() and acceptable(rows[i])
                and raw['sha256'] == rows[i]['v2_sha256'] and rows[i]['source'] == 'v2'):
            choices[i] = 'v2'
    return choices
