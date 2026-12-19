"""Reject repeated HUD invalidations. Only the native profiles establish CPU time."""
from pathlib import Path

story = Path(__file__).resolve().parents[2]/"app/Render/Story"
note = (story/'RideNote.swift').read_text()
ticket = (story/'CompletionTicket.swift').read_text()


def check(row, slip):
    bind = row.split("func configure(_ line: RuleLine",1)[1].split("func prepareInk()",1)[0]
    assert bind.index("guard check.line != line") < bind.index("check.line = line")
    assert "if copy.text != line.displayText" in bind
    assert "waitingForScroll && !scrolling" in row and "waitingForScroll = !newRoom && scrolling" in row
    assert "if let face = fonts[key]" in row
    prep = slip.split("func prepareCounts()",1)[1].split("private func showCount(",1)[0]
    assert prep.index("guard !Art.playing") < prep.index("for happy in 0...total")
    assert "for target in -1...total" in prep and "formattedCount(" in prep
    assert "forecast !== count" in prep
    assert "if accessibilityHint != hint" in slip
    assert "if pair.dim.center != point" in slip and "if pair.lit.center != point" in slip


check(note, ticket)
for marker in ["guard check.line != line", "if copy.text != line.displayText",
               "waitingForScroll && !scrolling", "waitingForScroll = !newRoom && scrolling",
               "if let face = fonts[key]", "guard !Art.playing", "for happy in 0...total",
               "for target in -1...total", "formattedCount(", "forecast !== count",
               "if accessibilityHint != hint", "if pair.dim.center != point", "if pair.lit.center != point"]:
    try:
        check(note.replace(marker,''), ticket.replace(marker,''))
    except (AssertionError, ValueError):
        continue
    raise AssertionError("Missed HUD mutation " + marker)
print("PASS HUD reuse · unchanged wishes, deferred scroll, prewarmed forecasts and ticket geometry")
