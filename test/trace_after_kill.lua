-- after killing the monster (frame 600 in battle_item_test), log entries of key routines
local dir = os.getenv("BOOT_OUT") or "/tmp"
local frame, n = 0, 0
local log = io.open(dir .. "/trace_kill.txt", "w")
for name, hex in string.gmatch(os.getenv("ADDRS") or "", "([%w_]+)=(%x+)") do
  local a = tonumber(hex, 16)
  emu.addMemoryCallback(function()
    if frame >= 240 and n < 80 then
      n = n + 1
      local s = emu.getState()
      log:write(string.format("[%d] %s a=%04X x=%04X y=%04X p=%02X sp=%04X\n", frame, name, s["cpu.a"], s["cpu.x"], s["cpu.y"], s["cpu.ps"], s["cpu.sp"])); log:flush()
    end
  end, emu.callbackType.exec, a, a, emu.cpuType.snes, emu.memType.snesMemory)
end
emu.addEventCallback(function() frame = frame + 1; if frame == 700 then log:close() end end, emu.eventType.endFrame)
