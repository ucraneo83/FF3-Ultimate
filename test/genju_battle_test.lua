-- Battle with an esper equipped (debug ROM): give Terra esper GENJU (hex index,
-- default 1E = Gilgamesh), start a battle, open the first ready character's
-- Magic command, screenshot. Logs Terra's battle spell list header.
local dir = os.getenv("BOOT_OUT") or "/tmp"
local W = emu.memType.snesWorkRam
local genju = tonumber(os.getenv("GENJU") or "1E", 16)
local frame = 0
local trace = {}
-- TRACE=hex snes address: log frame and cpu y each time it executes
if os.getenv("TRACE") then
  local a = tonumber(os.getenv("TRACE"), 16)
  emu.addMemoryCallback(function()
    local st = emu.getState()
    trace[#trace + 1] = string.format("[%d] exec %06X y=%04X a=%04X $161e=%02X", frame, a,
      st["cpu.y"] or -1, st["cpu.a"] or -1, emu.read(0x161E, W))
  end, emu.callbackType.exec, a, a, emu.cpuType.snes, emu.memType.snesMemory)
end
local seq = {}
for f, b in string.gmatch(os.getenv("SEQ") or "560:down,580:a", "(%d+):(%a+)") do
  seq[#seq + 1] = { tonumber(f), b }
end
emu.addEventCallback(function()
  for _, p in ipairs(seq) do
    if frame >= p[1] and frame < p[1] + 4 then emu.setInput({ [p[2]] = true }, 0) end
  end
end, emu.eventType.inputPolled)
emu.addEventCallback(function()
  frame = frame + 1
  if frame == 200 then
    emu.write(0x161E, genju, W)
  elseif frame == 242 then
    emu.write(0x11E0, 0, W); emu.write(0x11E1, 0, W); emu.write(0x11E2, 0, W); emu.write(0x11E3, 0, W)
    emu.write(0x56, 1, W)
  elseif frame == 540 or frame == 700 then
    local fh = io.open(string.format("%s/gb_%d.png", dir, frame), "wb"); fh:write(emu.takeScreenshot()); fh:close()
    if frame == 700 then
      local log = io.open(dir .. "/genju_battle_log.txt", "w")
      log:write(string.format("esper %02X, $161e now %02X\n", genju, emu.read(0x161E, W)))
      for _, t in ipairs(trace) do log:write(t .. "\n") end
      -- slot 0 spell list (w7e302c = pointer; entry 0 = esper: id, ?, targets, mp)
      for slot = 0, 3 do
        local x = slot * 2
        local p = emu.read(0x302C + x, W) + 256 * emu.read(0x302D + x, W)
        local s = ""
        for i = 0, 7 do s = s .. string.format(" %02X", emu.read(p + i, W)) end
        log:write(string.format("slot%d char ofs %04X list @%04X:%s  w3344=%02X\n", slot,
          emu.read(0x3010 + x, W) + 256 * emu.read(0x3011 + x, W), p, s, emu.read(0x3344 + x, W)))
      end
      log:close()
      emu.stop()
    end
  end
end, emu.eventType.endFrame)
