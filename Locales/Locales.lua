-- Glowey's Gear's text in the game's language.
--
-- The English text is the key: L["Spec"] is "Spec" on an English client, and on any other client
-- whose file has no line for it, so a missing line only shows English. Nothing is ever written to
-- L on a miss.
--
-- One file per language sits next to this one and returns at once on any other client:
--   local _, ns = ...
--   if ns.LOCALE ~= "deDE" then return end
--   local L = ns.L
--   L["Spec"] = "Spezialisierung"
-- Sentences are whole format strings ("Scoring gear for %s, level %d."), never glued from pieces,
-- so each language can put the words in its own order. What is saved or typed stays English:
-- setting keys, dropdown keys, spec keys, slash words.
--
-- Where the game has its own word for a thing, the game's word is used on other clients: slot
-- names, stat names and talent tree names never pass through this table at all (the game hands
-- them over already translated), and the few keys in GAME below take a global string.
-- Tools/locales.py checks that every key the code uses has a line in every language, that no
-- line is left over, and that the format holes match.

local ADDON, ns = ...

-- The engine is GloweyLib's Locale.lua (Libs\GloweyLib, loaded just before this file): ns.L,
-- ns.LOCALE (Daylight UI's own pick while it runs, else the Language picked on the General page of
-- Glowey's Plugins window, else the game's; enGB reads enUS, esMX esES), ns.GameText (gameText
-- "always": the game's own string, such as INVTYPE_HEAD, on any client that has it, for the words
-- the game already has in every language: slot and stat names) and ns.Plural ("format"). Counted
-- words: ns.Plural(n, L["%d upgrade"], L["%d upgrades"], L["%d upgrades#few"]). Russian has three
-- forms; its third ("few": 2-4, 22-24, ...) is a key ending in "#few" that only ruRU.lua carries.
-- French uses "one" for 0 and 1; Korean and Chinese have a single form.

-- Keys whose English is word for word one of the game's global strings, in the same sense: on a
-- non-English client the game's own translation stands in for ours, which stays as the fallback
-- when the client lacks the global. English clients keep ours.
local GAME = {
	["Auto"] = "SELF_CAST_AUTO",
}

ns.Locale.New(ADDON, ns, GAME, { plural = "format", gameText = "always" })
