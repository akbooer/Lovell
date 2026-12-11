--
-- controlpanel.lua
--

local _M = require "guillaume.objects" .GUIobject(...)

  _M.NAME = ...
  _M.VERSION = "2026.12.05"
  _M.DESCRIPTION = "control panel for main display"

require "logger" (_M)


-- 2026.05.19  split from mainGUI and redesign control layout using new Suitable widgets
-- 2026.09.25  use plugins.process_sequence() iterator
-- 2026.10.18  use controls.option to detect option key(s)
-- 2026.11.09  use love.event rather than pager thread
-- 2026.12.03  use chroma plugin to display different chroma menus
-- 2026.12.05  label panel pin/unpin


local controls  = require "controls"
local snapshot  = require "guillaume.snapshot"
local plugins   = require "plugins"

local love = _G.love
local le = love.event
local lg = love.graphics

local margin = 240          -- margin width for panel
local Hb = 25               -- button height

local pin_controls = controls.pin_controls

local ocular = {[true] = "Eyepiece...", [false] = "Landscape..."}

local layout      -- set in update()


local function row(...) return layout:row(...) end
--local function col(...) return layout:col(...) end

-- SUITable helper function to display plugins
local function Plugin(suit, name, ...)
  plugins: draw (name, suit, ...)
end

-------------------------------
--
-- UPDATE
--
local snapButton = ''

function _M.update(suit, controls, image)
  suit.Plugin = Plugin          -- ensure plugin helper function is installed in suit instance
  layout = suit.layout
  
  local W = margin - 40
  local H = lg.getHeight()
  local Wh = W / 2   -- half
  local Hb = 25
  local x,y
  local w,h = W/2 - 2, Hb
  local new_row
  
  local function place(plugin)
    if new_row then
      x,y = row(W/2 - 2, Hb)
      suit: Plugin(plugin, x,y, w,h)
    else
      suit: Plugin(plugin, x + Wh + 2, y, w, h)
    end
    new_row = not new_row
  end

  -- TODO: further tidy up this positioning, using place(name, x,y, ...)
  layout:reset(10,10)             -- position the layout origin...
  layout:padding(10,5)           -- ...and put extra pixels between cells in each direction
  
  if suit:Checkbox(pin_controls, layout:row(20, 20)) .hovered then
    layout: push(25, 10)
    suit: Label("pin/unpin", layout: col(80, 16))
    layout: pop()
  end

  suit: Plugin ("channel", row(W,Hb))
  x,y = row()
  
  -- LUMINANCE
  
--  row(0,0)
  
  suit: Plugin("stretch" , {id = '  '}, x + Wh + 2, y, w, h)
  
  suit: Plugin("luminance", x,y, w,h)
 
  -- CHROMINANCE

--  row(0,0)
  x,y = row()
  suit: Plugin("chroma", x + Wh + 2, y, w, h)
  
  local chroma = controls.chroma: get()    -- selected chroma workflow name
  suit: Plugin(chroma, x,y, w,h)
  
  row(0,5)
  
  x,y = row(W/2 - 2, Hb)
  suit: Plugin("synth", x,y, w,h)
  
  -- CONFIGURABLE PLUGINS
  
  for _, plugin in plugins.process_sequence() do
    place(plugin)
  end
  
--  place "platesolve"
      
  -- PRESTACK and STACK
  
  row(W, 5)
  new_row = true
  
  x,y = row(W/2 - 2, Hb)
  suit: Plugin("platesolve", x,y, w,h)
  suit: Controllable(controls.prestack, x + Wh + 2, y, w, h)
     
  -- DATABASES
  
  x,y = row(W/2 - 2, Hb)
  if suit: Choosable(controls.DBnames, {title = "Databases"}, x,y, w,h) .hit then
    le.push ("page", "database")
  end
--  suit: Controllable(controls.stacking, x + Wh + 2, y, w, h)
  suit: Plugin ("stack", x + Wh + 2, y, w, h)

  -- orientation and snapshot
 
  layout: reset(10, H - 125, 10, 10)
  layout: row(10, 10)
  local label = ocular[controls.eyepiece.checked]
  if suit: Button(label, layout: row(W, 30)) .hit then
    controls.eyepiece.checked = not controls.eyepiece.checked
  end
 
  local snap = suit: Button (snapButton, layout:row(80, 50))
  
  snapButton = snap.hovered and controls.option 
                    and "Large PNG" or "Snapshot"
  
  if snap.hit then
    snapshot.snap(image) 
  end
  
  layout:col(5, 20)
  
  suit:Checkbox (controls.flipUD, layout:col(120, 20))
  suit:Checkbox (controls.flipLR, layout:row(120, 20))
 end


return _M

-----
