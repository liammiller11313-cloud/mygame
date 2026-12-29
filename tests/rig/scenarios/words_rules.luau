--[[
	words_rules — the words players send each other, held against Roblox's rules for ready-made ones (CalloutConfig): no
	end marks, twelve at the most, short, no question, no greeting; the wheel's lines and what a ping is said with.
]]

return {
	seconds = 60,
	run = function(S)
		local CalloutConfig = S.lib("Config/CalloutConfig")
		if not CalloutConfig.ByTheRules then
			S.log("the rules are off in this tree: nothing to see here")
			return
		end
		S.expect(#CalloutConfig.Phrases == 8, "the wheel has %d lines", #CalloutConfig.Phrases)
		S.expect(CalloutConfig.LineEvery == 10, "ten seconds are %s", tostring(CalloutConfig.LineEvery))
		local wanted =
			{ "HELP", "LET'S GO", "AMMO HERE", "THANKS", "RELOADING", "WAIT", "I NEED HEALING", "YES" }
		for index, phrase in CalloutConfig.Phrases do
			S.expect(phrase.label == wanted[index], "line %d is %s", index, phrase.label)
			S.expect(string.upper(phrase.line) == phrase.label, "%s and %s", phrase.label, phrase.line)
			for _, text in { phrase.label, phrase.line } do
				S.expect(not string.find(text, "[%!%?%.…]"), "%s has an end mark", text)
				S.expect(#text < 25, "%s is too long", text)
			end
		end
		for kind, row in CalloutConfig.Kinds do
			S.expect(not string.find(row.line, "[%!%?%.]"), "%s: %s has an end mark", kind, row.line)
		end
		S.expect(CalloutConfig.line("Item", "MEDKIT") == "MEDKIT here", CalloutConfig.line("Item", "MEDKIT"))
		S.expect(CalloutConfig.line("Enemy", "TANK") == "TANK", CalloutConfig.line("Enemy", "TANK"))
		S.expect(
			CalloutConfig.line("InTrouble", "NICK") == "Help NICK",
			CalloutConfig.line("InTrouble", "NICK")
		)
		S.expect(CalloutConfig.line("Place", "") == "Over here", CalloutConfig.line("Place", ""))
		-- What a survivor says by himself is the game's own dialogue, and has its marks.
		S.expect(CalloutConfig.autoText(1, 2) == "Get it off me!", "what they say by themselves has changed")
	end,
}
