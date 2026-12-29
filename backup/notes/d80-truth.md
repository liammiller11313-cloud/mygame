# truth: the calls into Roblox, and the seven documents

Where a fact comes from: **page** = a page of Roblox saved in `$N/beta/launch`; **search** = WebSearch on December 29 (summaries, the pages themselves were not opened); **memory** = known, not looked up; **dump** = the API list in `tests/rig/core/api.json`.

## 1. Every call that the engine only pretends to know

| Call | Where | What is true | From | Ours |
|---|---|---|---|---|
| `Players:BanAsync{UserIds, Duration, DisplayReason, PrivateReason, ApplyToUniverse, ExcludeAltAccounts}` | BouncerService | server only; seconds, whole, -1 for good, 0 and other negatives fail; reasons 400 and 1000; `ExcludeAltAccounts = true` leaves other accounts alone, the default spreads to them; for good may reach an account of the owner's own | search | right. In a pcall, with a fallback |
| `Players.BanningEnabled` | documents, SAYS | **true by default**, only to be set in Studio, no script reads it | search and dump | documents said it has to be switched on: mended |
| the words BanAsync throws | `reasonOf` | an HTTP error contains "failure for UserId"; for a switched off API nothing is written down | search | unknown words get the line that fits both |
| `Players:UnbanAsync{UserIds, ApplyToUniverse}` | BouncerService | at most 50; only lifts bans of the same scope | search | right, both say universe |
| a list of bans | BouncerService header | Creator Hub has one: Moderation, Bans. No script has one (`GetBanHistoryAsync` is for one person) | search | comment mended, document names it |
| `Player:Kick(text)` | BouncerService | 400 characters since 2024 (200 before), cut off on phones when long | search | ours are under 100 |
| `Players:GetUserIdFromNameAsync` | BouncerService.find | throws "Unknown user" for nobody, "too many requests" when busy; an old name of somebody may be unknown | search | right |
| `UserService:GetUserInfosByUserIdsAsync` | learnNames | 200 ids a call; fewer come back for bad ones; 429 happens | search (creators) | right, pcall, the name falls back to USER id |
| `MarketplaceService:UserOwnsGamePassAsync` | PassService.askAgain | **remembers its answers**: "might return false because of caching behavior" after a purchase in the game; creators say 10 seconds (2019) or until the player is back (2025) | search | an honest buyer stood in the book: mended, see 2 |
| `PromptGamePassPurchaseFinished` | PassService | any client can say it | search | known, meant |
| `AnalyticsService:LogOnboardingFunnelStepEvent(player, step, name)` | StairsService | server only, published only; a repeated step counts once, a skipped one as done; expires after 180 days | page | right |
| `AnalyticsService:LogCustomEvent(player, name, value, fields)` | StairsService, FeedbackService | 100 names, 3 fields, 8,000 combinations a day, 120 + 20 x players a minute; fields by `Enum.AnalyticsCustomFieldKeys.CustomField01.Name`, strings | search | right: 3 names, few words, some 12 calls a player and visit |
| `TextService:FilterStringAsync(text, userId)` + `GetNonChatStringForBroadcastAsync()` | PlayerText, the wheel | yields, throws, in Studio nothing is filtered; can answer with an empty string | search | right: anything but the same line is not said |
| `BasePart:GetNetworkOwner()` | MoveWatch | server only; nil = the server; throws for anchored parts and whatever is welded to one | search | pcall, and no answer = not looked at |
| `SetNetworkOwnershipAuto`, `SetNetworkOwner(nil)` | MoveWatch, others | as `GetNetworkOwner` for what they throw at | search | pcall |
| `GetPartBoundsInBox` with `RespectCanCollide`, `CollisionGroup`, `MaxParts` | MoveWatch | exist; boxes round the parts, so a round part counts as a square one; terrain is not among them | search; the last from memory | errs to "something to stand on", which is the safe side; terrain under them is the ray's |
| `RaycastParams` `RespectCanCollide`, `CollisionGroup`, `IgnoreWater` | MoveWatch | exist | search, the last from memory | right |
| `Humanoid.SeatPart`, `WalkSpeed` | MoveWatch | exist | memory, dump | right |
| `DateTime:FormatLocalTime("MMM D, LT", locale)` | BouncerPage | `LT` is 8:30 PM in en-us; **throws for languages without a file** (reported: sv-se, fil-ph) | search | has a pcall; the engine throws now as well |
| DataStore names and keys | FL_Bans_v1 / bans | 50 letters; UpdateAsync may call its function again | search; the second from memory | the function changes nothing outside |
| `game:BindToClose` | BouncerService, FeedbackService | 30 seconds for all of them, side by side | search | 12 |
| a frozen or mixed table in a remote | all new ones | copied, not frozen on the other side; numbers and words as keys must not be mixed | search, the first from memory | none is mixed |
| attributes FL_DebugBeta and so on | | letters, numbers, _ | memory | right |

Changed in the engine: `UserOwnsGamePassAsync` remembers for as long as a visit (`X.passMemory = false` for the old way); `FormatLocalTime` wants a locale and throws for two; the client's player has a `LocaleId`; a comment at `X.banning`.
Not changed: `BanAsync` in Studio throws in the engine. Roblox only says that bans from Studio do not count. Our code never calls it there.

## 2. Findings

1. **Everybody who buys a pass would have stood in the owner's book.** They are asked about as they come in (no), they pay, Roblox goes on saying what it said, and after twelve minutes "A PASS ROBLOX DID NOT CONFIRM" stands beside a paying player's name, in LOOKED LIKE CHEATING and in the graph `Noticed`. `truth_pass` failed on the ground, and so did `gates_money only=pass` as soon as the engine remembered. Mended: `GateRules.Pass.Ask = {}` until it has been tried in the published game; the way to try it stands beside it. The mechanism is untouched and still tested (`gates_money` switches it on).
2. **BanningEnabled is on by default.** `CREATOR_HUB.md` sent the owner to switch on what is on. Mended, with three warnings (FOR GOOD and own accounts, hints are no proof, the way back) and Creator Hub's own list of bans.
3. **A place to live in the public repository.** `BETA_DAY.md` and `BetaConfig.lua` named the owner's state. It stood nowhere before 80d. Now US Central time, which the repository has long had.
4. **BETA_DAY.md could publish nothing.** It went from changing a file straight to Publish; without the step into Studio the old version goes out again on the day itself. Mended, with a look at the corner of the menu before publishing.
5. **CONTENT_QUESTIONS.md did not know the paintball gun**: round dots of paint on walls that everybody sees, beside Roblox's "spray paint on any visible surface", whose yes costs everybody under 16. Now named with both readings. Also: bodies lie 20 seconds and not 30 at the least; "Money back" is not what the question asks; the film that starts by itself.
6. FIRST_STEPS.md did not say which of the three words is set. It is BigSkip.
7. Small: "the page is green" was on no page; QUICK_WORDS had no "Not English"; a friend who joins by profile lands on the old server after a restart; how long the funnel needs.
8. TEST_EVENING.md has eighteen checks now: 10 the wheel, 17 REMOVE and LET BACK IN, 18 LOOKED LIKE CHEATING. 12 + 25 + 20 minutes by its own reckoning.

## 3. Left alone

- `StairsConfig.Since` is December 29, noon universal time. Whoever finished exactly one round between that hour and the publishing of 80d is put on step 7 and fills the seven before it. A handful of people. Better: set it to the hour of publishing.
- BAN FOR GOOD can reach the owner's own second account. The game could warn when it asks; the document does now.
- `ApplyDeviceBlock` (new: 24 hours, computers only) is not used. It would hit brothers and sisters.
- The seven rules for pictures: a second search has the same seven, still no page word for word.
- Whether a real phone needs 130 seconds.

## 4. For the join

- ARCHITECTURE, from bouncer's lines: "it needs Players.BanningEnabled, a tick in Studio that no script can read or set" + "(on unless somebody switched it off)". "Roblox has no way to list bans" -> "No script can list bans (Creator Hub can: Moderation, Bans)".
- ARCHITECTURE, wherever it says fifteen checks: eighteen.
- ARCHITECTURE or gates' lines on `Pass`: off until tried.
- BACKLOG: [ ] Buy a pass in the published game with `GateRules.Pass.Ask = { 240, 720 }`, stay fifteen minutes, look at the name in WHO IS HERE. Nothing there: leave the numbers in.
- tests/rig/README.md: `truth_pass` | somebody who has paid for a pass stands in no book, though Roblox goes on saying no until they come back. Scene `truth_locale` (boot=0) | the day on REMOVED AND BANNED in a language that has no dates. `X.passMemory`.

## 5. Run after the last change

`truth_pass`, `gates_money only=pass`, `inventory_pack`, `passes`, `gates_off`, `special_buy` both ways of signals; `bouncer_ban` both ways; `special_pass`, `special_whole`, `bouncer_strangers` (also `studio=true`), `stairs_count`, `feedback_server`, `gates_people`, `boot` with immediate; scenes `truth_locale`, `bouncer_page`, `bouncer_live` on pc1080 and iphone14, `stairs_film` and `stairs_timeline` on iphone14, `words_live` on pc1080: 0 fails. selene 0 errors, 7 warnings; remotes, audit, imports pass. Not run: `all`, the other check scripts (every place of the machine was taken).
