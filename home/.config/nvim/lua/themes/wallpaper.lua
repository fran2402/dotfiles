-- Generated from the wallpaper by ~/.config/quickshell/shade/scripts/apptheme.py
-- (Material You). Edits are overwritten on the next wallpaper change.
local M = {}

M.base_30 = {
  white = "#e6dcd5",
  darker_black = "#140e0a",
  black = "#1a1511",
  black2 = "#211c18",
  one_bg = "#26201c",
  one_bg2 = "#302a26",
  one_bg3 = "#38312d",
  grey = "#50453d",
  grey_fg = "#645850",
  grey_fg2 = "#7b6f66",
  light_grey = "#7b6f66",
  red = "#fd9976",
  baby_pink = "#ffbba4",
  pink = "#cdd89c",
  line = "#2b2521",
  green = "#9cc86c",
  vibrant_green = "#afe07b",
  nord_blue = "#d1b099",
  blue = "#e9a777",
  yellow = "#e8aa4e",
  sun = "#ffc166",
  purple = "#b4be83",
  dark_purple = "#a1ab71",
  teal = "#35b4a7",
  orange = "#f6a061",
  cyan = "#2bd2c2",
  statusline_bg = "#1f1915",
  lightbg = "#26201c",
  pmenu_bg = "#e9a777",
  folder_bg = "#e9a777",
}

M.base_16 = {
  base00 = "#1a1511",
  base01 = "#26201c",
  base02 = "#302a26",
  base03 = "#50453d",
  base04 = "#645850",
  base05 = "#e6dcd5",
  base06 = "#f4ede8",
  base07 = "#f4ede8",
  base08 = "#fd9976",
  base09 = "#f6a061",
  base0A = "#e8aa4e",
  base0B = "#9cc86c",
  base0C = "#2bd2c2",
  base0D = "#e9a777",
  base0E = "#b4be83",
  base0F = "#d88669",
}

M.type = "dark"

M = require("base46").override_theme(M, "wallpaper")

return M
