-- Summon an esper in battle (debug ROM): Terra equips esper GENJU (hex index,
-- default 1B = Leviathan) and gets 250 MP, battle, then SEQ presses (cycle to
-- Terra, Magic, esper row, cast). Screenshots every 20 frames from SHOT0 to
-- SHOT1; logs monster hp and Terra's mp.
local dir = os.getenv("BOOT_OUT") or "/tmp"
local W = emu.memType.snesWorkRam
local genju = tonumber(os.getenv("GENJU") or "1B", 16)
local shot0 = tonumber(os.getenv("SHOT0") or "600")
local shot1 = tonumber(os.getenv("SHOT1") or "1400")
local last = tonumber(os.getenv("END") or "1500")
local frame = 0
-- TRACE=name=hex,...: log the first few executions of these snes addresses
local ntrace = 0
for name, hex in string.gmatch(os.getenv("TRACE") or "", "([%w_]+)=(%x+)") do
  local a = tonumber(hex, 16)
  emu.addMemoryCallback(function()
    if ntrace < 60 then
      ntrace = ntrace + 1
      local st = emu.getState()
      trace_log = (trace_log or "") .. string.format("[%d] %s a=%04X x=%04X y=%04X p=%02X d=%04X db=%02X\n",
        frame, name, st["cpu.a"], st["cpu.x"], st["cpu.y"], st["cpu.ps"], st["cpu.d"] or -1, st["cpu.dbr"] or -1)
    end
  end, emu.callbackType.exec, a, a, emu.cpuType.snes, emu.memType.snesMemory)
end
local seq = {}
for f, b in string.gmatch(os.getenv("SEQ") or "560:y,575:y,590:y,620:down,640:a,670:up,700:a,730:a", "(%d+):(%a+)") do
  seq[#seq + 1] = { tonumber(f), b }
end
emu.addEventCallback(function()
  for _, p in ipairs(seq) do
    if frame >= p[1] and frame < p[1] + 4 then emu.setInput({ [p[2]] = true }, 0) end
  end
end, emu.eventType.inputPolled)
local log = io.open(dir .. "/genju_summon_log.txt", "w")
local function state(tag)
  local s = string.format("[%d] %s: terra mp=%d |", frame, tag,
    emu.read(0x3C08, W) + 256 * emu.read(0x3C09, W))
  for y = 8, 18, 2 do
    s = s .. string.format(" m%d hp=%d", (y - 8) / 2,
      emu.read(0x3BF4 + y, W) + 256 * emu.read(0x3BF5 + y, W))
  end
  log:write(s .. "\n"); log:flush()
end
emu.addEventCallback(function()
  frame = frame + 1
  if frame == 200 then
    emu.write(0x161E, genju, W)
    emu.write(0x160D, 250, W); emu.write(0x160E, 0, W)     -- terra mp 250 / 250
    emu.write(0x160F, 250, W); emu.write(0x1610, 0, W)
  elseif frame == 242 then
    emu.write(0x11E0, 0, W); emu.write(0x11E1, 0, W); emu.write(0x11E2, 0, W); emu.write(0x11E3, 0, W)
    emu.write(0x56, 1, W)
  end
  -- RNG=hex: set the battle random index (zbe) right after the cast is chosen
  if frame == 735 and os.getenv("RNG") then emu.write(0xBE, tonumber(os.getenv("RNG"), 16), W) end
  -- log the variant chosen for an advance esper (zb7) while the summon runs
  if frame > 735 and frame < 1100 and frame % 10 == 0 then
    local v = emu.read(0xB7, W)
    if v ~= lastv then log:write(string.format("[%d] zb5=%02X zb6=%02X zb7=%02X\n", frame,
      emu.read(0xB5, W), emu.read(0xB6, W), v)); lastv = v end
  end
  if frame == 550 or frame == last then state(frame == 550 and "before" or "after")
  elseif frame > 700 and frame % 50 == 0 then state("hp") end
  if frame >= shot0 and frame <= shot1 and frame % 20 == 0 then
    local fh = io.open(string.format("%s/gs_%05d.png", dir, frame), "wb"); fh:write(emu.takeScreenshot()); fh:close()
  end
  if frame == last then log:write(trace_log or ""); log:close(); emu.stop() end
end, emu.eventType.endFrame)
