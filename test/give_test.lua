local dir = os.getenv("BOOT_OUT") or "/tmp"
local W = emu.memType.snesWorkRam
local frame = 0
local log = io.open(dir .. "/give_log.txt", "w")
emu.addEventCallback(function()
  frame = frame + 1
  if frame == 120 or frame == 200 or frame == 300 then
    local fh = io.open(string.format("%s/give_%d.png", dir, frame), "wb"); fh:write(emu.takeScreenshot()); fh:close()
  end
  if frame == 300 then
    local s = ""
    for i = 0, 11 do
      local id = emu.read(0x1869 + i, W)
      local hb = (emu.read(0x1E20 + (i >> 3), W) >> (i & 7)) & 1
      if id ~= 0xFF then s = s .. string.format("%d:%X%02X x%d  ", i, hb, id, emu.read(0x1969 + i, W)) end
    end
    log:write("inventory: " .. s .. "\n"); log:close(); emu.stop()
  end
end, emu.eventType.endFrame)
