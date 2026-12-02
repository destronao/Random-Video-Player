-- random_video_player.lua
-- OBS Lua script to play random videos from a folder in a Media Source (ffmpeg_source).
--
-- Copyright (C) 2025  Destronao
--
-- This program is free software: you can redistribute it and/or modify
-- it under the terms of the GNU General Public License as published by
-- the Free Software Foundation, either version 3 of the License, or
-- (at your option) any later version.
--
-- This program is distributed in the hope that it will be useful,
-- but WITHOUT ANY WARRANTY; without even the implied warranty of
-- MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
-- GNU General Public License for more details.
--
-- You should have received a copy of the GNU General Public License
-- along with this program.  If not, see <https://www.gnu.org/licenses/>.

-- Reproduce un vídeo aleatorio de una carpeta en una Media Source (ffmpeg_source).
-- • Nuevo al mostrarse (opcional) • Encadenar al finalizar (opcional)
-- • Arranque fiable: STOP -> UPDATE -> PLAY diferido (sin obs_source_addref)
-- • Compatible con grupos/escenas anidadas
-- Requiere OBS 28+

local obs = obslua

-- ===== Config UI =====
local source_name = ""
local folder_path = ""
local include_subfolders = false

local pick_on_show     = true   -- elegir aleatorio al hacerse visible
local auto_next_on_end = false  -- encadenar al finalizar
local delay_ms_show    = 300    -- retardo al mostrar (evita negro)
local delay_ms_end     = 120    -- retardo tras finalizar antes de cambiar
local start_delay_ms   = 120    -- retardo para el PLAY diferido tras update

-- Extensiones válidas
local extensions = {".mp4",".mov",".mkv",".webm",".m4v"}

-- ===== Estado =====
local is_windows = (package.config:sub(1,1) == "\\")
local SEP = is_windows and "\\" or "/"
local is_visible = false
local last_path = nil

-- anti-reentrancia corta
local changing = false
local show_pending = false
local end_pending  = false

-- ===== Util =====
local function log(msg) obs.script_log(obs.LOG_INFO, "[rvp] "..tostring(msg)) end

local function has_valid_ext(path)
    if not path or path == "" then return false end
    local lower = path:lower()
    for _, ext in ipairs(extensions) do
        if lower:sub(-#ext) == ext then return true end
    end
    return false
end

local function list_files(dir, recurse)
    local files = {}
    if not dir or dir == "" then return files end

    -- OBS reads Windows filenames as Unicode and exposes them to Lua in UTF-8.
    -- Do not use shell output: its code page may not match OBS's encoding.
    local pending = {{path = dir, depth = 0}}
    local max_depth = 64 -- Bound traversal if a symlink or junction points back up.
    local depth_limit_reached = false

    while #pending > 0 do
        local current = table.remove(pending)
        local handle = obs.os_opendir(current.path)
        if handle then
            local prefix = current.path
            local last = prefix:sub(-1)
            if last ~= "/" and last ~= SEP then prefix = prefix .. SEP end

            while true do
                local entry = obs.os_readdir(handle)
                if not entry then break end
                local name = entry.d_name
                if name and name ~= "" and name ~= "." and name ~= ".." then
                    local path = prefix .. name
                    if entry.directory then
                        if recurse then
                            if current.depth < max_depth then
                                pending[#pending + 1] = {path = path, depth = current.depth + 1}
                            else
                                depth_limit_reached = true
                            end
                        end
                    elseif has_valid_ext(path) then
                        files[#files + 1] = path
                    end
                end
            end
            obs.os_closedir(handle)
        elseif current.depth == 0 then
            log("No se pudo abrir la carpeta de vídeos: " .. current.path)
        end
    end

    if depth_limit_reached then log("Se alcanzó el límite de profundidad al buscar vídeos.") end
    return files
end

local function pick_random_excluding(items, exclude_path)
    local n = #items
    if n == 0 then return nil end
    if n == 1 then return items[1] end
    math.randomseed(os.time() + tonumber(string.sub(tostring({}),8)))
    for _=1,8 do
        local pick = items[math.random(1, n)]
        if pick ~= exclude_path then return pick end
    end
    return items[math.random(1, n)]
end

local function get_media_source()
    if source_name == "" then return nil end
    return obs.obs_get_source_by_name(source_name)
end

-- ===== Arranque diferido tras UPDATE (estable, sin addref) =====
local function delayed_start_play()
    -- cancelamos el propio timer si estaba programado
    obs.timer_remove(delayed_start_play)

    local src = get_media_source()
    if not src then return end
    -- PLAY explícito (más fiable que restart inmediato tras update)
    obs.obs_source_media_play_pause(src, false) -- false = PLAY
    obs.obs_source_release(src)
end

-- ===== Core =====
local function set_media_file(src, path)
    if not src or not path then return end
    changing = true

    -- 1) STOP para evitar estados “raros”
    obs.obs_source_media_stop(src)

    -- 2) UPDATE del archivo + flags
    local settings = obs.obs_source_get_settings(src)
    obs.obs_data_set_bool(settings, "is_local_file", true)
    obs.obs_data_set_bool(settings, "looping", false)
    obs.obs_data_set_bool(settings, "restart_on_activate", false)
    obs.obs_data_set_bool(settings, "close_when_inactive", true)
    obs.obs_data_set_string(settings, "local_file", path)
    obs.obs_source_update(src, settings)
    obs.obs_data_release(settings)

    last_path = path

    -- 3) PLAY diferido (da tiempo a ffmpeg a abrir el archivo)
    obs.timer_add(delayed_start_play, start_delay_ms)

    -- liberar antirreentrancia un poco después
    local function clear_flag()
        obs.timer_remove(clear_flag)
        changing = false
    end
    obs.timer_add(clear_flag, start_delay_ms + 100)
end

local function choose_and_set()
    if changing then return end
    if source_name == "" or folder_path == "" then return end
    local src = get_media_source(); if not src then return end
    if obs.obs_source_get_id(src) ~= "ffmpeg_source" then obs.obs_source_release(src); return end

    local items = list_files(folder_path, include_subfolders)
    if #items == 0 then obs.obs_source_release(src); return end

    local pick = pick_random_excluding(items, last_path)
    set_media_file(src, pick)
    obs.obs_source_release(src)
end

-- ===== Visibilidad (source_show/hide) =====
local function on_timer_show()
    show_pending = false
    obs.timer_remove(on_timer_show)
    if not is_visible then return end

    if pick_on_show then
        -- Elegir NUEVO y arrancar
        choose_and_set()
    else
        -- No cambiamos de archivo: reiniciar el actual (STOP -> UPDATE flags -> PLAY diferido)
        local src = get_media_source()
        if src then
            obs.obs_source_media_stop(src)
            local st = obs.obs_source_get_settings(src)
            obs.obs_data_set_bool(st, "looping", false)
            obs.obs_data_set_bool(st, "restart_on_activate", false)
            obs.obs_data_set_bool(st, "close_when_inactive", true)
            -- sin cambiar local_file: usamos el actual
            obs.obs_source_update(src, st)
            obs.obs_data_release(st)
            obs.obs_source_release(src)

            obs.timer_add(delayed_start_play, start_delay_ms)
        end
    end
end

local function handle_source_show(calldata)
    local shown = obs.calldata_source(calldata, "source")
    if not shown then return end
    local name = obs.obs_source_get_name(shown)
    if name ~= source_name then return end
    is_visible = true
    if not show_pending then
        show_pending = true
        obs.timer_add(on_timer_show, delay_ms_show)
    end
end

local function handle_source_hide(calldata)
    local hidden = obs.calldata_source(calldata, "source")
    if not hidden then return end
    local name = obs.obs_source_get_name(hidden)
    if name ~= source_name then return end
    is_visible = false
    -- parar para que no siga “debajo”
    local src = get_media_source()
    if src then obs.obs_source_media_stop(src); obs.obs_source_release(src) end
end

-- ===== Visibilidad recursiva en escena actual (grupos/escenas) =====
local function scene_has_visible_target(scene, target_name, parent_visible)
    local items = obs.obs_scene_enum_items(scene)
    local found = false
    for _, item in ipairs(items) do
        local child_src = obs.obs_sceneitem_get_source(item)
        if child_src then
            local this_visible = parent_visible and obs.obs_sceneitem_visible(item)
            if obs.obs_source_get_name(child_src) == target_name and this_visible then
                found = true
            else
                local child_id = obs.obs_source_get_id(child_src)
                if child_id == "group" or child_id == "scene" then
                    local sub_scene = obs.obs_scene_from_source(child_src)
                    if sub_scene ~= nil then
                        if scene_has_visible_target(sub_scene, target_name, this_visible) then
                            found = true
                        end
                    end
                end
            end
        end
    end
    obs.sceneitem_list_release(items)
    return found
end

local function is_target_visible_in_current_scene()
    if source_name == "" then return false end
    local cur_scene_src = obs.obs_frontend_get_current_scene()
    if cur_scene_src == nil then return false end
    local cur_scene = obs.obs_scene_from_source(cur_scene_src)
    if cur_scene == nil then
        obs.obs_source_release(cur_scene_src)
        return false
    end
    local visible_here = scene_has_visible_target(cur_scene, source_name, true)
    obs.obs_source_release(cur_scene_src)
    return visible_here
end

local function schedule_show_if_visible()
    if not pick_on_show then return end
    if is_target_visible_in_current_scene() then
        is_visible = true
        if not show_pending then
            show_pending = true
            obs.timer_add(on_timer_show, delay_ms_show)
        end
    end
end

local function on_frontend_event(event)
    if event == obs.OBS_FRONTEND_EVENT_SCENE_CHANGED
        or event == obs.OBS_FRONTEND_EVENT_TRANSITION_STOPPED
        or event == obs.OBS_FRONTEND_EVENT_FINISHED_LOADING then
        schedule_show_if_visible()
    end
end

-- ===== Fin de vídeo (auto-next) =====
local function on_timer_end()
    end_pending = false
    obs.timer_remove(on_timer_end)
    if not is_visible then return end
    if auto_next_on_end then
        choose_and_set()
    end
end

local function on_media_ended(cd)
    if changing then return end
    if not auto_next_on_end then return end
    if not is_visible then return end
    if not end_pending then
        end_pending = true
        obs.timer_add(on_timer_end, delay_ms_end)
    end
end

local function connect_media_signals()
    local src = get_media_source()
    if not src then return end
    if obs.obs_source_get_id(src) ~= "ffmpeg_source" then obs.obs_source_release(src); return end
    local sh = obs.obs_source_get_signal_handler(src)
    obs.signal_handler_connect(sh, "media_ended", on_media_ended)
    obs.obs_source_release(src)
end

-- ===== UI =====
function script_description()
    return "Vídeo aleatorio desde carpeta en una Media Source.\n" ..
           "• Nuevo al mostrarse (opcional) • Encadenar al finalizar (opcional)\n" ..
           "• Arranque estable con STOP->UPDATE->PLAY diferido.\n" ..
           "Media Source: Loop OFF, Reiniciar al activar OFF, Cerrar al no estar activa ON."
end

function script_properties()
    local props = obs.obs_properties_create()

    local p_source = obs.obs_properties_add_list(
        props, "source_name", "Media Source objetivo",
        obs.OBS_COMBO_TYPE_EDITABLE, obs.OBS_COMBO_FORMAT_STRING
    )
    local sources = obs.obs_enum_sources()
    if sources then
        for _, s in ipairs(sources) do
            if obs.obs_source_get_id(s) == "ffmpeg_source" then
                local nm = obs.obs_source_get_name(s)
                obs.obs_property_list_add_string(p_source, nm, nm)
            end
        end
        obs.source_list_release(sources)
    end

    obs.obs_properties_add_path(props, "folder_path", "Carpeta de vídeos",
        obs.OBS_PATH_DIRECTORY, "", nil)
    obs.obs_properties_add_bool(props, "include_subfolders", "Incluir subcarpetas")

    obs.obs_properties_add_bool(props, "pick_on_show",     "Elegir al mostrar la fuente")
    obs.obs_properties_add_bool(props, "auto_next_on_end", "Reemplazar al finalizar (encadenar)")
    obs.obs_properties_add_int(props,  "delay_ms_show",    "Delay (ms) al mostrar",     0, 2000, 10)
    obs.obs_properties_add_int(props,  "delay_ms_end",     "Delay (ms) tras finalizar", 0, 2000, 10)
    obs.obs_properties_add_int(props,  "start_delay_ms",   "Delay (ms) de arranque",    0, 500,  10)

    local function on_click_refresh(props, p)
        choose_and_set(); return true
    end
    obs.obs_properties_add_button(props, "refresh_now", "Elegir aleatorio ahora", on_click_refresh)

    return props
end

function script_update(settings)
    source_name        = obs.obs_data_get_string(settings, "source_name")
    folder_path        = obs.obs_data_get_string(settings, "folder_path")
    include_subfolders = obs.obs_data_get_bool(settings,  "include_subfolders")

    pick_on_show       = obs.obs_data_get_bool(settings,  "pick_on_show")
    auto_next_on_end   = obs.obs_data_get_bool(settings,  "auto_next_on_end")
    delay_ms_show      = obs.obs_data_get_int(settings,   "delay_ms_show")
    delay_ms_end       = obs.obs_data_get_int(settings,   "delay_ms_end")
    start_delay_ms     = obs.obs_data_get_int(settings,   "start_delay_ms")

    connect_media_signals()
    schedule_show_if_visible()
end

function script_load(settings)
    -- Señales de fuente (show/hide)
    local h = obs.obs_get_signal_handler()
    obs.signal_handler_connect(h, "source_show", handle_source_show)
    obs.signal_handler_connect(h, "source_hide", handle_source_hide)

    -- Señales de media (fin)
    connect_media_signals()

    -- Callbacks de frontend (cambio de escena / transiciones / carga)
    obs.obs_frontend_add_event_callback(on_frontend_event)

    -- Si ya está visible al cargar
    schedule_show_if_visible()
end
