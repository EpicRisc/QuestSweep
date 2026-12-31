-- What QuestSweep knows about an item, where each fact comes from, and the one
-- gate every advice passes before the player sees it. Touches no frame.
--
-- Sources, most trusted first:
--   game       the client: class, bind type, quest item, starts a quest, Use effect, still loading
--   knowledge  Data\Knowledge.lua: never, uses, pieces
--   player     the player's own choice for this item
--   database   QuestieDB: its class for the item, and which quests are closed (Analyze)
-- An advice is sure when nothing in these speaks against it. QuestSweep deletes
-- only on a sure advice: where a source has a gap or two disagree, the item is a
-- question for the player instead.

local _, Q = ...
if Q.off then return end
local L = Q.L

local F = {}
Q.Facts = F

local CLASS_KEY = 13
local CLASS_QUEST = 12

-- Advice that lets an item go.
local GOING = { delete = true, suggest = true }

-- Closed according to QuestieDB's quest graph only: the game has no word on it.
-- (Completed quests, race, class and level are the game's own facts or fixed data.)
local INFERRED = { exclusive = true, breadcrumb = true, prereq = true, chain = true }

----------------------------------------------------------------------------
-- Facts
----------------------------------------------------------------------------

-- The player's own choice for an item, or nil.
function F.Choice(id)
    local o = Q.char and Q.char.overrides and Q.char.overrides[id]
    if o == "keep" or o == "bank" or o == "sell" or o == "delete" then return o end
    return nil
end

-- r: the inventory record; info: Q.Inv.Info.
function F.Of(r, info)
    return {
        id = r.id,
        -- game
        pending = info.pending or nil,
        class = info.classID,
        key = info.classID == CLASS_KEY,
        starts = r.starts,
        -- knowledge
        never = Q.Knowledge.never[r.id],
        uses = Q.Knowledge.uses[r.id],
        piece = Q.Knowledge.pieces[r.id],
        -- player
        chosen = F.Choice(r.id),
        -- database: its class, asked only where it matters (conflict below)
    }
end

-- QuestieDB has a quest item that the game files under another class: the game
-- may have given it a use of its own since, which QuestieDB's quests don't know.
-- The other way round (QuestieDB: no quest item, the game: one) the game backs
-- the quests: no doubt. Measured in the game on 4121 items (2026-12-31): all 45
-- deletes that a rule for both ways caught were the other way round. Asked once.
local function conflict(f)
    if f.conflict == nil then
        local db = not f.pending and type(f.class) == "number" and Q.DB.Item(f.id, "class")
        f.dbClass = type(db) == "number" and db or nil
        f.conflict = f.dbClass == CLASS_QUEST and f.class ~= CLASS_QUEST
    end
    return f.conflict
end

-- A Use effect (the green "Use:" line), asked once per analysis.
local function hasUse(f)
    if f.use == nil then f.use = Q.Inv.HasUse(f.id) or false end
    return f.use
end

-- A quest that lets it go is closed only by QuestieDB's quest graph: that link
-- (true for a piece), or nil when the game backs every one of them.
local function inferred(item)
    if item.pieceStatus then return INFERRED[item.pieceStatus.why] or nil end
    for _, l in ipairs(item.links) do
        if l.action == "delete" and not l.offer and INFERRED[l.status.why] then return l end
    end
    return nil
end

-- Why QuestSweep shouldn't count copies of it as extra: nil when nothing speaks against it.
function F.Unsure(item)
    local f = item.facts
    if not f then return nil end
    if f.pending then return "loading" end
    if f.key then return "key" end
    if conflict(f) then return "conflict" end
    if hasUse(f) then return "use" end
    return nil
end

----------------------------------------------------------------------------
-- Texts
----------------------------------------------------------------------------

-- Why selling beats deleting, with the price when QuestSweep knows one.
function F.SellHint(venue, price)
    if venue == "vendor" then
        return string.format(L["A merchant pays %s each - sell it, don't delete it."], Q.Value.Money(price))
    end
    if price then
        return string.format(L["Other players buy it (about %s each) - sell it at the auction house."], Q.Value.Money(price))
    end
    return L["Other players buy it - sell it at the auction house."]
end

local CHOICE_WHY = {
    keep = L["You chose to keep it."],
    bank = L["You chose to bank it."],
    sell = L["You chose to sell it."],
    delete = L["You chose to get rid of it."],
}

-- The line under the reason when an advice isn't sure, where the reason doesn't say it already.
F.DOUBT = {
    estimate = L["the count is only an estimate"],
    conflict = L["the game and the quest data disagree about this item"],
    inferred = L["only the quest data says so; the game can't confirm it"],
}

-- "Unsure: ..." for the detail and the tooltip, or nil.
function F.DoubtLine(item)
    local text = item and not item.override and item.doubt and F.DOUBT[item.doubt]
    return text and string.format(L["Unsure: %s"], text) or nil
end

----------------------------------------------------------------------------
-- The gate
----------------------------------------------------------------------------

local DROP = {}

local function doubt(item, reason, action, hint)
    item.doubt = reason
    item.action = action
    if hint then item.why = item.why .. " " .. hint end
end

-- Every advice passes these rows, top to bottom; each row may change it. The order
-- is the point: money first, then what isn't QuestSweep's business, then every
-- doubt (nothing is deleted on an advice that isn't sure), the player's choice last.
F.RULES = {
    { id = "money",       -- Worth money: sold, never deleted. Keys stay a choice of their own.
      when = function(it, f, ctx) return ctx.sell and it.venue and not f.key and GOING[it.action] end,
      apply = function(it)
          it.wasAction, it.action = it.action, "sell"
          it.why = it.why .. " " .. F.SellHint(it.venue, it.price)
      end },
    { id = "ordinary",    -- An ordinary item whose quests are all behind the player, that nobody
                          -- buys: it has a use of its own (Soul Shards). Keys stay a question.
      when = function(it, f) return it.plain and not f.chosen and not f.live and not f.pending and not f.key and GOING[it.action] end,
      apply = function() return DROP end },
    { id = "loading",     -- Not loaded: its worth is unknown.
      when = function(it, f) return f.pending and GOING[it.action] end,
      apply = function(it)
          doubt(it, "loading", "review")
          it.why = L["The game is still loading this item - one moment."]
      end },
    { id = "key",         -- A key may still open a door after its quest.
      when = function(it, f) return f.key and it.action == "delete" end,
      apply = function(it) doubt(it, "key", "suggest", L["Keys can still open doors - check before deleting."]) end },
    { id = "use",         -- What can still be used may outlast its quest (Knowledge.uses has the known ones).
      when = function(it, f) return it.action == "delete" and hasUse(f) end,
      apply = function(it) doubt(it, "use", "review", L["It still has a Use effect - check before deleting whether that stays useful."]) end },
    { id = "conflict",    -- QuestieDB's quest item is something else to the game.
      when = function(it, f) return it.action == "delete" and conflict(f) end,
      apply = function(it) doubt(it, "conflict", "review") end },
    { id = "inferred",    -- Closed by QuestieDB's quest graph alone. The reason names that
                          -- quest, even where another one is done for sure.
      when = function(it) return it.action == "delete" and inferred(it) ~= nil end,
      apply = function(it)
          local l = inferred(it)
          if type(l) == "table" then it.why, it.quest = l.why, l.quest end
          doubt(it, "inferred", "review")
      end },
    { id = "estimate",    -- How many the quest to take asks for is a guess: say so.
      when = function(it) local t = it.links[1] return it.action == "accept" and t and not t.need and t.estimate ~= nil end,
      apply = function(it) it.doubt = "estimate" end },
    { id = "choice",      -- The player's own choice wins over everything.
      when = function(_, f) return f.chosen ~= nil end,
      apply = function(it, f)
          it.suggested, it.suggestedWhy = it.action, it.why
          it.action, it.why, it.override = f.chosen, CHOICE_WHY[f.chosen], true
          if f.chosen == "sell" then
              it.venue = it.venue or "auction"
              it.why = it.why .. " " .. F.SellHint(it.venue, it.price)
          end
      end },
}

-- The item after every row, or nil when it isn't QuestSweep's business.
function F.Gate(item, ctx)
    local f = item.facts
    for _, rule in ipairs(F.RULES) do
        if rule.when(item, f, ctx) and rule.apply(item, f, ctx) == DROP then return nil end
    end
    return item
end
