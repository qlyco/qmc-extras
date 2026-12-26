local ui = include("libui")
local items = include("items.lua")

local AUTORUN = "/home/autorun.lua"
local SYSTEM_SHELL = "/sys/bin/shell"
local EXIT_ERROR = 1
local REFRESH_FRAMES = 60

local SCREEN_WIDTH = 640
local CHAR_WIDTH = 8
local BAR_HEIGHT = 24
local BOTTOM_TOP = 336
local GRID_LEFT = 4
local GRID_TOP = 30
local COLUMNS = 6
local ROWS = 4
local CELL_WIDTH = 104
local CELL_HEIGHT = 76
local LABEL_TOP = 48
local SCROLL_LEFT = 630
local SCROLL_HEIGHT = 300
local LONGEST_NAME = 12
local SPARE_CHARS = 6
local ICON_SIZE = 16
local BUTTON_WIDTH = 28
local BUTTON_HEIGHT = 20
local HINT_LEFT = 80
local LONGEST_HINT = 42
local LONGEST_PROGRAM_NAME = 24
local TITLE_LEFT = 34
local LONGEST_TITLE = 74
local LONGEST_OPEN_TITLE = 48
local RIGHT_BUTTON = 2

local BACKGROUND_COLOR = 0
local BAR_COLOR = 1
local LIGHT_COLOR = 2
local TEXT_COLOR = 3

local icons = loadspr(appdir() .. "/icons.bmp", ICON_SIZE, ICON_SIZE, 32)

local is_showing_programs = false
local file_to_open = nil
local shown_items = {}
local first_row = 0
local frames = 0

---@type any
local clipboard = nil
---@type any
local typing = nil
local next_action = nil

local mouse_x, mouse_y, wheel = 0, 0, 0
local hint = ""

local function shorten(name, longest)
  if (utf8.len(name) or #name) <= longest then
    return name
  end

  return name:sub(1, (utf8.offset(name, longest - 1) or longest - 1) - 1) .. ".."
end

local function refresh()
  if fstat(cwd()) ~= "folder" then
    chdir("/")
  end

  shown_items = is_showing_programs and items.programs() or items.in_folder(cwd())
end

local function show_files(folder)
  is_showing_programs = false
  file_to_open = nil
  first_row = 0
  chdir(folder or cwd())
  refresh()
end

local function show_programs(path)
  is_showing_programs = true
  file_to_open = path
  first_row = 0
  refresh()
end

local function start(program, ...)
  if which(program) == nil then
    ui.toast(program .. " is not installed")
    return
  end

  clear()

  if run(program, ...) == EXIT_ERROR then
    local note = is_showing_programs and ", maybe it needs a file" or ""
    ui.toast(program:match("[^/]*$") .. " failed" .. note)
  end

  refresh()
end

local function try(callback, ...)
  local is_ok, message = pcall(callback, ...)

  if not is_ok then
    ui.toast((message:gsub("^[^:]*:%d+: ", "")))
  end

  refresh()
  return is_ok
end

local function open(item)
  if file_to_open then
    local path = file_to_open
    show_files()
    start(item.path, path)
  elseif item.is_program then
    start(item.path)
  elseif item.is_folder then
    show_files(item.path)
  else
    start(items.tool_for(item.name), item.path)
  end
end

local function path_here(name)
  return fullpath(cwd() .. "/" .. name)
end

local function is_free(path)
  if fstat(path) then
    ui.toast(path:match("[^/]*$") .. " already exists")
    return false
  end

  return true
end

local function is_valid_name(name)
  local is_valid = name:match("%S") and name ~= "." and name ~= ".." and not name:find("/", 1, true)

  if not is_valid then
    ui.toast("invalid name")
  end

  return is_valid
end

local function ask_name(name, x, y, on_enter)
  typing = { name = name, x = x, y = y, on_enter = on_enter }
  ui.focus("name")
end

local function create_file(name)
  if is_free(path_here(name)) then
    start(items.tool_for_new(name), path_here(name))
  end
end

local function create_folder(name)
  if is_free(path_here(name)) then
    try(mkdir, path_here(name))
  end
end

local function rename(item, name)
  local is_same_file = name:lower() == item.name:lower()

  if is_same_file or is_free(path_here(name)) then
    try(mv, item.path, path_here(name))
  end
end

local function is_inside(path, folder)
  return path:lower():sub(1, #folder + 1) == folder:lower() .. "/"
end

local function paste()
  local path = path_here(clipboard.name)

  if is_inside(path, clipboard.path) then
    ui.toast("cannot paste a folder into itself")
    return
  elseif not is_free(path) then
    return
  end

  if not clipboard.is_cut then
    start("/sys/bin/copy", clipboard.path, path)
  elseif try(mv, clipboard.path, path) then
    clipboard = nil
  end
end

local function open_item_menu(item, item_x, item_y)
  local x, y = mouse_x, mouse_y
  local choices = {}

  if not item.is_folder then
    table.insert(choices, { "Open with", function() show_programs(item.path) end })
  elseif item.is_program then
    table.insert(choices, { "Show files", function() show_files(item.path) end })
  end

  table.insert(choices, { "Copy", function() clipboard = { name = item.name, path = item.path } end })
  table.insert(choices, { "Cut", function() clipboard = { name = item.name, path = item.path, is_cut = true } end })

  table.insert(choices, { "Rename", function()
    ask_name(item.name, item_x, item_y + LABEL_TOP - 2, function(name) rename(item, name) end)
  end })

  table.insert(choices, { "Delete", function()
    ui.message_box("Delete " .. shorten(item.name, LONGEST_HINT) .. "?", {
      { "Yes", function() start("/sys/bin/delete", item.path, "-y") end },
      { "No", function() end },
    })
  end })

  ui.menu(choices, x, y)
end

local function open_folder_menu(x, y)
  local choices = {
    { "New file", function() ask_name("", x, y, create_file) end },
    { "New folder", function() ask_name("", x, y, create_folder) end },
  }

  if clipboard then
    table.insert(choices, { "Paste", paste })
  end

  ui.menu(choices, x, y)
end

local function icon_button(icon, label, x, y)
  if ui.is_over(x, y, BUTTON_WIDTH, BUTTON_HEIGHT) then
    hint = label
  end

  return ui.icon_button(icons, icon, x, y, BUTTON_WIDTH, BUTTON_HEIGHT)
end

local function go_back()
  if is_showing_programs then
    show_files()
  else
    show_files(fullpath(cwd() .. "/.."))
  end
end

local function draw_top_bar()
  local title = cwd()

  if file_to_open then
    title = "Open " .. file_to_open:match("[^/]*$") .. " with..."
  elseif is_showing_programs then
    title = "Programs"
  end

  fillrect(0, 0, SCREEN_WIDTH, BAR_HEIGHT, BAR_COLOR)
  text(shorten(title, is_showing_programs and LONGEST_OPEN_TITLE or LONGEST_TITLE), TITLE_LEFT, 6, TEXT_COLOR)

  if title ~= "/" and icon_button(items.icons.back, "Back", 4, 2) then
    next_action = go_back
  end
end

-- There is no bottom bar here, so the full name is at the top.
local function draw_program_name()
  local name = shorten(hint, LONGEST_PROGRAM_NAME)
  text(name, SCREEN_WIDTH - CHAR_WIDTH * (utf8.len(name) + 1), 6, TEXT_COLOR)
end

local function draw_bottom_bar()
  local date = tostring(os.date("%a %d %b %Y  %H:%M"))
  local power_x = SCREEN_WIDTH - BUTTON_WIDTH - 4
  local y = BOTTOM_TOP + 2

  fillrect(0, BOTTOM_TOP, SCREEN_WIDTH, BAR_HEIGHT, BAR_COLOR)
  text(date, power_x - 8 - #date * CHAR_WIDTH, y + 4, TEXT_COLOR)

  if icon_button(items.icons.program, "Programs", 4, y) then
    next_action = show_programs
  elseif icon_button(items.icons.terminal, "Terminal", 36, y) then
    next_action = function() start(SYSTEM_SHELL) end
  elseif icon_button(items.icons.power, "Power", power_x, y) then
    next_action = exit
  end

  text(shorten(hint, LONGEST_HINT), HINT_LEFT, y + 4, TEXT_COLOR)
end

-- Nobody should delete /home or /usr by accident.
local function can_change_items()
  return not is_showing_programs and cwd() ~= "/"
end

local function draw_item(item, x, y)
  local width, height = CELL_WIDTH - 4, CELL_HEIGHT - 4
  local can_click = typing == nil

  if can_click and ui.is_over(x, y, width, height) then
    fillrect(x, y, width, height, BAR_COLOR)
    hint = item.name
  end

  drawspr(icons, item.icon, x + width // 2 - 16, y + 8, 0, 2)
  ui.label(shorten(item.name, LONGEST_NAME), x, y + LABEL_TOP, width, 16)

  if can_click and ui.clicked(x, y, width, height) then
    next_action = function() open(item) end
  elseif can_click and can_change_items() and ui.pressed(x, y, width, height, RIGHT_BUTTON) then
    open_item_menu(item, x, y)
  end
end

local function draw_items()
  local first_item = first_row * COLUMNS

  for i = 1, COLUMNS * ROWS do
    local item = shown_items[first_item + i]

    if item then
      local x = GRID_LEFT + (i - 1) % COLUMNS * CELL_WIDTH + 2
      local y = GRID_TOP + (i - 1) // COLUMNS * CELL_HEIGHT
      draw_item(item, x, y)
    end
  end

  if #shown_items == 0 then
    ui.label(is_showing_programs and "No programs installed" or "Empty folder", 0, BAR_HEIGHT, SCREEN_WIDTH, 312, LIGHT_COLOR)
  end

  local is_free_place = typing == nil and can_change_items()

  -- The top bar counts too, because a full folder has no free place.
  if is_free_place and ui.pressed(0, 0, SCREEN_WIDTH, BOTTOM_TOP, RIGHT_BUTTON) then
    open_folder_menu(mouse_x, mouse_y)
  end
end

local function draw_typing()
  local width = math.max(CELL_WIDTH - 4, (utf8.len(typing.name) + SPARE_CHARS) * CHAR_WIDTH)
  local x = math.clamp(typing.x, 0, math.max(0, SCREEN_WIDTH - width))

  typing.name = ui.input("name", typing.name, x, typing.y, width)

  if ui.is_typing() then
    return
  end

  local name, on_enter = typing.name, typing.on_enter
  typing = nil

  if keyp("enter") and is_valid_name(name) then
    next_action = function() on_enter(name) end
  end
end

local function run_autorun()
  local is_ok, problem = pcall(include, AUTORUN)

  if not is_ok then
    ui.toast(tostring(problem):match("^[^\n]*"))
  end
end

function _init()
  if fstat(AUTORUN) then
    run_autorun()
  end

  refresh()
end

function _update()
  mouse_x, mouse_y, _, wheel = mouse()
  frames += 1

  if next_action then
    local action = next_action
    next_action = nil
    action()
  elseif frames % REFRESH_FRAMES == 0 then
    refresh()
  end

  if not ui.is_popup_open() then
    first_row = math.max(0, first_row - wheel)
  end
end

function _draw()
  clear(BACKGROUND_COLOR)
  ui.start()
  hint = ""

  first_row = ui.scroll_bar(first_row, ROWS, math.ceil(#shown_items / COLUMNS), SCROLL_LEFT, GRID_TOP, SCROLL_HEIGHT)
  draw_items()
  draw_top_bar()

  if is_showing_programs then
    draw_program_name()
  else
    draw_bottom_bar()
  end

  if typing then
    draw_typing()
  end

  ui.finish()
end
