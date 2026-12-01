-- Battle round trip for items $100+ (debug ROM): Apocalypse in Terra's weapon
-- slot and Excalipoor x2 in inventory slot 9, battle, kill the monster,
-- check the 9th bits in the battle item list and after the battle.
local dir = os.getenv("BOOT_OUT") or "/tmp"
local W = emu.memType.snesWorkRam
local LIST = tonumber(os.getenv("ITEM_LIST") or "2686", 16)   -- wItemList
local frame = 0
emu.addEventCallback(function()
  if frame > 1000 and frame % 60 < 4 then emu.setInput({ a = true }, 0) end
end, emu.eventType.inputPolled)
local log = io.open(dir .. "/battle_item_log.txt", "w")
local function hibit(slot) return (emu.read(0x1E20 + (slot >> 3), W) >> (slot & 7)) & 1 end
local function entry(i)
  local a = LIST + i * 5
  return string.format("id=%02X flags=%02X qty=%d", emu.read(a, W), emu.read(a + 1, W), emu.read(a + 3, W))
end
local function dump(tag)
  log:write(string.format("%s: terra weapon=%02X equip_hi=%02X | slot0=%X%02X slot9=%X%02X x%d\n", tag,
    emu.read(0x161F, W), emu.read(0x1E70, W), hibit(0), emu.read(0x1869, W), hibit(9), emu.read(0x1872, W),
    emu.read(0x1972, W)))
  log:flush()
end
emu.addEventCallback(function()
  frame = frame + 1
  if frame == 200 then
    if not os.getenv("NOEQUIP") then
      emu.write(0x161F, 0x00, W); emu.write(0x1E70, 0x01, W)        -- Terra: Apocalypse
    end
    emu.write(0x1872, 0x0E, W); emu.write(0x1972, 2, W)             -- slot 9: Excalipoor x2
    emu.write(0x1E21, 0x02, W)
    dump("before battle")
  elseif frame == 242 then
    emu.write(0x11E0, 0, W); emu.write(0x11E1, 0, W); emu.write(0x11E2, 0, W); emu.write(0x11E3, 0, W)
    emu.write(0x56, 1, W)
  elseif frame == 600 then
    log:write("in battle: terra R-hand " .. entry(256) .. " | slot9 " .. entry(9) .. " | slot0 " .. entry(0) .. "\n")
    local fh = io.open(dir .. "/bi_battle.png", "wb"); fh:write(emu.takeScreenshot()); fh:close()
    for y = 8, 18, 2 do                                              -- kill the monsters
      emu.write(0x3EE4 + y, emu.read(0x3EE4 + y, W) | 0x80, W)
      emu.write(0x3BF4 + y, 0, W); emu.write(0x3BF5 + y, 0, W)
    end
  elseif frame > 600 and frame < 700 and frame % 30 == 0 then
    local st = emu.getState()
    log:write(string.format("[%d] pc=%02X%04X sp=%04X\n", frame, st["cpu.k"], st["cpu.pc"], st["cpu.sp"])); log:flush()
    if frame == 900 or frame == 1200 then
      local fh = io.open(dir .. string.format("/bi_%d.png", frame), "wb"); fh:write(emu.takeScreenshot()); fh:close()
    end
  elseif frame == 5000 then
    local fh = io.open(dir .. "/bi_after.png", "wb"); fh:write(emu.takeScreenshot()); fh:close()
    dump("after battle")
    log:close(); emu.stop()
  end
end, emu.eventType.endFrame)
