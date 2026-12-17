--
-- obsessions.lua
--

local _M = {
    NAME = ...,
    VERSION = "2026.12.13",
    AUTHOR = "AK Booer",
    DESCRIPTION = "observations and sessions database manager",
  }

-- 2025.01.12  Version 0
-- 2025.01.20  separate title line
-- 2025.02.24  add tally of unique object names
-- 2025.03.27  add LOAD button, using pager channel to switch display
-- 2025.05.23  added reducer parameter to observation
-- 2025.06.07  add file names rejected from stack

-- 2026.06.10  require controls module directly (rather than loadSession/saveSession parameter list
-- 2026.10.11  add "Go to Folder" for selected object
-- 2026.10.22  add focal_length and pixelsize to observation data, add Bayer pattern column (was hidden filter)
-- 2026.10.24  remove zoom adjustment (no image now that loadSession() is called before prestack)
-- 2026.10.27  add sorter for size column, using total number of pixels
-- 2026.11.08  save/restore screen X, Y, and zoom settings
-- 2026.11.09  use love.event rather than target and pager threads
-- 2026.11.12  add show_observations(name) to set object filter name
-- 2026.11.14  use "double" hit on spreadsheet to load observation
-- 2026.11.26  use controls: plugin_reset() as partial solution, here, of issue #22 (reload loop)
-- 2026.11.29  change Open Folder label to indicate external link
-- 2026.12.13  initial sort in reverse chronological order so latest observation appears at the top


local _log, _err = require "logger" (_M)

local controls = require "controls"
local telescopes = require "databases.telescopes"     -- for focal length info

local json  = require "lib.json"
local utils = require "utils"

local newTimer = utils.newTimer

local love = _G.love
local le = love.event
local lf = love.filesystem
local lg = love.graphics
local ls = love.system

local empty = _G.READONLY {}

-----

local Nsess = 0

local tally = {}          -- {name = count, name2 = count2, ...},   used by observing list
local folder_index = {}   -- used to identify new observations (unique folder names)

local observations = {
--      titles = {"Object", "Session", "Telescope", "Notes"} ,  -- , "Path"}
    }

-- sorting function for image size using total number of pixels...
-- ...only a few variants of 'm x n' here, so cache decoded product value
local sizeSorter do  
  local product = _G.MEMOIZE(
    function(x) 
      local a, b = x: match "(%d+)%D+(%d+)"
      return a and a * b or 0
    end)
  function sizeSorter(a,b) return (product(a) < product(b)) end
end

local cols = {
        {"Name",      w = 200, 
              input = {text = ''},                  -- search box input    
              sort = utils.alphanumeric_sort, },    -- to get things like Messier 51 into correct order
        {"OT",        w =  40, },
        {"Con",       w =  50, },
        {"Session",   w =  90, align = "center", },
        {'Time',      w =  50, align = "center", },
        {"Frames",    w =  40, align = "center", type = "number", label = '#'},
        {"Expo",      w =  70, align = "center", type = "number", format = utils.formatSeconds, },
        {"Bayer",     w =  60, align = "center", },
        {"Size",      w = 100, align = "center", sort = sizeSorter, },
        {"Telescope", w = 200, },
        {"Notes",     w = 300, },
        {"Path",      w = 300, },   -- not shown on screen
      }
      
local col_index = {1, --[[2,3,]] 4,5,6,7, 8, 9, 10, 11}   -- which columns to show

local widget = {cols = cols, col_index = col_index, tally = tally}    -- SUIT-able Table widget


-------------------------
--
-- EVENTS
--

function _M.show_observations(name)
  cols[1].input.text = name                       -- set the search name...
  le.push ("page", "database, observations")      -- ... and switch to this page
end


-------------------------
--
-- LOADER - sessions and observations
--

-- add another observation row to the database
local function obs_row(session, folder, name, obs)
  observations[#observations + 1] = {
            name, 
            'ot',
            'con',
            session,
            obs.time or '',
            obs.frames or '',     -- number of frames
            obs.exposure or '',
            obs.bayer or '',
            obs.size,
            obs.telescope or '', 
            obs.notes or '',
            folder,
          }
end
  
function _M.load()
  
  if widget.data then return widget end     -- data already loaded 
  
  local sess_path = "sessions/"
  local tally = tally
  local elapsed = newTimer()
  local sessions = lf.getDirectoryItems(sess_path)
  --
  -- for each session
  --
  for _, filename in ipairs(sessions) do
    local sess_name = filename: match "(%d+)%.json$"
    if sess_name then
      local session, err = json.read (sess_path .. filename)
      if not session then _err(filename, err) end
      Nsess = Nsess + 1
      --
      -- for each observation
      --
      for folder, obs in pairs(session.observations) do
        folder_index[folder] = true
        local name = obs.object or '?'
        tally[name] = (tally[name] or 0) + 1
        obs_row(sess_name, folder, name, obs)
      end
    end
  end
  
  -- do initial sort in reverse chronological order so latest appear at the top
  table.sort(observations, function(a,b) 
        return a[4] > b[4] or a[4] == b[4] and a[5] > b[5]    -- sort by session and time 
      end)
      
  _log(elapsed("%.3f ms, loaded %d observations from %d sessions", #observations, Nsess))
  widget = {cols = cols, col_index = col_index, tally = tally, data = observations}
  return widget
end


-------------------------------
--
-- SAVE/LOAD SESSION 
--

local info    -- current session

local function sessionID(epoch)
  return os.date("%Y%m%d", epoch)   -- YYYYMMDD
end


-- construct session and observation IDs and info
local function getInfo(frame)
  local sesID = sessionID(frame.epoch)            -- use observation date as session ID
  local obsID = frame.folder                      -- use observation folder as observation ID
  local path = "sessions/%s.json" % sesID         -- create path for meta file
  return sesID, obsID, path
end

local function non_blank(text)
  return (type(text) == "string" and #text > 0) and text or nil
end

function _M.saveSession()
  
  local stack = controls.info
  if not controls.subs then return end         -- no data to save
  
  local sesID, obsID, path = getInfo(stack)
  _log("saving metadata for session", sesID)
 
  -- update info from controls
  info.session.notes = non_blank(controls.ses_notes.text)
  local obs = info.observations[obsID or '']
  obs.object = non_blank(controls.object.text)
  obs.notes = non_blank(controls.obs_notes.text)
  obs.time = os.date("%H:%M", stack.epoch)
  obs.frames = stack.subs and #stack.subs or 0
  obs.exposure = stack.subs and stack.exposure / #stack.subs or 0   -- AVERAGE exposure per sub (seconds)
  obs.size = "%dx%d" % {stack.image: getDimensions()}
  obs.telescope = non_blank(controls.telescope.text)
  obs.focal_length = non_blank(controls.focal_len.text)
  obs.pixelsize = non_blank(controls.pixelsize.text)
  obs.reducer = tonumber(controls.reducer.text) and controls.reducer.text or nil
  obs.bayer = controls.BAYER

  -- screen settings
  obs.flipUD = controls.flipUD.checked or nil
  obs.flipLR = controls.flipLR.checked or nil
  obs.rotate = controls.rotate.value ~= 0 and tonumber("%.5f" % controls.rotate.value) or nil  -- radians
  obs.X = controls.X ~= 0 and math.floor(controls.X) or nil
  obs.Y = controls.Y ~= 0 and math.floor(controls.Y) or nil
  obs.zoom = ("%0.3f") % controls.zoom.value
  
  local reject
  for name, yes in pairs(controls.reject or empty) do
    reject = reject or {}
    reject[#reject+1] = yes and name or nil
  end
  obs.reject = reject
  
  -- write file
  info.observations[obsID] = obs
  json.write(path,  info)
  info = nil
  
  -- update observation tally if new observation (unique folder name)
  if not folder_index[path] then
    folder_index[path] = true
    local name = obs.object or '?'
    tally[name] = (tally[name] or 0) + 1
    -- add another row to observations    
    obs_row(sesID, path, obs.object, obs)
--    local ridx = widget.row_index or {}
--    ridx[#ridx + 1] = #observations
--    ridx.n = (ridx.n or 0) + 1
--    widget.row_index = ridx
  end
  
end

function _M.loadSession(frame)
--   print(pretty(frame))
--  local stack = stacking: get()  
--  if not stack then return end

  local sesID, obsID, path = getInfo(frame)
  _log ''
  _log("loading metadata for session", sesID)
  info = json.read(path) or {}
  info.session = {ID = sesID}
  -- update controls from metadata
  local obs = info.observations or {}
  local thisObs = obs[obsID] or {}
  _log("observation ID:", obsID)
  obs[obsID]= thisObs
  info.observations = obs
  
  -- choose correct Bayer pattern:
  -- menu selection takes priority, then observation data, then image file.
  local bopt = controls.prestack.bayer_opt
  local selected = bopt[bopt.selected]
  controls.BAYER = selected ~= "Auto" and selected or frame.bayer or thisObs.bayer
  
  local scope = frame.telescope or thisObs.telescope or ''
  
  controls.object.text    = frame.object or thisObs.object or ''
  controls.telescope.text = scope
  controls.reducer.text   = thisObs.reducer or ''
  controls.pixelsize.text = thisObs.pixelsize or frame.keywords.XPIXSZ or ''
  controls.ses_notes.text = info.session.notes or ''
  controls.obs_notes.text = thisObs.notes or ''
  controls.focal_len.text = thisObs.focal_length 
                              or frame.focallen
                              or telescopes: focal_length(controls.telescope.text) 
                              or controls.focal_len.text
  
 
  -- screen control cluster
  local default_zoom = math.max(utils.calcScreenRatios(frame.imageData))    -- max size of full screen image
  controls.zoom.value = thisObs.zoom or math.min(1, default_zoom)           -- limit to 1:1 with screen dimensions
  controls.flipUD.checked = thisObs.flipUD or false
  controls.flipLR.checked = thisObs.flipLR or false
  controls.rotate.value   = thisObs.rotate or 0
  controls.X = thisObs.X or 0
  controls.Y = thisObs.Y or 0
  
  
  -- get filenames of rejected subs
  local reject = {} 
  for _, name in ipairs(thisObs.reject or empty) do
    reject[name] = true
  end
  controls.reject = reject
    
  return info
end

-------------------------------
--
-- UPDATE GUI
--

local Loptions = {align = "left"}

function _M.update(suit, status)    -- status of the spreadsheet widget
  local layout = suit.layout
  local ridx = widget.row_index 
  local sel = widget.highlight or {}
  widget.highlight = sel
  local current = (ridx and widget.data[ridx[sel.anchor]] or empty)    -- currently selected observation
  local name, folder = current[1] or '', current[12] or ''
  
  layout: reset(550,20, 10,10)
  if suit: Button("Load Observation", layout: col(150, 30)) .hit or status.hit == "double" then
    le.push ("target", {"READ", current})     -- send the whole metadata
    controls: plugin_reset()                  -- solving issue #22
    le.push ("page", "main" )                 -- switch to main display
  end
  
  local h = lg.getHeight()
  suit: Label(name, Loptions, layout: col(250, 30))
  if folder and #folder > 0 then
    if suit: Button("Go To Folder >>", 20, h - 50, 180, 30) .hit then
      ls.openURL ("file://" .. folder)
    end
    suit: Label(folder, Loptions, 220, h - 50, 550, 30)
  end

end


return _M

-----
