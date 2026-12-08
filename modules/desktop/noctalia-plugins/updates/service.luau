--!nonstrict
-- Runs the `updates` script and publishes its lines as `entries`. GitHub can't
-- be watched, so besides the hourly check it checks at start, when flake.lock
-- changes, after waking up and when the widget asks (after `updater` closes).
-- While a check fails (offline), it retries every minute and keeps the last list.

local MINUTE = 60 * 1000
local HOUR = 60 * MINUTE

local lockPath = "@flakeDir@/flake.lock"

local running = false
local queued = false
local failed = false
local lastCheck = 0
local lockMtime = nil

local function check()
  if running then
    queued = true
    return
  end
  running = true
  noctalia.runAsync({ "updates" }, function(result)
    running = false
    lastCheck = noctalia.nowMs()
    failed = result.exitCode ~= 0
    if not failed then
      local entries = {}
      for line in string.gmatch(result.stdout, "[^\n]+") do
        table.insert(entries, line)
      end
      noctalia.state.set("entries", entries)
    end
    noctalia.state.set("failed", failed)
    if queued then
      queued = false
      check()
    end
  end, 2 * MINUTE)
end

local function lockChanged()
  local info = noctalia.fileInfo(lockPath)
  local mtime = if info then info.mtime else nil
  local changed = mtime ~= lockMtime
  lockMtime = mtime
  return changed
end

lockChanged()
check()

noctalia.state.watch("recheck", function()
  check()
end)

function update()
  noctalia.setUpdateInterval(MINUTE)
  local due = if failed then MINUTE else HOUR
  if lockChanged() or noctalia.nowMs() - lastCheck >= due then
    check()
  end
end

function onResume()
  check()
end
