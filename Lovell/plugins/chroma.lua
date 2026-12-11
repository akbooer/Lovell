--
-- chroma.lua
--

local _M = {
    NAME = ...,
    VERSION = "2026.10.04",
    AUTHOR = "AK Booer",
    DESCRIPTION = "PLUGIN – Types of chrominance processing",
  }

-- The sole purpose of this plugin is to provide a way for the selected chroma processing to be saved in a profile


require "logger" (_M)

-- 2026.10.04  Version 0



local plugin = {"RGB", "Hubble", '-––––––––––', "-SHO", "-HOO", "-HSO", 
                      id = '  ',     -- important that the number of blanks is different from any other blank ID
                      selected = 1, default = 1, size = {100, 20},
                      static = true}


-- RUN and DRAW methods


function plugin: run()
  -- required, but does nothing
end

 
function plugin: draw()  
  -- ditto
end


return plugin

-----

