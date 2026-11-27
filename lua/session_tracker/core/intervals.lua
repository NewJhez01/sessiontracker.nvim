local M = {}

local function check(list)
  for _, iv in ipairs(list) do
    assert(iv[1] >= 0 and iv[2] >= iv[1], "invalid interval")
  end
end

-- Joins intervals that touch or overlap. Never closes a gap, so totals are never rounded up.
function M.merge(list)
  check(list)
  local sorted = {}
  for _, iv in ipairs(list) do
    sorted[#sorted + 1] = { iv[1], iv[2] }
  end
  table.sort(sorted, function(a, b)
    return a[1] < b[1]
  end)
  local out = {}
  for _, iv in ipairs(sorted) do
    local last = out[#out]
    if last and iv[1] <= last[2] then
      if iv[2] > last[2] then
        last[2] = iv[2]
      end
    else
      out[#out + 1] = iv
    end
  end
  return out
end

function M.total(list)
  local sum = 0
  for _, iv in ipairs(M.merge(list)) do
    sum = sum + (iv[2] - iv[1])
  end
  return sum
end

function M.clip(list, from, to)
  local out = {}
  for _, iv in ipairs(M.merge(list)) do
    local s, e = math.max(iv[1], from), math.min(iv[2], to)
    if e > s then
      out[#out + 1] = { s, e }
    end
  end
  return out
end

function M.union(lists)
  local all = {}
  for _, list in ipairs(lists) do
    for _, iv in ipairs(list) do
      all[#all + 1] = iv
    end
  end
  return M.merge(all)
end

return M
