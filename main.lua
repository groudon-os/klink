-- Settings.app (Klink) controller — Full 9-Plug Switchboard Suite (Kahlua Lua 5.5)

local active_page = "page-home"
local current_theme = 0
local current_accent = 0
local current_scale_idx = 0
local night_light_enabled = false
local night_light_warmth = 50
local hot_corners_enabled = false
local dock_intellihide = 1
local clock_24h = 1
local dnd_enabled = 0
local wp_choice = "Default Day"
local wp_fill_label = "Zoom to fill display"

local accent_names = {
    "Blue", "Purple", "Pink", "Red",
    "Orange", "Yellow", "Green", "Graphite"
}

local scale_values = { 65536, 81920, 98304, 131072 }
local scale_labels = { "100% (1.0x)", "125% (1.25x)", "150% (1.5x)", "200% (2.0x)" }
local desktop_tab_ids = { "dtab-appearance", "dtab-dock", "dtab-multitasking", "dtab-wallpaper" }

local corner_actions = {
    "Do Nothing",
    "Multitasking View",
    "Applications Menu",
    "Maximize Window"
}
local corner_state = { tl = 3, tr = 1, bl = 2, br = 1 }

-- Search catalog: each plug maps to its tile id, category id, and searchable keywords
local search_plugs = {
    {
        id = "plug-desktop",
        cat = "cat-personal",
        keywords = "desktop appearance style theme light dark accent color blue purple pink red orange yellow green graphite wallpaper dock panel pelipper wingull intellihide autohide multitasking hot corner workspace"
    },
    {
        id = "plug-notifications",
        cat = "cat-personal",
        keywords = "notifications alerts banners dnd do not disturb bell quiet test notify"
    },
    {
        id = "plug-applications",
        cat = "cat-personal",
        keywords = "applications apps bundles default terminal code files permissions capability sandbox security installed"
    },
    {
        id = "plug-displays",
        cat = "cat-hardware",
        keywords = "displays monitor screen resolution retina scale scaling hidpi 100 125 150 200 night light warmth color temperature redshift"
    },
    {
        id = "plug-keyboard",
        cat = "cat-hardware",
        keywords = "keyboard typing repeat delay speed shortcut shortcuts hotkeys super alt tab bindings"
    },
    {
        id = "plug-mouse",
        cat = "cat-hardware",
        keywords = "mouse touchpad pointer cursor speed click double-click primary left right natural scrolling"
    },
    {
        id = "plug-network",
        cat = "cat-system",
        keywords = "network ethernet wired virtio ip ipv4 gateway dns tcp netqueue tls internet"
    },
    {
        id = "plug-datetime",
        cat = "cat-system",
        keywords = "date time clock 24h 12h hour calendar weekday panel top bar format"
    },
    {
        id = "plug-system",
        cat = "cat-system",
        keywords = "system about groudon rayquaza os version hardware cpu cores processor ram memory storage gfs disk onboarding welcome monitor"
    }
}

-- Known metadata for built-in system .app bundles (capability transparency inspector)
local known_apps = {
    ["Settings.app"]    = { icon = "preferences-system",       runtime = "Isolated Kahlua", perms = "system_settings, storage_folder", elevated = true },
    ["Files.app"]       = { icon = "system-file-manager",      runtime = "Isolated Kahlua", perms = "storage_folder, system_settings", elevated = true },
    ["Terminal.app"]    = { icon = "utilities-terminal",       runtime = "Native GEX",      perms = "console_stream",                  elevated = true },
    ["Code.app"]        = { icon = "accessories-text-editor",  runtime = "Native GEX",      perms = "storage_folder",                  elevated = true },
    ["Onboarding.app"]  = { icon = "system-software-install",  runtime = "Isolated Kahlua", perms = "system_settings",                 elevated = true },
    ["Showcase.app"]    = { icon = "applications-development", runtime = "Isolated Kahlua", perms = "Sandboxed — Zero Extra Grants",   elevated = false },
    ["Calculator.app"]  = { icon = "accessories-calculator",   runtime = "Isolated Kahlua", perms = "Sandboxed — Zero Extra Grants",   elevated = false },
    ["Monitor.app"]     = { icon = "utilities-system-monitor", runtime = "Isolated Kahlua", perms = "system_settings, storage_folder", elevated = true },
    ["ImageViewer.app"] = { icon = "multimedia-photo-viewer",  runtime = "Isolated Kahlua", perms = "storage_folder",                  elevated = true }
}

local default_app_order = {
    "Terminal.app",
    "Code.app",
    "Files.app",
    "Settings.app",
    "Showcase.app",
    "Onboarding.app",
    "Calculator.app",
    "Monitor.app",
    "ImageViewer.app"
}

local GFS_TOTAL_BYTES = 4096 * 4096

local function format_bytes(bytes)
    if bytes == nil or bytes <= 0 then
        return "0 B"
    end
    if bytes >= 1048576 then
        local mib = math.floor(bytes / 1048576)
        local tenths = math.floor(((bytes - (mib * 1048576)) * 10) / 1048576)
        return tostring(mib) .. "." .. tostring(tenths) .. " MiB"
    elseif bytes >= 1024 then
        return tostring(math.floor(bytes / 1024)) .. " KiB"
    end
    return tostring(bytes) .. " B"
end

local function trim_lower(s)
    if s == nil then
        return ""
    end
    local n = string.len(s)
    local a = 1
    while a <= n and string.sub(s, a, a) == " " do
        a = a + 1
    end
    local b = n
    while b >= a and string.sub(s, b, b) == " " do
        b = b - 1
    end
    if a > b then
        return ""
    end
    return string.lower(string.sub(s, a, b))
end

-- ============================================================================
-- Home Hub Search & Navigation
-- ============================================================================

local function apply_search_filter(query)
    local q = trim_lower(query)
    local cat_hits = {
        ["cat-personal"] = 0,
        ["cat-hardware"] = 0,
        ["cat-system"]   = 0
    }
    local total_hits = 0

    for i = 1, #search_plugs do
        local p = search_plugs[i]
        local matched = (q == "") or (string.find(p.keywords, q) ~= nil)
        if matched then
            ui_remove_class(p.id, "hidden")
            cat_hits[p.cat] = cat_hits[p.cat] + 1
            total_hits = total_hits + 1
        else
            ui_add_class(p.id, "hidden")
        end
    end

    for cat_id, cnt in pairs(cat_hits) do
        if cnt > 0 then
            ui_remove_class(cat_id, "hidden")
        else
            ui_add_class(cat_id, "hidden")
        end
    end

    if total_hits == 0 then
        ui_set_text("search-empty-title", "No settings matching \"" .. query .. "\"")
        ui_remove_class("search-empty", "hidden")
    else
        ui_add_class("search-empty", "hidden")
    end
end

function on_search_input(text)
    if active_page ~= "page-home" then
        on_back_home()
    end
    apply_search_filter(text)
end

local function open_plug(page_id, title)
    active_page = page_id
    ui_set_active("settings-stack", page_id)
    ui_set_text("hdr-title", title)
    ui_remove_class("back-btn", "hidden")
    ui_add_class("settings-search", "hidden")
end

function on_back_home()
    active_page = "page-home"
    ui_set_active("settings-stack", "page-home")
    ui_set_text("hdr-title", "System Settings")
    ui_add_class("back-btn", "hidden")
    ui_remove_class("settings-search", "hidden")
end

-- ============================================================================
-- Applications Plug: Dynamic /apps Scanner & Capability Inspector
-- ============================================================================

local function add_app_row(name, size_bytes, live_scan)
    local meta = known_apps[name]
    local icon_name = "application-x-executable"
    local runtime_lbl = "Isolated Kahlua"
    local perm_lbl = "Sandboxed — Zero Extra Grants"
    local elevated = false

    if meta ~= nil then
        icon_name = meta.icon
        runtime_lbl = meta.runtime
        perm_lbl = meta.perms
        elevated = meta.elevated
    end

    local sub = runtime_lbl
    if live_scan and size_bytes ~= nil and size_bytes > 0 then
        sub = runtime_lbl .. " · " .. format_bytes(size_bytes)
    end

    local row = ui_add("apps-list", { tag = "box", class = "app-row" })
    if row == nil then
        return
    end
    local left = ui_add(row, { tag = "box", class = "app-row-left" })
    if left ~= nil then
        ui_add(left, { tag = "icon", icon = icon_name, size = 24 })
        local info = ui_add(left, { tag = "box", class = "tight" })
        if info ~= nil then
            ui_add(info, { tag = "label", class = "title-4", text = name })
            ui_add(info, { tag = "label", class = "caption", text = sub })
        end
    end
    local badge_cls = "perm-badge-sandbox"
    if elevated then
        badge_cls = "perm-badge-elevated"
    end
    ui_add(row, { tag = "label", class = badge_cls, text = perm_lbl })
end

local function refresh_apps_list()
    ui_clear("apps-list")
    local entries = ui_list_dir("/apps")
    local live_apps = {}
    if entries ~= nil then
        for i = 1, #entries do
            local ent = entries[i]
            if ent ~= nil and ent.is_app then
                table.insert(live_apps, ent)
            end
        end
    end

    if #live_apps > 0 then
        for i = 1, #live_apps do
            add_app_row(tostring(live_apps[i].name), live_apps[i].size or 0, true)
        end
        ui_set_text("apps-count-badge", tostring(#live_apps) .. " apps")
        ui_set_text("apps-source-note", "Scanned live from /apps — least-privilege capability grants per Job")
    else
        for i = 1, #default_app_order do
            add_app_row(default_app_order[i], 0, false)
        end
        ui_set_text("apps-count-badge", tostring(#default_app_order) .. " apps")
        ui_set_text("apps-source-note", "System .app catalog — isolated per-Job handles & explicit app.toml grants")
    end
end

function on_refresh_apps()
    refresh_apps_list()
    ui_show_toast("Refreshed installed .app list")
end

-- ============================================================================
-- System Plug: Live GroudonSysPage + GFS Volume Info
-- ============================================================================

local function refresh_sys_info()
    local info = ui_sys_info()
    if info ~= nil then
        ui_set_text("sys-version", "Groudon OS " .. tostring(info.version) .. " — Rayquaza Desktop")
        ui_set_text("sys-arch", tostring(info.arch))
        local core_word = " CPU cores"
        if info.cores == 1 then
            core_word = " CPU core"
        end
        ui_set_text("sys-cores", tostring(info.cores) .. core_word)
        ui_set_text("sys-ram", tostring(info.ram_mib) .. " MiB RAM")
        ui_set_text("sys-summary", tostring(info.summary))
    end

    local vol = fs_volume_info()
    if vol ~= nil and ((vol.files or 0) > 0 or (vol.dirs or 0) > 0 or (vol.used_bytes or 0) > 0) then
        local used_b = vol.used_bytes or 0
        local f_cnt = vol.files or 0
        local d_cnt = vol.dirs or 0
        local blk_b = vol.block_bytes or 4096
        ui_set_text(
            "sys-storage-text",
            format_bytes(used_b) .. " / " .. format_bytes(GFS_TOTAL_BYTES) .. " (" .. tostring(f_cnt) .. " files, " .. tostring(d_cnt) .. " dirs · " .. tostring(blk_b) .. " B blk)"
        )
        local frac = used_b / GFS_TOTAL_BYTES
        if frac < 0.04 then frac = 0.04 end
        if frac > 1.0 then frac = 1.0 end
        ui_set_value("sys-storage-bar", frac)
    else
        ui_set_text("sys-storage-text", "Groudon HD — 16.0 MiB GFS CoW (4 KiB blocks)")
        ui_set_value("sys-storage-bar", 0.18)
    end
end

-- ============================================================================
-- Plug Open Handlers
-- ============================================================================

function on_open_desktop()       open_plug("page-desktop", "Desktop") end
function on_open_notifications() open_plug("page-notifications", "Notifications") end
function on_open_displays()      open_plug("page-displays", "Displays") end
function on_open_keyboard()      open_plug("page-keyboard", "Keyboard") end
function on_open_mouse()         open_plug("page-mouse", "Mouse & Touchpad") end
function on_open_network()       open_plug("page-network", "Network") end
function on_open_datetime()      open_plug("page-datetime", "Date & Time") end

function on_open_applications()
    refresh_apps_list()
    open_plug("page-applications", "Applications")
end

function on_open_system()
    refresh_sys_info()
    open_plug("page-system", "System")
end

-- ============================================================================
-- Plug 1: Desktop Handlers & Live Appearance Sync Helpers
-- ============================================================================

local function update_wp_status()
    ui_set_text("wp-status", wp_choice .. " · " .. wp_fill_label)
end

local function scale_q16_to_idx(q16)
    if q16 == nil or q16 <= 0 then
        return 0
    end
    if q16 < 73728 then
        return 0
    elseif q16 < 90112 then
        return 1
    elseif q16 < 114688 then
        return 2
    end
    return 3
end

local function apply_theme_ui(t)
    if t ~= 1 then t = 0 end
    current_theme = t
    if t == 1 then
        ui_remove_class("card-light", "style-card-active")
        ui_add_class("card-dark", "style-card-active")
        wp_choice = "Default Night"
        ui_add_class("wp-night", "style-card-active")
        ui_remove_class("wp-day", "style-card-active")
    else
        ui_remove_class("card-dark", "style-card-active")
        ui_add_class("card-light", "style-card-active")
        wp_choice = "Default Day"
        ui_add_class("wp-day", "style-card-active")
        ui_remove_class("wp-night", "style-card-active")
    end
    update_wp_status()
end

local function apply_accent_ui(idx)
    if idx == nil or idx < 0 or idx > 7 then
        idx = 0
    end
    for i = 0, 7 do
        if i == idx then
            ui_add_class("accent-" .. tostring(i), "swatch-active")
            ui_remove_class("accent-dot-" .. tostring(i), "hidden")
        else
            ui_remove_class("accent-" .. tostring(i), "swatch-active")
            ui_add_class("accent-dot-" .. tostring(i), "hidden")
        end
    end
    current_accent = idx
    local name = accent_names[idx + 1] or "Blue"
    ui_set_text("accent-readout", name)
end

local function apply_scale_ui(idx)
    if idx == nil or idx < 0 or idx > 3 then
        idx = 0
    end
    current_scale_idx = idx
    local lbl = scale_labels[idx + 1] or "100% (1.0x)"
    ui_set_value("scale-mode", idx)
    ui_set_text("scale-readout", lbl)
    ui_set_text("disp-monitor-scale", "Scale " .. lbl .. " · Porygon Pure-CSD 12-bit Linear-Light")
end

local function warmth_label(val)
    local kelvin = 5600 - math.floor(val * 32)
    return tostring(val) .. "% (" .. tostring(kelvin) .. " K)"
end

local function apply_night_light_ui(level)
    if level == nil or level < 0 then level = 0 end
    if level > 100 then level = 100 end
    if level > 0 then
        night_light_enabled = true
        night_light_warmth = level
        ui_set_checked("sw-night-light", true)
        local slider_val = level
        if slider_val < 20 then slider_val = 20 end
        ui_set_value("sl-night-warmth", slider_val)
        ui_set_text("night-warmth-val", warmth_label(level))
        ui_set_text("night-light-desc", "Night Light active — warm color temperature applied")
    else
        night_light_enabled = false
        ui_set_checked("sw-night-light", false)
        ui_set_text("night-light-desc", "Shift display colors warmer in Porygon for late-night comfort")
    end
end

local function apply_hot_corners_ui(val)
    local enabled = (val ~= nil and val ~= 0)
    hot_corners_enabled = enabled
    ui_set_checked("sw-hot-corners", enabled)
    if enabled then
        ui_set_text("hc-master-desc", "Hot Corners active — Porygon triggers configured corner actions")
    else
        ui_set_text("hc-master-desc", "Hot Corners disabled")
    end
end

local function apply_dock_intellihide_ui(val)
    local enabled = (val ~= nil and val ~= 0)
    if enabled then
        dock_intellihide = 1
        ui_set_checked("sw-dock-hide", true)
        ui_set_text("dock-hide-desc", "Pelipper glides out of the way when overlapped or maximized")
    else
        dock_intellihide = 0
        ui_set_checked("sw-dock-hide", false)
        ui_set_text("dock-hide-desc", "Pelipper always remains visible along the bottom edge")
    end
end

local function apply_clock_24h_ui(val)
    if val == 0 then
        clock_24h = 0
        ui_set_value("clock-format", 0)
        ui_set_text("clock-format-preview", "12-Hour format (2:30 PM) — synced live with Wingull top bar")
    else
        clock_24h = 1
        ui_set_value("clock-format", 1)
        ui_set_text("clock-format-preview", "24-Hour format (14:30) — synced live with Wingull top bar")
    end
end

local function apply_dnd_ui(val)
    local enabled = (val ~= nil and val ~= 0)
    if enabled then
        dnd_enabled = 1
        ui_set_checked("sw-dnd", true)
        ui_set_text("dnd-desc", "Do Not Disturb active — notification banners silenced in Wingull")
    else
        dnd_enabled = 0
        ui_set_checked("sw-dnd", false)
        ui_set_text("dnd-desc", "Notifications appear as subtle banners and sync with Wingull")
    end
end

local function sync_appearance_from_desktop()
    local info = ui_sys_info()
    if info == nil then
        return
    end
    if info.theme ~= nil then
        apply_theme_ui(info.theme)
    end
    if info.accent ~= nil then
        apply_accent_ui(info.accent)
    end
    if info.scale_q16 ~= nil and info.scale_q16 > 0 then
        apply_scale_ui(scale_q16_to_idx(info.scale_q16))
    end
    if info.night_light ~= nil then
        apply_night_light_ui(info.night_light)
    end
    if info.hot_corners ~= nil then
        apply_hot_corners_ui(info.hot_corners)
    end
    if info.dock_intellihide ~= nil then
        apply_dock_intellihide_ui(info.dock_intellihide)
    end
    if info.clock_24h ~= nil then
        apply_clock_24h_ui(info.clock_24h)
    end
    if info.dnd_enabled ~= nil then
        apply_dnd_ui(info.dnd_enabled)
    end
end

function on_appearance_changed(theme, accent, scale_q16)
    sync_appearance_from_desktop()
end

function on_prefs_changed()
    sync_appearance_from_desktop()
end

function on_desktop_tab(idx)
    local target = desktop_tab_ids[idx + 1] or "dtab-appearance"
    ui_set_active("desktop-stack", target)
end

local function select_theme(t)
    apply_theme_ui(t)
    if current_theme == 1 then
        ui_show_toast("Switched to Dark style")
    else
        ui_show_toast("Switched to Light style")
    end
    ui_set_appearance(current_theme, -1, 0)
end

function on_style_light() select_theme(0) end
function on_style_dark()  select_theme(1) end

local function select_accent(idx)
    apply_accent_ui(idx)
    local name = accent_names[current_accent + 1] or "Blue"
    ui_set_appearance(-1, current_accent, 0)
    ui_show_toast("Accent color: " .. name)
end

function on_accent_0() select_accent(0) end
function on_accent_1() select_accent(1) end
function on_accent_2() select_accent(2) end
function on_accent_3() select_accent(3) end
function on_accent_4() select_accent(4) end
function on_accent_5() select_accent(5) end
function on_accent_6() select_accent(6) end
function on_accent_7() select_accent(7) end

function on_dock_hide_toggle(checked)
    if checked then
        dock_intellihide = 1
        ui_set_text("dock-hide-desc", "Pelipper glides out of the way when overlapped or maximized")
        ui_show_toast("Dock auto-hide enabled")
    else
        dock_intellihide = 0
        ui_set_text("dock-hide-desc", "Pelipper always remains visible along the bottom edge")
        ui_show_toast("Dock always visible")
    end
    ui_set_prefs(-1, -1, dock_intellihide, -1, -1, -1)
end

function on_dock_size_change(val)
    ui_set_text("dock-size-val", tostring(val) .. " pt")
end

function on_dock_ws_toggle(checked)
    if checked then
        ui_set_text("dock-ws-desc", "Multitasking View trigger shown on the left of Pelipper")
    else
        ui_set_text("dock-ws-desc", "Workspace Switcher icon hidden from Pelipper")
    end
end

function on_panel_trans_toggle(checked)
    if checked then
        ui_set_text("panel-trans-desc", "Top bar stays translucent over wallpaper and darkens when maximized")
    else
        ui_set_text("panel-trans-desc", "Wingull top bar uses solid dark background at all times")
    end
end

function on_hot_corners_toggle(checked)
    hot_corners_enabled = checked
    if checked then
        ui_set_prefs(-1, 1, -1, -1, -1, -1)
        ui_set_text("hc-master-desc", "Hot Corners active — Porygon triggers configured corner actions")
        ui_show_toast("Hot Corners enabled")
    else
        ui_set_prefs(-1, 0, -1, -1, -1, -1)
        ui_set_text("hc-master-desc", "Hot Corners disabled")
        ui_show_toast("Hot Corners disabled")
    end
end

local function cycle_corner(key, btn_id, prefix)
    local next_idx = corner_state[key] + 1
    if next_idx > #corner_actions then
        next_idx = 1
    end
    corner_state[key] = next_idx
    local action = corner_actions[next_idx]
    ui_set_text(btn_id, prefix .. ": " .. action)
    if (not hot_corners_enabled) and next_idx ~= 1 then
        hot_corners_enabled = true
        ui_set_checked("sw-hot-corners", true)
        ui_set_text("hc-master-desc", "Hot Corners active — Porygon triggers configured corner actions")
        ui_set_prefs(-1, 1, -1, -1, -1, -1)
    end
    ui_show_toast(prefix .. " set to " .. action)
end

function on_hc_tl() cycle_corner("tl", "hc-tl", "Top-Left") end
function on_hc_tr() cycle_corner("tr", "hc-tr", "Top-Right") end
function on_hc_bl() cycle_corner("bl", "hc-bl", "Bottom-Left") end
function on_hc_br() cycle_corner("br", "hc-br", "Bottom-Right") end

function on_wp_day()
    select_theme(0)
end

function on_wp_night()
    select_theme(1)
end

function on_wp_fill_change(idx)
    if idx == 1 then
        wp_fill_label = "Centered at native resolution"
    else
        wp_fill_label = "Zoom to fill display"
    end
    update_wp_status()
end

-- ============================================================================
-- Plug 2: Displays Handlers
-- ============================================================================

function on_scale_change(idx)
    apply_scale_ui(idx)
    local q16 = scale_values[current_scale_idx + 1] or 65536
    local lbl = scale_labels[current_scale_idx + 1] or "100% (1.0x)"
    ui_set_appearance(-1, -1, q16)
    ui_show_toast("Display scale set to " .. lbl)
end

function on_night_light_toggle(checked)
    night_light_enabled = checked
    if checked then
        ui_set_prefs(night_light_warmth, -1, -1, -1, -1, -1)
        ui_set_text("night-light-desc", "Night Light active — warm color temperature applied")
        ui_show_toast("Night Light enabled (" .. warmth_label(night_light_warmth) .. ")")
    else
        ui_set_prefs(0, -1, -1, -1, -1, -1)
        ui_set_text("night-light-desc", "Shift display colors warmer in Porygon for late-night comfort")
        ui_show_toast("Night Light disabled")
    end
end

function on_night_warmth_change(val)
    night_light_warmth = val
    ui_set_text("night-warmth-val", warmth_label(val))
    if night_light_enabled then
        ui_set_prefs(night_light_warmth, -1, -1, -1, -1, -1)
    end
end

-- ============================================================================
-- Plug 3: Keyboard Handlers (Local Session Preview)
-- ============================================================================

function on_key_repeat_toggle(checked)
    ui_set_disabled("sl-repeat-delay", not checked)
    ui_set_disabled("sl-repeat-speed", not checked)
    if checked then
        ui_set_text("kb-repeat-desc", "Repeat characters while a key is held down (session preview)")
    else
        ui_set_text("kb-repeat-desc", "Key repeat disabled (session preview)")
    end
end

function on_repeat_delay_change(val)
    ui_set_text("repeat-delay-val", tostring(val) .. " ms")
end

function on_repeat_speed_change(val)
    ui_set_text("repeat-speed-val", tostring(val) .. " chars/s")
end

-- ============================================================================
-- Plug 4: Mouse & Touchpad Handlers (Local Session Preview)
-- ============================================================================

function on_mouse_primary_change(idx)
    if idx == 1 then
        ui_set_text("mouse-primary-desc", "Right button selects and activates items (session preview)")
    else
        ui_set_text("mouse-primary-desc", "Left button selects and activates items (session preview)")
    end
end

function on_pointer_speed_change(val)
    local tag = ""
    if val <= 3 then
        tag = " (Slow)"
    elseif val >= 8 then
        tag = " (Fast)"
    elseif val == 5 then
        tag = " (Default)"
    end
    ui_set_text("pointer-speed-val", tostring(val) .. " / 10" .. tag)
end

function on_dblclick_change(val)
    ui_set_text("dblclick-speed-val", tostring(val) .. " ms")
end

function on_natural_scroll_toggle(checked)
    if checked then
        ui_set_text("natural-scroll-desc", "Content moves in the direction of finger or wheel motion (session preview)")
    else
        ui_set_text("natural-scroll-desc", "Traditional wheel direction (session preview)")
    end
end

-- ============================================================================
-- Plug 5: Notifications Handlers
-- ============================================================================

function on_dnd_toggle(checked)
    if checked then
        dnd_enabled = 1
        ui_set_text("dnd-desc", "Do Not Disturb active — notification banners silenced in Wingull")
        ui_show_toast("Do Not Disturb enabled")
    else
        dnd_enabled = 0
        ui_set_text("dnd-desc", "Notifications appear as subtle banners and sync with Wingull")
        ui_show_toast("Do Not Disturb disabled")
    end
    ui_set_prefs(-1, -1, -1, -1, -1, dnd_enabled)
end

function on_test_notify()
    ui_notify("System Settings", "Notifications are working cleanly.", "notification-symbolic", 0)
    ui_show_toast("Test notification sent to Wingull")
end

function on_app_notif_toggle(checked)
    -- Per-application alert filter is session-local (no fake IPC toast)
end

-- ============================================================================
-- Plug 8: Date & Time Handlers
-- ============================================================================

function on_clock_format_change(idx)
    if idx == 0 then
        clock_24h = 0
        ui_set_text("clock-format-preview", "12-Hour format (2:30 PM) — synced live with Wingull top bar")
        ui_show_toast("Clock set to 12-Hour format")
    else
        clock_24h = 1
        ui_set_text("clock-format-preview", "24-Hour format (14:30) — synced live with Wingull top bar")
        ui_show_toast("Clock set to 24-Hour format")
    end
    ui_set_prefs(-1, -1, -1, -1, clock_24h, -1)
end

function on_show_date_toggle(checked)
    if checked then
        ui_set_text("show-date-desc", "Display month and day next to the top bar clock")
    else
        ui_set_text("show-date-desc", "Date hidden in Wingull top bar")
    end
end

function on_show_weekday_toggle(checked)
    if checked then
        ui_set_text("show-weekday-desc", "Include weekday abbreviation in the Wingull date label")
    else
        ui_set_text("show-weekday-desc", "Weekday omitted from the Wingull date label")
    end
end

-- ============================================================================
-- Plug 9: System Action Handlers
-- ============================================================================

function on_run_onboarding()
    ui_set_prefs(-1, -1, -1, 0, -1, -1)
    ui_launch_app("/apps/Onboarding.app")
    ui_show_toast("Launching Welcome Onboarding…")
end

function on_open_monitor()
    ui_launch_app("/apps/Monitor.app")
    ui_show_toast("Launching System Monitor…")
end

-- ============================================================================
-- Window Keyboard Shortcut: Escape returns to All Settings
-- ============================================================================

function on_key(key, mods)
    if key == "escape" and active_page ~= "page-home" then
        on_back_home()
    end
end

-- Initialize live desktop appearance state and dynamic views on startup
sync_appearance_from_desktop()
refresh_sys_info()
refresh_apps_list()
