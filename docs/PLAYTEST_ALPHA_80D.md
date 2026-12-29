# Playtest: alpha 80d

The last week of Alpha: nothing to import, and little to see. A line in the menu, two buttons for the owner, a big SKIP for new players, and a lot that works
quietly in the back. **What has no tick yet in `docs/PLAYTEST_ALPHA_80C.md` and `docs/PLAYTEST_ALPHA_80B.md` is looked at on this build as well.**

Tick a box when it behaves. When one does not, write down what you saw, the map, the device, and the yellow or red lines of the Output.

A line like `Watch` is typed in Studio, in the **server's** command bar (Test tab, **Current: Server**), as
`workspace:SetAttribute("FL_DebugTest", "Watch")`. Nothing typed like that works in the published game.

An evening with friends has a list of its own, eighteen checks for real phones: `docs/TEST_EVENING.md`.

## 0. Before you start

- [ ] `git pull`, `rojo serve`, **Connect**, Play: the client's line says that all controllers are loaded (the two numbers are the same), and no line in the Output is red.
- [ ] Nothing has to be imported this time.
- [ ] For BAN one look in Studio, once: click **Players** in the Explorer. **BanningEnabled** in the Properties has to be ticked, and most likely is. Without it REMOVE
      works and BAN does not.
- [ ] After you publish: restart the servers, as `docs/CREATOR_HUB.md`, number 10, says. Servers of 80c and 80d write on the same page of WHAT PLAYERS SAY, and the old
      ones leave the new line out.

## 1. What is new

| | Where | What it is |
|---|---|---|
| **BETA IS COMING** | the main menu, at the top | a strip of paper with the picture of ALPHA SURVIVOR. On a phone a press unfolds it. New players do not see it until their first round is over |
| **SKIP** | the film, only in somebody's very first round | large, in amber, at the top on the right. Everybody else has the small one |
| **A shorter wait** | the first round of somebody new who is alone | the vote for the map 10 seconds instead of 20, READY 25 instead of 45, then 8 instead of 15 |
| **The wheel** | hold PING | the same eight lines without `!`, and ten seconds between two of them. Roblox asks for both |
| **REMOVE and BAN** | WHO IS HERE, a name, only for the owner | each asks twice |
| **REMOVED AND BANNED** | the head of WHO IS HERE, only for the owner | who has just left, who is banned, LET BACK IN |
| **LOOKED LIKE CHEATING** | SETTINGS, WHAT PLAYERS SAY, at the foot of the count | how many people moved or shot in a way that looks like cheating. A bad connection can do it too. It only counts: nobody is moved, stopped or thrown out |
| **A pause is a pause** | playing alone | what you have running keeps its time in it: a turret, a shield, a walrus, a fire, a pipe bomb, the health of pills. (A reload, a medkit you have begun and the wait for the next ability go on, as before.) A Jockey no longer drags you on behind the menu, and nothing can be done from there |
| **Somebody is here now** | playing alone, paused, and somebody else's game loads | the pause ends, as before. Now you hear it, and under RESUME it says so in red |

## 2. Alone in Studio (15 minutes)

**The menu**

- [ ] `Beta:5`: the strip says BETA IN 5 DAYS, with the real picture of the badge. `Beta:1`: LAST DAY OF ALPHA. `Beta:0`: BETA IS COMING. `Beta:off`: as it really is,
      and that is no strip at all for somebody without a finished round.
- [ ] It lies on nothing: not on Roblox's buttons, not on your name or your money.

**The film**

- [ ] `Intro:BigSkip`: SKIP is large, in amber, at the top on the right, and hides nobody's face. One click ends the film. On the keyboard SPACE has to be held.

**Everything that throws you**

- [ ] Play a Classic round and do all of this: run, slide, jump off a roof, climb a truss, hang from a ledge, sit in a turret. Then `Special:Charger`, `Special:Tongue`,
      `Special:Jockey`, `Special:Hunter` and `Tank`, each until it had you. The Slingshot and the Rocket Launcher at the ground, several times in the air.
- [ ] Now `Watch`: the Output says **nothing noted**. If it does not, send that line: it is the most important check of this list.
- [ ] The same with a bad line: File > Studio Settings > Network > **Incoming Replication Lag** 0.5, then 1. Play a wave each. `Watch`: nothing noted. Put it back to 0.

**The pause**

- [ ] Classic alone, a turret up, P. The horde and the turret stand still. RESUME: both go on, and your first shot fires.
- [ ] P with the trigger held. The pause stays for as long as you want: wait a minute with the button still down.
- [ ] The same turret, P, wait two minutes, RESUME: it is still there and shoots for the rest of its time.
- [ ] `Special:Jockey`, and as it rides you, P: you stand where you are. RESUME: the ride goes on.
- [ ] Hurt yourself, take pills, P, wait two minutes, RESUME: the health is what it was.

**The four classic weapons** (BRICKBATTLER'S PACK)

- [ ] Each of the four fires with the left button as ever, and every press is one shot. This is the most important line here: something about them has changed.
- [ ] Slingshot: click as fast as you can for a minute, and reload whenever it is empty. Then `Watch`: nothing noted.
- [ ] With a controller: the Slingshot in your hand, View for the list, then the right trigger. Nothing flies.
- [ ] On the emulator's iPhone: FIRE shoots. With an empty magazine a tap beside the buttons does not.

**The wheel**

- [ ] `Words:silent`, then a line on the wheel: NOT SENT. TRY AGAIN IN A MOMENT. `Words:blocked`: ROBLOX DOES NOT ALLOW THIS LINE. `Words:off`.

**The owner's page**

Play alone, signed in as the owner. Nobody else has this page, and in a Studio test with two players nobody is the owner.

- [ ] `Bouncer`, then TAB, REMOVED AND BANNED: three made-up people, two of them with a line of what was noticed. REMOVE, SURE? on one: the row says REMOVED. BAN, 1 DAY, SURE? on one: it says that
      nobody can be banned from Studio.

**The cheat** (Studio with two players, Test > Clients and Servers)

Be in a round, on open ground, with a gun in your hand. `Calm:on` and `God:on` in the server's window keep the zombies away.

- [ ] In the first player's window, command bar, all in one line:
      `task.delay(8, function() game.Players.LocalPlayer.Character.HumanoidRootPart.CFrame += Vector3.new(200, 0, 0) end)`
      Click into the game at once. Stand still, and aim and let go with the right mouse button, again and again, until you jump. Then `Watch` in the server's window:
      `Far x1` beside that player. (With your hands off the mouse nothing is noted, and that is right: to the server it looks like a connection that hung.)
- [ ] `Watch:act`, and the same once more: the player is back where they stood, and can walk at once. This is what the switch does later. `Watch:on` puts it back to counting.

## 3. Somebody new (the published game, 10 minutes, an account that has never played, on a phone)

- [ ] PLAY NOW, then nothing at all. The vote for the map with 10 seconds, the film with the large SKIP, TONIGHT'S JOB with STARTS IN 25, wave 1 eight seconds after it. Write down when the first zombie came.
- [ ] The same with another new account, and SKIP as soon as it is there: the film is gone at once.
- [ ] With the sound off, SKIP, then do nothing: WALK stands on the left before WAVE 1, and BEHIND, LEFT, RIGHT or AHEAD at the foot before the first zombie is near.
- [ ] A friend joins while the vote for the map is up: its number jumps up by 10. A friend joins while TONIGHT'S JOB is up: that number jumps up by 20.
- [ ] No strip at the top of the menu before the first round. After it, it is there as soon as the cards that come up by themselves are gone.

## 4. With a friend (the published game, 15 minutes)

- [ ] Hold PING, choose HELP, let go: the friend reads HELP over your head, without `!`.
- [ ] Hold PING again at once: the lines are dim, and it says NEXT LINE IN 9 SECONDS. Keep holding: it lights up by itself, and letting go says the line. A tap on PING marks as quickly as ever meanwhile.
- [ ] Each of the eight lines once. None may say ROBLOX DOES NOT ALLOW THIS LINE.
- [ ] Ask your friend first. TAB, their name, REMOVE, SURE?: they see Roblox's window with "You were removed from this server". Your round goes on.
- [ ] They press Join on your profile three times: Roblox's window each time, and nobody in the round reads anything about it.
- [ ] REMOVED AND BANNED, their name, LET BACK IN, SURE?: they can come back.
- [ ] BAN, 1 DAY, SURE?: they are out, with Roblox's own window, and can join no server. LET BACK IN, SURE?: they can play again. Give Roblox a minute.
- [ ] Your friend opens WHO IS HERE: no REMOVE, no BAN, no REMOVED AND BANNED.
- [ ] On the PARTY page: INVITE beside their name, then CLOSE THIS PARTY (press it twice) before they answer, and again. The fifth INVITE within two minutes says YOU HAVE ASKED THEM A LOT. GIVE THEM A MINUTE.
- [ ] Your friend plays on a phone, runs, switches to airplane mode for three seconds and back, five times. Then they jump and put the game into the background for a
      minute. TAB: no line under their name. The next day WHAT PLAYERS SAY, at the foot of the count: NOBODY, OF … WHO PLAYED. That count has strangers in it too, so a name of
      something there need not be your friend.
- [ ] A slow gun and a pistol by turns, one shot each, for a minute: no line under that name either.

## 5. On phones and tablets (iPad 9, iPad 10, an iPhone, 10 minutes)

- [ ] The strip in the menu stands between Roblox's buttons and your money. A press unfolds it: ALPHA SURVIVOR IS ONLY FOR PLAYERS WHO WERE HERE BEFORE, and YOU HAVE IT. Any other press folds it.
- [ ] Press PLAY while it is open: the modes come, and the paper is gone.
- [ ] REMOVE and BAN with your thumb: every button takes the first press, and a second quick tap never says SURE by mistake.
- [ ] Typing a name on REMOVED AND BANNED: the keyboard does not cover the box.

## 6. A day later (Creator Hub)

- [ ] Analytics > Funnel > Onboarding: nine bars, from *Came in* to *Second round over*. How to read them: `docs/FIRST_STEPS.md`.
- [ ] Analytics > Custom events: `RoundEnd`, which can be split by mode, map and difficulty, and `Noticed`.
- [ ] When somebody buys a pass in the game: `docs/BACKLOG.md`, "After a week of alpha 80d", says what can be found out with it.

Everything else that only you can press is in `docs/CREATOR_HUB.md`, one thing at a time.

## 7. If something is wrong

| What is wrong | What to do |
|---|---|
| an honest player has a line under their name in WHO IS HERE | nothing happens to them. Do not ban for it, and send the line. `WatchRules.Enabled = false` in `src/server/Security/WatchRules.lua` switches the watch off |
| a pause ends by itself, and nobody has joined | `Paused.Refuse = false` in `src/server/Security/GateRules.lua` |
| a classic weapon does not fire any more | send word first. To help yourself meanwhile: in `src/client/Weapon/WeaponController.lua` delete the one line that is nothing but `guardNativeTool(definition)`. **Not** the line that begins with `local function`: without that one no gun works |
| BAN says ROBLOX TOOK NO BAN | chapter 0, **BanningEnabled**. The person is out of the server all the same. Send the yellow line `[BouncerService]` out of the console (F9, Server) |
| the strip in the menu is in the way | `BetaConfig.LastCall = false` |
| the big SKIP is in the way | `IntroConfig.FirstRound = "Film"` |
| a line of the wheel is dead | `CalloutConfig.ByTheRules = false` brings the old wheel back, and breaks Roblox's rule |
| a first round comes too fast | `GameModeConfig.FirstRound`, `Enabled = false` |

It has only been played in a stand-in for Roblox so far. What nobody can judge there: real connections, how long Roblox's filter and its bans take, and what a real phone adds to a first round.
