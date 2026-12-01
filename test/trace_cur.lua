-- Log nonzero writes to ITEM_HI_CUR ($1e1f) and reads of ITEM_HI_EQUIP / INV
-- that return nonzero, during the first 250 frames (debug start + optimum).
local dir = os.getenv("BOOT_OUT") or "/tmp"
local frame, n = 0, 0
local log = io.open(dir .. "/cur_log.txt", "w")
for _, b in ipairs({ 0x000000, 0x7E0000 }) do
  emu.addMemoryCallback(function(addr, value)
    if value ~= 0 and n < 40 then
      n = n + 1
      local s = emu.getState()
      log:write(string.format("[%d] write $%06X=%02X pc=%02X%04X x=%04X y=%04X\n", frame, addr, value,
        s["cpu.k"], s["cpu.pc"], s["cpu.x"], s["cpu.y"]))
    end
  end, emu.callbackType.write, b + 0x1E1F, b + 0x1E1F, emu.cpuType.snes, emu.memType.snesMemory)
end
emu.addEventCallback(function()
  frame = frame + 1
  if frame >= 250 then log:write("done\n"); log:close(); emu.stop() end
end, emu.eventType.endFrame)
