# Notes for the documents (stages: Classic packages 1, 3 and 4)

## docs/ARCHITECTURE.md

Under "New server modules", a chapter of its own after "How hard a night is":

> ### The six parts of a Classic round (`Round/StageService.lua` → `"StageService"`)
> ```lua
> StageService:starts(wave: number): string?          -- the name of the part this wave opens, for its card
> StageService:isEnd(wave: number): boolean           -- whether a part ends with it; never the last wave
> StageService:finish(wave: number, seconds: number): string? -- in the break: the XP, and what is said about the next wave
> StageService:test(what: string, value: any)         -- FL_DebugTest "Stage:<n>"
> ```
> `ClassicConfig.Stages.List`: PREPARATION 1-3, ESCALATION 4-6, PRESSURE 7-9, SURVIVAL 10-12, FINAL STRETCH 13-14, FINAL
> STAND 15. RoundService asks it, and does without where it says nothing (another mode, the switch off, an error).
> The wave table is untouched: no part makes a wave longer, larger or harder. At the end of a part everybody who is
> neither dead nor only watching is credited one `stages` (`StatsService:credit`), which `ProgressionConfig.Xp.Stage`
> makes 30 XP, and the break after it restocks for certain, unless the night's modifier has no restock at all.
> `FL_Stage` is the part the round is in, 1 to 6: the prep counts as part 1, and a break belongs to the part before
> it. 0 outside a Classic round.

Under "`Round/RoundService.lua`", with the methods: `RoundService:skipTo(wave: number): boolean -- a test's: the clock goes on to the break before that wave; Classic and Versus, forward only`

Under "What a round is counted for", a row: `| `stages` | the parts of a Classic round they were not dead at the end of, 30 XP each (`StageService`) |`

Under "What a round pays beyond its XP", in the row "Personal bests": `lifetime.bestRun` (kills in a row, the row's
`bestRun`) and `bestKills` (kills in one round) as well; both in every mode but Versus, 0 is no best yet, and
neither is written with `ClassicConfig.Runs.Enabled` off or for a profile that could not be read.

Under "`Level/AtmosphereService.lua`":

> **The morning.** A Classic round that was won, over a map with a sky, gets light in `ClassicConfig.Morning.Seconds`
> (7): out of the light of that moment through gray into a low sun, with the clock going on past midnight and never
> back. It stays through the results and the vote, and the place's own light comes back whole as the state leaves
> Victory. The last 12 seconds before the bell already pale by a tenth. Under a roof (`MapConfig` says which)
> it is half as much and the sun stays where it is. A wipe, every other mode and the switch off give the place's light
> back at once, as before. `hasSky(): boolean`, `test("morning")`.

Remotes: `WaveChanged.stage` (string, the first wave of a part only), `RoundEnded.jobs` ({done, asked}, Classic with
at least one job asked for), `RoundEnded.dawn` (true when it gets light; the results poster opens a little from the top).

Client table: `| `UI/TeamLine.lua` | *(none, a helper)* | the words of the line under the results' table: what a Classic team did together. ResultsReveal draws it where 20 points are left above PLAY AGAIN, so never on a phone |`

Row of `Audio/MusicController.lua`, at its end: "In Classic the drums get heavier with the parts of the round
(`ClassicConfig.Music.Drums`), from wave 13 on there is no soft bed under a wave (but in its opening silence, in a hush and
while a Witch cries), and once the flare of Last Light burns the Tank's track plays. Nothing of it under the main menu."

## docs/RANDOM_EVENTS.md, "Studio test switches"

`workspace:SetAttribute("FL_DebugTest", "Stage:4")` : goes on to the break before part 4 of a Classic round (2 to 6, forward only, not while the round waits for READY).
`workspace:SetAttribute("FL_DebugTest", "Morning")` : the morning in the middle of a round, for 8 seconds, and back.

## README.md

Nothing beyond the feature list: "Classic has six parts, each named on the card of its first wave, and it gets light when you hold out."

## Checks that pin exact source text

`scripts/campaign_ladder.py` (three lines: WaveChanged's fields, the break's line, the victory line) and
`scripts/campaign_towers.py` (StatsService's allow-list) hold RoundService and StatsService word for word. They are
moved along with this change; whoever joins another part that touches the same lines moves them again.
