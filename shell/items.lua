local PROGRAM_FOLDERS = { "/mnt", "/usr/bin" }
local FALLBACK_TOOL = "edit"

local items = {}

items.icons = {
  folder = 0, program = 1, file = 2, bmp = 3, wav = 4, qsong = 4, qmap = 5,
  terminal = 6, power = 7, back = 8, obj = 9,
}

local TOOLS = { bmp = "imgview", obj = "meshview", wav = "sndplay", qsong = "tracker", qmap = "map" }
local TOOLS_FOR_NEW = { bmp = "paint", obj = "edit", wav = "sampler" }

local function find_ending(name)
  return (name:match("%.(%w+)$") or ""):lower()
end

local function create(folder, name)
  local path = (folder == "/" and "" or folder) .. "/" .. name
  local is_folder = fstat(path) == "folder"
  local is_program = find_ending(name) == "lua"
  local icon = items.icons[find_ending(name)] or items.icons.file
  local order = 3

  if is_folder and folder ~= "/" and fstat(path .. "/main.lua") == "file" then
    is_program = true
  elseif is_folder then
    icon, order = items.icons.folder, 1
  end

  if is_program then
    icon, order = items.icons.program, 2
  end

  return { name = name, path = path, icon = icon, order = order, is_folder = is_folder, is_program = is_program }
end

local function sort(found)
  table.sort(found, function(a, b)
    if a.order ~= b.order then
      return a.order < b.order
    end

    return a.name:lower() < b.name:lower()
  end)

  return found
end

function items.in_folder(folder)
  local found = {}

  for _, name in ls(folder) do
    table.insert(found, create(folder, name))
  end

  return sort(found)
end

-- A mounted program replaces an installed one with the same name.
function items.programs()
  local found = {}
  local used_names = { shell = true }

  for _, folder in PROGRAM_FOLDERS do
    for _, item in fstat(folder) and items.in_folder(folder) or {} do
      item.name = item.name:gsub("%.lua$", "")

      if item.is_program and not used_names[item.name] then
        used_names[item.name] = true
        table.insert(found, item)
      end
    end
  end

  return sort(found)
end

function items.tool_for(name)
  return TOOLS[find_ending(name)] or FALLBACK_TOOL
end

function items.tool_for_new(name)
  return TOOLS_FOR_NEW[find_ending(name)] or items.tool_for(name)
end

return items
