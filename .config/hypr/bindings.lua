-- Personal keybindings migrated from bindings.conf for Omarchy 4's Lua config.

local function replace(keys, description, dispatcher, options)
  hl.unbind(keys)
  o.bind(keys, description, dispatcher, options)
end

-- Remove v4 preinstalled app/webapp bindings for applications removed during
-- the cleanup. Keep the repository-owned bindings below as the source of truth.
for _, keys in ipairs({
  "SUPER + SHIFT + O",       -- Obsidian
  "SUPER + SHIFT + ALT + M",  -- Cliamp
  "SUPER + SHIFT + A",        -- ChatGPT
  "SUPER + SHIFT + ALT + A",  -- Grok
  "SUPER + SHIFT + C",        -- HEY calendar
  "SUPER + SHIFT + E",        -- HEY mail
  "SUPER + SHIFT + ALT + E",  -- HEY new mail
  "SUPER + SHIFT + Y",        -- YouTube
  "SUPER + SHIFT + ALT + G",  -- WhatsApp default webapp
  "SUPER + SHIFT + CTRL + G", -- Google Messages
  "SUPER + SHIFT + P",        -- Google Photos
  "SUPER + SHIFT + X",        -- X
  "SUPER + SHIFT + ALT + X",  -- X post
}) do
  hl.unbind(keys)
end

-- Application bindings.
replace("SUPER + RETURN", "Herdr", "~/.config/hypr/scripts/launch-or-focus-herdr.sh")
replace("SUPER + ALT + RETURN", "Herdr", 'uwsm-app -- xdg-terminal-exec --dir="$(omarchy-cmd-terminal-cwd)" herdr')
replace("SUPER + SHIFT + RETURN", "Browser", "omarchy-launch-browser")
replace("SUPER + SHIFT + F", "File manager", "uwsm-app -- nautilus --new-window")
replace("SUPER + ALT + SHIFT + F", "File manager (cwd)", 'uwsm-app -- nautilus --new-window "$(omarchy-cmd-terminal-cwd)"')
replace("SUPER + SHIFT + B", "Browser", "omarchy-launch-browser")
replace("SUPER + SHIFT + ALT + B", "Browser (private)", "omarchy-launch-browser --private")
replace("SUPER + SHIFT + M", "Music", "omarchy-launch-or-focus spotify")
replace("SUPER + SHIFT + W", "WhatsApp", "~/.config/hypr/scripts/launch-or-focus-pwa-whatsapp.sh")

-- Custom overrides.
replace("SUPER + SHIFT + N", "Notification Center", "omarchy-shell notifications showHistory")
replace("SUPER + CTRL + M", "Toggle notification silencing", "omarchy-toggle-notification-silencing")
replace("SUPER + B", "Web browser", "chromium")
replace("SUPER + L", "Lock session", "loginctl lock-session")
replace("SUPER + W", "Close window (webapps to scratchpad)", "~/.config/hypr/close-active-window.sh", {
  allow_input_capture = true,
})
replace("SUPER + DELETE", "Force close window", "~/.config/hypr/force-close-active-window.sh")

-- Keep the Omarchy 3 menu muscle memory after the Omarchy 4 migration.
replace("SUPER + SPACE", "Apps menu", "omarchy-menu toggle apps")
replace("SUPER + ALT + SPACE", "Omarchy menu", "omarchy-menu toggle")

-- Numbers 1-3 are screens, not workspaces: 1 = laptop, 2 = top monitor,
-- 3 = right monitor. Screens are matched by serial so dock connector renames
-- (DP-9/DP-10...) don't swap them. When a screen isn't connected, the key falls
-- back to Omarchy's per-monitor workspace slot. Keys 4-0 keep Omarchy's
-- per-monitor workspaces (slot N of the focused screen).
local screens = {
  [1] = "^eDP",
  [2] = "T3LMTJ005534", -- ASUS VZ27EHF above the laptop
  [3] = "T3LMTJ005105", -- ASUS VZ27EHF to the right
}

local function find_screen(index)
  local pattern = screens[index]
  if not pattern then
    return nil
  end

  for _, monitor in ipairs(hl.get_monitors()) do
    if monitor.name:match(pattern) or (monitor.description or ""):find(pattern, 1, true) then
      return monitor
    end
  end

  return nil
end

for index = 1, 10 do
  local code = "code:" .. (index + 9)
  local focus_slot = o.workspaces.focus(index)
  local move_slot = o.workspaces.move_window(index, false)

  -- SUPER+N: jump to that screen (keeps whatever workspace it is showing).
  -- If that screen is already focused (e.g. laptop only), go to slot N on it
  -- instead, otherwise the key would do nothing.
  hl.unbind("SUPER + " .. code)
  o.bind("SUPER + " .. code, "Focus screen / workspace " .. index, function()
    local monitor = find_screen(index)
    if monitor and not monitor.focused then
      hl.dispatch(hl.dsp.focus({ monitor = monitor.name }))
    else
      focus_slot()
    end
  end)

  -- SUPER+SHIFT+N: send the window to that screen silently, without following.
  hl.unbind("SUPER + SHIFT + " .. code)
  o.bind("SUPER + SHIFT + " .. code, "Move window to screen / workspace " .. index, function()
    local monitor = find_screen(index)
    local window = hl.get_active_window()
    if monitor and not monitor.focused and window and monitor.active_workspace then
      hl.dispatch(hl.dsp.window.move({
        workspace = tostring(monitor.active_workspace.id),
        follow = false,
        window = "address:" .. window.address,
      }))
    else
      move_slot()
    end
  end)
end

replace("SUPER + SHIFT + S", "Move window to scratchpad", hl.dsp.window.move({
  workspace = "special:scratchpad",
  follow = false,
}))

replace("SUPER + M", "Gmail", "~/.config/hypr/scripts/launch-or-focus-pwa-gmail.sh")
