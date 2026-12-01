-- Dump the first 4 characters' equipment and the item 9th-bit RAM at frame 250.
local dir = os.getenv("BOOT_OUT") or "/tmp"
local tag = os.getenv("TAG") or "rom"
local W = emu.memType.snesWorkRam
local frame = 0
emu.addEventCallback(function()
  frame = frame + 1
  if frame == 250 then
    local f = io.open(dir .. "/equip_" .. tag .. ".txt", "w")
    for c = 0, 3 do
      local base = 0x161F + c * 37
      local s = ""
      for k = 0, 5 do s = s .. string.format("%02X ", emu.read(base + k, W)) end
      f:write(string.format("char %d: %s\n", c, s))
    end
    local hi = ""
    for k = 0, 15 do hi = hi .. string.format("%02X", emu.read(0x1E70 + k, W)) end
    f:write("equip_hi: " .. hi .. string.format("  cur=%02X magic=%02X%02X\n", emu.read(0x1E1F, W), emu.read(0x1E1E, W), emu.read(0x1E1D, W)))
    f:close()
    emu.stop()
  end
end, emu.eventType.endFrame)
