-- Debug ROM: open the main menu and the Items screen, take screenshots.
-- Env: BOOT_OUT. Presses: X at 300 (menu), A at 420 (Items), shots at 400, 520.
local dir = os.getenv("BOOT_OUT") or "/tmp"
local frame = 0
local presses = { { 300, "x" }, { 420, "a" } }
local shots = { [400] = "menu", [520] = "items" }
emu.addEventCallback(function()
  for _, p in ipairs(presses) do
    if frame >= p[1] and frame < p[1] + 4 then emu.setInput({ [p[2]] = true }, 0) end
  end
end, emu.eventType.inputPolled)
-- INJECT=1: put items $100 (Apocalypse) and $10E (Excalipoor) in slots 0 and 1
local inject = os.getenv("INJECT")
emu.addEventCallback(function()
  frame = frame + 1
  if inject and frame == 250 then
    local W = emu.memType.snesWorkRam
    emu.write(0x1869, 0x00, W); emu.write(0x1969, 1, W)       -- slot 0: low byte $00
    emu.write(0x186A, 0x0E, W); emu.write(0x196A, 2, W)       -- slot 1: low byte $0e
    emu.write(0x1E20, 0x03, W)                                -- 9th bits for slots 0, 1
  end
  if shots[frame] then
    local fh = io.open(string.format("%s/menu_%s.png", dir, shots[frame]), "wb")
    fh:write(emu.takeScreenshot()); fh:close()
  end
  if frame >= 520 then emu.stop() end
end, emu.eventType.endFrame)
