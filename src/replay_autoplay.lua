local obs         = obslua

-- 例: "C:\\Program Files\\VideoLAN\\VLC\\vlc.exe" --play-and-exit "{file}"
local custom_cmd  = ""
local EMPTY       = ""
local LAUNCHMODE  = {
    DEFAULT = "system",
    CUSTOM = "custom",
}
local launch_mode = LAUNCHMODE.DEFAULT

local function str_is_empty(target)
    if target == nil then
        return true
    end

    return target == EMPTY
end

local function str_is_not_empty(target)
    return not str_is_empty(target)
end

local function shell_quote(path)
    path = tostring(path or EMPTY)
    return '"' .. path .. '"'
end

local function open_with_system_default(file_path)
    local correct_file_path = shell_quote(file_path)
    os.execute('start "" ' .. correct_file_path)
end

local function create_powershell_cmd(exe, file_path)
    local cmd = 'powershell -NoProfile -Command "Start-Process -FilePath \'' .. exe .. '\' -ArgumentList @({file})"'
    return cmd:gsub("{file}", file_path)
end

local function create_cmd_cmd(exe, file_path)
    local cmd = 'cmd /C start "" ' .. exe .. ' "{file}"'
    return cmd:gsub("{file}", file_path)
end

local function open_with_custom_cmd(file_path)
    local cmd = tostring(custom_cmd or EMPTY)
    if str_is_empty(cmd) then
        open_with_system_default(file_path)
    end

    cmd = create_cmd_cmd(cmd, file_path)
    obs.script_log(obs.LOG_INFO, "カスタムコマンド：" .. cmd)
    local suc, exitcode, code = os.execute(cmd)
    if suc then
        code = code or 0
        obs.script_log(obs.LOG_DEBUG, "コマンド成功。終了コード：" .. code)
    else
        obs.script_log(obs.LOG_ERROR, "コマンド実行失敗。理由：", exitcode)
    end
end

local function launch_file(file_path)
    if str_is_empty(file_path) then
        obs.script_log(obs.LOG_DEBUG, "empty path")
        return
    end

    if launch_mode == LAUNCHMODE.CUSTOM then
        open_with_custom_cmd(file_path)
    else
        open_with_system_default(file_path)
    end
end

-- === スクリプト設定UI ===
function script_description()
    return [[
リプレイバッファ保存直後に動画を外部アプリで開きます。

• 既定アプリ … OSの関連付けで開く
• カスタム … コマンド欄に {file} を含む起動コマンドを記述

例:
  Windows:  C:/aviutl/aviutl.exe {file}
]]
end

-- スクリプトが読み込まれたとき
function script_load(settings)
    obs.script_log(obs.LOG_INFO, "スクリプト読み込み完了")
    obs.obs_frontend_add_event_callback(on_event)
end

function on_event(ev)
    if ev == obs.OBS_FRONTEND_EVENT_REPLAY_BUFFER_SAVED then
        local last = obs.obs_frontend_get_last_replay()
        if str_is_not_empty(last) then
            obs.script_log(obs.LOG_INFO, "[open last reply] last replay: " .. last)
            launch_file(last)
        else
            obs.script_log(obs.LOG_INFO, "last replay not found")
        end
    end
end

function script_properties()
    local props = obs.obs_properties_create()

    local p_list = obs.obs_properties_add_list(
        props, "launch_mode", "起動方法",
        obs.OBS_COMBO_TYPE_LIST, obs.OBS_COMBO_FORMAT_STRING
    )
    obs.obs_property_list_add_string(p_list, "既定アプリで開く", LAUNCHMODE.DEFAULT)
    obs.obs_property_list_add_string(p_list, "カスタムコマンド", LAUNCHMODE.CUSTOM)

    obs.obs_properties_add_text(props, "custom_cmd", "カスタムコマンド（{file} 必須）", obs.OBS_TEXT_DEFAULT)

    return props
end

function script_update(settings)
    launch_mode = obs.obs_data_get_string(settings, "launch_mode")
    custom_cmd  = obs.obs_data_get_string(settings, "custom_cmd")
end
