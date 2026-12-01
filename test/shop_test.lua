-- Shop test (ROM built with DEBUG=1 DEBUG_SHOP=1): when the shop opens,
-- inject Apocalypse ($100, slot 0) and Excalipoor x2 ($10E, slot 9), then
-- run the button sequence in SEQ (relative to the shop opening).
-- Env: BOOT_OUT, SEQ ("frame:button,..."), SHOTS ("frame,..."), END (frames).
local dir = os.getenv("BOOT_OUT") or "/tmp"
local W = emu.memType.snesWorkRam
local frame, open = 0, nil
local log = io.open(dir .. "/shop_log.txt", "w")
local seq, shots = {}, {}
for f, b in string.gmatch(os.getenv("SEQ") or "", "(%d+):(%a+)") do seq[#seq + 1] = { tonumber(f), b } end
for f in string.gmatch(os.getenv("SHOTS") or "", "%d+") do shots[tonumber(f)] = true end
local stop = tonumber(os.getenv("END") or "600")
local function hibit(slot) return (emu.read(0x1E20 + (slot >> 3), W) >> (slot & 7)) & 1 end
local function dump(tag)
  local s = ""
  for i = 0, 15 do
    local id = emu.read(0x1869 + i, W)
    if id ~= 0xFF then s = s .. string.format("%d:%X%02X x%d  ", i, hibit(i), id, emu.read(0x1969 + i, W)) end
  end
  local gil = emu.read(0x1860, W) + emu.read(0x1861, W) * 256 + emu.read(0x1862, W) * 65536
  log:write(string.format("%s: gil=%d  %s\n", tag, gil, s)); log:flush()
end
emu.addEventCallback(function()
  if not open then return end
  local t = frame - open
  for _, p in ipairs(seq) do
    if t >= p[1] and t < p[1] + 4 then emu.setInput({ [p[2]] = true }, 0) end
  end
end, emu.eventType.inputPolled)
emu.addEventCallback(function()
  frame = frame + 1
  if not open and emu.read(0x0200, W) == 3 and frame > 30 then
    open = frame
    emu.write(0x1869, 0x00, W); emu.write(0x1969, 1, W)
    emu.write(0x1872, 0x0E, W); emu.write(0x1972, 2, W)
    emu.write(0x1E20, 0x01, W); emu.write(0x1E21, 0x02, W)
    log:write(string.format("shop opened at frame %d\n", frame))
    dump("start")
  end
  if open then
    local t = frame - open
    if shots[t] then
      local fh = io.open(string.format("%s/shop_%04d.png", dir, t), "wb")
      fh:write(emu.takeScreenshot()); fh:close()
    end
    if t >= stop then dump("end"); log:close(); emu.stop() end
  end
  if frame > 3000 and not open then log:write("shop never opened\n"); log:close(); emu.stop() end
end, emu.eventType.endFrame)
