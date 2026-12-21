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
playtest. The fix is a few Campaign-only branches, and this checks that each is
still there, in the right place, with comments stripped and stylua's wrapping
folded, so moving or dropping one fails here rather than in a playtest:

1. RoundService.endRound notes whether the round was Campaign, and who it was
   for (everybody without LeftMatch), before its timers start. Once the poster
   has had ResultsDuration, a Campaign round, won or lost, sends those players
   home (LeftMatch, ReturnToMenu) and returns. That branch comes after the
   Versus half-time return and before the wipe block and the map vote, which
   stay Classic's and Versus's.
2. The LeaveMatch remote takes its sender off that list, and so does a mode
   pick (MatchmakingService.requestMode calls RoundService:onModePicked), so
   the pick PLAY AGAIN sends is not undone when the poster's time is up,
   whichever remote the client sends first.
3. MatchmakingService forgets the picks as a Campaign round ends (on
   roundEnded, inside endRound, so a pick made before its next tick is kept),
   and until the post-round window ends only a pick made since counts, as a
   head or as a vote: a player who has not picked is neither a vote for the
   default nor a head that lets one player's Versus pick claim Versus.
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
            ("self.roundEnded:fire(outcome)", "roundEnded firing"),
            (
                "local campaignRun = mode == CAMPAIGN table.clear(campaignHomeward) if campaignRun then "
                "for _, player in Players:GetPlayers() do "
                "if player:GetAttribute(Attributes.Player.LeftMatch) ~= true then "
                "campaignHomeward[player] = true end end end",
                "the note of whether this was a Campaign round and who it was for (everybody not "
                "already in the menu), taken as the round ends",
            ),
            (
                "task.delay(GameModeConfig.Matchmaking.ResultsDuration, function() "
                "if mine ~= generation then return end",
                "the results timer, which must come after that note (the round's mode and roster "
                "are only this round's until the next one starts)",
            ),
            ("if halfTime then return end", "the Versus half-time return"),
            (
                "if campaignRun then local survivors = Registry.find(\"SurvivorService\") "
                "local versus = Registry.find(\"VersusService\") for player in campaignHomeward do "
                "if player.Parent == Players then "
                "player:SetAttribute(Attributes.Player.LeftMatch, true) "
                "player:SetAttribute(Attributes.Player.Ready, false)",
                "the Campaign send-home (LeftMatch for everybody the round was for), after the "
                "half-time return",
            ),
            (
                "table.clear(campaignHomeward) "
                "Remotes.Event.ReturnToMenu:FireAllClients({ reason = outcome }) return end",
                "the Campaign send-home's ReturnToMenu and its return",
            ),
            (
                "if outcome == Enums.RoundState.TeamWipe then",
                "the wipe block, after the Campaign branch",
            ),
            (
                "local vote = Registry.find(\"MapVoteService\") if vote then "
                "pendingMap = vote:beginVote() end",
                "the map vote, still opened after a Classic or Versus win, after both",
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
        code.count("campaignRun") == 3,
        "RoundService.endRound: campaignRun should appear exactly three times (the note taken as the "
        "round ends, the roster it gates and the send-home it gates), and it does not",
    )

    start = luau.body_of(source, "function RoundService:start()")
    check(
        start is not None
        and luau.tight(
            "player:SetAttribute(Attributes.Player.LeftMatch, true) campaignHomeward[player] = nil"
        )
        in luau.tight(start),
        "the LeaveMatch remote no longer takes its sender off the Campaign send-home list, so PLAY "
        "AGAIN pressed on a Campaign poster would be undone when the poster's time is up",
    )

    picked = luau.body_of(source, "function RoundService:onModePicked(player: Player)")
    check(
        picked is not None
        and luau.tight(picked)
        == luau.tight("function RoundService:onModePicked(player: Player) campaignHomeward[player] = nil"),
        "RoundService:onModePicked no longer just takes the player off the Campaign send-home list, so "
        "a mode picked on a Campaign poster without a LeaveMatch first would be undone when the "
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
            "if roundMode() == MODES.Campaign then table.clear(desired) "
            "picksOnlyUntil = serverNow() + MM.PostRoundDuration end end)) end"
        )
        in luau.tight(start),
        "MatchmakingService no longer forgets the picks as a Campaign round ends, on roundEnded (kept, "
        "they would claim Campaign again at once and count down to another round), or forgets them "
        "after another mode's round too",
    )
    check(
        step is not None and "table.clear(desired)" not in luau.tight(step),
        "MatchmakingService clears the picks on its tick again: a pick made between a Campaign round's "
        "end and that tick (up to a quarter of a second) would be wiped after its player had been "
        "told their round was starting",
    )
    check(
        code.count("table.clear(desired)") == 1,
        "MatchmakingService should clear the picks in exactly one place, the end of a Campaign round: "
        "a Classic win keeps them on purpose, so the team that held plays the next map",
    )
    check(
        len(re.findall(r"\bpicksOnlyUntil = ", code)) == 2
        and luau.tight("local picksOnlyUntil = 0") in code,
        "picksOnlyUntil is set somewhere other than its declaration and the end of a Campaign round, "
        "so the tally's picks-only rule could reach Classic or Versus",
    )
    tally = luau.body_of(source, "local function tallyPreferredMode(): string?")
    if check(tally is not None, "MatchmakingService's tallyPreferredMode not found"):
        ordered(
            luau.tight(tally),
            (
                (
                    "local picksOnly = serverNow() < picksOnlyUntil local players = {} "
                    "for _, player in Players:GetPlayers() do "
                    "if inMatch(player) and (desired[player] ~= nil or not picksOnly) then "
                    "table.insert(players, player) end end local count = #players",
                    "the head count that, just after a Campaign round, takes only the players who have "
                    "picked since it ended (the rest are on their way to the menu; counted for the "
                    "default they would outvote PLAY AGAIN)",
                ),
                (
                    "if count >= minPlayersFor(mode) then",
                    "the test of which modes can start, after that head count (counting the players "
                    "about to be sent home, one player's Versus pick could claim Versus and then lose "
                    "it to Classic when they went)",
                ),
                (
                    "for _, player in players do local vote = desired[player] or GameModeConfig.DefaultMode "
                    "if votes[vote] then votes[vote] += 1 end end",
                    "the vote, over those same heads (silence counts for the default outside that "
                    "window, as it always has)",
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
                    "Campaign poster's send-home (without it, PLAY AGAIN's pick lasts only if the "
                    "client sends LeaveMatch first)",
                ),
                ("desired[player] = mode", "recording the pick"),
                (
                    "local promise = if running == MODES.Campaign then \"Pick a mode again when it ends.\" "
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
        "poster, with no vote and nothing claimed; PLAY AGAIN outlasts the poster; nothing promises "
        "the next Campaign round; Classic and Versus keep the vote and their next round"
    )
    return 0


if __name__ == "__main__":
    sys.exit(main())
