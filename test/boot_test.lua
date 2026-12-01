-- Boot test: screenshot at several frames, check the expansion bank is mapped.
local frames = 0
local shots = { [900] = true, [2400] = true, [4200] = true }
local last = 4200
local dir = os.getenv("BOOT_OUT") or "/tmp"

local log = io.open(dir .. "/boot_log.txt", "w")
emu.addEventCallback(function()
  frames = frames + 1
  if shots[frames] then
    local fh = io.open(string.format("%s/boot_%05d.png", dir, frames), "wb")
    fh:write(emu.takeScreenshot()); fh:close()
  end
  if frames == last then
    local f0 = emu.read(0xF00000, emu.memType.snesMemory)
    local ff = emu.read(0xFFFFFF, emu.memType.snesMemory)
    local c0 = emu.read(0xC0FFC0, emu.memType.snesMemory)
    log:write(string.format("frames=%d $F00000=%02X $FFFFFF=%02X $C0FFC0=%02X\n", frames, f0, ff, c0))
    log:close()
    emu.stop()
  end
end, emu.eventType.endFrame)
