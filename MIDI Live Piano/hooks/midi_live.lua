local event_file_path = ModPath .. "midi_events.txt"

local POLL_INTERVAL = 0.03
local MAX_CHANNELS = 32

local midi_live_state = {
    offset = 0,
    pending = "",
    note_to_channel = {},
    channel_to_note = {},
    last_poll_t = 0,
    piano = nil,
    update_callback_seen = false
}

local black_notes = {
    [22] = true, [25] = true, [27] = true, [30] = true, [32] = true,
    [34] = true, [37] = true, [39] = true, [42] = true, [44] = true,
    [46] = true, [49] = true, [51] = true, [54] = true, [56] = true,
    [58] = true, [61] = true, [63] = true, [66] = true, [68] = true,
    [70] = true, [73] = true, [75] = true, [78] = true, [80] = true,
    [82] = true, [85] = true, [87] = true, [90] = true, [92] = true,
    [94] = true, [97] = true, [99] = true, [102] = true, [104] = true,
    [106] = true
}

local midi_to_piano = {}
local current_black = 0
local current_white = 0

for note = 21, 128 do
    if black_notes[note] then
        current_black = current_black + 1
        if current_black < 37 then
            midi_to_piano[note] = {
                "b_" .. string.format("%02d", current_black),
                "key_anim_black_" .. tostring(current_black)
            }
        end
    else
        current_white = current_white + 1
        if current_white < 53 then
            midi_to_piano[note] = {
                "a_" .. string.format("%02d", current_white),
                "key_anim_white_" .. tostring(current_white)
            }
        end
    end
end

local function release_note(note)
    local channel = midi_live_state.note_to_channel[note]

    if channel then
        midi_live_state.note_to_channel[note] = nil
        midi_live_state.channel_to_note[channel] = nil
    end
end

local TEST_SEQUENCE = "play_key_white_26"

local function play_midi_note(self, note, channel)
    if not self._unit or not alive(self._unit) then
        return
    end

    local damage = self._unit:damage()
    if not damage then
        log("[MIDI Live Piano] Piano damage extension is unavailable.")
        return
    end

    damage:run_sequence_simple(TEST_SEQUENCE)
    log("[MIDI Live Piano] Triggered test sequence: " .. TEST_SEQUENCE)
end

local function handle_midi_event(self, line)
    line = line:gsub("%s+$", "")

    local note, velocity = line:match("^N,(%d+),(%d+)$")

    if note then
        note = tonumber(note)
        velocity = tonumber(velocity)

        if note < 21 or note > 128 then
            return
        end

        release_note(note)

        local channel
        for i = 1, MAX_CHANNELS do
            if not midi_live_state.channel_to_note[i] then
                channel = i
                break
            end
        end

        if not channel then
            log("[MIDI Live Piano] No free sound channel.")
            return
        end

        midi_live_state.note_to_channel[note] = channel
        midi_live_state.channel_to_note[channel] = note

        log("[MIDI Live Piano] Playing note: " .. tostring(note))
        play_midi_note(self, note, channel)
        return
    end

    local released_note = line:match("^F,(%d+)$")
    if released_note then
        release_note(tonumber(released_note))
    end
end

local function poll_midi_events(self)
    local file = io.open(event_file_path, "rb")
    if not file then
        return
    end

    local file_size = file:seek("end")
    if not file_size then
        file:close()
        return
    end

    if file_size < midi_live_state.offset then
        midi_live_state.offset = 0
        midi_live_state.pending = ""
    end

    file:seek("set", midi_live_state.offset)

    local data = file:read("*a") or ""
    midi_live_state.offset = file:seek() or midi_live_state.offset
    file:close()

    if data == "" then
        return
    end

    log("[MIDI Live Piano] Read MIDI data, bytes: " .. tostring(#data))

    local combined = midi_live_state.pending .. data
    local last_newline = combined:match(".*()\n")

    if not last_newline then
        midi_live_state.pending = combined
        return
    end

    local complete_data = combined:sub(1, last_newline - 1)
    midi_live_state.pending = combined:sub(last_newline + 1)

    for line in complete_data:gmatch("[^\n]+") do
        handle_midi_event(self, line)
    end
end

local original_init = UnoPianoBase.init

function UnoPianoBase:init(unit, ...)
    original_init(self, unit, ...)
    self._unit = unit

    if not self.is_slave then
        midi_live_state.piano = self
    end
end

Hooks:Add("GameSetupUpdate", "MIDI_Live_Piano_Poll_Events", function(t, dt)
    local piano = midi_live_state.piano

    if not piano or piano.is_slave then
        return
    end

    if not piano._unit or not alive(piano._unit) then
        midi_live_state.piano = nil
        return
    end

    if not midi_live_state.update_callback_seen then
        midi_live_state.update_callback_seen = true
        log("[MIDI Live Piano] GameSetupUpdate callback is running.")
    end

    if not t or t < midi_live_state.last_poll_t then
        return
    end

    midi_live_state.last_poll_t = t + POLL_INTERVAL
    poll_midi_events(piano)
end)
