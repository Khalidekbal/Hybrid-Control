"""Insert a row into the acceptance-series table of TUNING_LOG.md (after its last row)."""
import sys
p = sys.argv[1]
row = sys.argv[2]
lines = open(p, encoding="utf-8").read().split("\n")
start = max(i for i, l in enumerate(lines) if l.startswith("| Series # |"))
end = start + 2
while end < len(lines) and lines[end].startswith("| "):
    end += 1
lines.insert(end, row)
open(p, "w", encoding="utf-8").write("\n".join(lines))
