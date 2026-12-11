--
-- stretch.lua
--

local _M = {
    NAME = ...,
    VERSION = "2026.12.03",
    AUTHOR = "AK Booer",
    DESCRIPTION = "PLUGIN – Types of stretch",
  }

-- The sole purpose of this plugin is to provide a way for the selected stretch to be saved in a profile


require "logger" (_M)

-- 2026.10.04  Version 0
-- 2026.12.03  move options menu here (in preparation for saving parameter profiles... and it's neater)


local luminance   = {checked = false, action = nil, text = "protect RGB"}   -- Lupton processing

local plugin = {
                  id = "Stretch", 
                  static = true,
                  "MidTone", "Asinh", "Hyper", "Gamma", "ModGamma", "Log", "Linear",
--                  '-'..('–'): rep(20),            -- unselectable divider
--                  luminance,                      -- special checkbox (as menu element...)
                  luminance   = luminance,        --- (...and indexed by name)
                  selected = 1, default = 1}


plugin.documentation = [[
Provides a variety of stretch functions:

MidTone – the PixInsight screen stretch function

Asinh – classic Asinh stretch

Hyper – aggressive stretch for subtle features

Gamma – classic gamma function, tends to boost low noise

ModGamma - modified gamma suppressing strong low-level stretch

Log - basic log function

Linear - no stretch, but slider changes gain
]]


-- RUN and DRAW methods


function plugin: run()
  -- required, but does nothing
end

 
function plugin: draw()  
  -- ditto
end


return plugin

-----

