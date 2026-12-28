# 80b: small things I do myself at the join
- Season/Meter.lua:67 writes the end date in UTC (`os.date("!*t", endsAt)`): "ENDS FEBRUARY 22", but in the US it is over on the evening of the 21st. The player's own date of the last second: `os.date("*t", endsAt - 1)`. Look for other places that write a date of the season (docs, results, PASS OVER).
