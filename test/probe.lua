-- General probe (debug ROM). Env:
--   SEQ     "frame:button,..." presses (held 4 frames)
--   POKE    "frame:addr=val,..." writes to work ram (hex addr/val)
--   SPOKE   "frame:offset=val,..." writes to save ram (hex)
--   BATTLE  "frame:group" starts battle group (hex) at that frame
--   WDUMP   "addr:len,..." work ram dumped every DSTEP frames (from DUMP0) and at END
--   SDUMP   "offset:len,..." save ram dumped likewise
--   TRACE   "name=hex,..." log executions of these snes addresses (first 200)
--   SHOT0/SHOT1/STEP screenshots, END last frame
local dir = os.getenv("BOOT_OUT") or "/tmp"
local W, S = emu.memType.snesWorkRam, emu.memType.snesSaveRam
local frame = 0
local last = tonumber(os.getenv("END") or "1200")
local shot0 = tonumber(os.getenv("SHOT0") or "99999")
local shot1 = tonumber(os.getenv("SHOT1") or "0")
local step = tonumber(os.getenv("STEP") or "20")
local dstep = tonumber(os.getenv("DSTEP") or "100")
local dump0 = tonumber(os.getenv("DUMP0") or "0")
local seq, pokes, spokes = {}, {}, {}
for f, b in string.gmatch(os.getenv("SEQ") or "", "(%d+):(%a+)") do seq[#seq + 1] = { tonumber(f), b } end
for f, a, v in string.gmatch(os.getenv("POKE") or "", "(%d+):(%x+)=(%x+)") do
  pokes[#pokes + 1] = { tonumber(f), tonumber(a, 16), tonumber(v, 16) } end
for f, a, v in string.gmatch(os.getenv("SPOKE") or "", "(%d+):(%x+)=(%x+)") do
  spokes[#spokes + 1] = { tonumber(f), tonumber(a, 16), tonumber(v, 16) } end
-- HOLD "f0-f1:addr=val,...": write work ram every frame from f0 to f1 (hex addr/val)
local holds = {}
for f0, f1, a, v in string.gmatch(os.getenv("HOLD") or "", "(%d+)-(%d+):(%x+)=(%x+)") do
  holds[#holds + 1] = { tonumber(f0), tonumber(f1), tonumber(a, 16), tonumber(v, 16) } end
local bframe, bgroup = string.match(os.getenv("BATTLE") or "", "(%d+):(%x+)")
bframe = tonumber(bframe); bgroup = tonumber(bgroup or "0", 16)
emu.addEventCallback(function()
  for _, p in ipairs(seq) do
    if frame >= p[1] and frame < p[1] + 4 then emu.setInput({ [p[2]] = true }, 0) end
  end
end, emu.eventType.inputPolled)
local log = io.open(dir .. "/probe_log.txt", "w")
local ntrace = 0
for name, hex in string.gmatch(os.getenv("TRACE") or "", "([%w_]+)=(%x+)") do
  emu.addMemoryCallback(function()
    if ntrace >= 200 then return end
    ntrace = ntrace + 1
    local st = emu.getState()
    log:write(string.format("[%d] %s a=%04X x=%04X y=%04X p=%02X\n", frame, name,
      st["cpu.a"], st["cpu.x"], st["cpu.y"], st["cpu.ps"]))
  end, emu.callbackType.exec, tonumber(hex, 16), tonumber(hex, 16), emu.cpuType.snes, emu.memType.snesMemory)
end
-- RING "f0-f1": record executed addresses in frames f0..f1; on the first
-- execution outside rom (except the $1500 nmi/irq trampolines) write the last
-- 400 addresses to ring_log.txt and stop recording
local r0, r1 = string.match(os.getenv("RING") or "", "(%d+)-(%d+)")
r0 = tonumber(r0); r1 = tonumber(r1)
if r0 then
  local ring, rn, frozen = {}, 0, false
  emu.addMemoryCallback(function(addr)
    if frozen or frame < r0 or frame > r1 then return end
    rn = rn + 1; ring[rn % 4000] = addr
    local bank, lo = addr >> 16, addr & 0xffff
    local bad = (bank == 0x7e or bank == 0x7f) or ((bank & 0x7f) < 0x40 and lo < 0x8000 and not (lo >= 0x1500 and lo < 0x1520))
    if bad then
      frozen = true
      local f = io.open(dir .. "/ring_log.txt", "w")
      f:write(string.format("frame %d, %d recorded\n", frame, rn))
      for i = math.max(1, rn - 399), rn do f:write(string.format("%06X\n", ring[i % 4000])) end
      f:close()
    end
  end, emu.callbackType.exec, 0, 0xffffff, emu.cpuType.snes, emu.memType.snesMemory)
end
local function dump()
  for a, n in string.gmatch(os.getenv("WDUMP") or "", "(%x+):(%d+)") do
    local s = string.format("[%d] wram %s:", frame, a)
    for i = 0, tonumber(n) - 1 do s = s .. string.format(" %02X", emu.read(tonumber(a, 16) + i, W)) end
    log:write(s .. "\n")
  end
  for a, n in string.gmatch(os.getenv("SDUMP") or "", "(%x+):(%d+)") do
    local s = string.format("[%d] sram %s:", frame, a)
    for i = 0, tonumber(n) - 1 do s = s .. string.format(" %02X", emu.read(tonumber(a, 16) + i, S)) end
    log:write(s .. "\n")
  end
  -- PDUMP "offset:len": prg rom bytes (hex rom offsets), to check what was loaded
  for a, n in string.gmatch(os.getenv("PDUMP") or "", "(%x+):(%d+)") do
    local s = string.format("[%d] prg %s:", frame, a)
    for i = 0, tonumber(n) - 1 do
      s = s .. string.format(" %02X", emu.read(tonumber(a, 16) + i, emu.memType.snesPrgRom)) end
    log:write(s .. "\n")
  end
  log:flush()
end
emu.addEventCallback(function()
  frame = frame + 1
  for _, p in ipairs(pokes) do if frame == p[1] then emu.write(p[2], p[3], W) end end
  for _, p in ipairs(spokes) do if frame == p[1] then emu.write(p[2], p[3], S) end end
  -- PRGPOKE "addr=val,..." (hex rom offsets) written at frame 200
  if frame == 200 then
    for a, v in string.gmatch(os.getenv("PRGPOKE") or "", "(%x+)=(%x+)") do
      emu.write(tonumber(a, 16), tonumber(v, 16), emu.memType.snesPrgRom) end
  end
  for _, p in ipairs(holds) do if frame >= p[1] and frame <= p[2] then emu.write(p[3], p[4], W) end end
  if bframe and frame == bframe then
    emu.write(0x11E0, bgroup & 0xff, W); emu.write(0x11E1, bgroup >> 8, W)
    emu.write(0x11E2, 0, W); emu.write(0x11E3, 0, W)
    emu.write(0x56, 1, W)
  end
  if frame >= dump0 and frame % dstep == 0 then dump() end
  if frame >= shot0 and frame <= shot1 and frame % step == 0 then
    local fh = io.open(string.format("%s/p_%05d.png", dir, frame), "wb"); fh:write(emu.takeScreenshot()); fh:close()
  end
  if frame == last then dump(); log:close(); emu.stop() end
end, emu.eventType.endFrame)
