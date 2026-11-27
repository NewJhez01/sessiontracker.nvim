local M = {}

function M.parse_numstat(text)
  local added, removed = 0, 0
  for line in (text or ""):gmatch("[^\n]+") do
    local a, r = line:match("^(%d+)\t(%d+)\t")
    if a then
      added = added + tonumber(a)
      removed = removed + tonumber(r)
    end
  end
  return { added = added, removed = removed }
end

function M.carry(carried, diff)
  return { added = carried.added + diff.added, removed = carried.removed + diff.removed }
end

function M.totals(carried, diff)
  return math.max(0, carried.added + diff.added), math.max(0, carried.removed + diff.removed)
end

return M
