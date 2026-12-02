-- Extended save block test. Env:
--   SEQ     "frame:button,..." presses (held 4 frames)
--   POKE    "frame:addr=val,..." writes to work ram (hex addr/val)
--   SPOKE   "frame:offset=val,..." writes to save ram (hex)
--   SDUMP   "offset:len,..." save ram dumped every 100 frames and at END
--   SHOT0/SHOT1/STEP screenshots, END last frame
local dir = os.getenv("BOOT_OUT") or "/tmp"
local W, S = emu.memType.snesWorkRam, emu.memType.snesSaveRam
local frame = 0
local last = tonumber(os.getenv("END") or "1200")
local shot0 = tonumber(os.getenv("SHOT0") or "99999")
local shot1 = tonumber(os.getenv("SHOT1") or "0")
local step = tonumber(os.getenv("STEP") or "20")
local seq, pokes, spokes = {}, {}, {}
for f, b in string.gmatch(os.getenv("SEQ") or "", "(%d+):(%a+)") do seq[#seq + 1] = { tonumber(f), b } end
for f, a, v in string.gmatch(os.getenv("POKE") or "", "(%d+):(%x+)=(%x+)") do
  pokes[#pokes + 1] = { tonumber(f), tonumber(a, 16), tonumber(v, 16) } end
for f, a, v in string.gmatch(os.getenv("SPOKE") or "", "(%d+):(%x+)=(%x+)") do
  spokes[#spokes + 1] = { tonumber(f), tonumber(a, 16), tonumber(v, 16) } end
emu.addEventCallback(function()
  for _, p in ipairs(seq) do
    if frame >= p[1] and frame < p[1] + 4 then emu.setInput({ [p[2]] = true }, 0) end
  end
end, emu.eventType.inputPolled)
local log = io.open(dir .. "/save_ex_log.txt", "w")
-- TRACE=name=hex,...: log executions of these snes addresses
for name, hex in string.gmatch(os.getenv("TRACE") or "", "([%w_]+)=(%x+)") do
  emu.addMemoryCallback(function()
    local st = emu.getState()
    log:write(string.format("[%d] %s a=%04X x=%04X y=%04X p=%02X\n", frame, name,
      st["cpu.a"], st["cpu.x"], st["cpu.y"], st["cpu.ps"]))
  end, emu.callbackType.exec, tonumber(hex, 16), tonumber(hex, 16), emu.cpuType.snes, emu.memType.snesMemory)
end
local function sdump()
  for a, n in string.gmatch(os.getenv("SDUMP") or "", "(%x+):(%d+)") do
    local s = string.format("[%d] sram %s:", frame, a)
    for i = 0, tonumber(n) - 1 do s = s .. string.format(" %02X", emu.read(tonumber(a, 16) + i, S)) end
    log:write(s .. "\n")
  end
  log:flush()
end
emu.addEventCallback(function()
  frame = frame + 1
  for _, p in ipairs(pokes) do if frame == p[1] then emu.write(p[2], p[3], W) end end
  for _, p in ipairs(spokes) do if frame == p[1] then emu.write(p[2], p[3], S) end end
  if frame % 100 == 0 then sdump() end
  if frame >= shot0 and frame <= shot1 and frame % step == 0 then
    local fh = io.open(string.format("%s/s_%05d.png", dir, frame), "wb"); fh:write(emu.takeScreenshot()); fh:close()
  end
  if frame == last then sdump(); log:close(); emu.stop() end
end, emu.eventType.endFrame)
