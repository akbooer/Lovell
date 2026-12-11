--
-- profiles.lua
--

local _M = {
    NAME = ...,
    VERSION = "2026.12.11",
    DESCRIPTION = "Profiles - plugin workflows and parameters ...",
  }

local _log = require "logger" (_M)

-- 2026.12.02  Version 0
-- 2026.12.11  add set_current_profile()


local json = require "lib.json"
local plugins = require "plugins"

local love = _G.love
local le = love.event
local ls = love.system
local lf = love.filesystem

local EMPTY = _G.READONLY {}

-------------------------------
--
-- UTILITIES
--

-- return keyword for widget type
local function keyword(x)
  return type(x) == "table" and
              x.selected and "select" or
              x.value and "value" or
              x.checked and "checked"
              or nil    
end

-- return string representation of workflow
local function workflow(profile)
  local w = profile.workflow
  local str = {}
  for i = 1, plugins.process_sequence._max do
    local name = w[i]
    if name then
      str[#str+1] = (plugins[name] or EMPTY).id
    end
  end
  return table.concat(str, ', ')
end


-------------------------------
--
-- PROFILE database
--

local cols = {
      {"Name",   w = 250, },
      {"Workflow", w = 500, },
      {"Bundle", },               -- text representation of bundle parameters
      {"Raw", },                  -- raw profile data
    }

local widget = {cols = cols}    -- SUIT-able Table widget

local function get_current_profile()
  local info = {
    bundle = {},
    workflow = plugins.process_sequence}
  for a, plugin in pairs(plugins) do
    local params = {}
    if plugin.selected and plugin.selected ~= plugin.default then   -- it's a single Choosable
      params.selected = plugin.selected
    else
      for name, x in pairs(plugin) do
        if type(x) == "table" and x.id then    -- it's a widget     
          local value = x[keyword(x)]
          if value ~= x.default then    -- only save non-default values
            params[name] = value
          end
        end
      end
    end
    info.bundle[a] = next(params) and params or nil
  end
  return info
end

-- TODO: need to force poststack processing pass after loading
local function set_current_profile(info)
  if not (info and info.bundle and info.workflow) then return end
  
  plugins.process_sequence: set(info.workflow)    -- setting profile is the easy bit
  local bundle = info.bundle

  for plugin_name, plugin in pairs(plugins) do              -- for each plugin
    local params = bundle[plugin_name] or EMPTY

    if params then
      if plugin.selected then   -- it's a single Choosable
        plugin.selected = params.selected or plugin.default 
      else
        for name, x in pairs(plugin) do                 -- for each parameter
          if type(x) == "table" and x.id then           -- it's a widget     
            local key = keyword(x)
--            _log(plugin_name, name, key)
            x[key] = params[name] or x.default
          end
        end
      end
    end
  end
end

local filename = "settings/%s.json"

local function write_profile(name)
  return json.write(filename % name, get_current_profile())
end

local function read_profile(name)
  return json.read(filename % name)
end

-------------------------------
--
-- (RE-)LOAD
--

local function reload()
  local data = {}
  
  local dir = lf.getDirectoryItems "settings/"

  for _, filename in ipairs (dir) do
    local name = filename: match "([^%./]+)%.json"
    if name then 
      local profile = read_profile(name)
      local flow = workflow(profile)
      data[#data+1] = {name, flow, pretty(profile.bundle), profile}
    end
  end
  
  widget = {cols = cols, data = data, col_index = {1,2}}
  _log("loaded ", tostring(#data), "profiles")
  return widget
end

function _M.load()
  if not widget.data then      -- only load initial data once
    reload()
  end
  return widget
end

-------------------------------
--
-- UPDATE
--

local profile = {text = ''}
local left = {align = "left"}

local function infopanel()
  local sel = widget.highlight
  return widget.data[widget.row_index[sel.anchor]] or EMPTY
end

-- get spreadsheet row, if row omitted then get currently selected row (if any)
local function get_row(row)
  local ridx = widget.row_index
  local sel = widget.highlight or EMPTY
  return ridx and widget.data[ridx[row or sel.anchor]] or EMPTY    -- currently selected observation
end

function _M.update(suit, status)
  local layout = suit.layout
  local function row(...) return layout: row(...) end
  local function col(...) return layout: col(...) end
  
  row(0,0)

  local sel = widget.highlight or {}
  widget.highlight = sel

  if status.hit then
    local row = get_row()
    local name = row[1] or ''
    profile.text = name
    if status.hit == "double" then
      set_current_profile(row[4])   -- use raw data column
      le.push ("page", "main")
      return true     -- true flag indicates changed profile
    end
  end

  col(40, 30)
  if suit: Button("Create Profile", col(170, 30)) .hit and #profile.text > 0 then
    write_profile(profile.text)
    reload()    -- simple way to update spreadsheet
  end
  col(10, 30)
  suit: Typeable(profile, left, col(250, 30))
  col(10, 30)
  if suit: Button("Delete Profile", col(170, 30)) .hit then
    lf.remove (filename % profile.text)
    reload()
  end
  
  col(200,30)
  if suit: Button("Workflow editor...", col(170, 30)) .hit then
    le.push("page", "process")
  end
  
  col(10,30)
  if suit: Button("Profile folder >>", col(170, 30)) .hit then
    local url = "file://%s/settings"
    ls.openURL(url % lf.getSaveDirectory())
  end
  
  -- top button and label
  
  layout: reset(560,20, 10,10)
  if suit: Button("Load Profile", col(150, 30)) .hit or status.hit == "double" then
    -- load profile
    local row = get_row()
    set_current_profile(row[4] or EMPTY)   -- use raw data column
    le.push("page", "main")
    return true     -- true flag indicates changed profile
  end
  
  col(0,30)
  suit: Label(profile.text, left, col(250,25))
  
  -- info panel 
  
  layout: reset(860,70, 10, 10)
  suit: Button("Parameters (non default)", row(400, 60))
  
  if status.hovered then
    local r,c = status.id.row, status.id.col
      suit: Label (get_row(r)[3], {align ="left", valign = "top"}, row(400, 500))
  end

end



return _M

-----

