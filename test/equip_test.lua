-- Equip round trip (debug ROM): Apocalypse ($100) put in Terra's weapon slot,
-- then Equip > Terra > Empty, then the Item menu. Screenshots + RAM log.
local dir = os.getenv("BOOT_OUT") or "/tmp"
local W = emu.memType.snesWorkRam
local frame = 0
local log = io.open(dir .. "/equip_log.txt", "w")
-- {frame, button}
local seq = {
  { 300, "x" },                                   -- main menu
  { 360, "down" }, { 380, "down" }, { 400, "a" },  -- Equip
  { 460, "a" },                                   -- Terra
  { 520, "right" }, { 540, "right" }, { 560, "right" }, { 580, "a" },  -- Empty
  { 660, "b" },                                   -- back to the main menu
  { 800, "a" },                                   -- Items (cursor returns to it)
}
local shots = { [500] = "equip_before", [640] = "equip_after", [770] = "main_menu", [960] = "items_after" }
local function dump(tag)
  local inv = ""
  for i = 0, 11 do inv = inv .. string.format("%02X:%d ", emu.read(0x1869 + i, W), emu.read(0x1969 + i, W)) end
  log:write(string.format("%s: terra equip %02X %02X %02X %02X %02X %02X  equip_hi=%02X  inv_hi=%02X %02X\n  inv %s\n",
    tag, emu.read(0x161F, W), emu.read(0x1620, W), emu.read(0x1621, W), emu.read(0x1622, W),
    emu.read(0x1623, W), emu.read(0x1624, W), emu.read(0x1E70, W), emu.read(0x1E20, W), emu.read(0x1E21, W), inv))
end
emu.addEventCallback(function()
  for _, p in ipairs(seq) do
    if frame >= p[1] and frame < p[1] + 4 then emu.setInput({ [p[2]] = true }, 0) end
  end
end, emu.eventType.inputPolled)
emu.addEventCallback(function()
  frame = frame + 1
  if frame == 250 then
    emu.write(0x161F, 0x00, W)                    -- Terra's weapon: low byte $00
    emu.write(0x1E70, 0x01, W)                    -- 9th bit of Terra's slot 0
    dump("injected")
  end
  if shots[frame] then
    local fh = io.open(string.format("%s/%s.png", dir, shots[frame]), "wb")
    fh:write(emu.takeScreenshot()); fh:close()
  end
  if frame == 650 then dump("after empty") end
  if frame >= 960 then dump("end"); log:close(); emu.stop() end
end, emu.eventType.endFrame)
