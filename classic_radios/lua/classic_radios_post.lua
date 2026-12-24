-- Classic Radios: hides the pickup card (title and "hold to play") of the Zombies audio logs.
-- Only the picture is hidden: reach, button and use are the game's own.
pcall(function()
local builder = rawget(_G, "MenuBuilder")
if not builder or type(builder.BuildRegisteredType) ~= "function" then return end
if rawget(_G, "ClassicRadiosCard") then return end
rawset(_G, "ClassicRadiosCard", true)

local function fnv(name)
  local bit = rawget(_G, "bit")
  if not bit then return nil end
  local hi, lo = 0xcbf29ce4, 0x84222325
  name = string.lower(name)
  for i = 1, #name do
    lo = bit.bxor(lo, string.byte(name, i))
    local a0, a1, a2, a3 = lo % 65536, math.floor(lo / 65536) % 65536, hi % 65536, math.floor(hi / 65536) % 65536
    local r0 = a0 * 0x01b3
    local r1 = a1 * 0x01b3 + math.floor(r0 / 65536)
    local r2 = a2 * 0x01b3 + a0 * 0x0100 + math.floor(r1 / 65536)
    local r3 = a3 * 0x01b3 + a1 * 0x0100 + math.floor(r2 / 65536)
    lo = (r1 % 65536) * 65536 + r0 % 65536
    hi = (r3 % 65536) * 65536 + r2 % 65536
  end
  return string.format("%08x%08x", hi, lo)
end

-- game functions can be stored by name or by hashed name
local cache = {}
local function fn(tableName, name)
  local id = tableName .. "." .. name
  if cache[id] then return cache[id] end
  local t = rawget(_G, tableName)
  if t == nil then return nil end
  local ok, v = pcall(function() return t[name] end)
  if not (ok and type(v) == "function") then
    v = nil
    local K = rawget(_G, "KRONOS")
    local hex = fnv(name)
    if type(K) == "table" and type(K.H) == "function" and hex then
      local ok2, key = pcall(K.H, hex, 0)
      if ok2 and key ~= nil then
        ok, v = pcall(function() return t[key] end)
        if not (ok and type(v) == "function") then v = nil end
      end
    end
  end
  cache[id] = v
  return v
end

local function isAudioName(v)
  return type(v) == "string" and string.find(string.lower(v), "zmintel_.*audiolog") ~= nil
end

local function aimingAtRadio(card)
  local getLootData = fn("Game", "getlootdata")
  if not getLootData then return false end
  local ok, data = pcall(getLootData, card._controllerIndex or 0)
  if not ok or not data then return false end
  if isAudioName(data.name) then return true end
  if type(data.name) == "string" then return false end
  -- hashed name: ask the item table for its reference
  local getEntry = fn("COMMON_ITEM", "GetItemSpawnEntryByScriptable")
  if not getEntry then return false end
  local ok2, entry = pcall(getEntry, data.name)
  return ok2 and entry ~= nil and isAudioName(entry.ref)
end

local function attach(card)
  local setAlpha, update = card.SetAlpha, card.UpdateLootCard
  if type(setAlpha) ~= "function" or type(update) ~= "function" then return end
  local wanted, hidden = 1, false
  local function check()
    local ok, r = pcall(aimingAtRadio, card)
    hidden = ok and r or false
    if hidden then end
    return hidden
  end
  card.SetAlpha = function(self, alpha, ...)
    if self ~= card then return setAlpha(self, alpha, ...) end
    wanted = alpha
    if check() then return setAlpha(self, 0) end
    return setAlpha(self, alpha, ...)
  end
  card.UpdateLootCard = function(self, ...)
    local before = hidden
    local r = update(self, ...)
    if self == card then
      check()
      if hidden then setAlpha(self, 0) elseif before then setAlpha(self, wanted) end
    end
    return r
  end
end

local native = builder.BuildRegisteredType
builder.BuildRegisteredType = function(name, options, ...)
  local widget = native(name, options, ...)
  if widget then
    pcall(function()
      if widget.GetLootCardState and widget.UpdateLootCard and widget.InteractButton then attach(widget) end
    end)
  end
  return widget
end
end)
