#!/usr/bin/env python3
"""
campaign_postround: what happens after a Campaign round ends, held as text.

    python3 -I scripts/campaign_postround.py

A Campaign round never runs straight into another (docs/CAMPAIGN.md, "After"):
after the escape comes the results poster, then the main menu, with no mode
claimed and no countdown running. In alpha60 it did run into another. A
Campaign win took Classic's victory path (the map vote, then the lobby), and
MatchmakingService claimed Campaign again from every player's last pick, so a
new round started 50 seconds after the escape, three times in a row in a
playtest. A wipe in the other modes sends the team home as well, and used to take
whoever had just pressed PLAY AGAIN with it. This checks that each part of the
fix is still there, in the right place, with comments stripped and stylua's
wrapping folded, so moving or dropping one fails here rather than in a playtest:

1. RoundService.endRound notes whether the round was Campaign, and whom its end
   sends home, before roundEnded fires and its timers start: after a Campaign
   round everybody without LeftMatch, after a wipe the same less anybody still
   waiting to play (asksToPlay). Once the poster has had its time (20 s after a
   Campaign, 14 after a lost VERSUS half that was the last, 8 after the rest:
   GameModeConfig.resultsTime), a Campaign round, won
   or lost, sends those players home (LeftMatch, ReturnToMenu) and returns. That
   branch comes after the Versus half-time return and before the wipe block, which goes by the same list, and the map
   vote, which stays Classic's and Versus's.
2. The LeaveMatch remote takes its sender off that list, and so does a mode
   pick (MatchmakingService.requestMode calls RoundService:onModePicked), so
   the pick PLAY AGAIN sends is not undone when the poster's time is up,
   whichever remote the client sends first.
3. MatchmakingService forgets the picks of everybody on that list as the round
   ends (on roundEnded, inside endRound, so a pick made before its next tick is
   kept), and until the post-round window ends only the picks that are left and
   those made since count, as a head or as a vote: a player who has not picked is
   neither a vote for the default nor a head that lets one player's Versus pick
   claim Versus. A tie goes to the mode more people have picked since the last
   round began.
4. Nothing promises a player in a Campaign round the next one: requestMode's
   answer to a pick made while one runs says to pick a mode again when it
   ends. (campaign_lobby.py holds the spectate card's matching line.)

Needs only Python 3, runs isolated (python3 -I), and borrows campaign_ladder.py's
Luau reader, putting scripts/ on sys.path itself.
"""
import os
import re
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
if HERE not in sys.path:
    sys.path.insert(0, HERE)

import campaign_ladder as luau  # noqa: E402  (the Luau reader: tight() and body_of())

ROUND = ("src", "server", "Round", "RoundService.lua")
MATCHMAKING = ("src", "server", "Round", "MatchmakingService.lua")

problems = []


def check(ok, message):
    if not ok:
        problems.append(message)
    return ok


def ordered(code, steps, what):
    """Each (snippet, name) of `steps` is in `code`, each after the one before it."""
    at = -1
    for snippet, name in steps:
        found = code.find(luau.tight(snippet), at + 1)
        if not check(found >= 0, f"{what}: {name} is missing, or no longer after what comes before it"):
            return
        at = found


def round_checks():
    source = luau.read(*ROUND)
    end_round = luau.body_of(source, "function RoundService:endRound(outcome: string)")
    if not check(end_round is not None, "RoundService.endRound not found"):
        return
    code = luau.tight(end_round)

    ordered(
        code,
        (
            (
                "local campaignRun = mode == CAMPAIGN table.clear(homeward) if campaignRun or (outcome == "
                "Enums.RoundState.TeamWipe and not halfTime) then for _, player in Players:GetPlayers() do "
                "if player:GetAttribute(Attributes.Player.LeftMatch) ~= true and (campaignRun or not "
                "asksToPlay(player)) then homeward[player] = true end end end",
                "the note of whether this was a Campaign round and whom its end sends home (everybody not "
                "already in the menu; after a wipe in another mode, less anybody still waiting to play), "
                "taken as the round ends",
            ),
            (
                "local rest = if campaignRun or (outcome == Enums.RoundState.TeamWipe and not halfTime) "
                "then GameModeConfig.resultsTime(mode, outcome == Enums.RoundState.TeamWipe) + HOME_GAP "
                "else GameModeConfig.Matchmaking.PostRoundDuration self.restUntil = serverNow() + rest",
                "how long the lobby waits for the server (a moment past the send-home, or the vote's whole time "
                "after a win and between Versus halves), said before roundEnded, where MatchmakingService asks it",
            ),
            (
                "self.roundEnded:fire(outcome)",
                "roundEnded firing, after that list is made (MatchmakingService forgets the picks of "
                "everybody on it when it hears this)",
            ),
            (
                "task.delay(GameModeConfig.resultsTime(mode, outcome == Enums.RoundState.TeamWipe), function() "
                "if mine ~= generation then return end",
                "the results timer, which must come after that note (the round's mode and roster "
                "are only this round's until the next one starts)",
            ),
            ("if halfTime then return end", "the Versus half-time return"),
            (
                "if campaignRun then local survivors = Registry.find(\"SurvivorService\") "
                "local versus = Registry.find(\"VersusService\") for player in homeward do "
                "if player.Parent == Players then "
                "player:SetAttribute(Attributes.Player.LeftMatch, true) "
                "player:SetAttribute(Attributes.Player.Ready, false)",
                "the Campaign send-home (LeftMatch for everybody the round was for), after the "
                "half-time return",
            ),
            (
                "table.clear(homeward) "
                "Remotes.Event.ReturnToMenu:FireAllClients({ reason = outcome }) return end",
                "the Campaign send-home's ReturnToMenu and its return",
            ),
            (
                "if outcome == Enums.RoundState.TeamWipe then local survivors = "
                "Registry.find(\"SurvivorService\") local versus = Registry.find(\"VersusService\") "
                "for player in homeward do if player.Parent ~= Players then continue end "
                "player:SetAttribute(Attributes.Player.LeftMatch, true)",
                "the wipe block, after the Campaign branch, sending home only who is on the list "
                "(everybody, and PLAY AGAIN on a lost Classic round would be undone)",
            ),
            (
                "local vote = Registry.find(\"MapVoteService\") if vote and playersInTheMatch() > 0 then "
                "pendingMap = vote:beginVote() end",
                "the map vote, still opened after a Classic or Versus win, after both, and only while "
                "somebody is left in the match to play the next map",
            ),
        ),
        "RoundService.endRound",
    )

    # The vote is reached only past the Campaign branch's return.
    branch = code.find(luau.tight("if campaignRun then local survivors"))
    wipe = code.find(luau.tight("if outcome == Enums.RoundState.TeamWipe then"))
    check(
        branch < 0 or wipe < 0 or "beginVote" not in code[branch:wipe],
        "RoundService.endRound: the Campaign branch opens a map vote again (a vote for a round "
        "nobody asked for, and its result would stop the vote held with the next countdown)",
    )
    check(
        code.count("campaignRun") == 5,
        "RoundService.endRound: campaignRun should appear exactly five times (the note taken as the "
        "round ends, twice in the list it gates, how long the lobby waits and the send-home it gates), "
        "and it does not",
    )

    start = luau.body_of(source, "function RoundService:start()")
    check(
        start is not None
        and luau.tight(
            "player:SetAttribute(Attributes.Player.LeftMatch, true) homeward[player] = nil"
        )
        in luau.tight(start),
        "the LeaveMatch remote no longer takes its sender off the send-home list, so PLAY "
        "AGAIN pressed on a poster would be undone when the poster's time is up",
    )

    picked = luau.body_of(source, "function RoundService:onModePicked(player: Player)")
    check(
        picked is not None
        and luau.tight(picked)
        == luau.tight("function RoundService:onModePicked(player: Player) homeward[player] = nil"),
        "RoundService:onModePicked no longer just takes the player off the send-home list, so "
        "a mode picked on a poster without a LeaveMatch first would be undone when the "
        "poster's time is up",
    )


def matchmaking_checks():
    source = luau.read(*MATCHMAKING)
    code = luau.tight(source)
    step = luau.body_of(source, "function MatchmakingService:_step()")
    start = luau.body_of(source, "function MatchmakingService:start()")
    check(
        start is not None
        and luau.tight(
            "local roundService = round() if roundService and roundService.roundEnded then "
            "serviceTrove:add(roundService.roundEnded:connect(function() "
            "for _, player in Players:GetPlayers() do if roundService:isGoingHome(player) then "
            "desired[player] = nil pickedFresh[player] = nil "
            "picksOnlyUntil = restUntil() end end end)) end"
        )
        in luau.tight(start),
        "MatchmakingService no longer forgets, on roundEnded, the picks of everybody the round's end sends "
        "home (kept, they would claim the mode again at once and count down to another round), or forgets "
        "those of somebody who is not going",
    )
    check(
        step is not None and "desired" not in luau.tight(step),
        "MatchmakingService clears the picks on its tick again: a pick made between a round's "
        "end and that tick (up to a quarter of a second) would be wiped after its player had been "
        "told their round was starting",
    )
    # A search for other players has picks of its own to take back (startSearch, stopSearch, a move):
    # an EVERY MAN one it made itself, or the one its player has just replaced by asking for it.
    first = code.find("function MatchmakingService:_whyNotSearch")
    last = code.find("local function stepSearches")
    check(0 < first < last, "MatchmakingService's search functions have moved: this file sets them apart by name")
    rest = code[:first] + code[last:]
    check(
        "table.clear(desired)" not in code and rest.count("desired[player] = nil") == 2,
        "MatchmakingService should forget a pick in exactly two places, as a round sends its player home "
        "and as they leave the server: "
        "a Classic win keeps them on purpose, so the team that held plays the next map",
    )
    check(
        len(re.findall(r"\bpicksOnlyUntil = ", code)) == 2
        and luau.tight("local picksOnlyUntil = 0") in code,
        "picksOnlyUntil is set somewhere other than its declaration and the end of a round that sends "
        "its team home, so the tally's picks-only rule could reach a Classic win",
    )
    check(
        step is not None and luau.tight("lobbyHoldUntil = restUntil()") in luau.tight(step)
        and luau.tight(
            "local said = service and service.restUntil local now = serverNow() "
            "return if typeof(said) == \"number\" and said > now then said else now + MM.PostRoundDuration"
        ) in code,
        "the lobby's clock no longer waits as long as RoundService says it does (restUntil), or no longer falls "
        "back on PostRoundDuration for a round that ended without saying: with a time already past, the next "
        "round would begin without a countdown",
    )
    heads = luau.body_of(source, "local function lobbyPlayers(): { Player }")
    check(
        heads is not None
        and luau.tight(
            "local picksOnly = serverNow() < picksOnlyUntil local players = {} "
            "for _, player in Players:GetPlayers() do "
            "if inMatch(player) and (desired[player] ~= nil or not picksOnly) then "
            "table.insert(players, player) end end return players"
        )
        in luau.tight(heads),
        "MatchmakingService.lobbyPlayers no longer takes, just after a round that sends its team home, only "
        "the players with a pick (the rest are on their way to the menu; counted for the default they "
        "would outvote PLAY AGAIN)",
    )
    tally = luau.body_of(source, "local function tallyPreferredMode(): string?")
    if check(tally is not None, "MatchmakingService's tallyPreferredMode not found"):
        ordered(
            luau.tight(tally),
            (
                (
                    "local players = lobbyPlayers() local count = #players",
                    "the head count, which is lobbyPlayers'",
                ),
                (
                    "if (if AGAINST[mode] then headsFor(mode) else count) >= minPlayersFor(mode) then",
                    "the test of which modes can start, after that head count (counting the players "
                    "about to be sent home, one player's Versus pick could claim Versus and then lose "
                    "it to Classic when they went)",
                ),
                (
                    "local silence = if (IS_PRIVATE and begunHere) or (decided and not MM.SilenceCounts) then nil "
                    "else GameModeConfig.DefaultMode "
                    "for _, player in players do local vote = desired[player] or silence "
                    "if vote and votes[vote] then votes[vote] += 1 if pickedFresh[player] then "
                    "picks[vote] = (picks[vote] or 0) + 1 end end end",
                    "the vote, over those same heads (silence counts for the default only while nobody "
                    "has decided, and for nothing at all in a party's own server that has played, "
                    "where the silent one has just come in by the code), with the picks made since the "
                    "last round counted apart",
                ),
                (
                    "local more = (picks[mode] or 0) - (if best then picks[best] or 0 else 0) "
                    "local wins = tally > bestVotes or (tally == bestVotes and (more > 0 or (more == 0 and "
                    "(mode == claimedMode or (best ~= claimedMode and mode == GameModeConfig.DefaultMode)))))",
                    "the tie, which goes to the mode more people have picked since the last round began (with "
                    "two players every disagreement is a tie, and silence used to beat CAMPAIGN)",
                ),
            ),
            "MatchmakingService.tallyPreferredMode",
        )

    request = luau.body_of(
        source, "function MatchmakingService:requestMode(player: Player, requested: string): boolean"
    )
    if check(request is not None, "MatchmakingService.requestMode not found"):
        ordered(
            luau.tight(request),
            (
                ("player:SetAttribute(Attributes.Player.LeftMatch, false)", "clearing LeftMatch"),
                (
                    "local service = round() if service and typeof(service.onModePicked) == \"function\" "
                    "then pcall(service.onModePicked, service, player) end",
                    "the word to RoundService that this player picked a mode, which takes them off a "
                    "poster's send-home (without it, PLAY AGAIN's pick lasts only if the "
                    "client sends LeaveMatch first)",
                ),
                ("desired[player] = mode", "recording the pick"),
                (
                    "local promise = if running == MODES.Campaign or not inMatch(player) then \"Pick a mode again when it ends.\" "
                    "elseif running == mode then \"You are in the next one.\" "
                    "else \"You are in the next round.\"",
                    "the answer to a pick made while a round runs, which must not promise the next "
                    "round in Campaign (its whole team goes to the menu after it, picks forgotten)",
                ),
            ),
            "MatchmakingService.requestMode",
        )


def main():
    try:
        round_checks()
        matchmaking_checks()
    except (OSError, ValueError, IndexError, TypeError, AttributeError) as err:
        problems.append(f"could not read what this checks: {type(err).__name__}: {err}")
    if problems:
        print("campaign postround: FAILED", file=sys.stderr)
        for problem in problems:
            print(f"  - {problem}", file=sys.stderr)
        return 1
    print(
        "campaign postround: a Campaign round, won or lost, sends its team to the main menu after the "
        "poster, with no vote and nothing claimed; PLAY AGAIN outlasts the poster, a lost Classic round's "
        "too; nothing promises the next Campaign round; Classic and Versus keep the vote and their next round"
    )
    return 0


if __name__ == "__main__":
    sys.exit(main())
