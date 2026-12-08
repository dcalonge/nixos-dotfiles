--!nonstrict
-- The number of pending updates, listed in the tooltip. A click runs
-- `updater` (pull and switch, or update Flatpaks, in a terminal) and asks the
-- service to check again once it closes.

local entries = noctalia.state.get("entries") or {}
local failed = noctalia.state.get("failed") or false

local function render()
  barWidget.setGlyph("package")
  barWidget.setText(tostring(#entries))
  local tooltip = if #entries > 0 then table.concat(entries, "\n") else "Up to date"
  if failed then
    tooltip ..= "\nCan't reach GitHub; showing the last check"
  end
  barWidget.setTooltip(tooltip)
end

noctalia.state.watch("entries", function(value)
  entries = value or {}
  render()
end)

noctalia.state.watch("failed", function(value)
  failed = value or false
  render()
end)

function update()
  noctalia.setUpdateInterval(60 * 60 * 1000)
  render()
end

function onClick()
  noctalia.runAsync({ "updater" }, function()
    noctalia.state.set("recheck", noctalia.nowMs())
  end)
end
