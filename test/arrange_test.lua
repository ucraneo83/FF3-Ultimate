-- Arrange test (debug ROM): inject Apocalypse ($100, slot 0) and Excalipoor
-- ($10E, slot 9), open Items, choose ARRANGE. Screenshots + inventory dump.
local dir = os.getenv("BOOT_OUT") or "/tmp"
local W = emu.memType.snesWorkRam
local frame = 0
local log = io.open(dir .. "/arrange_log.txt", "w")
local seq = { { 300, "x" }, { 380, "a" }, { 460, "b" }, { 500, "right" }, { 540, "a" } }
local shots = { [450] = "before", [530] = "options", [640] = "after" }
local function hibit(slot) return (emu.read(0x1E20 + (slot >> 3), W) >> (slot & 7)) & 1 end
local function dump(tag)
  local s = ""
  for i = 0, 15 do
    local id = emu.read(0x1869 + i, W)
    if id ~= 0xFF then s = s .. string.format("%d:%X%02X x%d  ", i, hibit(i), id, emu.read(0x1969 + i, W)) end
  end
  log:write(tag .. ": " .. s .. "\n")
end
emu.addEventCallback(function()
  for _, p in ipairs(seq) do
    if frame >= p[1] and frame < p[1] + 4 then emu.setInput({ [p[2]] = true }, 0) end
  end
end, emu.eventType.inputPolled)
emu.addEventCallback(function()
  frame = frame + 1
  if frame == 250 then
    emu.write(0x1869, 0x00, W); emu.write(0x1969, 1, W)     -- slot 0: Apocalypse
    emu.write(0x1872, 0x0E, W); emu.write(0x1972, 2, W)     -- slot 9: Excalipoor x2
    emu.write(0x1E20, 0x01, W); emu.write(0x1E21, 0x02, W)  -- 9th bits of slots 0 and 9
    dump("before")
  end
  if shots[frame] then
    local fh = io.open(string.format("%s/arrange_%s.png", dir, shots[frame]), "wb")
    fh:write(emu.takeScreenshot()); fh:close()
  end
  if frame >= 640 then dump("after"); log:close(); emu.stop() end
end, emu.eventType.endFrame)
