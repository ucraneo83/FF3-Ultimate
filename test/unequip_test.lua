-- Event "remove equipment" test (ROM built with DEBUG=1 DEBUG_UNEQUIP=1):
-- Apocalypse is put in Terra's weapon slot before the event removes her
-- equipment; afterwards it must be in the inventory with its 9th bit.
local dir = os.getenv("BOOT_OUT") or "/tmp"
local W = emu.memType.snesWorkRam
local frame = 0
local log = io.open(dir .. "/unequip_log.txt", "w")
local function hibit(slot) return (emu.read(0x1E20 + (slot >> 3), W) >> (slot & 7)) & 1 end
local function dump(tag)
  local s = ""
  for i = 0, 15 do
    local id = emu.read(0x1869 + i, W)
    if id ~= 0xFF then s = s .. string.format("%d:%X%02X x%d  ", i, hibit(i), id, emu.read(0x1969 + i, W)) end
  end
  local e = ""
  for k = 0, 5 do e = e .. string.format("%02X ", emu.read(0x161F + k, W)) end
  log:write(string.format("%s: terra equip %s hi=%02X | inv %s\n", tag, e, emu.read(0x1E70, W), s)); log:flush()
end
emu.addEventCallback(function()
  frame = frame + 1
  if frame == 120 then
    emu.write(0x161F, 0x00, W); emu.write(0x1E70, 0x01, W)         -- Terra: Apocalypse
    dump("injected")
  elseif frame == 600 then
    dump("after remove_equip"); log:close(); emu.stop()
  end
end, emu.eventType.endFrame)
