--
-- settingsGUI.lua
--

local _M = require "guillaume.objects" .GUIobject()

  _M.NAME = ...
  _M.VERSION = "2026.11.29"
  _M.DESCRIPTION = "GUI - settings, session and observation info"

-- 2024.11.28  Version 0
-- 2024.12.18  add button to show FITS headers

-- 2025.02.17  add latitude and longitude, and signature, from session.controls.settings
-- 2025.03.07  remove old FITS headers.txt before writing new one
-- 2025.05.08  add default stacking mode
-- 2025.05.12  add retain controls settings option (on observation reload)
-- 2025.05.22  add reducer parameter
-- 2025.05.31  show _G.VERSION
-- 2025.06.15  tidy up formatting with pre-computed layouts

-- 2026.06.05  use database page for viewing FITS headers
-- 2026.08.26  add button to go to plugins page
-- 2026.10.08  add default stretch setting
-- 2026.11.09  use love.event rather than pager thread
-- 2026.11.12  use new Typeable widget to clear text input
-- 2026.11.29  change external link labels


local _log = require "logger" (_M)


local suit = require "suit" .new()

local controls  = require "controls"

local love = _G.love
local le = love.event
local lg = love.graphics

local settings = controls.settings

local ses = controls.ses_notes
local obs = controls.obs_notes

local retainControls = {text = "retain controls"}
local showHelp = {text = "show help"}
local Lalign = {align = "left"}


-------------------------
--
-- UTILITIES
--

local layout = suit.layout
local row, col = _M.rowcol(layout)

local function widget(info, ...)
  local sw
  if type(info) == "string" then 
    sw = suit.Label
  elseif info.selected then
    sw = suit.Choosable
  elseif info.cursor then
    sw = suit.Typeable
  else
    sw = suit.Checkbox
  end
  return sw(suit, info, ...)
end

local widgets do
  widgets = function (ws)
    for i, x,y,w,h in ws.coords() do
      local item, opt = unpack(ws[i])
      if opt then
        widget(item, opt, x,y, w,h)
      else
        widget(item, x,y, w,h)
      end
    end
  end
end


-------------------------
--
-- panels
--

local coords = {}
local ditto = _G.READONLY {}
local stack_default, stretch_default

  
coords.stickies = layout: cols {pos = {120, 80}, padding = {20, 0}, {200, 30}, ditto, {200, 25}, ditto}
--coords.stickies = layout: cols {pos = {120, 80}, padding = {20, 0}, {200, 30}, ditto }

local function stickies()  

  -- first-time init
  stack_default = stack_default or        -- clone stack options menu
          {selected = 1, id = "Default stack: ", unpack(controls.stackOptions)}
  stretch_default = stretch_default or    -- clone stretch options menu
          {selected = 1, id = "Default stretch: ", unpack(controls.stretch)}
          
 -- get current values
  stack_default.selected = settings.stacking or 1
  stretch_default.selected = settings.stretch or 1
  retainControls.checked = settings.retainControls
  showHelp.checked = settings.showHelp
  
  -- possible update
  widgets {
      coords = coords.stickies,
      {stack_default},
      {stretch_default},
      {retainControls},
      {showHelp},
    }
  
  -- save any changes
  settings.stacking = stack_default.selected
  settings.stretch = stretch_default.selected  
  -- 'false', not 'nil', ensures these are written (and read) in settings file 
  settings.retainControls = retainControls.checked or false
  settings.showHelp = showHelp.checked or false
end


coords.telescope1 = layout: cols {pos = {120, 135}, padding = {20, 0}, {200, 20}, ditto, ditto, ditto}
coords.telescope2 = layout: cols {pos = {120, 160}, padding = {20, 0}, {200, 30}, ditto, ditto, ditto}

local function telescope()
  
  local scope = controls.telescope
  local focal = controls.focal_len
  local reducer = controls.reducer
  local pixel = controls.pixelsize
  
  widgets {
    coords = coords.telescope1,
    {"telescope", Lalign},
    {"focal length (mm)", Lalign},
    {"reducer (x)", Lalign},
    {"pixel size (µm)", Lalign}}
   
  layout: reset(20, 160)
  if suit: Button("Clear", {id = "clearScope"}, row(80, 30)) .hit then
    scope.text = ''
    focal.text = ''
    reducer.text = ''
    pixel.text = ''
  end

  widgets {
    coords = coords.telescope2,
    {scope, {id = "scope", align = "left"}},
    {focal, {id = "focal", align = "left"}},
    {reducer, {id = "reducer", align = "left"}},
    {pixel, {id = "pixel", align = "left"}}}

end


coords.notes1 = layout: rows {pos = {120, 200}, padding = {20, 5}, {200, 20}, {860, 30}}
coords.notes2 = layout: rows {pos = {120, 265}, padding = {20, 5}, {200, 20}, {860, 30}}

local function notes()
  
  layout: reset(20, 225)  
  if suit: Button("Clear", {id = "clearObs"}, row(80, 30)) .hit then
    controls.obs_notes.text = ''
  end
  
  widgets {
    coords = coords.notes1,
    {"observing notes", Lalign},
    {obs, {id = "obs_notes", align = "left"}}}
  
  layout: reset(20, 290)  
  if suit: Button("Clear", {id = "clearSes"}, row(80, 30)) .hit then
    controls.ses_notes.text = ''
  end

  widgets {
    coords = coords.notes2, 
    {"session notes", Lalign},
    {ses, {id = "ses_notes", align = "left"}}}

end


local function buttons()
  
  layout: reset(120, 400, 20, 0)
  if suit:Button("Log file >>", col(200, 40)) .hit then
    local url = "file://%s/Lövell.log"
    _log "open log file"
    love.system.openURL(url % love.filesystem.getSaveDirectory())
  end
  
  if suit:Button("Snapshot folder >>", col()) .hit then
    local url = "file://%s/snapshots"
    _log "open snapshot folder"
    love.system.openURL(url % love.filesystem.getSaveDirectory())
  end  
  
  if suit:Button("Masters folder >>", col()) .hit then
    local url = "file://%s/masters"
    _log "open Masters folder"
    love.system.openURL(url % love.filesystem.getSaveDirectory())
  end
  
  if suit:Button("Configure Plugins...", col()) .hit then
    le.push ("page", "process")
  end 
  
end


local function lat_long_api()
  layout: reset(120, 500, 20, 0)
  suit:  Label("latitude", Lalign, layout: col(120, 30))
  suit: Label("longitude", Lalign, layout: col())
  
  layout: reset(120, 530, 20, 0)
  suit: Typeable(settings.latitude, layout: row(120, 30))
  suit: Typeable(settings.longitude, layout: col())
  
end


local function signature()
  local sig = settings.signature
  local w,h = lg.getDimensions()
  layout: reset(w - 300, h - 150)
  suit:Label("signature (for images)", {align = "left"}, row(250, 30))
  suit: Typeable(sig, {id = "signature", align = "left"}, row())
  layout: down()
  suit:Label("version " .. _G.VERSION, layout: row())
end

-------------------------
--
-- UPDATE / DRAW
--

function _M.update(dt)
  dt = dt
  stickies()
  telescope()
  notes()
  buttons()
  lat_long_api()
  signature()
end

function _M.draw()
  suit: draw()
end
 
-------------------------
--
-- KEYBOARD
--

function _M.keypressed(key)
  suit:keypressed(key)
end

function _M.textinput(...)      
  suit:textinput(...)
end

-----

return _M

-----
