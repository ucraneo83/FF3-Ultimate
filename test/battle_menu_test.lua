-- Battle Item menu (debug ROM): Apocalypse in Locke's weapon slot, Excalipoor
-- in inventory slot 0; start a battle, open the first ready character's Item
-- command, screenshot.
local dir = os.getenv("BOOT_OUT") or "/tmp"
local W = emu.memType.snesWorkRam
local frame = 0
local seq = { { 560, "down" }, { 580, "down" }, { 600, "a" } }
emu.addEventCallback(function()
  for _, p in ipairs(seq) do
    if frame >= p[1] and frame < p[1] + 4 then emu.setInput({ [p[2]] = true }, 0) end
  end
end, emu.eventType.inputPolled)
emu.addEventCallback(function()
  frame = frame + 1
  if frame == 200 then
    emu.write(0x1644, 0x00, W); emu.write(0x1E71, 0x01, W)        -- Locke: Apocalypse
    emu.write(0x1869, 0x0E, W); emu.write(0x1969, 2, W)           -- slot 0: Excalipoor x2
    emu.write(0x1E20, 0x01, W)
  elseif frame == 242 then
    emu.write(0x11E0, 0, W); emu.write(0x11E1, 0, W); emu.write(0x11E2, 0, W); emu.write(0x11E3, 0, W)
    emu.write(0x56, 1, W)
  elseif frame == 540 or frame == 700 then
    local fh = io.open(string.format("%s/bm_%d.png", dir, frame), "wb"); fh:write(emu.takeScreenshot()); fh:close()
    if frame == 700 then emu.stop() end
  end
end, emu.eventType.endFrame)
