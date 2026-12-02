-- Esper spell learning after a battle (debug ROM): Terra equips esper GENJU
-- (hex index, default 1C = Cactuar), her progress on SPELLS (hex ids) is set
-- to 0, battle, kill the monsters, win; log the progress before and after.
local dir = os.getenv("BOOT_OUT") or "/tmp"
local W = emu.memType.snesWorkRam
local genju = tonumber(os.getenv("GENJU") or "1C", 16)
local spells = {}
for h in string.gmatch(os.getenv("SPELLS") or "2A,26,27", "%x+") do spells[#spells + 1] = tonumber(h, 16) end
local frame = 0
emu.addEventCallback(function()
  if frame > 1000 and frame % 60 < 4 then emu.setInput({ a = true }, 0) end
end, emu.eventType.inputPolled)
local log = io.open(dir .. "/genju_learn_log.txt", "w")
local function dump(tag)
  local s = ""
  for _, sp in ipairs(spells) do s = s .. string.format(" %02X:%d", sp, emu.read(0x1A6E + sp, W)) end
  log:write(string.format("%s: esper=%02X progress%s\n", tag, emu.read(0x161E, W), s)); log:flush()
end
emu.addEventCallback(function()
  frame = frame + 1
  if frame == 200 then
    emu.write(0x161E, genju, W)
    -- formation 0 gives AP magic points (BattleMagicPoints at $dfb400)
    emu.write(0x1FB400, tonumber(os.getenv("AP") or "10"), emu.memType.snesPrgRom)
    for _, sp in ipairs(spells) do emu.write(0x1A6E + sp, 0, W) end
    dump("before battle")
  elseif frame == 242 then
    emu.write(0x11E0, 0, W); emu.write(0x11E1, 0, W); emu.write(0x11E2, 0, W); emu.write(0x11E3, 0, W)
    emu.write(0x56, 1, W)
  elseif frame == 600 then
    for y = 8, 18, 2 do                                              -- kill the monsters
      emu.write(0x3EE4 + y, emu.read(0x3EE4 + y, W) | 0x80, W)
      emu.write(0x3BF4 + y, 0, W); emu.write(0x3BF5 + y, 0, W)
    end
  elseif frame >= 700 and frame <= 1500 and frame % 50 == 0 then
    local fh = io.open(string.format("%s/gl_%d.png", dir, frame), "wb"); fh:write(emu.takeScreenshot()); fh:close()
  elseif frame == 3000 then
    dump("after battle")
    log:close(); emu.stop()
  end
end, emu.eventType.endFrame)
