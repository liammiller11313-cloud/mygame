# The test engine

What stands in for Roblox when there is no Studio: the game runs in it unmodified, on a clock that is only counted. `core/` is what both sides share.

## Server

The game's real server (`src/server/init.server.lua` and every module it loads, unmodified) on a stand-in for Roblox: services, a world of boxes, bodies that walk, stores, and clients that send what the real client sends. A whole Classic round of fifteen waves takes well under a minute.

    python3 -I tests/rig/server.py <tree> <scenario | file.luau | all> [name=value ...] [-q | -v]

    python3 -I tests/rig/server.py . boot                                   does everything load
    python3 -I tests/rig/server.py . classic_short map=Clinton seed=7       three waves with bots
    python3 -I tests/rig/server.py . all signals=deferred                   every scenario, a line each (three at a time; at_once=2)
    python3 -I tests/rig/server.py /some/other/copy /tmp/mine.luau -v       your scenario, with all that is printed

`<tree>` is any copy of the project; nothing is read from the engine's own tree but the engine. Exit code 0 only without fails and errors. The last line is `SUMMARY scenario=.. seed=.. checks=.. fails=.. errors=.. warns=.. virtual=..s cpu=..s`.

**It needs** `luaurun` in `/usr/local/bin` (`luaurun/README.md`), Python 3, and `setarch` (without it the same seed does not play the same round twice). `core/api.json` is there already; `core/make_api.py` makes it anew when Roblox has new classes.

### Options

| Option | What it does |
|---|---|
| `seed=1` | everything that is rolled. The same seed is the same round, to the last shot |
| `hz=20` | frames a second |
| `signals=immediate` or `deferred` | `Workspace.SignalBehavior` |
| `datastore=down`, `memorystore=down` | every call fails |
| `teleport=refuse` or `late` | `TeleportAsync` throws, or says yes and fails 12 seconds later |
| `studio=true` | `IsStudio()`, `JobId` is `""`, `PlaceId` 0 |
| `assets=true` | a model for every weapon and every infected in `ServerStorage.Assets` (without it the game builds its grey boxes) |
| `maps=bare`, `none` or `Clinton,Backrooms` | maps with a ground and nothing else, no maps, or only these |
| `ping=0.05` | seconds a remote takes, one way |
| `caught=true` | also lists every error the game swallowed in a `pcall` of its own and said nothing about |
| `profile=true` | where the processor time went, by function |
| `seconds=..`, `cpu=..` | the end of the server's time, and of the processor's, for a run that hangs |
| anything else | for the scenario: `S.opt("name", default)` |

### What it says

`FAIL` is an `expect` or a `till` that did not hold. `ERROR xN` is something that threw, once, with its count and its trace in the game's own files; `(caught by the game)` before it means that the game caught it and warned, which counts as an error all the same (a warning with a line of the game's code in it, or the bootstrap's `FAILED`). `ENGINE has no X:Y` means the game called something of Roblox nobody has written here: add it with `A.define` in `server/engine.luau`, `cloud.luau` or `world.luau`.

A place, a speed or a wait that is not a number (0/0) is an error where it is given, with its trace. A body with such a place is
gone for good, and it shows only much later.

### Scenarios that are here

| Scenario | Looks at |
|---|---|
| `engine` | the test engine itself: 67 things Roblox is known to do. Run it after any change in `core/` or `server/` |
| `boot` | every module loads, registers and starts; the four maps are found |
| `lobby` | two players join, pick Classic, vote, are in the round; both leave |
| `classic_short` | three waves: kills, pay, hits, the counter. `waves=`, `players=`, `map=`, `difficulty=` |
| `campaign_short` | the first light tower's puzzle on foot, whichever it is, and the tower is lit |
| `lootrooms` | the objective of each map, done step by step as the guide says it; the room opens |
| `modes` | every mode on every map, and two on bare maps |
| `specials` | every special and every boss in front of a survivor (`Special:<kind>`): each does harm, those that hold somebody hold, each can be shot dead, and whom it held is free then |
| `saving` | join, earn, buy, leave, a new server, the same again; another server's lock; a store that does not answer for a while; `datastore=down` writes nothing |
| `leaving` | one leaves and comes back into the round; everybody leaves in a wave; the next ones get a round |

Whole rounds, played by bots from the menu to the end and back into it:

| Scenario | Looks at |
|---|---|
| `classic_full` | all fifteen waves, the win, the vote after it, LEAVE MATCH. The team is kept alive, so that the end is seen every time |
| `campaign_full` | the film, every tower with its puzzle, the finale, the helicopter, the menu; kept alive as well |
| `solo` | one player, Classic and Campaign, whom nobody helps: mostly the other end, the wipe |
| `versus_full` | two halves with the sides changed, points, winners and losers |
| `versus_press` | somebody plays a special and presses for an attack that cannot come: too close, nobody in reach, a wall in between, too soon. They read why, once for each press, nobody else does, and stepping back in time still brings the attack |
| `everyman_full` | until one is left; everybody has a place of his own |

One thing each:

| Scenario | Looks at |
|---|---|
| `events` | every random event once: it starts, is told, ends by itself, and the lamps are as before |
| `tank` | four bots against a Tank with all his health |
| `breather` | what the quiet time gives back (rounds, the dead) and what not |
| `shopping` | a gun, a part, paint and a charm: paid once, not sold without the money, there on the next server |
| `passes` | a pass owned before, bought in the middle of a round, not bought, and Roblox not answering |
| `pause` | everything stands still for one who is alone, nothing does in company, and nothing stays frozen |
| `rejoin` | a dropped line comes back into a Campaign round with its deaths and falls; LEAVE MATCH does not |
| `votes` | a clear winner, a change of mind, a tie, silence, and the vote of somebody who has left |
| `bad_input` | 60 kinds of nonsense to every remote with a listener, in the menu, in a round and on the floor: nothing throws, nobody gains anything |

What came with alpha 80a, one part of it each:

| Scenario | Looks at |
|---|---|
| `alone_first` | somebody's very first round, alone: the map is asked for, how hard it is to be is not, and it is EASY (TourConfig.PlayNow, Round/DifficultyVoteService) |
| `alone_orders` | the orders that ask for teammates to be got back on their feet, played by somebody who has none: every two waves alone count as one (ProgressionConfig.deltaAlone), and with a friend beside them no wave does |
| `alone_wally` | Wally gets somebody up who is alone (WallyConfig.Alone), and nobody else |
| `att_classic_busy` | a whole Classic round by a team that does everything there is: two in THE SIGNAL's circle, two at the generator's cord, the nests shot, and every few seconds somebody nails a doorway of the map shut, in the middle of the horde |
| `att_classic_cost` | what a second costs the server with sixty Commons alive and four survivors on the map: rays, casts, boxes and paths, and how many instances there are |
| `att_classic_doors` | doorways of every kind on a floor above the map, and boards in each that takes them: narrow and wide, low and high, with a sill, on a slope, with stairs behind it, with a door in it, two side by side, with somebody in it |
| `att_classic_end` | everything of a Classic round on at once, and then it is over: a job, boards in doorways and on backs, the golden gun on the floor and in a hand, a random event |
| `att_classic_gold` | the golden gun and who loses it: she has it and her line drops, comes back, dies with it, and the next round |
| `att_classic_hands` | several hands at one thing, on a floor above the map: two who nail the same doorway in the same moment, one who takes down what the other nails up, one who leaves with the hammer in his hand, a Tank's blow in the middle of it, a hold spread over two sets, somebody who goes down at it; and four at the generator's cord ... |
| `att_classic_kinds` | a room above the map with one door, boards across it, somebody in there, and one infected of every kind outside: each must come through or do its harm in there, or the boards would be a wall |
| `att_classic_long` | a server that lives long: the same short round over and over, each with boards, a job, the golden gun and thirty Commons, ended by a switch |
| `att_classic_shut` | a team that has shut itself in: a house of the scenario's own on the map's open ground, both doors boarded and boarded again as often as they give, for some waves on any difficulty |
| `att_money_exits` | the way out at the worst moment: gone in the frame a round is paid, a gift taken, a stamp given or something bought, with a store that takes seconds; the server closing in that same frame; back before the write is through; the store away and back |
| `att_money_ledger` | an evening of rounds in every mode, with a season on, and one book: what a profile holds after a round, less what it held before, has to be what the cards of that round said |
| `att_money_remotes` | what a client can send to THE LONG NIGHT, the feedback and everything held or voted that is new, with a season on, which bad_input has not: nonsense, floods, unknown lamps, before the profile is there, by a stranger to the owner's page |
| `att_money_season` | THE LONG NIGHT begins and ends while people play: a start that lies ahead gives nothing, the round it begins in is the first that is paid, the round it ends in is not, and what was lit and not taken is theirs once, also for somebody who comes a day later |
| `att_rounds_chaos` | everything that can happen to people in a round, in no order at all: falls, hangs, pins, holds that are begun, broken off and carried away from, Wally taken, thrown and smashed, pauses, LEAVE MATCH, a dropped line and the way back, deaths |
| `att_rounds_evening` | people come, go, walk out and change their minds at every moment of an evening: before anybody has picked, in each vote, in the countdown, while the map loads, in the film, the prep, a wave, a break, over the results |
| `att_rounds_piles` | what is left lying about after a round |
| `att_rounds_places` | where eight people are put down, on every map and in both of the modes for a team: at the start, coming late, back in a break after a death, back after a dropped line, and got up by a defibrillator |
| `att_rounds_tally` | the results say how many of the radio's jobs were done |
| `att_rounds_voted` | a round that was voted on, HARD and then DEVIL, by one player alone and after a round on another difficulty: it is that hard, and whoever wins it has the badge for it |
| `att_wire_evening` | evenings for the tape (server.py … tape=<file> of=<player>, then scenes/replay.luau): whole rounds with what people do in them, from the menu and back into it |
| `award_light` | the color of a flashlight, as everybody else sees it: the lamp on the gun in Ana's hands is hers, the wall it falls on is as bright as under the plain one, and it changes without the gun being built again |
| `badges_deeds` | what is done in the middle of a round: a friend got up for the 25th time, 500 with a blade, 10 bosses, Wally, a loot room, a tower, a gun of one's own |
| `badges_modes` | the two modes in which not everybody wins: a Versus half and EVERY MAN FOR THEMSELVES, as they are played |
| `badges_roblox` | Roblox's own badges, a first join with everything done before, and what a cheat can do |
| `badges_rounds` | real rounds, begun by people who press PLAY and ended by RoundService itself: which badge each end is worth, to whom, and that nobody gets one a step before |
| `boards_horde` | boards on a real map (Level/BoardService): where they can go there, how long a Common, twelve Commons and a Charger take to come through, that the infected do come through and nobody stays behind them, that the map has as many parts after it as before, and what sixty of them cost a server with every set up |
| `boards_off` | boards are Classic's own (Config/ClassicConfig.isOn): in Campaign, Versus and EVERY MAN FOR THEMSELVES there is no stack at the workbench, nothing goes up for somebody who says they have some, and no mark is laid out |
| `boards_server` | boards in Classic, the server's half (Level/BoardService), on a floor of the scenario's own above the map: taken at the workbench, carried, nailed up plank by plank, let go of and gone on with, mended, taken down, broken; where none may go; what a client says that is not so; and that a round leaves nothing behind |
| `classic80_holds` | work one can hold USE at (Round/WorkHolds), with a thing of the scenario's own: held to its end, let go of, broken by a hit, walked away from, taken up again where it was left, shared by two, and nothing for whoever asks from across the street, fifty times a second, or for somebody else's body |
| `feedback_server` | what players say of a round: what is taken, what is not, what is kept of it, and who may read it |
| `finds_gold` | the golden gun of a Classic round and the loot room's (Round/FindService): the lot is forced, no pad is free in the first break and nothing is said; in the second it lies on a pad of the map's own, far enough away, the radio says so once and behind the wave's own line; two press in the same moment and one has it ... |
| `finds_round` | a whole Classic round with bots, the lot for the golden gun won: it is laid out in the break after wave 6 and nowhere else in time, the team fights on, and it is gone with the round |
| `finds_runs` | kills in a row (StatsService, ClassicConfig.Runs): 25 of them 2.4 seconds apart are one line, and at 50 there is another; 2.6 seconds apart they are none |
| `first_book` | the waves lived through and the longest time held out, for everybody a round has: who was there from the start, who came late, who lost the connection and came back, who was out for good before the end, and who walked out |
| `first_down` | nobody's profile can be read (run it with datastore=down): it says 0 rounds of everybody, so nobody is paid for a first match or given anything to start with, nothing goes into the book, and nothing is written |
| `first_kit` | what somebody in their first rounds spawns with: a medkit and pills in the first, pills in the next two, nothing after that; once a round, whoever dies or drops out in it; made up for when the profile comes late; nothing in VERSUS and in EVERY MAN FOR THEMSELVES |
| `first_match` | the first match pays, once in a life and never to somebody who has rounds; the first one of a day pays a little, won or lost; and the fuller book counts what it says |
| `first_off` | all three switches off (EconomyConfig.FirstMatchPay = 0, EconomyConfig.Newcomers.Enabled = false, ProgressionConfig.FirstMatchEnabled = false): a new player's first round is paid and equipped as before |
| `hardness_alone` | one player through a whole Classic round (GameModeConfig.Alone), who is kept up by the server so that every wave is seen |
| `hardness_campaign` | a Campaign round alone and on DEVIL, as it is voted: the vote after the map's, the round on what was picked, its towers and its first waves with nobody tripping over the new numbers, and no special who holds people |
| `hardness_numbers` | every number of every row of HardnessConfig, at the place where it is spent |
| `hardness_off` | HardnessConfig.Enabled = false: the lobby, the round and its pay are alpha 79z's |
| `hardness_pay` | what a won round pays for how hard it was, to whom, and once: Dollars, XP and Scrip as they arrive in the profile, and what the client is told |
| `hardness_tear` | somebody alone and held gets free by SHOVE, for GameModeConfig.Alone's TearCost, and can do it again TearAgain seconds later; the last one up of a team of two has GameConfig's 25 health and 90 seconds |
| `hardness_vote` | the vote on the difficulty (Round/DifficultyVoteService), through the remotes a client has, in all its cases |
| `inventory_pack` | what BRICKBATTLER'S PACK gives reaches its owner's machine, which is all INVENTORY can show: for somebody who had it before they came, and for somebody who buys it in the middle of a round |
| `jobs_lost` | a job nobody does costs nothing, and a round that ends in the middle of one leaves nothing of it |
| `jobs_nest` | THE NEST (Events/Jobs/Nest): laid, counted down, awake after the first of them, and paid; and one that is still asleep when the round ends goes with it |
| `jobs_rounds` | a whole Classic round with the radio's jobs in it (Events/JobService): when they come, that each is over before the next boss, that nothing which would be a second thing to do runs beside one, how many kinds they were (one with no place is left out, and the Output says so), and that nothing is left of them after it |
| `jobs_signal` | THE SIGNAL (Events/Jobs/Signal), measured to the second with one, with two and with nobody in the circle; the pay, its supply drop and how that goes again, the events that wait for a job and those that do not |
| `jobs_waits` | when the radio asks for nothing (Events/JobService): while a second thing to do is on, while a boss is up, while half of them are down; in no other mode, and not with the switch off |
| `joined_evening` | one evening from the first step to the last, on one server, with everything that came new in alpha 80a in the order a player meets it: join, PLAY, the vote for the map, HOW HARD IS TONIGHT?, the round, what the difficulty paid, the badges for it, the row in RECORDS, a card bought with that Scrip and put on, and the ... |
| `killer_word` | what the server says of a death, and when: the kill feed names what it was, by a kind this game has, in the same second as the state; and the record a poster compares with is still the old one when the round is over |
| `leave_pay` | whether what LEAVE MATCH says before it leaves is true on the server (UI/PauseController's `leaving`): no XP and no bonus for whoever left, the money from their kills kept, no way back in, a round that goes on for the others and ends for somebody alone; and that somebody out of lives is paid if they stay and is not if they go |
| `leave_wait` | how long the next round is waited for (MatchmakingService's nothingOpen): shorter once everything is voted for and everybody has picked, alone and with others, on a fresh server and after a round that was won or lost; and never shorter while somebody has not picked, a vote is open, a party is on its way or somebody is searching |
| `little_charms` | the eight charms of THE LONG NIGHT: the server lays out all sixteen, each new one has its weight near its middle and is no larger than the ones there were, and on every gun it hangs clear of the strip with the name |
| `paints_worn` | which coat every gun of the bench gets for the six paints of THE LONG NIGHT, and what the Output says: with no paint file at all, with the first two only, with Paint-3 beside them, with a Paint-3 that is not whole, and with one that came without its pictures |
| `power_ends` | a round that is over while the generator is down (Events/Jobs/Power): the team wiped out, the round won by a switch, or everybody gone to the menu |
| `power_job` | THE POWER (Events/Jobs/Power): the generator stands on the map from the prep on, dies when the radio asks for it and takes the lamps and the sky with it, is started by holding USE, by one, by two, in pieces and after a hit, and fills the guns of whoever is next to it |
| `power_off` | THE POWER's switch, and the rounds that have none: with ClassicConfig.Jobs.Power off, with the jobs off, and in a Campaign and an Every Man round no generator is ever put up and nothing of the map is touched |
| `power_others` | who else may want the lamps and the sky while THE POWER is on (Events/Jobs/Power) |
| `puzzle_meshes` | the can, the key, the fuse, its case and the junction box of the light towers: out of models/Puzzle-1.glb where the place has it, out of parts where it has not |
| `puzzle_ways` | every way models/Puzzle-1.glb can come into a place, and what the game makes of each: which things are meshes, which are laid out of parts, and that nothing of the import is left lying about |
| `saving_rounds` | the whole server, with a player whose profile alpha 79z wrote: nothing old is lost, a card is bought and worn through the real remotes, rounds and a match go into the history, somebody leaves in the middle and comes back, and a second server has all of it |
| `sheets_campaign` | the mission sheets in Campaign: what an escape is worth to whoever made it (alone, never down, with Wally, on HARD), that a stamp is paid once, that an old escape counts as a profile comes in, and what Wally dares them to |
| `sheets_classic` | the mission sheets in Classic: PISTOLS AND BLADES with a real pistol up to wave 8 and forty kills, the same with one rifle kill among them, the loot room for whoever was alive as it opened, all fifteen waves for whoever was there for them, and a round with test switches, which is worth nothing |
| `stages_morning` | the light after a Classic round (AtmosphereService) |
| `stages_parts` | the six parts of a Classic round (Round/StageService), with waves of a few seconds: each part's name on the card of its first wave and on no other, each break's line once, five payments for everybody who is not dead and none for whoever is, supplies for certain at the end of a part, the XP in the round's pay, the ... |
| `stages_records` | the longest run and the most kills of a round, in the record (LeaderboardConfig.blankLifetime, RecordConfig.Bests): a profile from before they existed loads and gets them, the first round shouts neither, a better one does and a worse one changes nothing, all the old numbers stay, and nothing is written for a profile ... |
| `tear_wild` | the map's own wood (Level/WildWood), with its switch turned on for this test only: of a door, a house wall, a floor, a bed, a crate, the gate of a loot room, a door that is tagged to stay and a door with nothing behind it, one door goes, and in the next round every property of every part is what it was |
| `tear_wood` | boards in a doorway and the horde outside (Infected/Tearing): one Common whose victim is round the corner finds the boards on its way, tears them off plank by plank and comes in; it takes an open door that is not far; a crowd gives out its places, five at a set and three at a plank, and nobody stands in anybody; a ... |
| `walls_apart` | nobody is put down inside anybody (Survivors/SpawnApart): eight at the start, whoever comes back by a defibrillator where the helper kneels, two onto one place that is taken, one who joins late, a place at the edge of a roof, and one in a closet with no room beside it, where the old place is the only one there is |
| `walls_refused` | what the server says to a press that cannot be: through a wall (twice, and then it gives in), from too far off, with a defibrillator and nobody under it, for a hold that a hit or a few steps broke off |
| `watts_round` | THE LONG NIGHT on the whole server: a round lights what SeasonConfig says it does, the first of a day pays more and only once, whoever did nothing has nothing, the gifts are taken over the real remotes, and a server that restarts knows all of it |
| `watts_switch` | FL_DebugTest "Season:<watts>" in a Studio: a street to look at with no season in the game, gifts taken and bought with it, a whole round on it, and all of it gone with "Season:off" and never in the store |

What came with alpha 80b:

| Scenario | Looks at |
|---|---|
| `fix_again` | PLAY AGAIN asks for the mode just played while another one is next, and what the server says then |
| `fix_menu_rpg` | what the shop says about the RPG-7 is what it does to a horde, to whoever fires it and to a Tank |
| `fix_menu_servers` | FIND SERVERS with more lobbies than fit on one page of the list: the best ones are shown, and a pressed row is found again |
| `fix_menu_silence` | the lobby's mode when some say nothing: silence is no vote |
| `fix_near_gold` | the golden gun when whoever has it dies, closes the game, leaves the match or falls into a hole: it lies there again with the rounds that were left in it |
| `fix_near_gold_more` | the golden gun after it has been left behind once: twice into a hole, its pad kept and given back, two who press for it at once, a swap and a death, and none of it left on the floor by whoever wins with it and goes to the menu |
| `fix_near_nowhere` | bots in the Backrooms, eight on DEVIL whom nothing can hurt (`map=` `players=` `difficulty=` `mode=` `god=0`): every search of the Director that found no place, for whom and by which rule, and that none is lost that is asked for once |
| `fix_near_paid` | a kill while the results are up pays nothing, because the card is out (`outcome=wipe`) |
| `fix_near_pause` | somebody alone pauses and leaves the match, and their game never says that the pause is over |
| `fix_near_room` | a Charger, a Hunter, a Jockey and a Tongue put down too near for what they do, 30 s each: how often they attack and how, how long they back off, and that it is never into a wall or off an edge (`only=still/passage/wall/corner/ledge/walks/two` `kind=` `players=` `difficulty=` `trace=1`) |
| `fix_near_spitter` | a Spitter who has stared at somebody over something low goes on with them when her acid is ready, and not after a shove or when they are far away |
| `fix_near_worst` | a special that is going back for room, and what can happen to it just then: a shove, a pipe bomb, CRYO BLAST that comes or wears off, a wall between them, a death, somebody who leaves, the end of the round (`only=` `kind=`) |
| `fix_results_versus` | what the posters of a VERSUS match are told while people leave it: `infected` is who played them as the half ended (also somebody taken over to the empty side), who won comes after the poster and once, with points that agree, and a Classic round afterwards says neither. How long the last poster stays: 14 seconds after a VERSUS match, 8 after a Classic round |
| `fix_season_early` | a gift pressed before THE LONG NIGHT begins is answered with IT HAS NOT BEGUN YET, one after it with THE LONG NIGHT IS OVER, and one while it is on is given |
| `guns_lib` | (no test itself) the import of the five new guns made up for the tests: a box for every mesh of `Assets/ImportedGuns`; `lib.only`, `lib.without` and `lib.picture` make it a worse one |
| `last_evening_books` | one evening of four people with the five new guns, over two servers, the second without their file: after every round of every mode the poster, RECORDS, the record of a life and the kills by gun say the same number, and what is written when somebody goes is what they had (`seconds=40` of fighting in each) |
| `last_evening_gold` | the golden gun of a round that was won with it in somebody's hands is not in the next one, though they close the game or leave as that is being set up (`after=` seconds) |
| `last_evening_late` | a special that found no place and is tried for again does not come into a silence that has begun, or over what the wave may have; with nothing changed it comes |
| `last_evening_saved` | a friend who is got up while the results are up is worth neither dollars nor XP, and the stamp says neither (outcome=win or wipe) |
| `last_evening_sides` | a second VERSUS match for the four who are left of eight is two against two |
| `last_evening_versus` | two VERSUS matches in one evening, and two of six pick another mode in between: they are in the menu, with no side and no ghost in the fight, and are let in again once they ask (late=1: they change their mind while the match is being set up) |
| `last_evening_with` | another scenario on a server that has the file of the five new guns, played by people who own and carry them (`of=att_money_ledger` and whatever that one takes) |
| `newguns_absent` | a whole evening without `Guns-6.glb`, with the owner of the game and a friend: not one of the five is named in anything the server sends, in an attribute, in a text or in the place. `mode=` for Campaign and EVERY MAN |
| `newguns_file` | the five guns that need `Guns-6.glb`, on one server after the other with the same stores: no file, the file, none again, the file again, and files that are not right. No trace of them without it, and nobody loses anything |
| `newguns_round` | the five in a round: a round a shot and no faster than it says, the lever-action loaded one by one and shot in the middle of that, the crossbow's bolt through three and not through a Tank or a Witch and heard by nobody, the floor and the loot |
| `newguns_rules` | the five guns against somebody whose client has been changed: none is had without paying for it, stands in a slot it does not belong in, takes a part it has no place for or shoots faster than it may. And what a gun is quiet for: a nest and a Witch sleep on beside the crossbow, and wake for any other |
| `special_flames` | the LAMPLIGHTER's flames: in the air, on walls, floors, bodies, falling bodies, doors and moving things, on a window that breaks; what catches fire at them and how many, how long they last, how many there can be, in water, at the end of a round and when whoever tossed them falls or leaves; and the Flare Gun's flare |
| `special_rocket` | the FOURTH OF JULY's rocket: at a friend, at one's own feet, at a wall, at the sky, through a window, into a crowd and at a Tank; one burst for each, never the same firework twice running |
| `special_rules` | both against somebody whose client has been changed: without the pass, faster than they shoot, more than the bottle holds, from far away, with numbers that are none |
| `special_modes` | both in Campaign, EVERY MAN and VERSUS, against people who are specials too, and what the kills count for (`only=Campaign`, `EveryMan` or `Versus`) |
| `special_pass` | the passes: bought in the menu and in a round, owned with no file in the place, the file in the place and the pass off sale, Roblox not answering, the owner of the game, and a loadout that was saved with one |
| `special_fair` | no test but a measuring: every gun that costs Dollars, and the two, against a Common, five of them, each special, a Tank and a horde without an end. The table in docs/WEAPON_BALANCE.md is from it, one gun a run (`guns= times=12 seed=1` to `4`, `player=good`). With `check=1` for the two alone it fails when one of them has left the place that table gives it |

What came with alpha 80d, the message wheel by Roblox's rules:

| Scenario | Looks at |
|---|---|
| `words_rules` | the wheel's lines and what a ping is said with: no end marks, no more than twelve, short |
| `words_wheel` | ten seconds between two lines from one player whatever their game sends, pings as quick as ever, Roblox's filter asked once for each line and player, and what comes of one that takes words out, does not answer, or answers when they have left |
| `words_off` | CalloutConfig.ByTheRules = false: the wheel of alpha 80c |

Its other parts:

| Scenario | Looks at |
|---|---|
| `watch_honest` | nobody honest is noticed (Security/MoveWatch): every thing in this game that moves a body, one after the other; `part=evening mode= map=` for whole rounds by bots |
| `watch_lines` | bad lines and a late server: hangs of one to five seconds, bodies that arrive in jerks, glide or are thought on, long frames, five frames a second; then a round in which everybody has another one (`only=walks`, `only=round`, `mode=`, `map=`; `only=fuzz sets=12` for lines the dice make up) |
| `watch_cheats` | two and three times the speed, flying, hovering, over a crowd, across the map, through walls and into the loot room: each noticed within seconds, by its own name (`map=`) |
| `watch_acts` | with Act on: put back to where they stood, beside whoever stands there now, out of the round after the fifth time, new in the next one; `only=lines` a round of bad lines in which nobody is moved |
| `watch_off` | with Enabled off nothing happens; and what the owner reads of a day, out of the store, with no name in it |
| `watch_lib` | (no test itself) what they have in common |
| `gates_flood` | `per=2000` messages a second to every remote with a listener, in the menu and in a round: what one costs, what comes back, what the others get, and who is noticed for it. `table=1` for all of them |
| `gates_guns` | more shots, hits and rounds than there are: too fast, two guns by turns, blades, from behind a wall, round a corner, from the floor, a pin and the grave, an empty Tool; and an honest hand whose line hangs (`only=` `hang=`) |
| `gates_honest` | whole rounds in every mode with lines that hang: nobody stands in the book (`mode=` `map=` `hang=` `every=` `skill=`) |
| `gates_money` | guns, looks, parts, abilities, gifts and titles for nothing; a pass that was only said to be bought, one Roblox answers late for, one it does not answer for (`only=things/pass`) |
| `gates_off` | every switch of Security/GateRules off: alpha 80c |
| `gates_pause` | playing on in one's own pause, and a turret that was there before |
| `gates_people` | what can be done to others: invitations, votes, READY, a pause in company, revives and heals in no time, an ability twice, the menu for a new body, pings |
| `gates_rooms` | the loot room of each map, the vault's code and the light towers without the work |
| `gates_versus` | the infected side of VERSUS: a body before its time, and one that outruns its legs |
| `bouncer_ban` | REMOVE, BAN and LET BACK IN on the server: who is out and for how long, what Roblox is asked for, what is kept of it, brothers and sisters, a ban that is over, Roblox refusing in every way, a store that is down, two servers, 260 bans |
| `bouncer_round` | somebody removed in a party, in the vote, in a wave with the golden gun, and as the last one alive: the same as if they had closed the game, done both ways and compared |
| `bouncer_lifted` | somebody banned on this server and let back in from another: they come in here as well, and whoever was only removed does not |
| `bouncer_strangers` | whoever is no owner, with a client of their own making; the owner against themselves; a flood (also `studio=true`) |
| `bouncer_off` | on a copy with BouncerConfig.Enabled = false |
| `bouncer_lib` | (no test itself) an owner who presses the buttons |
| `stairs_count` | the steps of somebody new as Roblox gets them: each once, upwards, when true; old players, profiles that could not be read or come late, leaving, a dropped line, another day, VERSUS, the switch (`case=`) |
| `stairs_studio` | the same in a Studio: nothing goes out, and the switches Stairs, Stairs:new and Intro:BigSkip |
| `stairs_clock` | the gate, the prep and the first quiet of a first round, alone, with somebody, with somebody who comes, paused, and switched off (`case=`) |
| `stairs_film` | who has the film with each of the three words of IntroConfig.FirstRound (`case=`) |
| `beta_day` | the whole server on the days round the one Beta goes out (BetaConfig.Out): who has ALPHA SURVIVOR and the card ALPHA, who is told, who gets Roblox's, and that nobody new does |
| `honest_moves` | conveyors, a body moved while its line is dead, a phone put away in a jump, the edge of the ground, a map that is late, dead lines of 6 to 12 s, a crowd, tall and tiny bodies: nobody is noticed (each by itself, `only=`) |
| `honest_dice` | an honest machine worked out by itself on lines of the dice, thrown about by the server meanwhile (`sets=` `seed=`) |
| `honest_hands` | quick honest hands: guns by turns, the Classic Tools, ten seconds of a trigger in one go, a blade and a shove (`only=swap/sling/hang/late/blade`, `all=true` for every pair) |
| `honest_cost` | what the watch costs with eight players and sixty Commons, and that it moves nobody with Act off |
| `cheater_watch` | ways past Security/MoveWatch for somebody who has read it, ways to have it write somebody else down, and the honest things that look like either (`part=self`, `others`, `honest`, `lines` with `seed=` and `sets=`) |
| `cheater_book` | the owner's pages against somebody who wants them wrong: out and in again, twenty times in a day, and `joins=200` strangers who send everything there is |
| `pause_things` | what somebody alone has as they pause is what they have after it: pills, a bomb, a fire, a turret, a shield, a strike, the cold, a walrus (`only=`); and a stray press now and then does not end a pause |
| `pause_held` | a pause while a Hunter, a Jockey, a Charger, a Tongue or a Tank has them or is coming |
| `company_table` | every state a survivor can be in, against every way out of a round (closing the game, REMOVE, BAN, a slow BAN, LEAVE MATCH, that twice, by the server, and with the game closed in the same moment): what the others are left with, and whether the next round comes (a handful; `only=whole` for all, a quarter of an hour; `ways=`) |
| `company_lobby` | the same before there is a round: parties, the search, both votes, the map loading |
| `company_acts` | the owner's buttons at the owner's worst moments, a Roblox that never answers, and whoever was removed knocking at the door |
| `company_words` | eight people on the message wheel, and a filter that is slow or silent |
| `company_evening` | the two evenings of the dice with REMOVE and BAN in the place of leaving (`which=evening` or `chaos`) |
| `company_round` | a whole round by eight bots with the watch allowed to act, a REMOVE, a BAN and a LEAVE MATCH in it (`mode=`, `map=`, `help=1`) |
| `newcomer_friend` | a friend who joins somebody's first round at another second each time (19 of them, Campaign and Classic): the gate, the prep, the steps (`case=`, `friend=0`) |
| `newcomer_ways` | what strangers do instead: leave in the film, close the app, press three times, leave in wave 1 and come back (`case=`) |
| `first_vote` | for how long the vote for the map is open and the lobby counts: ten seconds for somebody new and alone, twenty for everybody else, and twenty again as soon as somebody comes, on every screen in one frame; a party's server, a party that is not sent, another mode, the menu and back, a round that does not begin, the round after it; no vote is cut off before its clock says so (`case=` `mode=`) |
| `vote_dice` | lobbies in which people come, go, pick, vote and look for a match by dice while the map is voted for: every clock keeps its word (`dice=` `many=` `show=1`; more than twenty lobbies want `cpu=500`) |
| `saves_requests` | how often eight players and a round of Classic ask the stores, by store and kind of key (runs on an older tree as well) |
| `truth_pass` | somebody who has paid for a pass stands in no book, though Roblox goes on saying no until they come back |
| `papers_cheat` | "The cheat" of docs/PLAYTEST_ALPHA_80D.md as it is written there: a jump of 200 studs is noticed while a hand is on the mouse, not after ten still seconds without a word, and with Watch:act they are put back (`map=`) |
| `weld_late` | Roblox answers a BAN or a LET BACK IN after the owner has done the next thing: what was done last stands |
| `weld_pause` | a pause while somebody who was removed knocks, a friend who ends it and is removed, a round that ends inside it, and the next round |
| `change_yesterday` | somebody with twelve rounds behind them, for the tape (`tape=<file> of=Ana`), on this build and on an older one: the same but for what was meant to change (`mode= map= players= waves= pause=`) |
| `change_presses` | everything they press in an evening, by the dice, for the tape as well (`dice= players=1 many=`); and no line off the wheel is lost ten seconds after the last |
| `cost_crowd` | no test but a measuring: what a second costs a server while eight fight sixty Commons (`parts=1` how much of it is Security/, `cheats=8`, `lines=1`), for one tree after the other |
| `cost_evening` | whole rounds one after the other on one server, kept alive: the processor's time, rays, what goes over the wire (`wire=1` by name), and memory, instances and connections in the menu after each (`mode= rounds=`); connections may not grow |
| `cost_twelve` | what a server keeps of people who have gone: `joins=` guests who fight and leave, and in the next round nothing holds their Players any more |

`tests/rig/worlds/beta_worlds.py` does the same with profiles that seven old builds have written, and says at its top how it is called.
`saves_evenings.py` beside it makes up evenings round that day on servers of every build at once, with a store that fails, by seed
(`seeds=1-20`, `day=no`, `same=yes`, `trace=1`): who has ALPHA SURVIVOR, nothing lost, nothing twice. `saves_pages.py`: the page of the day of
what players say, written by 80c and this build at once, and the list of bans by two owners.
What the engine learned for them: `Players:BanAsync` and `UnbanAsync` with what they refuse, `client.kicked`, other accounts of one
person (`others = { userId }` at a join), `X.banDelay`, `X.banDown`, `X.bans`; `S.E.charts`, what went to AnalyticsService; and
`X.passMemory` (false: Roblox does not remember its
first no about a pass for the length of a visit); `S.G.core.E.patch = function(path, source) return newSource or nil end` before `S.restart()`, for another word in a config that is
frozen.

Those that end in `_off` want a copy of the project in which the part is switched off in its config.

A line `-- all also runs it with: datastore=down` in a scenario makes `all` start it a second time that way. A file that returns a function (`bots`, `checks`) is a library and not started.

**In every whole round** `checks.luau` looks on: is somebody held by something dead, does something walk about without health, does the round go on over a team that is down, is a wave not over at its end; and it keeps books of its own of what every kill was worth, which the pay at the end has to agree with.

`KNOWN` is a fault of the game that has been found and not mended (`S.known`). It fails nothing, so that whoever tests something else is not sent after it, and `all` repeats it at the end. Whoever mends it turns the `known` into an `expect`.

### Bots

`S.use("bots")` gives people to play with (`scenarios/bots.luau`). They see what is in front of them and not behind a wall, need a moment to notice and to turn, aim at the body and miss about as often as people do, fire in the gun's rhythm, reload, step back, shove, fetch ammunition and medkits, help each other up and free each other. In Campaign they walk to the marked tower, need a person's time for its puzzle (its answer they are given), stay in the ring and go to the helicopter. All of it goes through the remotes a real client sends.

    local bots, checks = S.use("bots"), S.use("checks")
    local out = bots.playRound({ mode = "Campaign", map = "Clinton", players = 3, skill = 0.5 })   -- to its end
    out.won, out.wave, out.towers, out.minutes, out.players[1].kills
    checks.menu(out.clients)                              -- and everybody is back in the menu

    local team = bots.team(clients, { skill = 0.5 })      -- or: from now on these play
    bots.stop(team)

`skill` is 0 for a first evening, 0.5 for the usual player, 1 for a good one: of 100 shots about 40, 47 and 48 meet something, and 13, 15 and 23 of those the head. `checks.help(clients)` keeps a team alive, `checks.switch("Special:Hunter")` and `checks.event("Blackout")` are the tester's switches (`config = { studio = true }` in the scenario), `checks.slay(client, body, seconds)` shoots something dead.

They step out of acid and fire, wait at the edge of a pool for it to dry, and break off what they hold USE for when they burn. They do not do the jobs the radio asks
for and nail up no boards, so what a job or a set of boards is worth cannot be read off their rounds.

### The bench

How hard is the game? Whole rounds by bots, and what came of them:

    python3 -I tests/rig/bench.py . mode=Campaign map=Zombieville players=3 skill=0.5 rounds=8 seed=1
    python3 -I tests/rig/bench.py . mode=Classic players=2 difficulty=Easy rounds=16 at_once=2 out=/tmp/easy.jsonl

It prints how many were won, how far the others came, minutes, kills, downs, deaths, Dollars and XP for each player, on average and with the spread, and writes a JSON line for each round. `difficulty=` is voted for where the tree has that vote, and set at the Director where it has only his presets; what the tree does not know is refused.

- **`played`** is how many rounds everybody in it has finished before (5 when nothing is said). With 0 they are newcomers: the game gives them a medkit and pills, and
  whoever is alone plays on EASY, whatever `difficulty` says.
- **It compares.** Two trees, two numbers in a config, two or three players: the same seeds, and the one with fewer wins is harder. It does not say how many real people will win: bots do not panic, do not talk, do not learn a map, and nobody has measured yet how the one goes over into the other.
- **Eight rounds are few.** With 4 of 8 won, the true share can be anything from one in six to five in six. Take 24 and more before you change a number of the game.
- The maps here are boxes with the right places on them. Which of two maps is harder in Roblox, it cannot say.

### Faults put in on purpose

Tests that never fail prove nothing, so 28 faults were put into copies of the game, one at a time (28 Dec 2026), and the scenarios that should notice were run. All 28 are seen now; two were missed at first, and the scenarios were mended for them.

| fault | seen by |
| --- | --- |
| a misspelt property, a nil index in a rare event, an event that never ends | `events` |
| a remote that is never answered, a gun or a part without its price | `shopping` |
| a bought pass the screen never hears of | `passes` |
| a bonus or a kill paid twice | `solo`, by the books (`checks.books`) |
| a profile that could not be read and is written all the same | `saving` |
| a special that never dies, does no harm, or holds on when it is dead | `specials` |
| a common infected that shots in the head do not kill | `specials` (missed at first: a stray bullet in the chest did it) |
| a Tank that never dies | `tank` |
| a round that goes on with everybody dead; a menu that never opens after it | `solo` (the menu was missed at first: only the flag was looked at) |
| a vote the winner of which does not win | `votes` |
| a wave that never ends | `classic_full` |
| a tower that never counts as lit | `campaign_full` |
| the same side twice, two with the same place | `versus_full`, `everyman_full` |
| no ammunition in the break | `breather` |
| a pause in company, somebody who left and is back | `pause`, `rejoin` |
| input that is not looked at, Scrip for the asking | `bad_input` |
| an error only with deferred signals | `classic_short signals=deferred`; without that word nobody sees it, so run `all` both ways |

What the game catches twice, a test sees only when both are broken: a special that forgets to let go is still seen to by the InfectedService and by the next step of the SurvivorService.

### How to write a scenario

    return {
        seconds = 300,                  -- of the server's time; more is a fail
        run = function(S)
            local clients = S.round({ map = "Clinton", mode = "Classic", players = 2 })
            local ana = clients[1]
            ana.fight()
            S.ready(clients)
            S.till(function() return ana.get("Player", "RoundKills") >= 5 end, 120, "five kills")
            S.expect(ana.count.HitConfirmed > 5, "only %d hits", ana.count.HitConfirmed)
        end,
    }

| `S.` | |
|---|---|
| `expect(ok, format, ...)` | a check |
| `till(fn, seconds, what)` | waits until `fn()` is true and gives its value; a fail if it never is |
| `wait(seconds)`, `now()`, `log(format, ...)`, `opt(name, default)` | |
| `lib("Config/PassConfig")`, `module("Director/SpawnVolume")`, `service("PassService")` | a module under `src/shared`, under `src/server`, and `Registry.get`: the very ones the server uses |
| `attr(name, value?)` | an attribute of Workspace; `world()` is Workspace |
| `join(name, options)`, `leave(client)` | `options`: `userId`, `joinData` (TeleportData), `friends`, `load` (seconds), `quiet` (never says it has loaded), `keepFilm` (does not skip the Campaign's film). The same name is the same player again |
| `round({ map, mode, players, difficulty, clients })` | the real way: join, load, pick the mode, vote, the countdown. `difficulty` is voted for, or set at the Director on a tree without that vote |
| `ready(clients)` | READY until the gate opens |
| `restart()` | everybody leaves, the server closes, a new one starts on the same stores |
| `allow(pattern)` | an error with this in it is meant to be there |
| `use(name)` | a library beside the scenarios: `bots`, `checks` |
| `printed(text, since)` | the last line the game printed with this in it |
| `known(ok, format, ...)` | an `expect` for a fault that is known and not mended yet |
| `puzzles` | `solveTower(client, index, seconds)`, `openLootRoom(client, seconds)` (call `watchDeals()` before the round), `answer(deal)` |
| `E` | what lies outside the server, with its switches: `passes`, `give(userId, passId)`, `buys`, `prompts`, `badges`, `awarded`, `badgesDown`, `dataDown` (true, or a function of store, key and call), `dataDelay`, `dataCalls`, `peek(store, key)`, `poke(store, key, value)`, `memory`, `memoryDown`, `teleport`, `teleports`, `marketDown`, `passDelay`, `filter`, `filterDown`, `usersDown`, `avatarsDown`, `messages`, `publish(topic, value)`. All of them are in `server/cloud.luau` |
| `G` | the engine: `G.W` the world, `G.F` the physics, `G.game`, `G.services`, `G.clients`, `G.core` |

| A client | |
|---|---|
| `player`, `body()`, `root()`, `humanoid()`, `state()`, `gone` | |
| `last[remote]`, `count[remote]`, `at[remote]` | its last arguments as an array, how often it came, and when |
| `on(remote, fn)`, `fire(remote, ...)`, `invoke(remote, ...)`, `answer(remote, fn)` | |
| `get("Player", "Health")`, `attr("FL_Health")` | an attribute by the game's own word for it, or by its name |
| `walkTo(place or instance, seconds, within)` | on foot, round things; says whether it got there. `head(place)` sets off and comes back at once, `stand()` stops, `place(at)` puts the body there |
| `weapon()`, `ammo()`, `shoot(target)`, `reload()`, `switch(slot)`, `shove(target)` | one pull of the trigger, as `WeaponController` sends it: rate, seed, `seen` |
| `use("Medkit")`, `use("Throwable", at)`, `press(prompt, act)`, `release()` | USE as `PromptController` sends it |
| `fight(options)`, `rest()` | plays by itself: shoots, shoves, reloads, heals, helps up, fetches medkits and rounds. `sway`, `aim`, `reach`, `home`, `fetch` |

### The maps

The owner's maps exist only in the owner's place. `server/maps.luau` builds a stand-in for each: a ground, houses with doorways, a street, the `FL_` nodes that `TagMap.lua` leaves, items, crates, and the objective with its loot room, under the names the game looks for. Zombieville and Clinton have a radio mast, Crossroads has none, the Backrooms is a maze under one ceiling. They say whether the game's code works, not whether the real map is right: `studio-scripts/MapAudit.lua` does that.

### What it does not do like Roblox

- **Physics is a stand-in.** A character is an upright post that slides along walls and steps over what is lower than its hips; a loose part is a ball the size of its lower half that bounces a little and lies still. Nothing turns over and nothing pushes anything: infected stop at a survivor, but a survivor walks through infected. Corpses come apart where hinges would hold them. `Touched` never fires (nothing in the server listens to it).
- **Shapes** are turned boxes, balls and wedges; a cylinder, a mesh and a union are their box. There is no terrain and no water. Thick casts (`Blockcast`, `Spherecast`) have square corners.
- **Paths** are searched on squares of three studs; costs, links and jumps are not there.
- **Clients see everything at once.** What a player's machine would still be loading is there, and a change of a property or an attribute has no delay; only remotes take `ping`. Who owns a part's physics is kept and does nothing.
- **The game's client is not running.** A client here sends what the real one sends in the cases above, and nothing else: no film, no menu, no aim of a person. The real one is the part *Screens*.
- **Sounds and animations** have a length (2 seconds, 1 second) and no content; a joint is moved only by what the game writes itself, not by a clip.
- `Random` gives the same numbers for the same seed, on both sides, but not Roblox's own.
- **Limits** of Roblox are mostly not counted: request budgets of the stores, the rate of remotes, memory, how many instances.
- Handlers of a signal run in the order they were connected.

## Screens

The game's real client (`src/client/init.client.lua` and all its controllers, unmodified) on one of nine devices. Its screens are laid out as Roblox lays them out, can be pressed with a finger, a mouse or a controller, and can be drawn as pictures. Nothing of this gets into the game: `default.project.json` maps only `src/`.

    python3 -I tests/rig/screens.py <tree> <scene name | file.luau> <device[,device...] | all> [key=value ...] [draw=1] [out=<folder>]

    python3 -I tests/rig/screens.py . boot all                              does the client start, on every device
    python3 -I tests/rig/screens.py . touch iphone14,ipad10 draw=1 out=/tmp/p   thumbs, with pictures
    python3 -I tests/rig/screens.py /some/other/copy my_scene.luau pc1080 who=new v=1

`<tree>` is any copy of the project. Exit code 0 only when nothing failed and no error came. The last line of each device is `SUMMARY scene=.. device=.. checks=.. fails=.. errors=.. cpu=..s`. A run takes 2 to 10 seconds a device, two at a time.

**It needs** `luaurun` (`luaurun/README.md`), Python 3, and for `draw=1` node with playwright. The fonts are in `client/fonts` with their licenses; `client/fonts/measure.py` makes `metrics.json` out of them.

### What it says

| Line | Means |
|---|---|
| `FAIL ..` | an `expect` of the scene did not hold, or a press went to something else |
| `ERROR ..` | something threw: a handler, a thread, a controller at boot, the scene. Once each, with the trace in the game's own files |
| `KNOWN n faults ..` | faults of the game that the scene lists as known. `v=1` says them, `strict=1` fails them |
| `WARN ..` | what the game itself warned about (does not fail) |
| `ENGINE has no X:Y` | the game called something of Roblox that nobody has written here yet: write it in `client/services.luau` or `client/world.luau` |

### Devices

`pc1080` (1920 x 1080, mouse and keys), `pcpad` (the same with a controller), `ipad9` (1080 x 810), `ipad10` (1180 x 820), `iphone14` (844 x 390, 47 left and right, 21 below), `e17` (844 x 390, 59 and 59, 21), `up17` (390 x 844, 47 above, 34 below), `half` (590 x 820), `small` (640 x 360). Roblox's own bar is 58 high on all, with its two buttons at the left. They are in `client/devices.luau`.

### Scenes that are here

| Scene | Looks at |
|---|---|
| `engine` | the test engine itself, on screens whose right answers were worked out by hand. Run it after any change in `client/` or `core/` |
| `boot` | every controller loads, starts, and nothing complains up to the main menu |
| `menu` | each word of the menu's row opens its page and the page's way out closes it |
| `vote` | the map vote: the cards, a press, what the server hears, the winner |
| `hud` | four moments of a round: nothing off the glass, behind the notch or under Roblox's buttons, thumbs reach their buttons |
| `touch` | every button of the menu, the modes and all pages: 42 points, on top, not over another |

### The wire between the two

`server.py` with `tape=<file> of=<player>` writes down all that the real server sends to one player: instances, properties, attributes, tags, remotes, answers, and what the player's machine sent back. `screens.py … replay boot=0 tape=<file>` plays it to the real client at its own times and draws what the player would see. `studio=1` when the scenario had `studio = true`, `season=3` when it had that.

    python3 -I tests/rig/server.py . versus_full tape=/tmp/ana.tape of=Ana
    python3 -I tests/rig/screens.py . replay iphone14 boot=0 tape=/tmp/ana.tape hz=10 every=30 at=RoundEnded,RoundPayout words=1 draw=1 out=/tmp/p

It fails on an error or a warning of the client, on a remote it does not have and on one that nobody listens to. The options are at the top of `scenes/replay.luau`. A player on a tape has no hands: a lesson that asks them to walk stays up.

For what a press leads to there is `wire/live.luau`: the real server and one real client in one run, talking to each other (`scenes/att_wire_play_now.luau` plays a newcomer's first two rounds with it).

What came with alpha 80b:

| Scene | Looks at |
|---|---|
| `fix_camera_menu` | the camera keeps its place and its turn while there is nobody to look out of, as in the menu after a round: what one frame rounds the next must not have three times |
| `fix_cards_aside` | an invitation on the menu and on every page of a phone lies on no way out and on no clock, and < BACK and CLOSE work with it there; IN YOUR INVENTORY is gone after four seconds and covers no button (run with boot=0) |
| `fix_cleared` | the card of a won wave worth $310, $1,480, $12,480 and $99,999: on the glass, off the keys, not under the level's card |
| `fix_dead` | a dead player is told when they are back once at a time: by the death card, then by the watch card |
| `fix_long_words` | words that something small lay on, or that were cut: the papers under the lamps before and after they are taken, NEW on every tile of INVENTORY, sixteen wide letters on a gun's tag (run with boot=0) |
| `fix_menu_later` | every page that is built late: nothing of it is there before, all of it is in the frame it is opened in, and it looks as if it had always been there (run with boot=0) |
| `fix_menu_light` | how often the menu changes its brightness in any one second, the bulb, LIGHT and the photograph together: three times at most (hz=60 for=300) |
| `fix_menu_lightsout` | the same as the lobby's clock runs out and the lights go (hz=60; `for=` is how many countdowns) |
| `fix_menu_offsale` | Roblox says OFF SALE while the shop is open: only the tab goes, and whoever is at the guns keeps the gun they look at (boot=0, at=gun or at=pass) |
| `fix_menu_passes` | what a game pass costs is what Roblox says, and one that is off sale is not on the wall (alone, shop=fail, shop=slow, shop=off) |
| `fix_name_keys` | NAME at the workbench under a finger: the first press brings the keys, and pressing twice leaves them there |
| `fix_narrow` | twelve posters with and without the lobby's clock and with the XP card: every word on the glass, in its box, off the others, off Roblox's buttons. `only=held` for one, `window=640x800` for a window of that size |
| `fix_near_back` | a Charger, a Hunter, a Jockey and a Tongue go backwards and to a side, looking at whoever they back away from: a foot on the ground stays where it is there (`lines=1` prints every part of every frame, from which a picture can be made) |
| `fix_notices` | two or three lines that come in the same second: every piece of news is up long enough to be read, a warning waits for nothing, and what it cut short comes back after it |
| `fix_results_turn` | the posters after a round while the phone is turned over them, there and back, and after a won round on HARD and on DEVIL: every word on the glass, in its box, off the others and off Roblox's buttons, and who won a VERSUS match still there |
| `fix_rivals` | EVERY MAN: 4 PLAYER KILLS on the out card and the poster, never BEAT 4 PLAYERS |
| `fix_sides` | the end of a VERSUS half and of the match, for both sides: who put the light out has won that half and does not read WIPED OUT in red; who won the match by points is on the last poster. The table is headed PLAYERS, and the winner's music is for whoever won, the infected too |
| `fix_thumbs` | what a thumb presses in a round and what Roblox's bar leaves free: the pause button is 44 points and drawn as before, the bar is read one way (also with topbar=safe), nothing shows through the list of PAUSE, and a press on another loadout asks for no keys |
| `fix_thumbs_cards` | cards that come by themselves at the worst moment: a page opened while an invitation is still coming down, a second one to the same page, and an invitation, a line of the party, a badge and IN YOUR INVENTORY together, which do not lie on each other on a phone (run with boot=0) |
| `last_hands_busy` | (pc1080, boot=0, `only=Crossbow` for one) the five guns of Util/NewGuns in one's own hands when a reload is broken off by another gun, a shove, a slide, a pin, a fall, a death, and by losing the gun: every piece and both arms are back where they were |
| `last_hands_end` | the music when a round is over, for survivors and for the infected of a VERSUS half, whichever arrives first, the round's state or the results |
| `last_hands_friend` | (boot=0) a lever-action rifle and a crossbow in a friend's hands (Effects/WorkedGuns): no weld of the server's is left on what moves, also when the pieces or the welds come after the gun; in a heal, put away in a stroke, watched by the dead, dead and gone |
| `last_screens_lists` | a gun that is asked for in the shop or in INVENTORY is whole on the wall, however far down it hangs and however large the screen is; FIRE RATE is what the gun does, also where one round is all it holds; THE REST IS IN THE SHOP counts what is in the shop (`shop=off`: the pass is off sale) |
| `last_screens_watch` | a dead player who watches the others has two arrows, NEXT and BACK, and up again AIM is AIM |
| `last_screens_words` | what stands under a setting is a sentence and says none of the builder's words |
| `newguns_hands` | the five in one's own hands and in somebody else's, with the real server behind them: the pieces, the lever and the hammer ahead of the bolt, casings that fall out of the P90, one string and one pair of limbs at any time (boot=0; shoots with the mouse, so on a computer) |
| `newguns_pages` | the menu's pages while the server says that none of the five is in, that all are, and that none is again; `models=1` gives the shelf plain models |
| `special_horde` | a measuring as well: a horde that walks, in the open and through a doorway. `check=1` fails when one of the two does more than its place allows |
| `special_duel` | a measuring as well: EVERY MAN, one against one, how long each gun needs for a rival who runs from side to side. `check=1` as above |
| `special_walls` | a flame does not reach through a wall, a shut door or a floor, for a zombie and for a rival, and falls when its door opens |
| `special_places` | both beside a turret, boards, the workbench, a Witch who sits, a nest that sleeps, under a very low roof (`map=Backrooms` as well) |
| `special_buy` | bought while an older answer is on its way, while dead, as the line drops and as the server closes; and somebody who had their Robux back, for the hand, the loadouts and all that was theirs |
| `special_whole` | a whole Classic or Campaign (`mode=`) played by four bots who carry both, and what it costs beside `guns=plain` |
| `special_pages` | the shop's PASSES, INVENTORY and the loadout's lists with the LAMPLIGHTER and the FOURTH OF JULY: `state=sale`, `off`, `silent` (Roblox does not answer) and `owner` (boot=0) |
| `words_wheel` | (alpha 80d) the message wheel under a thumb, a mouse (`locked=1`: the mouse of a fight) and a controller: a line chosen and said, the ten seconds it counts and says nothing, ready with the button still held, pings in between, a line Roblox did not let through, and what the others see |
| `words_live` | (alpha 80d) the wheel with the real server behind it (pc1080, boot=0, `ping=0.4` for a slow line): every line that is let go of as soon as the wheel is ready is said, and never less than ten seconds after the one before |
| `watch_page` | (alpha 80d) LOOKED LIKE CHEATING, the last line of the count on WHAT PLAYERS SAY |
| `bouncer_list` | (alpha 80d) the two buttons on a name, every question answered with yes, with NO and not at all, two quick taps, people who come and go meanwhile (`who=stranger`, `round=1`; boot=0) |
| `bouncer_page` | (alpha 80d) REMOVED AND BANNED: empty, full, two hundred, a store that is down, Studio, no answer, nonsense, a name typed (boot=0) |
| `bouncer_live` | (alpha 80d) the same with the real server behind the real client: noticed, banned, removed, banned after leaving, found by name, let back in (boot=0) |
| `stairs_timeline` | (alpha 80d, boot=0) second by second from the first frame to the first zombie, real client and real server; `first= off=1 map=1 skip=1 ready=1 rounds=` |
| `stairs_film` | (alpha 80d) the large SKIP through the whole film: on the glass, over no word; touch, click, held and let go too soon |
| `stairs_whose` | (alpha 80d, boot=0) who has the large one |
| `beta_menu` | (alpha 80d) the strip at the top of the menu about Beta (UI/LastCall): its words on every day, that it lies on nothing, a press unfolds it, what it gives way to, who does not see it |
| `beta_off` | (alpha 80d) the menu and INVENTORY without it: BetaConfig.LastCall off, or Beta out with `beta=1` (boot=0) |
| `pause_live` | (alpha 80d, boot=0) a pause in the middle of everything, real client and real server, with the finger, key or stick still down (`only=`, `hold=`, `ping=`) |
| `pause_guest` | (alpha 80d, boot=0) a pause that somebody else's game ends, and how whoever paused hears of it (`settings=1`: out of SETTINGS) |
| `tool_shut` | (alpha 80d) a Classic Tool that Roblox may not set off by itself: empty, in a reload, behind a page, on the floor |
| `honest_count` | (alpha 80d, pc1080, boot=0) what the real client sends in a fight, counted on the real server |
| `cheater_page` | (alpha 80d) WHAT PLAYERS SAY with every kind of thing that can be noticed |
| `screens_strip` | (alpha 80d) the strip about Beta beside everything else the menu has up: rich, long names, a party, a countdown, QUICK MATCH's last word, a controller on glass, under each page, turned |
| `screens_crowd` | (alpha 80d) an evening of everything that can come up on the menu by itself, in any order (`seed= steps=`): nothing lies on the strip nor it on anything |
| `screens_owner` | (alpha 80d, boot=0) WHO IS HERE with thirty long names, keys typed on REMOVED AND BANNED and after it, the round that begins and ends, the owner who dies |
| `screens_ring` | (alpha 80d, pcpad, boot=0) the owner's buttons and page with a controller alone: everything can be reached, the ring is never on nothing |
| `screens_often` | (alpha 80d) the fifth invitation: why it was not sent can be read |
| `company_live` | (alpha 80d, boot=0; `open=wheel`, `pause`, `list`) what somebody said goes with them; NOT SENT after three seconds; put out by the server and in the menu |
| `newcomer_evening` | (alpha 80d, boot=0) every word that comes onto the glass with its second, real client and real server; `skip= skips= map= ready= shop= mode= friend= invite= rounds= until=fight every=5`; fails when WALK or the howl's words come too late |
| `first_vote` | (alpha 80d) the clock and the fuse of the short vote on the glass, and how they grow when a friend comes |
| `truth_locale` | (alpha 80d, boot=0) the day on REMOVED AND BANNED in a language that has no dates |
| `weld_tool` | (alpha 80d) every way a Classic Tool leaves the hand and comes back: the first press fires, and a tap may |
| `cost_phone` | (alpha 80d) a measuring: what a second of the menu, of a fight and of a Classic Tool costs a client, and the share of what 80d added |
| `street_ends` | what the plate on THE STREET says about the end of the season, from eight days to the last minute, and that it names the last day on the player's own calendar (put TZ=America/Chicago in front of the command) |

What came with alpha 80a:

| Scene | Looks at |
|---|---|
| `alone_floor` | what somebody who plays alone reads: that Wally is getting them up, off the floor and off a ledge, with the seconds; the tip that says he will; the order that waves count for, on the card in the round and in CAREER; and none of it with company |
| `alone_play_now` | PLAY for somebody who has never finished a round: what it says while that is not known yet, for somebody new, and for everybody else; what one press sends; an invitation and a friend's pick before it; the round that is running here; ALL MODES beside it; and Wally's first card with the round on the loud button. ... |
| `att_hud_eyes` | what the att_hud_ scenes look with: where every word on the screen stands, and what lies on what |
| `att_hud_gone` | what stays when its reason is gone: a job, a boss, a tip, a badge, a caption, boards and a hold are up, and then the round is won or lost, one leaves for the menu while the others play on, or another mode begins |
| `att_hud_modes` | campaign, VERSUS on both sides and EVERY MAN: none of what Classic alone has is on the screen there, even with boards in the pocket and a job left over from the round before, and each mode has its own |
| `att_hud_sounds` | how many sounds of the client start in one second when all of it comes at once (a wave with a new part, a badge, a notice, a job, a boss, a friend down, twelve kills, the radio), and whether anything of it plays on |
| `att_hud_together` | what a round of Classic can put on the screen in one second, from many parts at once: a job with a boss while the radio talks and a friend falls, a badge as the part of the round changes, the dark with boards asked for, the last wave with all of it, a death under a tip |
| `att_hud_touch` | thumbs, a mouse or a controller in a round of Classic while things come and go on the screen: every button of the pad is still under the thumb, USE does what the prompt says and at the right thing, a hold runs until it is let go of, a press that comes to nothing fires no shot, and no card takes a press from what is under it |
| `att_money_poster` | a round that was over before its first wave pays nobody and sends no payout |
| `att_pages_deep` | what is opened from another page and lies over it: out of SETTINGS (HOW TO PLAY, TELL SPACECASE201, WHAT PLAYERS SAY, GOT A CODE?), out of THE STREET (GOT A CODE?) and off the menu's tape |
| `att_pages_over` | what comes by itself while a page is open: a badge, a level's award, something new for INVENTORY, a countdown that begins, an invitation, the vote |
| `att_pages_people` | every page for the two ends of what a player can be, and for a long name |
| `att_pages_round` | the pages a round can have open: everything on the pause sheet, SETTINGS and what opens out of it, WHO IS HERE |
| `att_pages_silent` | the server never answers a press |
| `att_pages_ways` | every page of the menu, and every way out of it: its own button, B or BACKSPACE, a round that begins, a vote that begins behind it, twice in one moment, and one page over the other |
| `att_pages_weight` | how heavy every page is: the instances it makes when it is first opened and after it has been used (every list pushed to its end and back), and the processor's time of the engine for that opening |
| `att_rounds_words` | every word that stands on the menu's pages, in a round, in the pause menu and on the results |
| `att_wire_boards` | two boards in hand, and somebody says something: the count of the boards must not lie on the words, on no screen |
| `att_wire_cleared` | the card of a wave that is won with everybody on their feet, with kills, dollars and XP on it: its line must not run into the keys of a phone or a tablet, nor into the health bars |
| `att_wire_nobody` | the round is over and the server has taken the body away: the results are up, and the card of who is watched does not stand behind their words |
| `att_wire_versus` | two things a tape of a whole VERSUS match showed, in the order the server sends them |
| `att_wire_won` | a round of Classic that is won, as the server says it: the results, and with them the lobby's clock, which runs for the vote and the next round from that moment on |
| `award_bench` | the street's paints and charms in the drawers of the workbench: LAMP 12 in place of a level and a price, four pages of paint, THE STREET as the way there from the menu and only words in a round; and nothing without a season |
| `award_card` | the card after a round, with THE LONG NIGHT and without: which words it says where, that the lamp goes on after the XP has counted, that all of it leaves when the card always left, and that without a season it is the card it was |
| `award_inventory` | what THE LONG NIGHT has to do with INVENTORY: LAMP 12 in place of a level and a price, the way to THE STREET, the shelf for flashlights, the names among the callsigns; and nothing of it without a season. who=new, who=all as in inventory_base. page=<key> for one page's pictures alone |
| `award_kit` | what the scenes about the card after a round and about the season's things have in common |
| `award_light` | one's own flashlight in another color: the beam and the light on the hands take it at once, as bright on a wall as the plain one, through a round, with an id nobody knows, and off again |
| `award_look` | pictures of the card that says what a round was worth, with a season on |
| `award_names` | the season's three names in the callsign's place wherever one is shown: over a head, in WHO IS HERE, in RANKS and on the menu's nameplate, next to the old ones and the titles |
| `badges_menu` | the cards over the main menu: everything done before in one, single ones after each other, and what they wait for: a page, the vote, the way round the menu |
| `badges_plate` | every badge at every size, earned and not, with its letter and with Roblox's picture; and the letter that stays when the picture does not come |
| `badges_round` | a badge earned in the middle of a round: the card stands where nothing else does, on every screen, and keeps off when there is something more pressing |
| `boards_hud` | boards on a screen (UI/BoardsController): the offer in front of an opening and what it says where there can be none, held and let go of, the words on a set and on the stack, a key that stays down, the count beside the slots, and that nothing of it is there without boards or in another mode |
| `buttons_every` | opens every page of the game and presses every button on it: each shows that it is held, gives up showing it when the finger slides off, and makes a sound when it is let go |
| `buttons_pages` | the list of pages that buttons_every opens, one after the other |
| `cards_list` | WHO IS HERE, in the main menu: by its button, by its key and from a controller, with however many people. people=1/4/8/30 how many are on the server (8) round=1 a round is on, and this player is in the menu |
| `cards_names` | the seventeen name cards at 90, 180, 300 and 500, with a short and a long name, in every color: the name stands on one line inside its place and can be read, and so does the level. sheet=1 the owner's picture: all of them at 500, 1600 wide (scenes are run on pc1080) |
| `cards_off` | the list switched off (PlayerListConfig.Enabled = false, which the scene writes before anything of the client has run: start it with boot=0): no key, no button, no error, and Roblox's own list comes and goes as it did |
| `cards_round` | WHO IS HERE in the middle of a round: the look with the key held, the list that stays, the button beside PAUSE, what is said of everybody, and that the player has their controls back afterwards. people=8 how many are on the server mode=Versus/EveryMan/Campaign |
| `classic80_ground` | what Classic's extras stand on, on a screen: the prompt of a thing one can work at (Attributes.Work), the one that only says what it waits for, the boards' own offer, and the counter at the top for what the radio asks for, which goes before the bonus and gives way to it again |
| `feedback_card` | HOW WAS THAT ROUND? as a player has it: when Wally asks and when he does not, a face, a line written with the keyboard up, an answer of every kind, and the round that takes somebody who is still writing |
| `feedback_page` | WHAT PLAYERS SAY: nobody but the owner has the row or the screen; for the owner a full day, an empty one, one that is late, one that could not be read, and the days leafed through |
| `feedback_tell` | TELL SPACECASE201 from its three places: the strip of tape on the menu, SETTINGS, and PAUSE in the middle of a round, where the gun, the cursor and the list behind it have to be as they were afterwards |
| `finds_words` | the words of Classic's finds on a screen: a survivor who says that they have 25 or 50 in a row, with the count beside the crosshair at its height, a friend's chip saying the same, the lines for the golden gun and the loot room's with the longest names there are, and the prompt over the gun itself |
| `first_career` | what somebody sees of their first match, in the menu: the orders of the day with the first match among them, and THIS WEEK still within reach of a thumb; the service record with its new rows; the card that names what a first match paid; and the award after the round |
| `first_round` | the notice about what somebody starts with, over the HUD of a round that begins, with both things in their slots; and the award of a first match after it |
| `hardpage_edge` | the page where something else is going on: under the loading screen for somebody who joins in the middle of the vote, over the round's results, with somebody at the workbench, with Wally showing somebody new around, and a phone or a window that changes its shape under it |
| `hardpage_kit` | what the scenes about HOW HARD IS TONIGHT? have in common: a lobby that counts down to a round with a map that has been chosen, other people in it, and the server's word on the vote |
| `hardpage_look` | the page as it stands, with 1, 2, 4 and 8 people, for the eye and for the measures: nothing off the glass, nothing too small for a finger, no word outside its box, four names on one line |
| `hardpage_off` | for a copy of the project with HardnessConfig.Enabled = false: no page, no word, no error, whatever is sent |
| `hardpage_play` | what the page does: a press seen at once and sent once, a change of mind, a state that was on its way already, a server that says no, the end of the vote that moves, HIDE and B, the shop that hears of it, the map's answer before it, somebody who joins, the mode flipped under it, a server that falls silent, and the ... |
| `hardpage_word` | how hard tonight is, on the screens that were there before: the prepare minute, the pause sheet, the results with what it paid, the card with the round's XP, and tonight's sheet with a round running |
| `inventory_act` | what a press does: the way in and out, and on each page the thing that can be done there, with the device's own hands |
| `inventory_arrive` | what is new and what is not, and who says so. case=before the pack was bought long ago, and Roblox's answer comes late case=open bought with the page open case=shop bought in the shop: a gun, then the pack; the line over the shop and the way there case=round bought in the middle of a round: it is in there at once, and ... |
| `inventory_base` | what the scenes of INVENTORY begin with: the client in the menu, somebody with things of their own, and a server that answers what the page asks it |
| `inventory_fit` | everything that can be pressed on every page: large enough for a thumb, on the glass, on top, not over another; type that can be read; words that have room |
| `inventory_more` | the rest of INVENTORY. case=edit the picker at the start of a round, and EDIT, which opens the editor by itself as ever case=leak opened and shut thirty times: nothing is left over, and nothing goes on running case=figure the avatar is turned by hand, by A and D, and rolls on case=vote a map vote comes while the page ... |
| `inventory_off` | with a part of it switched off |
| `inventory_pics` | a picture of every page of INVENTORY |
| `jobs_screen` | what the radio's job looks like on a screen (UI/JobGuide, Signpost, EventController): the sign over the circle from far off, over the shoulder, in the circle and gone with the job, before the next clue's; the count under the clock with its last ten seconds, and what it is beside a boss's bar and the notice when it is done |
| `joined_evening` | one evening on one screen, in the order somebody meets what came new in alpha 80a: the menu, PLAY, the vote for the map, HOW HARD IS TONIGHT?, the round, the results with what the difficulty paid, the badges for it, INVENTORY with the new row in RECORDS and the badges with NEW on them, a card bought and put on, and ... |
| `killer_best` | YOUR BEST and NEW BEST on the results poster, on every screen: where each is said, where nothing is, that the line runs into nothing beside it, and the one stamp a new one is heard with |
| `killer_campaign` | the tip while you wait in Campaign, where the job and its towers stand on the same side of a phone as the tip |
| `killer_death` | what got you, on the death card, and the tips while you wait |
| `killer_hold` | the tip under MOVING YOU TO ANOTHER SERVER |
| `killer_off` | with every switch of this off, the game is what it was: YOU ARE DEAD for every killer, no tip while you wait or under HOLD ON, and no line about a best |
| `leave_ask` | LEAVE MATCH asks first: what it says in every kind of round and where it does not ask at all, a double tap where the finger already was, the way out by B, BACKSPACE, a press beside it and by waiting, where a controller lands, and that the round ending under it leaves nothing behind |
| `leave_infected` | what a zombie player of VERSUS has on the glass (UI/PlayedInfected): nothing but the others' bars and the picker as a ghost, with PAUSE free over it; his own health, his kind and what JUMP does with a body; what a hit, a death, the half time, a late arrival and LEAVE MATCH do to it |
| `little_bench` | the charms of THE LONG NIGHT on the client: the board of the workbench has its eight and no more, with a season and without, and on the gun in somebody's own hands the four that glow do, each no wider than it should |
| `little_cards` | the four name cards of THE LONG NIGHT, looked at closely: at 500, 320, 160 and 90, with the longest and the shortest name, in the palest and the darkest color anybody can wear, and beside three of the others. only=CardDiner one card, at 1000 wide, to see what is wrong with it |
| `little_list` | WHO IS HERE with eight people on the four cards of THE LONG NIGHT, and the shelf of cards in INVENTORY: every row and tile is drawn, nothing runs over, and it can be read on the glass of a phone |
| `paints_bench` | the drawer with the six cans of THE LONG NIGHT: each has a painted tin beside it that shows its own pattern in its own two colors, and under the tags lie the coats the gun on the mat will wear: the paint's own when Paint-3 was imported, else the older one it is like. cards=1 says where every piece of the tins lies ... |
| `power_words` | THE POWER as it reads on a screen: the prompt over the generator that is down, the ring while it is being pulled, and the counter at the top with its pulls |
| `saving_mirror` | this client's copy of the cards, badges and rounds: there before anything has come, as it was sent afterwards, whole when what was sent is not, and told of to whoever listens |
| `sheets_page` | MISSIONS, in a panel of the size THE STREET gives it: the four sheets on every device, empty, half full and full; the arrows, a finger across the sheet and the arrow keys; a new stamp that comes down once and is news until then; and tonight's dare |
| `sheets_vote` | the map vote with somebody's mission sheets known: a card says how many stamps its map has, where that fits, and says nothing of them where it does not, or in a copy of the project with SheetConfig.Enabled = false |
| `stages_card` | a part of the round on the card of its first wave: every part's name stands whole on the tape, also the longest one on the smallest phone, the waves between have the line they always had, the last wave its lockup, and nobody's payload can break it |
| `stages_music` | what plays in a Classic round (MusicController) |
| `stages_results` | the team's line under the table of a Classic round (UI/TeamLine): the sums of the rows above it and the radio's jobs, clear of PLAY AGAIN and of the award card, not on a phone, not alone, not in Versus, and with eight names only where there is still room |
| `stages_rows` | the two new bests on INVENTORY's RECORDS: both rows are there, whole, with what the profile says, and with a line instead of a number for somebody who has none yet |
| `street_base` | what the scenes of THE STREET begin with: a season that began three days ago, the client in the menu, and a server that answers what the page asks for |
| `street_look` | pictures of THE STREET as somebody finds it, after its lamps have gone on (run with boot=0 draw=1). watts, scrip, taken and bought as in street_base. at=9 opens it at a lamp, more=1 at the second paper of it, menu=1 takes a picture of the menu's row as well, early=0.9 one in the middle of the lamps going on |
| `street_missions` | the second tab of THE STREET |
| `street_off` | no season: the menu's row, SETTINGS and everything else is what it was before there was a street |
| `street_play` | THE STREET with the device's own hands: in from the menu's row, along all thirty lamps, a gift taken, one paid for, one that cannot be, an answer that never comes, codes, MISSIONS, and out again by every way there is |
| `street_things` | a picture of everything that lies under a lamp of THE LONG NIGHT, small as it hangs there and large as the card shows it, all of it on one sheet (UI/ThingPicture) |
| `tear_motion` | the haul at the boards (Effects/InfectedMotion.tear) on a body of six parts and on one of fifteen: the hands reach the wood, the body hangs back from it, the head stays inside its hit volume, and afterwards every joint is what it was |
| `walls_reach` | what the prompt offers and what it does not (Util/ReachClear), and what it says when a press or a hold came to nothing |

Those that end in `_base` or `_kit`, and `buttons_pages`, are used by others and not started. Those that end in `_off` want a copy of the project in which the part is
switched off. All `street_` scenes and `killer_hold` want `boot=0`, which their heads say. `buttons_every` takes some minutes a device: give it `limit_s=1800`.

### How to write a scene

A scene is a Luau file. The client is up when its first line runs (`boot=0` leaves that to the scene: `boot()`). It has all the globals of a script, and these:

| Name | What it is |
|---|---|
| `menu(changes)` | past the loading screen, standing in the main menu, with a profile (`profile` is its table: `level`, `dollars`, `owned`, `loadouts`, `rounds`; none played means Wally's tour comes) |
| `round{...}`, `guns()`, `votes()`, `who{...}` | a round with a team; plain models for the weapons; the map vote; the profile sent again. `client/kit.luau` has them all |
| `run(seconds)`, `step(frames)` | time passes (30 frames a second, `hz=60` for more) |
| `hear(remote, ...)` | a remote arrives from the server. Attributes are set by the scene: `me:SetAttribute(PA.Health, 40)` |
| `sent`, `P.onSend = function(name, ...)` | what the client sent; a place to answer it as the server would |
| `tap(button)`, `hold(button, seconds)`, `click(button)` | a press in the middle of it by the device's own rules: a finger, the mouse, or on `pcpad` the selection and A. It fails when something else gets the press. A list round it is scrolled first |
| `drag(button or {x, y}, dx, dy, seconds)`, `wheel(list, steps)` | |
| `key(keyCode)`, `pad(keyCode)`, `type_(words)`, `walk(button)` | keys; a controller's; typing in the box that has the focus; how many presses of the D-pad lead to a button, or nil |
| `setDevice(device, true)` | another glass: a phone that is turned. `DEVICE` is the one there is |
| `absolute(object)` | x, y, w, h in points from the corner of the glass, and its scale |
| `buttons(gui)`, `words(gui)`, `spills(gui)` | what can be pressed, what is written, words that run over their box |
| `checkFingers(gui, tag)`, `checkGlass(gui, tag)` | the checks of `touch` and `hud`, for any screen |
| `expect(ok, format, ...)`, `KNOWN`, `ERRORS` | a check; `table.insert(KNOWN, { pattern, least })` for a fault that is known |
| `SHOT(name)` | writes down all that is drawn; `draw=1` makes a PNG of it |
| `Registry`, `moduleAt("shared/Config/UITheme")`, `playerGui`, `me`, `PA`, `P.part`, `newInstance`, `V`, `readfile`, `loadchunk`, `CFG.here`, `CFG.extra` | the rest. `CFG.extra` holds the key=value pairs |

A short one:

```lua
menu()
tap(Registry.find("MainMenuController"):spot("Codes")[1])
run(2)
local page = playerGui.FL_Codes_Panel
tap(page:FindFirstChild("Input", true))
type_("WALLY")
tap(page:FindFirstChild("Redeem", true))
expect(sent[#sent].name == "RedeemCode", "the code is sent (%s)", sent[#sent].name)
SHOT("codes")
```

### Switches

`signals=immediate` (deferred otherwise), `hz=60`, `studio=1`, `reduced=1` (Reduce Motion), `console=1`, `assets=fail`, `avatar=fail`, `shop=fail` (`slow`: ten seconds for an answer, `off`: the passes are off sale), `topbar=safe` (below), `limit=<virtual seconds>`, `limit_s=<real ones>`, `all=1` (says every check), `v=1` (what the game prints and warns), `pictures='{"rbxassetid://1":"/a.png"}'`.

### Pictures

`client/render.js` draws a dump with Chromium. The owner's uploaded pictures are not in the repository; `client/pictures/pictures.json` maps ids to stand-ins (`draw.py` makes them: the menu's bulb with its glass where the game looks for it, four plain maps). An id that is not there is a thin box with its number, a ViewportFrame a box with its name.

### What the engine does NOT do like Roblox

- **No 3D and no physics.** The world is a plain backdrop. Nobody walks or falls; rays meet the boxes of parts. Particles, lights, beams and what is in a ViewportFrame are not drawn. Whatever depends on a body moving needs the server engine.
- **The server is a stand-in.** It answers only `RequestInitialState`. Everything else a scene has to say with `hear`.
- **Assumed, because Roblox does not write it down** (each in one place, to be changed when a real device says otherwise):
  - a finger is given to what lies on top of a screen even when it is clear and not `Active` (`client/input.luau`; it is how the iPad behaved in alpha 74: `docs/LOOK.md`, "A sheet nobody sees");
  - `TopbarInset` counts from the corner of the glass. The game reads it both ways; `topbar=safe` counts from inside the notch;
  - `UITextSizeConstraint`, `UISizeConstraint` and `CanvasPosition` are real points under a UIScale (`SCALE_LIMITS` in `client/layout.luau`);
  - `TextScaled` takes the largest whole size at which the words stand in the box, and breaks a word only when that gives a larger one; `TextTruncate` cuts between letters;
  - where the D-pad goes when the game does not say: to the nearest piece that way.
- **AbsoluteSize and AbsolutePosition move once a frame**, after RenderStepped. A piece that was never laid out says 0, 0, a ScreenGui 800 x 600. Screens that are off are not measured.
- **Fonts:** Oswald, Roboto Condensed, Special Elite and Roboto are the real ones; every other family is measured and drawn as Roboto (a run says so). Arrows and the like have a width of about an em. Widths agree with the browser to 0.1%; Roblox may round a letter's advance.
- **Not there:** UITableLayout, UIPageLayout and flex (a run says when one is met), Path2D, `SafeAreaCompatibility`'s stretching (the game switches it off), 9-slices, AutoButtonColor's darkening, elastic scrolling and its glide, two fingers at once, Roblox's own stick and jump button on a phone, billboards over heads (laid out, not drawn).
- Rotation turns a piece and all in it when it is drawn and pressed; `AbsolutePosition` stays the unturned one. `ClipsDescendants` does nothing for turned pieces, as in Roblox.
- Every picture and sound loads within a moment, a sound is 2 seconds long.

### How it is put together

`screens.py` starts `client/main.luau` in `luaurun` once per device: the scene's names, the hands, the report. `client/engine.luau` makes the player's machine out of `core/` and: `layout.luau` (where things stand, pure), `text.luau` (lines and widths, pure), `ui.luau` (when screens are laid out and what they say of themselves), `input.luau` (who gets a press), `services.luau`, `players.luau`, `world.luau`, `server.luau`. `dump.luau` writes down what is drawn, `render.js` draws it.
