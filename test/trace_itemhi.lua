-- Trace the 9th-bit lookups while the Item menu draws (debug ROM, same inputs
-- as menu_test.lua with INJECT). Logs InvItemHi_ext calls (slot, result) and
-- writes to ITEM_HI_CUR ($1e1f) with the writing pc.
local dir = os.getenv("BOOT_OUT") or "/tmp"
local frame = 0
local log = io.open(dir .. "/itemhi_log.txt", "w")
local inv = tonumber(os.getenv("INV_ADDR") or "F00294", 16)
local rtlAddr = nil
emu.addMemoryCallback(function()
  if frame < 420 then return end
  local s = emu.getState()
  log:write(string.format("[%d] InvItemHi y=%04X db=%02X\n", frame, s["cpu.y"], s["cpu.dbr"] or s["cpu.db"] or 0))
end, emu.callbackType.exec, inv, inv, emu.cpuType.snes, emu.memType.snesMemory)
for _, b in ipairs({ 0x000000, 0x7E0000 }) do
  emu.addMemoryCallback(function(addr, value)
    if frame < 420 then return end
    local s = emu.getState()
    log:write(string.format("[%d]   write $%06X=%02X pc=%02X%04X\n", frame, addr, value, s["cpu.k"], s["cpu.pc"]))
  end, emu.callbackType.write, b + 0x1E1F, b + 0x1E1F, emu.cpuType.snes, emu.memType.snesMemory)
end
local presses = { { 300, "x" }, { 420, "a" } }
emu.addEventCallback(function()
  for _, p in ipairs(presses) do
    if frame >= p[1] and frame < p[1] + 4 then emu.setInput({ [p[2]] = true }, 0) end
  end
end, emu.eventType.inputPolled)
emu.addEventCallback(function()
  frame = frame + 1
  if frame == 250 then
    local W = emu.memType.snesWorkRam
    emu.write(0x1869, 0x00, W); emu.write(0x1969, 1, W)
    emu.write(0x186A, 0x0E, W); emu.write(0x196A, 2, W)
    emu.write(0x1E20, 0x03, W)
    local s = ""
    for i = 0, 11 do s = s .. string.format("%02X:%d ", emu.read(0x1869 + i, W), emu.read(0x1969 + i, W)) end
    log:write("inventory: " .. s .. string.format(" hi=%02X %02X\n", emu.read(0x1E20, W), emu.read(0x1E21, W)))
  end
  if frame >= 520 then log:close(); emu.stop() end
end, emu.eventType.endFrame)
