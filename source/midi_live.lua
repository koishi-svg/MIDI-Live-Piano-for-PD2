local event_file_path = ModPath .. "midi_events.txt"

local POLL_INTERVAL = 0.03
local FIRST_MIDI_NOTE = 21
local LAST_MIDI_NOTE = 108

local midi_live_state = {
    offset = 0,
    pending = "",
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

local midi_to_sequence = {}
local current_black = 0
local current_white = 0

for note = FIRST_MIDI_NOTE, LAST_MIDI_NOTE do
    if black_notes[note] then
        current_black = current_black + 1
        midi_to_sequence[note] = "play_key_black_" .. current_black
    else
        current_white = current_white + 1
        midi_to_sequence[note] = "play_key_white_" .. current_white
    end
end

local function play_midi_note(self, note)
    local sequence = midi_to_sequence[note]

    if not sequence then
        return false
    end

    if not self._unit or not alive(self._unit) then
        return false
    end

    local damage = self._unit:damage()

    if not damage then
        log("[MIDI Live Piano] Piano damage extension unavailable.")
        return false
    end

    damage:run_sequence_simple(sequence)

    log("[MIDI Live Piano] MIDI " .. tostring(note) .. " -> " .. sequence)

    return true
end

local function midi_note_to_event_id(note)
    if note < FIRST_MIDI_NOTE or note > LAST_MIDI_NOTE then
        return nil
    end

    return note - FIRST_MIDI_NOTE + 1
end

local function send_piano_note_to_peers(self, note)
    if not Network or not Network:is_server() then
        return
    end

    if not managers or not managers.network then
        return
    end

    local session = managers.network:session()

    if not session or not self._unit or not alive(self._unit) then
        return
    end

    local event_id = midi_note_to_event_id(note)

    if not event_id then
        return
    end

    session:send_to_peers_synched(
        "sync_unit_event_id_16",
        self._unit,
        "base",
        event_id
    )
end

local function handle_midi_event(self, line)
    line = line:gsub("%s+$", "")

    local note, velocity = line:match("^N,(%d+),(%d+)$")

    if not note then
        return
    end

    note = tonumber(note)
    velocity = tonumber(velocity)

    if velocity <= 0 or note < FIRST_MIDI_NOTE or note > LAST_MIDI_NOTE then
        return
    end

    if play_midi_note(self, note) then
        send_piano_note_to_peers(self, note)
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

function UnoPianoBase:sync_net_event(event_id, peer)
    if type(event_id) ~= "number" then
        return
    end

    if event_id < 1 or event_id > 88 then
        return
    end

    local note = event_id + 20

    play_midi_note(self, note)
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
    end

    if not t or t < midi_live_state.last_poll_t then
        return
    end

    midi_live_state.last_poll_t = t + POLL_INTERVAL

    poll_midi_events(piano)
end)
