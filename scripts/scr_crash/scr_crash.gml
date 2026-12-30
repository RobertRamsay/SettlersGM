/// scr_crash.gml - catch an unhandled exception, write a report, offer to send it.
///
/// WHY THERE IS NO EMAIL IN HERE
///
/// A shipped game cannot send email. To talk to an SMTP server it would have to
/// carry a username and password, and everything in the executable belongs to
/// whoever downloaded it - the account would be reading other people's mail, or
/// sending spam under Bob's name, within a week of anyone caring to look. There
/// is no version of "embed the credentials but hide them well" that survives an
/// afternoon with a hex editor.
///
/// So the game POSTs the report to CRASH_REPORT_URL and something on the far
/// side does the emailing, where the credentials live on a machine the player
/// does not have. That endpoint can be a form-relay service or three lines of
/// PHP on robertramsay.co.uk - the game does not care which, it just posts.
/// Until the macro is filled in the report is written to disk and nothing is
/// sent, which is a perfectly good state to ship in: the file is beside the
/// saves and a player can attach it to a message.
///
/// AND IT ASKS FIRST
///
/// The report carries a stack trace and the tail of the net log, and the file
/// paths in those contain the player's Windows account name. Sending that
/// without asking is the kind of thing that turns up in a forum thread, so the
/// game asks once, on the next launch, and remembers the answer. A refusal is
/// remembered too - asking again every time is just wearing them down.

#macro CRASH_LOG_PATH     "settlers_crash.txt"
#macro CRASH_INI_SECTION  "crash"

/// Where a report gets posted. EMPTY MEANS NEVER SEND - the report is still
/// written to disk, and the player is not asked anything.
///
/// The body is JSON. With CRASH_REPORT_STYLE "relay" it is
/// { subject, message, access_key }, which is what the form-relay services
/// take: Formspree wants the form's own URL here and no key, Web3Forms wants
/// https://api.web3forms.com/submit and the key from the signup mail in
/// CRASH_REPORT_KEY. With "discord" it is { content } and this is a channel
/// webhook URL - see CRASH_REPORT_STYLE.
///
/// The address the mail goes TO is configured at that service, not here, which
/// is worth the trouble on its own: it can be changed without shipping a build,
/// and it is not sitting in the executable for a scraper to find.
/// THIS URL IS PUBLIC. It is in the executable, and it is in this file, and
/// this file is in a public repository - which is the shorter path of the two,
/// because bots scrape GitHub for exactly this string. GitHub's own secret
/// scanning knows the Discord webhook format and may revoke it on push, which
/// would be it doing the right thing.
///
/// That is survivable, and it is why a webhook is the right tool: the worst
/// anybody can do with it is post into one channel. If that channel starts
/// filling with rubbish, delete the webhook in Discord, make a new one, and
/// change this line. Nothing else is exposed. Do keep it a channel of its own
/// that nothing important lives in.
#macro CRASH_REPORT_URL   "https://discord.com/api/webhooks/1546636690276491414/C3YZs8H_pSG-4Ea5cksoWObdaWkt_YsJBhGRLiyJykgdbKdtr1A72p7mrsY9OeKd1WpW"

/// Only some services want one. Left empty it is left out of the request.
/// This is a submission key, not a password - the worst somebody can do with it
/// is send mail to the address it is already pointed at.
#macro CRASH_REPORT_KEY   ""

/// What shape the far end expects. "relay" is the JSON above; "discord" is a
/// Discord channel webhook, which wants { content } and nothing else.
///
/// A WEBHOOK, NOT AN ACCOUNT. Channel settings -> Integrations -> Webhooks
/// gives a URL that can do exactly one thing: post a message into that one
/// channel. It carries no login, cannot read anything, cannot touch any other
/// channel, and if it ever gets abused it is deleted and reissued. An account
/// token in a shipped game would be the whole account - every server, every DM
/// - in the hands of anyone who opened the exe in a hex editor, and automating
/// a user account is against Discord's rules on top of that.
///
/// What it does cost: the URL is in the executable, so somebody who goes
/// looking can post into that channel. Give it a channel of its own that
/// nothing else uses, and the worst case is noise in a room built for noise.
#macro CRASH_REPORT_STYLE "discord"

/// Discord rejects a message over 2000 characters outright. The report is
/// written most-useful-first - version, exception, stack, then saves, then the
/// net log - so trimming the end loses the least important part.
///
/// 1800 rather than something nearer 2000 because the header, the code fence
/// and the trimmed-here note are all outside this count, and the version
/// string in the header is not a fixed width. Worked out exactly, 1900 leaves
/// seven characters spare, which is the kind of margin that holds until the
/// day the version number gets longer and then silently drops every report.
#macro CRASH_DISCORD_MAX  1800

/// How much of the net log to attach. Enough to see what the session was doing,
/// short enough that nobody has to scroll for the stack trace.
#macro CRASH_LOG_TAIL     40

/// Where the world the crash happened in is written, beside the ordinary saves.
///
/// NOT attached to the report, and it never will be: these run to tens of
/// megabytes, a Discord webhook takes eight, and it is somebody's game rather
/// than a diagnostic to be posted anywhere without being asked. What the report
/// carries is its NAME and size, so it can be asked for - and the file is one
/// the player already has, in the place they keep their saves.
///
/// One file, overwritten each time: a crash that repeats would otherwise fill
/// the disk with the same world over and over.
#macro CRASH_SAVE_PATH    "settlers_crash_save.dat"

/// Set false to stop writing it at all.
#macro CRASH_SAVE_ENABLED true

function crash_init() {
    global.crash_request  = -1;
    global.crash_pending  = "";     /* a report waiting for an answer */
    global.crash_asking   = false;
    global.crash_notice   = "";     /* what to say on screen, if anything */

    /* Frames left on a notice that has served its purpose. A question stays up
       until it is answered; an answer gets a few seconds and then gets out of
       the way. Without this the line sat there for the rest of the session. */
    global.crash_notice_frames = 0;

    /* The buttons of the question on screen: labels, what each does, and
       where each was drawn last frame ([x1, y1, x2, y2]) so it can be
       clicked. The rectangles are filled in by crash_prompt_draw, because
       only the drawing knows how wide the words came out. */
    global.crash_buttons = [];
    global.crash_actions = [];
    global.crash_hits    = [];

    /* The second line of the report sent last (its date and time), quoted
       in the save-link message so the two can be matched up in the channel. */
    global.crash_stamp = "";
    /* Whether the report sent last said a crash save was written for it.
       Only then is the player asked for one - an older crash save on disk
       belongs to a different crash. */
    global.crash_had_save = false;
    /* The save-link post in flight, kept apart from the report's own. */
    global.crash_link_request = -1;

    /* True while the handler is running. Building the report reads files,
       loads every save into a buffer and walks the net log - any of which can
       throw, and a throw from inside the handler re-enters it. That recursion
       does not stop, and a stack overflow reports as an access violation, which
       looks nothing like the bug that started it. */
    global.crash_handling = false;

    exception_unhandled_handler(crash_handler);
}

/// Called by GameMaker when something goes wrong that nothing caught. The game
/// is about to stop, so this does the least it can: build the text, write it,
/// and get out. No network here - a socket call from inside a dying runtime is
/// how a crash report becomes a hang.
function crash_handler(_ex) {
    if (global.crash_handling) {
        /* Something in here threw. Say so and stop, rather than going round
           again on the way to a stack overflow. */
        show_debug_message("crash: the crash handler itself failed");
        return;
    }
    global.crash_handling = true;

    /* The exception message on its own, first and unconditionally. Everything
       below can fail; this cannot, and it is the one line that matters. */
    var _headline = "crash: ";
    if (is_struct(_ex)) {
        _headline += string(_ex.message);
    } else {
        _headline += string(_ex);
    }
    show_debug_message(_headline);

    var _text = _headline;
    try {
        _text = crash_report_text(_ex);
    } catch (_inner) {
        /* A report that could not be built is still worth what was gathered
           before it broke, plus why it broke. */
        _text = _headline + "\n\n(the full report could not be built: "
                + string(_inner.message) + ")";
        show_debug_message("crash: could not build the full report - "
                           + string(_inner.message));
    }

    var _f = file_text_open_write(CRASH_LOG_PATH);
    if (_f >= 0) {
        /* One line at a time: file_text_write_string does not break on the
           newlines already in the text, so the file would be one long line. */
        var _lines = crash_split_lines(_text);
        for (var _i = 0; _i < array_length(_lines); _i++) {
            file_text_write_string(_f, _lines[_i]);
            file_text_writeln(_f);
        }
        file_text_close(_f);
    }

    /* And into the output log, in full.
       Writing the file and then logging only that a file was written is a
       useless pair when the game is running from the IDE: the output window is
       right there, the developer is watching it, and it says nothing about what
       actually happened. The file is for the player's machine; this is for
       Bob's. */
    show_debug_message("=== SettlersGM crash ===");
    var _echo = crash_split_lines(_text);
    for (var _e = 0; _e < array_length(_echo); _e++) {
        show_debug_message(_echo[_e]);
    }
    show_debug_message("=== report also written to " + CRASH_LOG_PATH + " ===");

    global.crash_handling = false;
}

/// Everything worth knowing, in the order somebody reading it wants it.
function crash_report_text(_ex) {
    var _out = "SettlersGM crash report";
    _out += "\n" + date_datetime_string(date_current_datetime());
    _out += "\nversion " + game_version();
    _out += "\n" + os_get_info_line();

    _out += "\n\n--- what went wrong ---";
    if (is_struct(_ex)) {
        _out += "\n" + string(_ex.message);
        if (variable_struct_exists(_ex, "script")) {
            _out += "\nin " + string(_ex.script)
                    + " line " + string(_ex.line);
        }
        /* longMessage repeats the message and the script around the one new
           line (which event of which object). Only lines not already
           written go in: the 1.2.6 pathfinder reports spent a sixth of
           their Discord allowance saying the same thing three times. */
        if (variable_struct_exists(_ex, "longMessage")) {
            var _long = crash_split_lines(string(_ex.longMessage));
            for (var _l = 0; _l < array_length(_long); _l++) {
                var _line = string_trim(_long[_l]);
                if (_line != "" && string_pos(_line, _out) == 0) {
                    _out += "\n" + _line;
                }
            }
        }
        if (variable_struct_exists(_ex, "stacktrace")) {
            _out += "\n\n--- stack ---";
            var _st = _ex.stacktrace;
            for (var _i = 0; _i < array_length(_st); _i++) {
                /* gml_Script_ is on every frame and says nothing. */
                _out += "\n" + string_replace(string(_st[_i]), "gml_Script_", "");
            }
        }
    } else {
        _out += "\n" + string(_ex);
    }

    /* What the world was doing when it stopped, then the faults that led up to
       it. Both go ABOVE the save listing and the net log on purpose: a Discord
       webhook takes the first CRASH_DISCORD_MAX characters and drops the rest,
       so the order of this function is the order of what survives. */
    _out += "\n\n--- state ---\n" + crash_state_block();

    var _checks = crash_world_checks();
    if (_checks != "") {
        _out += "--- checks ---\n" + _checks;
    }

    var _faults = fault_report();
    if (_faults != "") {
        _out += "\n--- faults ---\n" + _faults;
    }

    _out += "\n\n--- saves ---\n" + crash_save_listing();
    _out += crash_write_save();

    /* The net log, when there is one. A crash during a networked game is much
       easier to read with the last few turns in front of you. */
    var _tail = crash_log_tail();
    if (_tail != "") {
        _out += "\n\n--- last " + string(CRASH_LOG_TAIL) + " net log lines ---\n";
        _out += _tail;
    }

    return _out;
}

/// The world at the moment it stopped: how far in, how big, how much of it
/// there was, and whether anybody else was connected.
///
/// "Delivered unexpected resource" is a sentence about a building; "at tick
/// 380000, on a size 7 map, with 900 serfs and a networked game running" is the
/// difference between reading that sentence and being able to look for it.
///
/// Every part is wrapped: this runs when something has already gone wrong, and
/// half of it is worth more than none of it. The game comes from fault_set_game
/// rather than through the interface, which may be mid-rebuild.
function crash_state_block() {
    var _out = "";

    try {
        var _game = global.fault_game;
        if (_game == undefined) {
            _out += "no game running (start screen)\n";
        } else {
            var _map = _game.get_map();
            _out += "tick " + string(_game.get_tick())
                    + ", speed " + string(_game.game_speed)
                    + ", mission " + string(_game.mission_index) + "\n";
            _out += "map " + string(_map.geom.cols) + "x"
                    + string(_map.geom.rows) + "\n";
            _out += "serfs " + string(_game.serfs.size())
                    + ", buildings " + string(_game.buildings.size())
                    + ", flags " + string(_game.flags.size())
                    + ", inventories " + string(_game.inventories.size())
                    + ", players " + string(_game.players.size()) + "\n";
        }
    } catch (_e) {
        _out += "(game state unreadable: " + string(_e.message) + ")\n";
    }

    try {
        if (net_is_active()) {
            _out += "net role " + string(global.net_role)
                    + " phase " + string(global.net_phase)
                    + " - " + net_status_line() + "\n";
        } else {
            _out += "net off\n";
        }
    } catch (_e2) {
        _out += "(net state unreadable)\n";
    }

    return _out;
}

/// Things in the world that should never be true, checked at the moment of
/// the crash. Empty when all is well, so a healthy world costs the report
/// nothing. Short on purpose: it sits above the faults, inside the part of
/// the report Discord keeps.
///
/// Each check is one that a past crash needed and did not have. The 1.2.6
/// pathfinder crash (walk cost index 5) was a height step of 5 between
/// neighbouring tiles; the report could not say where it was, what was
/// built near it or which digger made it.
#macro CRASH_CHECK_SHOW 2

function crash_world_checks() {
    var _out = "";
    var _game = global.fault_game;
    if (_game == undefined) {
        return "";
    }

    /* Neighbouring heights more than 4 apart. Freeserf's slope tables stop at
       4, and neither the generator nor levelling should ever exceed it. */
    try {
        var _map = _game.get_map();
        var _count = 0;
        var _shown = 0;
        var _tiles = _map.geom.tile_count;
        for (var _p = 0; _p < _tiles; _p++) {
            var _h = _map.get_height(_p);
            for (var _d = Direction.right; _d <= Direction.down; _d++) {
                var _q = _map.move(_p, _d);
                var _step = abs(_h - _map.get_height(_q));
                if (_step > 4) {
                    _count += 1;
                    if (_shown < CRASH_CHECK_SHOW) {
                        _shown += 1;
                        /* Capped: a crowded corner of the map must not push
                           the faults out of the part Discord keeps. */
                        var _line = "step " + string(_step) + " "
                                    + crash_tile(_map, _p) + "/" + crash_tile(_map, _q)
                                    + crash_near(_game, _map, _p);
                        if (string_length(_line) > 240) {
                            _line = string_copy(_line, 1, 237) + "...";
                        }
                        _out += _line + "\n";
                    }
                }
            }
        }
        if (_count > _shown) {
            _out += "(" + string(_count) + " steps > 4 in all)\n";
        }
    } catch (_e) {
        _out += "(height check failed: " + string(_e.message) + ")\n";
    }

    /* Diggers digging for a site that no longer has them, and levelling
       sites whose recorded digger is not digging for them. Either is the
       bookkeeping that let a digger outlive his building before 1.2.7. */
    try {
        var _serfs = _game.serfs.objects;
        var _bad = 0;
        var _first = "";
        for (var _i = 0; _i < array_length(_serfs); _i++) {
            var _s = _serfs[_i];
            if (_s == undefined || _s.state != SerfState.digging) {
                continue;
            }
            /* Only diggers that recorded their site; older saves did not. */
            var _site = _s.s[$ "digging_bld"];
            if (_site != undefined && _site != 0 && _s.digging_site() == undefined) {
                _bad += 1;
                if (_first == "") {
                    _first = " e.g. serf " + string(_i) + " site "
                             + string(_s.s[$ "digging_bld"]);
                }
            }
        }
        if (_bad > 0) {
            _out += string(_bad) + " digger(s) with no site" + _first + "\n";
        }

        var _blds = _game.buildings.objects;
        _bad = 0;
        _first = "";
        for (var _j = 0; _j < array_length(_blds); _j++) {
            var _b = _blds[_j];
            if (_b == undefined || !_b.is_leveling() || !_b.holder) {
                continue;
            }
            var _dg = _game.get_serf(_b.first_knight);
            if (_dg == undefined || _dg.state != SerfState.digging) {
                _bad += 1;
                if (_first == "") {
                    _first = " e.g. bld " + string(_j) + " holder serf "
                             + string(_b.first_knight);
                }
            }
        }
        if (_bad > 0) {
            _out += string(_bad) + " levelling site(s) without their digger"
                    + _first + "\n";
        }
    } catch (_e2) {
        _out += "(digger check failed: " + string(_e2.message) + ")\n";
    }

    return _out;
}

/// "(col,row)h" for a tile.
function crash_tile(_map, _pos) {
    return "(" + string(_map.pos_col(_pos)) + "," + string(_map.pos_row(_pos))
           + ")h" + string(_map.get_height(_pos));
}

/// What could have changed the ground at _pos: large buildings and diggers
/// within three tiles. One short clause each.
function crash_near(_game, _map, _pos) {
    var _out = "";
    var _blds = _game.buildings.objects;
    for (var _i = 0; _i < array_length(_blds); _i++) {
        var _b = _blds[_i];
        if (_b == undefined || crash_dist(_map, _b.pos, _pos) > 3) {
            continue;
        }
        if (_map.get_obj(_b.pos) != MapObject.large_building &&
            _map.get_obj(_b.pos) != MapObject.castle) {
            continue;
        }
        _out += "; bld " + string(_i) + " t" + string(_b.get_type())
                + " p" + string(_b.progress) + " lv" + string(_b.u)
                + (_b.burning ? " burning" : "")
                + (_b.holder ? " holder " + string(_b.first_knight) : "");
    }
    var _serfs = _game.serfs.objects;
    for (var _j = 0; _j < array_length(_serfs); _j++) {
        var _s = _serfs[_j];
        if (_s == undefined || _s.get_type() != SerfType.digger ||
            _s.pos < 0 || crash_dist(_map, _s.pos, _pos) > 3) {
            continue;
        }
        _out += "; digger " + string(_j) + " st" + string(_s.state)
                + " site " + string(_s.s[$ "digging_bld"])
                + " tgt " + string(_s.s.digging_target_h);
    }
    return _out;
}

/// Hex distance between two tiles, wrapping round the map.
function crash_dist(_map, _a, _b) {
    var _dx = _map.dist_x(_a, _b);
    var _dy = _map.dist_y(_a, _b);
    if ((_dx >= 0) == (_dy >= 0)) {
        return max(abs(_dx), abs(_dy));
    }
    return abs(_dx) + abs(_dy);
}

/// Write the world the crash happened in, next to the ordinary saves, and
/// return the line about it for the report.
///
/// It is not sent anywhere - see CRASH_SAVE_PATH - but a crash that only
/// happens in one particular game is otherwise unreproducible, and by the time
/// anybody asks, the player has usually played on over their own saves.
///
/// Wrapped, and last in the report: saving is a walk over the entire world, and
/// the world is the thing that has just gone wrong. If it throws, the report is
/// already built and this adds a line saying it could not be written.
function crash_write_save() {
    if (!CRASH_SAVE_ENABLED) {
        return "";
    }

    var _game = global.fault_game;
    if (_game == undefined) {
        return "";
    }

    try {
        if (!game_store_save(CRASH_SAVE_PATH, _game)) {
            return "\ncrash save: could not be written\n";
        }
    } catch (_e) {
        return "\ncrash save: could not be written ("
               + string(_e.message) + ")\n";
    }

    var _size = "?";
    var _b = buffer_load(CRASH_SAVE_PATH);
    if (_b >= 0) {
        _size = string(buffer_get_size(_b));
        buffer_delete(_b);
    }

    return "\ncrash save: " + CRASH_SAVE_PATH + "  (" + _size + " bytes)\n";
}

/// os_get_info returns a map on some platforms and nothing useful on others, so
/// this sticks to what is always there.
function os_get_info_line() {
    return "os " + string(os_type) + " " + string(os_version)
           + ", browser " + string(browser_width) + "x" + string(browser_height)
           + ", display " + string(display_get_width())
           + "x" + string(display_get_height());
}

/// The last CRASH_LOG_TAIL lines of the net log, or "" if there is no log.
function crash_log_tail() {
    if (!file_exists(NET_LOG_PATH)) {
        return "";
    }

    var _f = file_text_open_read(NET_LOG_PATH);
    if (_f < 0) {
        return "";
    }

    /* A ring, so the whole file never has to be held at once - a long session
       writes a lot of these. */
    var _ring = array_create(CRASH_LOG_TAIL, "");
    var _n = 0;
    while (!file_text_eof(_f)) {
        _ring[_n mod CRASH_LOG_TAIL] = file_text_read_string(_f);
        file_text_readln(_f);
        _n += 1;
    }
    file_text_close(_f);

    var _first = 0;
    var _count = _n;
    if (_n > CRASH_LOG_TAIL) {
        _first = _n mod CRASH_LOG_TAIL;
        _count = CRASH_LOG_TAIL;
    }

    var _out = "";
    for (var _i = 0; _i < _count; _i++) {
        _out += _ring[(_first + _i) mod CRASH_LOG_TAIL] + "\n";
    }
    return _out;
}

/// The save slots, by name and size.
///
/// Worth having because a crash that only happens with one particular save is
/// otherwise pure guesswork - the name is what lets Bob ask for the right file.
/// It is also the one part of this report that carries something the player
/// wrote themselves, which is another reason the game asks before sending it.
function crash_save_listing() {
    var _out = "";

    for (var _i = 0; _i < SAVEGAME_SLOTS; _i++) {
        if (!savegame_slot_exists(_i)) {
            continue;
        }

        var _size = "?";
        var _b = buffer_load(savegame_slot_path(_i));
        if (_b >= 0) {
            _size = string(buffer_get_size(_b));
            buffer_delete(_b);
        }

        _out += string(_i + 1) + ". " + savegame_slot_label(_i)
                + "  (" + _size + " bytes)\n";
    }

    if (_out == "") {
        _out = "(none)\n";
    }
    return _out;
}

/// Split on newlines. Hand-rolled to match the rest of the port, which does not
/// use string_split.
function crash_split_lines(_str) {
    var _out = [];
    var _from = 1;
    var _n = string_length(_str);

    while (_from <= _n + 1) {
        var _to = _from;
        while (_to <= _n && string_char_at(_str, _to) != "\n") {
            _to += 1;
        }
        array_push(_out, string_copy(_str, _from, _to - _from));
        _from = _to + 1;
    }

    return _out;
}

// ------------------------------------------------------- the next launch

/// Called once from obj_game Create, AFTER crash_init.
///
/// If the last run left a report, this decides what to do with it. Nothing is
/// sent without an answer, and the answer is remembered - a player who said no
/// is not asked again every time they start the game.
function crash_check_previous() {
    if (!file_exists(CRASH_LOG_PATH)) {
        return;
    }

    global.crash_pending = crash_read_report();

    if (CRASH_REPORT_URL == "") {
        /* Nowhere to send it. Say where the file is and leave it alone - a
           player who wants to help can attach it to a message. */
        global.crash_notice = "The game crashed last time. The report is in "
                              + CRASH_LOG_PATH;
        return;
    }

    ini_open(PROGRESS_PATH);
    var _answer = ini_read_string(CRASH_INI_SECTION, "send", "");
    ini_close();

    if (_answer == "no") {
        crash_discard();
        return;
    }

    if (_answer == "yes") {
        /* Answered yes once before, so it goes without asking again. Said out
           loud, because a report leaving the machine unprompted should be
           visible somewhere. */
        show_debug_message("crash: a previous run said yes - sending without asking");
        crash_send();
        return;
    }

    crash_ask("The game crashed last time. Send a report?",
              ["[ YES ]", "[ NO ]"], ["send", "discard"]);
}

/// Put a question with buttons on screen. It stays until it is answered.
function crash_ask(_text, _labels, _actions) {
    global.crash_asking  = true;
    global.crash_buttons = _labels;
    global.crash_actions = _actions;
    global.crash_hits    = [];
    /* Not crash_say: a question waits for an answer rather than timing out. */
    global.crash_notice_frames = 0;
    global.crash_notice = _text;
}

/// One of the buttons was pressed (or its key).
function crash_button(_action) {
    switch (_action) {
        case "send":     crash_answer(true);  break;
        case "discard":  crash_answer(false); break;
        case "show":     crash_show_save();   break;
        case "paste":    crash_paste_link();  break;
        case "itch":     crash_open_itch();   break;
        case "itch_done":
            global.crash_asking = false;
            crash_say("Thank you - that really helps.");
            break;
        case "no_link":
            global.crash_asking = false;
            crash_say("No problem. Thank you for the report.");
            break;
    }
}

/// Called once a frame from obj_game's Step while a question is up.
function crash_prompt_step() {
    var _prompt = (array_length(global.crash_actions) > 0) ?
                  global.crash_actions[0] : "";
    if (_prompt == "send") {
        if (keyboard_check_pressed(ord("Y"))) {
            crash_button("send");
            return;
        }
        if (keyboard_check_pressed(ord("N")) ||
            keyboard_check_pressed(vk_escape)) {
            crash_button("discard");
            return;
        }
    } else {
        if (keyboard_check_pressed(vk_escape)) {
            crash_button("no_link");
            return;
        }
        /* Ctrl+V is what anybody does with a link in their clipboard. */
        if (keyboard_check(vk_control) && keyboard_check_pressed(ord("V"))) {
            crash_button("paste");
            return;
        }
    }

    /* The words are drawn as buttons, so they are buttons. Checked here
       rather than through the interface's own event plumbing because this
       notice sits above all of it and is about a run that has already ended. */
    if (mouse_check_button_released(mb_left)) {
        var _mx = display_mouse_x();
        var _my = display_mouse_y();
        for (var _i = 0; _i < array_length(global.crash_hits); _i++) {
            var _r = global.crash_hits[_i];
            if (_mx >= _r[0] && _mx <= _r[2] && _my >= _r[1] && _my <= _r[3]) {
                crash_button(global.crash_actions[_i]);
                return;
            }
        }
    }
}

/// Draw the notice and, while it is a question, its buttons. Called from
/// obj_game's Draw. The buttons follow the text on the same line when they
/// fit, and go on the line under it when they do not.
function crash_prompt_draw() {
    draw_set_colour(c_black);
    draw_text_ext(5, 5, global.crash_notice, NET_TEXT_LINE, NET_TEXT_WIDTH);
    draw_set_colour(c_yellow);
    draw_text_ext(4, 4, global.crash_notice, NET_TEXT_LINE, NET_TEXT_WIDTH);
    draw_set_colour(c_white);

    if (!global.crash_asking) {
        return;
    }

    var _gap = string_width("  ");
    var _width = 0;
    for (var _i = 0; _i < array_length(global.crash_buttons); _i++) {
        _width += string_width(global.crash_buttons[_i]) + _gap;
    }

    var _text_w = string_width(global.crash_notice);
    var _x = 4 + _text_w + _gap;
    var _y = 4;
    if (_text_w > NET_TEXT_WIDTH || _x + _width > NET_TEXT_WIDTH) {
        _x = 4;
        _y = 4 + string_height_ext(global.crash_notice, NET_TEXT_LINE,
                                   NET_TEXT_WIDTH) + 4;
    }

    global.crash_hits = [];
    for (var _j = 0; _j < array_length(global.crash_buttons); _j++) {
        var _label = global.crash_buttons[_j];
        var _w = string_width(_label);
        array_push(global.crash_hits, [_x, _y, _x + _w, _y + string_height(_label)]);
        draw_set_colour(c_black);
        draw_text(_x + 1, _y + 1, _label);
        draw_set_colour(c_white);
        draw_text(_x, _y, _label);
        _x += _w + _gap;
    }
}

function crash_read_report() {
    var _f = file_text_open_read(CRASH_LOG_PATH);
    if (_f < 0) {
        return "";
    }

    var _out = "";
    while (!file_text_eof(_f)) {
        _out += file_text_read_string(_f) + "\n";
        file_text_readln(_f);
    }
    file_text_close(_f);
    return _out;
}

/// Y or N, once, on the launch after a crash.
/// Say something and give it a life span. Every path out of the question goes
/// through here, because a question that is answered and does not change is
/// indistinguishable from a key that did nothing - which is exactly what it
/// looked like.
function crash_say(_text) {
    global.crash_notice = _text;
    global.crash_notice_frames = 5 * 60;   /* about five seconds at 60fps */
}

/// Called once a frame from obj_game's Step.
function crash_notice_step() {
    if (global.crash_notice_frames <= 0) {
        return;
    }
    global.crash_notice_frames -= 1;
    if (global.crash_notice_frames <= 0) {
        global.crash_notice = "";
    }
}

function crash_answer(_send) {
    if (!global.crash_asking) {
        return;
    }
    global.crash_asking = false;

    ini_open(PROGRESS_PATH);
    if (_send) {
        ini_write_string(CRASH_INI_SECTION, "send", "yes");
    } else {
        ini_write_string(CRASH_INI_SECTION, "send", "no");
    }
    ini_close();

    if (_send) {
        crash_send();
        return;
    }

    crash_discard();
    crash_say("Report discarded. It will not be sent.");
}

function crash_send() {
    /* Both of these are silent dead ends if they just return: the question is
       gone, the answer changed nothing on screen, and pressing the key again
       does nothing because crash_asking is already false. */
    if (CRASH_REPORT_URL == "") {
        crash_say("Nowhere to send it. The report is in " + CRASH_LOG_PATH);
        return;
    }
    if (global.crash_pending == "") {
        crash_say("The report could not be read from " + CRASH_LOG_PATH);
        return;
    }

    var _lines = crash_split_lines(global.crash_pending);
    global.crash_stamp = (array_length(_lines) > 1) ? _lines[1] : "";
    global.crash_had_save =
        string_pos("crash save: " + CRASH_SAVE_PATH, global.crash_pending) > 0 &&
        file_exists(CRASH_SAVE_PATH);

    /* json_stringify does the escaping. Building this string by hand would
       fall over on the first save called Bob"s Game, and a stack trace is full
       of backslashes. */
    var _body = {
        subject: "SettlersGM crash - " + game_version(),
        message: global.crash_pending
    };
    if (CRASH_REPORT_KEY != "") {
        _body.access_key = CRASH_REPORT_KEY;
    }

    if (CRASH_REPORT_STYLE == "discord") {
        /* A webhook takes { content } and a hard 2000-character limit. The
           report goes inside a code fence so Discord shows the stack trace as
           written instead of turning the underscores into italics. */
        var _text = global.crash_pending;
        var _room = CRASH_DISCORD_MAX;
        if (string_length(_text) > _room) {
            _text = string_copy(_text, 1, _room)
                    + "\n... trimmed, the full report is in "
                    + CRASH_LOG_PATH;
        }

        _body = {
            content: "**SettlersGM crash - " + game_version() + "**\n"
                     + "```\n" + _text + "\n```"
        };
    }

    /* http_post_string sends text/plain, which the relays reject.

       The User-Agent is not decoration: Discord's API refuses a request that
       does not carry one, and refuses it with a 400 that looks from this side
       exactly like the send silently not working. GameMaker does not set one
       of its own. */
    var _headers = ds_map_create();
    ds_map_add(_headers, "Content-Type", "application/json");
    ds_map_add(_headers, "Accept", "application/json");
    ds_map_add(_headers, "User-Agent",
               "SettlersGM/" + string(game_version()) + " (crash reporter)");

    global.crash_request = http_request(CRASH_REPORT_URL, "POST", _headers,
                                        json_stringify(_body));
    ds_map_destroy(_headers);

    crash_say("Sending the crash report...");
    show_debug_message("crash: posting report");
}

/// The report has been dealt with, one way or the other. The file goes, because
/// a report that stays on disk is sent again on every launch.
function crash_discard() {
    global.crash_pending = "";
    if (file_exists(CRASH_LOG_PATH)) {
        file_delete(CRASH_LOG_PATH);
    }
}

// ----------------------------------------------- the save, if they will

/// A crash that only happens in one particular game can often only be found
/// in that game, and the report cannot carry it: a save is megabytes and a
/// webhook takes eight, and it is somebody's game, not ours to post.
///
/// So the player is asked, after the report has gone, whether they will put
/// the crash save somewhere themselves (Google Drive, Dropbox, anywhere that
/// gives a link) and paste the link back. The game never uploads the file and
/// never sends a link the player did not paste. Asked once per crash, and
/// only when that crash wrote a save.
///
/// Or they can leave the link in a comment on the game's itch page, which
/// also gives them somewhere to say what they were doing and get an answer.
function crash_ask_for_save() {
    crash_ask("Report sent, thank you. Would you share the game it crashed in?"
              + " Upload the crash save to Google Drive (or similar), share it"
              + " as 'anyone with the link' and copy the link. Then press PASTE"
              + " LINK to send it, or ITCH PAGE to post it in a comment there.",
              ["[ SHOW FILE ]", "[ PASTE LINK ]", "[ ITCH PAGE ]", "[ NO THANKS ]"],
              ["show", "paste", "itch", "no_link"]);
}

/// Open the itch page so the link can go in a comment. The clipboard is left
/// alone, because the link may be in it; the crash's date is shown instead, to
/// match the comment to its report. The other buttons stay, in case they have
/// not uploaded the file yet or would rather not post in public.
function crash_open_itch() {
    url_open(UPDATE_PAGE_URL);
    crash_ask("Paste the link in a comment on the itch page (anyone can read"
              + " it there), and mention the crash of " + global.crash_stamp
              + ". Page not open? " + UPDATE_PAGE_URL,
              ["[ SHOW FILE ]", "[ PASTE LINK ]", "[ ITCH PAGE ]", "[ DONE ]"],
              ["show", "paste", "itch", "itch_done"]);
}

/// Where the crash save is, as the player's file manager knows it.
function crash_save_full_path() {
    return game_save_id + CRASH_SAVE_PATH;
}

/// Open the folder the crash save is in, with it selected where the system
/// can do that. The question stays up: they still have to come back with
/// the link.
function crash_show_save() {
    var _path = crash_save_full_path();
    if (!file_exists(CRASH_SAVE_PATH)) {
        crash_ask("The crash save is not there any more (" + _path + ").",
                  ["[ OK ]"], ["no_link"]);
        return;
    }
    if (os_type == os_windows) {
        execute_shell_simple("explorer.exe",
                             "/select,\"" + string_replace_all(_path, "/", "\\") + "\"");
    } else {
        url_open("file://" + game_save_id);
    }
    show_debug_message("crash: showing " + _path);
}

/// Take a link from the clipboard and send it on, tagged with the report it
/// belongs to. Only a single http(s) link goes: anything else in the
/// clipboard - a password, an address, a paragraph - stays where it is.
function crash_paste_link() {
    var _link = "";
    if (clipboard_has_text()) {
        _link = string_trim(clipboard_get_text());
    }

    var _ok = string_length(_link) > 10 && string_length(_link) < 600 &&
              (string_pos("https://", _link) == 1 ||
               string_pos("http://", _link) == 1) &&
              string_pos(" ", _link) == 0 && string_pos("\n", _link) == 0;
    if (!_ok) {
        global.crash_notice = "The clipboard does not hold a link yet. Upload"
            + " the crash save, copy its share link, then press PASTE LINK.";
        return;
    }

    var _headers = ds_map_create();
    ds_map_add(_headers, "Content-Type", "application/json");
    ds_map_add(_headers, "User-Agent",
               "SettlersGM/" + string(game_version()) + " (crash reporter)");
    var _body = {
        content: "**SettlersGM crash save - " + game_version() + "**\n"
                 + "for the report of " + global.crash_stamp + "\n"
                 + _link
    };
    global.crash_link_request = http_request(CRASH_REPORT_URL, "POST", _headers,
                                             json_stringify(_body));
    ds_map_destroy(_headers);

    global.crash_asking = false;
    crash_say("Sending the link...");
}

/// From obj_game's Async HTTP event. A failure is not worth troubling the
/// player with, but the file stays put so the next launch can try again.
function crash_handle_async(_async) {
    if (global.crash_link_request >= 0 &&
        _async[? "id"] == global.crash_link_request) {
        global.crash_link_request = -1;
        var _http = _async[? "http_status"];
        if (_async[? "status"] == 0 && _http >= 200 && _http < 300) {
            crash_say("Link sent. Thank you - that really helps.");
        } else {
            /* Asked again, so the link is not lost: it is still in their
               clipboard and one press sends it. */
            crash_ask("The link could not be sent (" + string(_http)
                      + "). Try again?",
                      ["[ PASTE LINK ]", "[ ITCH PAGE ]", "[ NO THANKS ]"],
                      ["paste", "itch", "no_link"]);
        }
        return true;
    }

    if (global.crash_request < 0) {
        return false;
    }
    if (_async[? "id"] != global.crash_request) {
        return false;
    }

    global.crash_request = -1;

    /* Everything the reply says, into the log. "Could not send" on its own is
       the same non-answer as "report written" was: the HTTP code is what
       separates a blocked network from a request Discord rejected, and those
       want completely different fixes. Discord answers 204 with an empty body
       when it works. */
    var _status = _async[? "status"];
    var _http   = _async[? "http_status"];
    show_debug_message("crash: send finished - status " + string(_status)
                       + ", http " + string(_http)
                       + ", reply " + string(_async[? "result"]));

    /* status 0 means the request completed, which is not the same as the far
       end having liked it. Anything outside the 2xx range is a refusal. */
    if (_status == 0 && _http >= 200 && _http < 300) {
        show_debug_message("crash: report sent");
        crash_discard();
        if (global.crash_had_save) {
            crash_ask_for_save();
        } else {
            crash_say("Crash report sent. Thank you.");
        }
    } else if (_status == 0) {
        crash_say("The report was refused (HTTP " + string(_http)
                  + "). Kept for next time.");
    } else {
        crash_say("The report could not be sent. It has been kept for next"
                  + " time.");
    }

    return true;
}

// ===========================================================================
// Play reports
// ===========================================================================
/// A one-line note to the same webhook when a game starts, so there is some
/// idea of whether anybody is playing this and on what.
///
/// This runs on OTHER PEOPLE'S MACHINES, so what it sends matters:
///
///   - Nothing that identifies a person. No user name, no machine name, no
///     file paths, no addresses. What goes out is the version, the platform,
///     which kind of game it is, and an install tag.
///
///   - The install tag is a random number made once and kept in the save
///     directory. It tells one installation apart from another - three games
///     from one person rather than three people - without saying who anybody
///     is. Deleting it or copying the game elsewhere just makes a new one.
///
/// TWO THINGS TO DO BEFORE THIS SHIPS TO ANYBODY ELSE:
///
///   1. Tell players it exists. A line in the readme and on the start screen
///     is enough - "this sends an anonymous note when a game starts" - but it
///     has to be somewhere they can see without reading the source.
///
///   2. Give them the switch. REPORT_ENABLED is a compile-time macro, which
///     is your switch, not theirs. A checkbox in the options popup writing to
///     a setting this function reads is the honest version.
///
/// Undisclosed reporting from installed software is the kind of thing that
/// turns a well-liked project into a thread about spyware, and it is a very
/// cheap thing to get right up front.

/// Master switch. false and nothing is ever sent.
#macro REPORT_ENABLED     true

/// While true, the result of every send is put on screen as well as logged.
/// OFF now that the webhook is confirmed working: a player has no use for a
/// line about a report succeeding, and none at all for one about it failing.
/// The debug log still records the status, the HTTP code and the reply, so
/// turning this back on is only ever needed to watch it happen live.
#macro REPORT_TEST_MODE   false

/// Discord's webhooks are rate limited (roughly 30 requests a minute) and a
/// burst gets the webhook disabled rather than throttled. One start cannot be
/// followed by another inside this many seconds.
#macro REPORT_MIN_GAP     10

#macro REPORT_TAG_FILE    "install_tag.txt"

function report_init() {
    global.report_request = -1;
    global.report_last    = -1000000;
    global.report_tag     = "";
}

/// A random id for this installation, made once and kept. Not tied to the
/// machine, the user or the network - if the file goes, the next launch is a
/// new installation as far as this is concerned, and that is fine.
function report_install_tag() {
    if (global.report_tag != "") {
        return global.report_tag;
    }

    if (file_exists(REPORT_TAG_FILE)) {
        var _f = file_text_open_read(REPORT_TAG_FILE);
        if (_f != -1) {
            global.report_tag = string_trim(file_text_read_string(_f));
            file_text_close(_f);
        }
    }

    if (global.report_tag == "") {
        randomise();
        var _hex = "0123456789ABCDEF";
        for (var _i = 0; _i < 8; _i++) {
            global.report_tag += string_char_at(_hex, irandom(15) + 1);
        }

        var _w = file_text_open_write(REPORT_TAG_FILE);
        if (_w != -1) {
            file_text_write_string(_w, global.report_tag);
            file_text_close(_w);
        }
    }

    return global.report_tag;
}

/// Post one line. Returns true if a request actually went out.
function report_post(_text) {
    if (!REPORT_ENABLED) {
        return false;
    }
    if (CRASH_REPORT_URL == "") {
        return false;
    }

    /* A crash report is the more important of the two and must not have its
       reply stolen, so a play report waits rather than overlapping it. */
    if (global.crash_request >= 0 || global.report_request >= 0) {
        show_debug_message("report: a request is already in flight - skipped");
        return false;
    }

    var _now = current_time / 1000;
    if (_now - global.report_last < REPORT_MIN_GAP) {
        show_debug_message("report: too soon after the last one - skipped");
        return false;
    }
    global.report_last = _now;

    var _body = { content: _text };

    /* Same two traps as the crash post: text/plain is refused, and Discord
       rejects a request with no User-Agent using a 400 that looks from here
       exactly like the send quietly not working. */
    var _headers = ds_map_create();
    ds_map_add(_headers, "Content-Type", "application/json");
    ds_map_add(_headers, "Accept", "application/json");
    ds_map_add(_headers, "User-Agent",
               "SettlersGM/" + string(game_version()) + " (play report)");

    global.report_request = http_request(CRASH_REPORT_URL, "POST", _headers,
                                         json_stringify(_body));
    ds_map_destroy(_headers);

    show_debug_message("report: posting - " + _text);
    if (REPORT_TEST_MODE) {
        crash_say("Sending play report...");
    }
    return true;
}

/// Called from Interface.set_game, which every game start funnels through -
/// a mission, a skirmish, a loaded save and a network game alike.
function report_game_started(_game) {
    if (_game == undefined) {
        return;
    }

    var _kind = "custom game";
    if (_game.mission_index >= 0) {
        _kind = "mission " + string(_game.mission_index + 1);
    }
    if (global.net_role != NetRole.off) {
        _kind += " (net play)";
    }

    var _size = "?";
    var _map = _game.get_map();
    if (_map != undefined) {
        _size = string(_map.geom.size);
    }

    report_post("**game started** - " + _kind
                + " - v" + game_version()
                + " - " + os_get_info_string()
                + " - map size " + _size
                + " - install " + report_install_tag());
}

/// Platform only. Deliberately not os_get_info(), which carries device and
/// user detail that has no business leaving somebody's machine.
function os_get_info_string() {
    switch (os_type) {
        case os_windows: return "windows";
        case os_macosx:  return "macos";
        case os_linux:   return "linux";
        default:         return "other";
    }
}

/// From obj_game's Async HTTP event, before the crash handler and the update
/// check get a look. Returns true when the reply was this module's.
function report_handle_async(_async) {
    if (global.report_request < 0) {
        return false;
    }
    if (_async[? "id"] != global.report_request) {
        return false;
    }

    global.report_request = -1;

    var _status = _async[? "status"];
    var _http   = _async[? "http_status"];
    show_debug_message("report: finished - status " + string(_status)
                       + ", http " + string(_http)
                       + ", reply " + string(_async[? "result"]));

    if (!REPORT_TEST_MODE) {
        return true;
    }

    /* status 0 means the request completed, which is not the same as the far
       end having liked it. Discord answers 204 with an empty body on success;
       anything outside 2xx is a refusal and the code says which. */
    if (_status == 0 && _http >= 200 && _http < 300) {
        crash_say("Play report sent OK (HTTP " + string(_http) + ")");
    } else if (_status == 0) {
        crash_say("Play report REFUSED - HTTP " + string(_http)
                  + ". See the log.");
    } else {
        crash_say("Play report FAILED to send - status " + string(_status)
                  + ". No network?");
    }

    return true;
}
