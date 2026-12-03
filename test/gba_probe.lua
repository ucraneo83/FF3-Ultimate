-- GBA probe (FF6 Advance ROM). Env:
--   SEQ        "frame:button,..." presses (held 4 frames)
--   SHOT0/SHOT1/STEP screenshots, END last frame
--   READS      "f0-f1": log byte reads from rom ($08000000-$09FFFFFF) in those frames
--              to gba_reads.txt as "frame addr" (consecutive runs collapsed)
--   WDUMP      "addr:len,..." gba bus memory dumped at END (hex, small ranges)
--   BDUMP      "addr:len,..." gba bus memory dumped at END to gba_<addr>.bin (binary)
local dir = os.getenv("BOOT_OUT") or "/tmp"
local M = emu.memType
local frame = 0
local last = tonumber(os.getenv("END") or "1200")
local shot0 = tonumber(os.getenv("SHOT0") or "99999")
local shot1 = tonumber(os.getenv("SHOT1") or "0")
local step = tonumber(os.getenv("STEP") or "50")
local seq = {}
for f, b in string.gmatch(os.getenv("SEQ") or "", "(%d+):(%a+)") do seq[#seq + 1] = { tonumber(f), b } end
emu.addEventCallback(function()
  for _, p in ipairs(seq) do
    if frame >= p[1] and frame < p[1] + 4 then emu.setInput({ [p[2]] = true }, 0) end
  end
end, emu.eventType.inputPolled)
local r0, r1 = string.match(os.getenv("READS") or "", "(%d+)-(%d+)")
r0 = tonumber(r0); r1 = tonumber(r1)
local rlog
if r0 then
  rlog = io.open(dir .. "/gba_reads.txt", "w")
  local runa, runb, runf = -1, -1, 0
  emu.addMemoryCallback(function(addr)
    if frame < r0 or frame > r1 then return end
    if addr == runb + 1 or addr == runb then runb = addr; return end
    if runa >= 0 then rlog:write(string.format("%d %07X %d\n", runf, runa & 0x1ffffff, runb - runa + 1)) end
    runa, runb, runf = addr, addr, frame
  end, emu.callbackType.read, 0x08000000, 0x09ffffff, emu.cpuType.gba, M.gbaMemory)
end
emu.addEventCallback(function()
  frame = frame + 1
  -- LOADSTATE=file: start from a save state written by SAVESTATE (frame numbers
  -- keep counting from 1, so SEQ/SHOT frames are relative to the loaded state)
  if frame == 2 and os.getenv("LOADSTATE") then
    local fh = io.open(os.getenv("LOADSTATE"), "rb"); local s = fh:read("a"); fh:close()
    emu.loadSavestate(s)
  end
  if frame >= shot0 and frame <= shot1 and frame % step == 0 then
    local fh = io.open(string.format("%s/g_%05d.png", dir, frame), "wb"); fh:write(emu.takeScreenshot()); fh:close()
  end
  if frame == last and os.getenv("SAVESTATE") then
    local fh = io.open(os.getenv("SAVESTATE"), "wb"); fh:write(emu.createSavestate()); fh:close()
  end
  if frame == last then
    local log = io.open(dir .. "/gba_log.txt", "w")
    for a, n in string.gmatch(os.getenv("WDUMP") or "", "(%x+):(%d+)") do
      local s = a .. ":"
      for i = 0, tonumber(n) - 1 do s = s .. string.format(" %02X", emu.read(tonumber(a, 16) + i, M.gbaMemory)) end
      log:write(s .. "\n")
    end
    log:close()
    for a, n in string.gmatch(os.getenv("BDUMP") or "", "(%x+):(%d+)") do
      local fh = io.open(string.format("%s/gba_%s.bin", dir, a), "wb")
      local base, t = tonumber(a, 16), {}
      for i = 0, tonumber(n) - 1 do
        t[#t + 1] = string.char(emu.read(base + i, M.gbaMemory))
        if #t == 4096 then fh:write(table.concat(t)); t = {} end
      end
      fh:write(table.concat(t)); fh:close()
    end
    if rlog then rlog:close() end
    emu.stop()
  end
end, emu.eventType.endFrame)
