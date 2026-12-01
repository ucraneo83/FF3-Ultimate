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
emu.addEventCallback(function()
  frame = frame + 1
  if shots[frame] then
    local fh = io.open(string.format("%s/menu_%s.png", dir, shots[frame]), "wb")
    fh:write(emu.takeScreenshot()); fh:close()
  end
  if frame >= 520 then emu.stop() end
end, emu.eventType.endFrame)
