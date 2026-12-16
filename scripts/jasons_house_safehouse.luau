-- Jason's House - A Post-Chapter 1 Safehouse, v1.2
-- 1. Keeps Jason's Key Lento house as it was before the Chapter 1 fire, inside and out.
-- 2. With the house owned in your save (tools\Own-JasonsHouse), the game's own safehouse works again:
--    map icon, sleeping in the bed, the wardrobe, the shower and the rest.
-- 3. A disc golf basket and a disc in the yard, if you also have the GTA VI disc golf mod (its spawner plugin
--    and basket model). Without it they just don't appear.
-- Fallback for a save where the house is NOT owned: set OWN_PROMPTS and OWN_MAP_ICON to true for our own
-- SLEEP prompt (clock +8 h), WARDROBE prompt (3 saved outfits) and map icon.
-- Needs game_ui.luau (from VISE's scripts\lib) in your scripts\lib folder for the fallback features.
local ENABLED = true
local OWN_PROMPTS = false   -- our SLEEP and WARDROBE prompts (fallback)
local OWN_MAP_ICON = false  -- our safehouse icon (fallback)
local YARD_DISC_GOLF = true -- basket + disc in the yard (needs the disc golf mod)

local okUI, GameUI = pcall(require, "game_ui")

local REQUEST = "0x85651925A68983A5" -- STREAMING::REQUEST_IPL_HASH u64->
local REMOVE  = "0x4BFEB469A5C1A308" -- STREAMING::REMOVE_IPL_HASH u64->
local IPL_ON  = "0xEF42C48328864646" -- STREAMING::IS_IPL_ACTIVE_HASH u64->b
local AT      = "0xA3B96F8F322C9361" -- INTERIOR::GET_INTERIOR_AT_COORDS v3->i32
local READY   = "0x2BA240376BEA9F2D" -- INTERIOR::IS_INTERIOR_READY i32->b
local SET_ON  = "0xEE3128C6E8B2F554" -- INTERIOR::ACTIVATE_INTERIOR_ENTITY_SET i32,u32,i32,b->
local SET_OFF = "0xF85AE000CC47E5D3" -- INTERIOR::DEACTIVATE_INTERIOR_ENTITY_SET i32,u32,b->
local SET_IS  = "0xEDA0A7BDCD7EF35D" -- INTERIOR::IS_INTERIOR_ENTITY_SET_ACTIVE i32,u32->b

local HOUSE = { -2350.4, -5530.5, 6.0 }
local NEAR, CHECK_EVERY = 300.0, 60

local TURN_OFF = {
    "ky_35_billionaire_house_fire", "ky_35_billionaire_house_fire_slod",
    "ky_35_ky_35_billionaire_house_fire", "ky_35_ky_35_billionaire_house_fire_slod",
    "ky_35_playerhouse_aftermath", "ky_35_playerhouse_aftermath_lod",
    "ky_35_player_broken_steps", "ky_35_player_broken_steps_02", "ky_35_player_broken_steps_singles",
    "ky_35_player_broken_roof",
}
local TURN_ON = {
    "ky_35_billionaire_house_1", "ky_35_billionaire_house_1_slod",
    "ky_35_ky_35_billionaire_house_1", "ky_35_ky_35_billionaire_house_1_slod",
    "ky_35_player_fixed_steps", "ky_35_player_fixed_steps_02", "ky_35_player_fixed_steps_singles",
    "ky_35_player_completed_roof", "ky_35_player_completed_slats", "ky_35_player_completed_steps",
    "ky_35_playerhouse_interior",
}
local LAYERS_ON = { "0x4F0FAB8B", "0xC8688877", "0x560641BC", "0x4D96C241", "0x4E099AFE",
    "0x5790D9EF", "0x5FE36F79", "0xD3968ADD", "0xE960744F" }
local SETS = { "0xB1944400", "0xD70191C4", "0x06884C7B", "0x4F0FAB8B", "0x7880A5A0", "0x70A232AD", "0xEE09F148",
    "0xD77F7717", "0x78776D6E", "0xE479904D", "0xC8688877", "0xF373BD48", "0x94FD3F7A", "0x560641BC", "0x4D96C241",
    "0xA4EB6C43", "0x870099A5", "0xF53C6278", "0xA1C8F7FC", "0x04ADAF5E", "0x4E099AFE", "0x5A6D6AB7", "0x7DC00CDF",
    "0x6895E28B", "0x683A7B42", "0x5790D9EF", "0x27D69B70", "0x39EE3F9F", "0x8821F864", "0x749BD158", "0x7EBE9BBF",
    "0x88E0B003", "0xE9642E47", "0x9521A742", "0x4E123323", "0x9E3BB22D", "0x5FE36F79", "0xCE6E5524", "0xC3D013A2",
    "0xC64B28C7", "0x2462B9ED", "0xAB5C6C8C", "0xFAEC3800", "0xBDA4F2B4", "0xB3C5DEF6", "0x1AB6612D", "0xD3968ADD",
    "0xE960744F" }
local want = {}
for _, h in ipairs(SETS) do want[h] = false end
for _, h in ipairs(LAYERS_ON) do want[h] = true end

local queue = {}
local function say(s) table.insert(queue, "Jason house: " .. s) end
local function call(name, sig, ...)
    local r = table.pack(pcall(vise.native.call, name, sig, ...))
    if not r[1] then return nil, r[2] end
    return r[2], nil, r[3], r[4]
end
local function ipl(name) return call(IPL_ON, "u64->b", vise.mm3_64(name)) end
local function setIpl(name, on) call(on and REQUEST or REMOVE, "u64->", vise.mm3_64(name)) end
local function me() return call("PLAYER::PLAYER_PED_ID", "->h") end
local function myPos()
    local ped = me()
    if not ped then return nil end
    local ok, x, y, z = pcall(vise.native.call, "ENTITY::GET_ENTITY_COORDS", "h,b->v3", ped, true)
    if ok and x then return x, y, z end
    return nil
end

-- ---------- house restore ----------
local tick, wasNear, toldOutside, toldInside = 0, false, false, false
local function restore()
    local x, y, z = myPos()
    if not x then return end
    local dx, dy, dz = x - HOUSE[1], y - HOUSE[2], z - HOUSE[3]
    if dx * dx + dy * dy + dz * dz > NEAR * NEAR then
        if wasNear then toldOutside, toldInside = false, false end
        wasNear = false
        return
    end
    wasNear = true
    local changed = 0
    for _, n in ipairs(TURN_OFF) do if ipl(n) then setIpl(n, false); changed += 1 end end
    for _, n in ipairs(TURN_ON) do if ipl(n) == false then setIpl(n, true); changed += 1 end end
    if changed > 0 and not toldOutside then say("outside restored"); toldOutside = true end
    local id = call(AT, "v3->i32", HOUSE[1], HOUSE[2], HOUSE[3])
    if not id or id == 0 or not call(READY, "i32->b", id) then return end
    local fixed = 0
    for _, h in ipairs(SETS) do
        local on = call(SET_IS, "i32,u32->b", id, tonumber(h))
        if on ~= nil and on ~= want[h] then
            if want[h] then call(SET_ON, "i32,u32,i32,b->", id, tonumber(h), 0, false)
            else call(SET_OFF, "i32,u32,b->", id, tonumber(h), false) end
            fixed += 1
        end
    end
    if fixed > 0 and not toldInside then say(string.format("inside restored (%d layer(s) changed)", fixed)); toldInside = true end
end

-- ---------- map icon ----------
local blipDone = false
local function makeBlip()
    blipDone = true
    if not okUI then say("map icon: game_ui.luau not found in scripts\\lib (" .. tostring(GameUI) .. ")") return end
    local style, serr = GameUI.map.style("jasons_house_safehouse", {})
    say("map icon: safehouse style " .. tostring(style) .. (serr and (" (" .. tostring(serr) .. ")") or ""))
    local coords = { x = HOUSE[1], y = HOUSE[2], z = HOUSE[3] }
    local id, berr
    if style then id, berr = GameUI.map.blip(coords, { style = style, text = "Jason's House" }) end
    if not id then
        id, berr = GameUI.map.blip(coords, { text = "Jason's House" })
        say("map icon: plain blip " .. tostring(id) .. " " .. tostring(berr))
    else
        say("map icon: safehouse blip " .. tostring(id))
    end
end

-- ---------- spots, bed, wardrobe ----------
local spots = { bed = { -2352.38, -5534.37, 7.00 }, wardrobe = { -2353.32, -5530.67, 7.00 } }
local bedPrompt, wardPrompt = nil, nil
local function dropPrompts()
    if bedPrompt then pcall(function() bedPrompt:remove() end) end
    if wardPrompt then pcall(function() wardPrompt:remove() end) end
    bedPrompt, wardPrompt = nil, nil
end

local function sleep()
    local h = call("CLOCK::GET_CLOCK_HOURS", "->i32")
    local m = call("CLOCK::GET_CLOCK_MINUTES", "->i32")
    if not h then say("sleep: could not read the clock") return end
    local nh = (h + 8) % 24
    local _, err = call("CLOCK::ADVANCE_CLOCK_TIME_TO", "i32,i32,i32->", nh, m or 0, 0)
    say(string.format("sleep: %02d:%02d -> %02d:%02d %s", h, m or 0, nh, m or 0, err and tostring(err) or "ok"))
    if okUI then GameUI.hint("JASON'S HOUSE", "You slept 8 hours.", 4) end
end

-- Wardrobe: 3 outfits in the player's story saves (vise.gameui.save_get/save_set, luau-cookbook "Data in the Player's Saves").
local SAVE_NAME = "Jasons House Wardrobe"
local NONE = "0x0000000000000000"
local seenGen, outfits = -1, {} -- outfits[i] = { model = "0x..", items = { "0x.." } }
local function encode()
    local lines = {}
    for i = 1, 3 do
        local o = outfits[i]
        if o then table.insert(lines, i .. "|" .. o.model .. "|" .. table.concat(o.items, ",")) end
    end
    return table.concat(lines, "\n")
end
local function decode(s)
    local t = {}
    for line in string.gmatch(s or "", "[^\n]+") do
        local i, model, list = string.match(line, "^(%d)|([^|]+)|(.*)$")
        if i then
            local items = {}
            for it in string.gmatch(list, "[^,]+") do table.insert(items, it) end
            t[tonumber(i)] = { model = model, items = items }
        end
    end
    return t
end
local function readSave()
    local ok, gen, payload = pcall(vise.gameui.save_get, SAVE_NAME)
    if not ok or type(gen) ~= "number" then return end
    if gen ~= seenGen then
        seenGen = gen
        outfits = decode(payload)
        dropPrompts() -- prompts go with the old game script on a load
    end
end

local loading = nil -- { coll, req, waited, slot }
local function saveOutfit(slot)
    local ped = me()
    local model = ped and call("ENTITY::GET_ENTITY_MODEL", "h->u64", ped)
    local coll = call("MISC::_REQUEST_OUTFIT_COLLECTION", "->i32")
    if not (ped and model and coll) then say("wardrobe: could not copy the outfit") return end
    local items = {}
    if call("MISC::_COPY_PED_OUTFIT_TO_COLLECTION", "h,i32->b", ped, coll) then
        for i = 0, 200 do
            local it = call("VISE::_GET_OUTFIT_COLLECTION_ITEM", "i32,i32->u64", coll, i)
            if not it or it == NONE then break end
            table.insert(items, it)
        end
    end
    call("MISC::_RELEASE_OUTFIT_COLLECTION", "i32->", coll)
    if #items == 0 then say("wardrobe: the outfit copy was empty") return end
    outfits[slot] = { model = model, items = items }
    local ok, setOk, why = pcall(vise.gameui.save_set, SAVE_NAME, seenGen, encode())
    say(string.format("wardrobe: outfit %d saved (%d items, model %s), save_set %s %s",
        slot, #items, model, tostring(ok and setOk), tostring(why)))
    if okUI then GameUI.hint("WARDROBE", "Outfit " .. slot .. " kept. Save the game to keep it for good.", 4) end
end
local function wearOutfit(slot)
    local o = outfits[slot]
    local ped = me()
    if not (o and ped) then return end
    local model = call("ENTITY::GET_ENTITY_MODEL", "h->u64", ped)
    if model ~= o.model then
        say("wardrobe: outfit " .. slot .. " belongs to model " .. o.model .. ", you are " .. tostring(model))
        if okUI then GameUI.hint("WARDROBE", "That outfit belongs to the other character.", 4) end
        return
    end
    local coll = call("MISC::_REQUEST_OUTFIT_COLLECTION", "->i32")
    if not coll then return end
    local put = 0
    for _, it in ipairs(o.items) do
        if call("MISC::_INSERT_OUTFIT_COLLECTION_ITEM", "i32,u64->b", coll, it) then put += 1 end
    end
    local ok, taken = pcall(vise.native.call, "VISE::_LOAD_OUTFIT_COLLECTION", "i32->b", coll)
    say(string.format("wardrobe: wearing %d: %d of %d items in, load %s", slot, put, #o.items, tostring(ok and taken)))
    if ok and taken then loading = { coll = coll, waited = 0, slot = slot }
    else call("MISC::_RELEASE_OUTFIT_COLLECTION", "i32->", coll) end
end
local function pollLoad(dt)
    local l = loading
    if not l then return end
    l.waited += dt
    local ok, done = pcall(function()
        l.req = l.req or vise.native.call("MISC::_GET_APPEARANCE_OF_OUTFIT_COLLECTION", "i32->h", l.coll)
        if not vise.native.call("MISC::_HAS_OUTFIT_REQUEST_LOADED", "h->b", l.req) then return false end
        vise.native.call("INVENTORY::_APPLY_INVENTORY_ITEM_TO_PED", "h,h,b->b", me(), l.req, false)
        return true
    end)
    if ok and not done and l.waited <= 5 then return end
    say("wardrobe: outfit " .. l.slot .. (ok and done and " on" or (" not on: " .. tostring(done))))
    pcall(vise.native.call, "MISC::_RELEASE_OUTFIT_COLLECTION", "i32->", l.coll)
    loading = nil
end
local function openWardrobe()
    if not okUI then return end
    local rows, acts = {}, {}
    for i = 1, 3 do
        table.insert(rows, outfits[i] and ("Wear outfit " .. i) or { text = "Empty " .. i, enabled = false })
        table.insert(acts, function() wearOutfit(i) end)
    end
    for i = 1, 3 do
        table.insert(rows, "Save as outfit " .. i)
        table.insert(acts, function() saveOutfit(i) end)
    end
    table.insert(rows, "Leave"); table.insert(acts, function() end)
    -- no hint box: it stayed on screen 8 s; B or Leave closes the list at once
    local ok, why = GameUI.menu(rows, {
        on_select = function(index) local f = acts[index]; if f then f() end end,
        on_cancel = function() end })
    if not ok then say("wardrobe list failed: " .. tostring(why)) end
end

local function keepPrompts()
    if not okUI then return end
    if spots.bed and not (bedPrompt and bedPrompt:exists()) then
        bedPrompt = GameUI.prompt_at(spots.bed[1], spots.bed[2], spots.bed[3], "SLEEP", function() sleep() end)
    end
    if spots.wardrobe and not (wardPrompt and wardPrompt:exists()) then
        wardPrompt = GameUI.prompt_at(spots.wardrobe[1], spots.wardrobe[2], spots.wardrobe[3], "WARDROBE", function() openWardrobe() end)
    end
end

-- ---------- disc golf basket and disc in the yard (the disc golf mod's spawner plugin places them) ----------
local YARD = {
    { id = "jh_yard_basket", model = "0x6EFFD188BE34A35C", x = -2361.97, y = -5537.65, z = 2.17, heading = math.rad(0.7),
      scale = 1 / 0.30, ground = true, freeze = true, dynamic = false }, -- the disc golf mod's basket, built at 0.30 size
    { id = "jh_yard_disc", model = "0x09988C074D0943B4", x = -2347.06, y = -5542.83, z = 2.12, heading = math.rad(4.1),
      scale = 1, ground = true, freeze = true, dynamic = false },
}
local yardDone, fadedFor = false, 0
local function yard(dt)
    if yardDone or not YARD_DISC_GOLF then return end
    if call("CAMERA::IS_SCREEN_FADED_IN", "->b") then fadedFor += dt else fadedFor = 0 end
    if fadedFor < 3 or not wasNear then return end -- in the world for 3 s and near the house
    yardDone = true
    for _, o in ipairs(YARD) do
        pcall(vise.events.emit, "discgolf:obj_delete", { id = o.id })
        pcall(vise.events.emit, "discgolf:obj_spawn", o)
    end
    say("yard: asked the disc golf spawner for the basket and disc")
end

say("v1.2 loaded (own prompts " .. tostring(OWN_PROMPTS) .. ", own icon " .. tostring(OWN_MAP_ICON) .. "). GameUI " .. (okUI and "found" or "NOT found (map icon, bed and wardrobe need scripts\\lib\\game_ui.luau)"))

vise.on_tick(function(dt: number)
    for _ = 1, 8 do
        local line = table.remove(queue, 1)
        if not line then break end
        vise.log(line)
    end
    if not ENABLED then return end
    if okUI then GameUI.update() end
    if OWN_PROMPTS then readSave() end -- our outfit list lives in the save only for the fallback wardrobe
    pollLoad(dt)
    yard(dt)
    tick += 1
    if tick < CHECK_EVERY then return end
    tick = 0
    restore()
    if OWN_MAP_ICON and not blipDone then makeBlip() end
    if OWN_PROMPTS then keepPrompts() else dropPrompts() end
end)
