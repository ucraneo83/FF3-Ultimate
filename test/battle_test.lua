-- FF6 battle test harness (use with the DEBUG=1 ROM).
-- Env: BOOT_OUT (output dir), BATTLE (battle group, hex), BG (battle bg, hex),
--      FRAMES (total frames to run), SHOT_EVERY (screenshot interval, 0 = none),
--      TEST (none | evade), HIT_RTS (address of CheckHit's rts, hex).
local dir     = os.getenv("BOOT_OUT") or "/tmp"
local group   = tonumber(os.getenv("BATTLE") or "0", 16)
local bg      = tonumber(os.getenv("BG") or "0", 16)
local total   = tonumber(os.getenv("FRAMES") or "6000")
local every   = tonumber(os.getenv("SHOT_EVERY") or "300")
local test    = os.getenv("TEST") or "none"
local hitRts  = tonumber(os.getenv("HIT_RTS") or "C22301", 16)

local WRAM = emu.memType.snesWorkRam
local frame = 0
local state = "title"      -- title -> field -> battle
local fieldFrame, battleFrame = nil, nil
local log = io.open(dir .. "/battle_log.txt", "w")

local function rd(a) return emu.read(a, WRAM) end
local function rd16(a) return rd(a) + rd(a + 1) * 256 end
local function note(s) log:write(string.format("[%6d] %s\n", frame, s)); log:flush() end

-- hit statistics: [target][physical/magic] = {hit, miss}
local stats = {}
emu.addMemoryCallback(function()
  if state ~= "battle" then return end
  local st = emu.getState()
  local y = st["cpu.y"] & 0xFF
  local miss = (st["cpu.ps"] & 1) == 1
  local kind = ((rd(0x11A2) & 1) == 1) and "phys" or "magic"
  local key = string.format("target %d %s", y // 2, kind)
  stats[key] = stats[key] or { hit = 0, miss = 0 }
  if miss then stats[key].miss = stats[key].miss + 1 else stats[key].hit = stats[key].hit + 1 end
end, emu.callbackType.exec, hitRts, hitRts, emu.cpuType.snes, emu.memType.snesMemory)

-- vanish test: at CheckHit entry, turn the attack into instant-death magic and
-- vanish the target; targets 0-1 also get instant death protection, 2-3 don't
local hitEntry = tonumber(os.getenv("HIT_ENTRY") or "C2220D", 16)
if test == "vanish" then
  emu.addMemoryCallback(function()
    if state ~= "battle" then return end
    local y = emu.getState()["cpu.y"] & 0xFF
    if y >= 8 then return end
    emu.write(0x11A2, (rd(0x11A2) & 0xFE) | 0x02, WRAM)   -- magic + instant death
    emu.write(0x11A4, rd(0x11A4) & 0x8F, WRAM)            -- not "removes vanish"/auto-hit/etc
    emu.write(0xB3, rd(0xB3) | 0x80, WRAM)                -- vanish applies
    emu.write(0x3EE4 + y, rd(0x3EE4 + y) | 0x10, WRAM)    -- VANISH
    if y < 4 then
      emu.write(0x3AA1 + y, rd(0x3AA1 + y) | 0x04, WRAM)  -- instant death protection
    else
      emu.write(0x3AA1 + y, rd(0x3AA1 + y) & 0xFB, WRAM)
    end
  end, emu.callbackType.exec, hitEntry, hitEntry, emu.cpuType.snes, emu.memType.snesMemory)
end

-- press A on alternating 10-frame windows while on the title/new game screens
emu.addEventCallback(function()
  if state == "title" and (frame % 20) < 10 then
    emu.setInput({ a = true, start = (frame % 120) < 10 }, 0)
  end
end, emu.eventType.inputPolled)

emu.addEventCallback(function()
  frame = frame + 1
  local map = rd16(0x1F64) & 0x1FF

  if state == "title" and map == 0x4B then
    state = "field"; fieldFrame = frame
    note(string.format("field reached, map=%03X", map))
  elseif state == "field" and frame - fieldFrame == 180 then
    emu.write(0x11E0, group & 0xFF, WRAM); emu.write(0x11E1, group >> 8, WRAM)
    emu.write(0x11E2, bg & 0xFF, WRAM);    emu.write(0x11E3, 0, WRAM)
    local cs = os.getenv("CMDSET")              -- window | short: bit 7 of $1d4d
    if cs then
      local v = emu.read(0x1D4D, WRAM)
      if cs == "short" then v = v | 0x80 else v = v & 0x7F end
      emu.write(0x1D4D, v, WRAM)
      note(string.format("command setting %s ($1d4d=%02X)", cs, v))
    end
    emu.write(0x56, 1, WRAM)
    state = "battle"; battleFrame = frame
    note(string.format("battle triggered: group=%03X bg=%02X test=%s", group, bg, test))
  end

  -- evade test: party gets max Evade, zero MBlock (stored inverted: low = evasive)
  if test == "evade" and state == "battle" and frame - battleFrame > 120 then
    for t = 0, 3 do
      emu.write(0x3B54 + t * 2, 0x01, WRAM)
      emu.write(0x3B55 + t * 2, 0xFF, WRAM)
    end
  end

  if every > 0 and frame % every == 0 then
    local fh = io.open(string.format("%s/bt_%06d.png", dir, frame), "wb")
    fh:write(emu.takeScreenshot()); fh:close()
  end
  if frame >= total then
    local keys = {}
    for k in pairs(stats) do keys[#keys + 1] = k end
    table.sort(keys)
    for _, k in ipairs(keys) do note(string.format("%-18s hit=%d miss=%d", k, stats[k].hit, stats[k].miss)) end
    note(string.format("end: state=%s map=%03X", state, map))
    log:close()
    emu.stop()
  end
end, emu.eventType.endFrame)
