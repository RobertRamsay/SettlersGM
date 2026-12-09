/// scr_savegame — snapshot the whole Game struct to disk and read it back.
///
/// Freeserf's savegame.cc is a hand written section-per-class text format. This
/// is a reflective serialiser instead: it walks the Game struct with
/// variable_struct_get_names and writes whatever it finds, so new fields are
/// picked up without touching this file.
///
/// The one thing reflection cannot handle on its own is object identity.
/// Flag.other_endpoint holds live Flag and Building structs (mirroring the C++
/// union), so a plain dump would either recurse forever or lose the sharing.
/// Anything that lives in one of Game's Collections is therefore written as
/// {__r: kind, i: index} and relinked in a second pass once every object exists.

// 2: version 1 files were written with the map stored twice, and restoring the
// duplicate replaced the live Map with a plain copy. Those files cannot be
// repaired on read, so they are refused rather than half loaded.
// 3: versions 1 and 2 wrote null for anything produced by a bitwise operation
// (Player.flags, Map.height and friends), because is_real() is false for int64.
#macro SAVEGAME_VERSION 3

/// The flat per-tile arrays every Map carries. Checked after a load, because a
/// short or hole-y one of these shows up much later as an undefined terrain
/// type deep inside the minimap or the viewport.
#macro SAVEGAME_MAP_ARRAYS ["height", "type_up", "type_down", "mineral", \
                            "res_amount", "obj", "serf", "knight", "owner", \
                            "obj_index", "paths", "idle_serf"]
#macro SAVEGAME_SLOTS 10

/// Labels starting with this were generated rather than typed, so there is no
/// name worth carrying over when the slot is selected for overwriting.
#macro SAVEGAME_DEFAULT_PREFIX "Tick "

/// Fields that must never be followed: back references, GPU/GUI objects and
/// things rebuilt from scratch on load.
#macro SAVEGAME_SKIP ["game", "interface", "ctor", "handlers", "geom", "parent", "floats"]

/// Collections on Game, in the order they are rebuilt.
#macro SAVEGAME_COLLECTIONS ["players", "flags", "inventories", "buildings", "serfs"]

/// Fields of Game written separately rather than inline.
#macro SAVEGAME_GAME_SKIP ["players", "flags", "inventories", "buildings", "serfs", "map"]

/// Why the last load failed, for the UI to display. "" means it succeeded.
function savegame_fail(_reason) {
    global.savegame_last_error = _reason;
    show_debug_message("savegame: " + _reason);
    return undefined;
}

function savegame_last_error() {
    if (!variable_global_exists("savegame_last_error")) {
        return "";
    }
    return global.savegame_last_error;
}

function savegame_init_tables() {
    if (variable_global_exists("savegame_ref_kinds")) {
        return;
    }
    global.savegame_last_error = "";
    // instanceof() name -> the Game collection it belongs to.
    global.savegame_ref_kinds = {
        Player: "players",
        Flag: "flags",
        Inventory: "inventories",
        Building: "buildings",
        Serf: "serfs",
    };
    global.savegame_skip = SAVEGAME_SKIP;
}

/// Which collection does this struct live in? undefined for plain structs.
function savegame_ref_kind(_value) {
    savegame_init_tables();
    var _name = instanceof(_value);
    if (_name == undefined) {
        return undefined;
    }
    if (!variable_struct_exists(global.savegame_ref_kinds, _name)) {
        return undefined;
    }
    return global.savegame_ref_kinds[$ _name];
}

function savegame_is_skipped(_name) {
    savegame_init_tables();
    var _n = array_length(global.savegame_skip);
    for (var _i = 0; _i < _n; _i++) {
        if (global.savegame_skip[_i] == _name) {
            return true;
        }
    }
    return false;
}

// ---------------------------------------------------------------- encoding

function savegame_encode_value(_value, _depth) {
    if (_depth > 32) {
        return undefined;
    }
    if (is_undefined(_value) || is_method(_value)) {
        return undefined;
    }
    // GML's bitwise operators yield int64, and is_real() is false for those.
    // Player.flags is built with |= and &=, Map.height comes from the generator
    // the same way - both were falling past every branch below and being
    // written as null. real() normalises them.
    if (is_real(_value) || is_bool(_value) || is_int32(_value) || is_int64(_value)) {
        return real(_value);
    }
    if (is_string(_value)) {
        return _value;
    }
    if (is_array(_value)) {
        var _n = array_length(_value);
        var _out = array_create(_n, undefined);
        for (var _i = 0; _i < _n; _i++) {
            _out[_i] = savegame_encode_value(_value[_i], _depth + 1);
        }
        return _out;
    }
    if (is_struct(_value)) {
        var _kind = savegame_ref_kind(_value);
        if (_kind != undefined) {
            return { __r: _kind, i: _value.index };
        }
        return savegame_encode_struct(_value, _depth + 1, []);
    }
    return undefined;
}

/// _extra_skip lets a caller drop fields it is writing separately.
function savegame_encode_struct(_source, _depth, _extra_skip) {
    var _out = {};
    var _names = variable_struct_get_names(_source);
    var _n = array_length(_names);

    for (var _i = 0; _i < _n; _i++) {
        var _name = _names[_i];
        if (savegame_is_skipped(_name)) {
            continue;
        }

        var _skip_this = false;
        var _m = array_length(_extra_skip);
        for (var _j = 0; _j < _m; _j++) {
            if (_extra_skip[_j] == _name) {
                _skip_this = true;
            }
        }
        if (_skip_this) {
            continue;
        }

        var _value = variable_struct_get(_source, _name);
        if (is_method(_value)) {
            continue;
        }

        var _encoded = savegame_encode_value(_value, _depth + 1);
        if (is_undefined(_encoded) && !is_undefined(_value)) {
            show_debug_message("savegame: cannot encode field '" + _name +
                               "' of type " + typeof(_value) + " - saved as null");
        }
        _out[$ _name] = _encoded;
    }

    return _out;
}

/// Collection members are written in full here; everywhere else they are refs.
function savegame_encode_collection(_collection) {
    var _objects = [];
    var _n = array_length(_collection.objects);

    for (var _i = 0; _i < _n; _i++) {
        var _object = _collection.objects[_i];
        if (_object == undefined) {
            _objects[_i] = undefined;
        } else {
            _objects[_i] = savegame_encode_struct(_object, 0, []);
        }
    }

    return {
        last_object_index: _collection.last_object_index,
        free_object_indexes: savegame_encode_value(_collection.free_object_indexes, 0),
        objects: _objects,
    };
}

function savegame_encode_game(_game) {
    var _map = _game.get_map();

    var _data = {
        version: SAVEGAME_VERSION,
        map_size: _map.geom.size,
        map: savegame_encode_struct(_map, 0, []),
        game: savegame_encode_struct(_game, 0, SAVEGAME_GAME_SKIP),
        collections: {},
    };

    var _n = array_length(SAVEGAME_COLLECTIONS);
    for (var _i = 0; _i < _n; _i++) {
        var _name = SAVEGAME_COLLECTIONS[_i];
        _data.collections[$ _name] = savegame_encode_collection(
            variable_struct_get(_game, _name));
    }

    return _data;
}

// ---------------------------------------------------------------- decoding

function savegame_is_ref(_value) {
    if (!is_struct(_value)) {
        return false;
    }
    return variable_struct_exists(_value, "__r") && variable_struct_exists(_value, "i");
}

/// Rebuild a value. `_current` is whatever the freshly constructed object
/// already holds there: when it is a struct we fill it in place rather than
/// substituting a plain copy, so members built by a constructor (RandomState,
/// MapUpdateState, the Map itself) keep their type and therefore their statics.
function savegame_decode_value(_value, _current, _game, _depth) {
    if (_depth > 32) {
        return undefined;
    }
    if (is_undefined(_value) || is_real(_value) || is_bool(_value) || is_string(_value)) {
        return _value;
    }

    if (is_array(_value)) {
        var _n = array_length(_value);
        var _out = array_create(_n, undefined);
        var _current_is_array = is_array(_current);
        for (var _i = 0; _i < _n; _i++) {
            var _element = undefined;
            if (_current_is_array && _i < array_length(_current)) {
                _element = _current[_i];
            }
            _out[_i] = savegame_decode_value(_value[_i], _element, _game, _depth + 1);
        }
        return _out;
    }

    if (is_struct(_value)) {
        if (savegame_is_ref(_value)) {
            var _collection = variable_struct_get(_game, _value.__r);
            return _collection.get(_value.i);
        }
        if (is_struct(_current)) {
            savegame_apply_struct(_current, _value, _game);
            return _current;
        }
        var _out_struct = {};
        var _names = variable_struct_get_names(_value);
        var _m = array_length(_names);
        for (var _j = 0; _j < _m; _j++) {
            _out_struct[$ _names[_j]] = savegame_decode_value(
                variable_struct_get(_value, _names[_j]), undefined, _game, _depth + 1);
        }
        return _out_struct;
    }

    return undefined;
}

/// Copy decoded fields onto a live struct, leaving its statics alone.
function savegame_apply_struct(_target, _source, _game) {
    var _names = variable_struct_get_names(_source);
    var _n = array_length(_names);
    for (var _i = 0; _i < _n; _i++) {
        var _name = _names[_i];
        if (savegame_is_skipped(_name)) {
            continue;
        }
        var _current = undefined;
        if (variable_struct_exists(_target, _name)) {
            _current = variable_struct_get(_target, _name);
        }

        var _decoded = savegame_decode_value(variable_struct_get(_source, _name),
                                             _current, _game, 0);

        // A null in the file would otherwise wipe out a field the constructor
        // had already given a sane default, turning a missing number into a
        // crash the next time anything reads it.
        if (is_undefined(_decoded) && !is_undefined(_current)) {
            show_debug_message("savegame: '" + _name +
                               "' is null in the file, keeping " + string(_current));
            continue;
        }

        variable_struct_set(_target, _name, _decoded);
    }
}

/// Rebuild a game from decoded JSON.
///
/// _repair says whether the load-time repairs run afterwards. They are on for
/// every real load and OFF for the round-trip self test, and that distinction
/// is not a detail: the repairs deliberately CHANGE the game they are handed -
/// travelling knights are sent off again, occupancy layers are rebuilt from the
/// map, garrison counts are corrected against reality - so a self test that
/// encodes, decodes and compares would be comparing the file against a game
/// that has been mended since. It would fail on a perfectly good save and say
/// serialisation was broken when nothing of the sort had happened.
///
/// What the self test is for is the round trip: does every field survive being
/// written and read. Repairs are a separate question, and the game answers it
/// by loading normally.
function savegame_decode_game(_data, _repair = true) {
    savegame_init_tables();

    if (!is_struct(_data) || !variable_struct_exists(_data, "version")) {
        return savegame_fail("file has no version field");
    }
    if (_data.version != SAVEGAME_VERSION) {
        return savegame_fail("save is version " + string(_data.version) + ", need " +
                             string(SAVEGAME_VERSION) + " - please save again");
    }

    var _game = new Game();
    _game.map = new Map(new MapGeometry(_data.map_size));

    // Pass one: every collection slot must exist before anything is linked,
    // because objects reference each other in both directions.
    var _cn = array_length(SAVEGAME_COLLECTIONS);
    for (var _c = 0; _c < _cn; _c++) {
        var _name = SAVEGAME_COLLECTIONS[_c];
        var _saved = _data.collections[$ _name];
        var _collection = variable_struct_get(_game, _name);
        _collection.clear();
        var _n = array_length(_saved.objects);
        for (var _i = 0; _i < _n; _i++) {
            if (_saved.objects[_i] != undefined) {
                _collection.get_or_insert(_i);
            }
        }
        _collection.last_object_index = _saved.last_object_index;
        _collection.free_object_indexes = _saved.free_object_indexes;
    }

    // Pass two: fill in the fields, resolving refs against the objects above.
    for (var _c = 0; _c < _cn; _c++) {
        var _name = SAVEGAME_COLLECTIONS[_c];
        var _saved = _data.collections[$ _name];
        var _collection = variable_struct_get(_game, _name);
        var _n = array_length(_saved.objects);
        for (var _i = 0; _i < _n; _i++) {
            if (_saved.objects[_i] != undefined) {
                savegame_apply_struct(_collection.get(_i), _saved.objects[_i], _game);
            }
        }
    }

    savegame_apply_struct(_game.map, _data.map, _game);
    savegame_apply_struct(_game, _data.game, _game);

    if (!savegame_check_map(_game, _data)) {
        return undefined;
    }

    savegame_split_building_ticks(_game);

    /* Everything below here MENDS the loaded game rather than restoring it.
       See the note on this function for why the self test asks for it to be
       skipped. */
    if (!_repair) {
        return _game;
    }

    savegame_fix_serf_layers(_game);
    savegame_check_flag_buildings(_game);
    savegame_audit_garrisons(_game);
    savegame_kick_knights(_game);

    return _game;
}

/// Cut every flag-to-building link that names no live building.
///
/// Flag.has_building() does the checking and the cutting; this only makes sure
/// it happens at load rather than whenever a search first wanders past the
/// flag. A save written while a link was stale stores it as a ref to an empty
/// slot, and that loads as undefined behind a has-building bit that still says
/// yes - which is how the same file crashed 1.1.7.0, 1.1.8.0 and 1.1.9.0 in
/// update_inventories_cb. Doing it here also dates the fault: one noted at the
/// load tick came in with the file, one noted later was made in this game.
///
/// It also runs the other way, for files written by 1.2.0.0. That build cut a
/// stale link instead of repairing it, and the building on the far side was
/// usually alive - left standing behind a flag that no longer knew it, unable
/// to be supplied and crashing the game the next time it sent for a knight.
/// Every live building that names a flag with no building on it is put back.
/// Unlinking also wiped the flag's inventory bits, so a finished stock or
/// castle gets them back as its inventory's modes say they should be.
function savegame_check_flag_buildings(_game) {
    var _flags = _game.flags.objects;
    var _n = array_length(_flags);
    for (var _i = 0; _i < _n; _i++) {
        if (_flags[_i] != undefined) {
            _flags[_i].has_building();
        }
    }

    var _buildings = _game.buildings.objects;
    var _bn = array_length(_buildings);
    for (var _i = 0; _i < _bn; _i++) {
        var _building = _buildings[_i];
        if (_building == undefined || _building.get_flag_index() <= 0) {
            continue;
        }
        var _flag = _game.flags.get(_building.get_flag_index());
        if (_flag == undefined || _flag.has_building() ||
            _flag.claiming_building() != _building) {
            continue;
        }
        fault_note("building.flag_link.missing",
                   "building " + string(_building.get_index()) + " on flag " +
                   string(_flag.get_index()) + " which had no building - relinked");
        _flag.link_building(_building);
        if (_building.is_done() && !_building.is_burning() &&
            _building.has_inventory()) {
            var _inv = _building.get_inventory();
            _flag.set_has_inventory();
            _flag.set_accepts_resources(_inv.get_res_mode() == InventoryMode.mode_in);
            _flag.set_accepts_serfs(_inv.get_serf_mode() == InventoryMode.mode_in);
        }
    }
}

/// Check every garrison's knight bookkeeping against reality, and correct it.
///
/// A military building keeps two counts: stock[0].available, the knights
/// inside, and stock[0].requested, the ones on their way. Nothing checks them
/// against anything. They are written from a dozen places - a knight arriving,
/// leaving, dying, being called out, giving up on the walk, a building being
/// captured - and a single missed decrement leaves a garrison believing in a
/// knight who does not exist, for the rest of that game and every save made
/// from it.
///
/// That is not theoretical. A player watched two or three knights walk up to
/// one hut and turn back to the castle, over and over, in a loaded game; the
/// hut was asking for knights it did not need and refusing the ones that came.
/// Demolishing it and building another in the same spot fixed it, which is the
/// clearest possible statement that the fault was in that building's counters
/// and not in the knights.
///
/// Both numbers have a truth to compare against:
///
///   available  is the knights in the building's own first_knight list, which
///              is what every other part of the game walks to find them.
///   requested  is the live knights whose knight_dest_building names this
///              building - the field both send paths set when one is called
///              out, and that knight_drop_dest clears when he gives up.
///
/// Anything else is a miscount, and a miscount is corrected here rather than
/// reported and left, because the player cannot do anything about it and the
/// alternative is the loop above. Every correction goes through fault_note, so
/// a save that needed fixing says so in the log and in the next crash report.
///
/// Deterministic: it walks collections in index order and every comparison is
/// integer, so two machines loading the same file make the same corrections.
/// Cut a garrison's knight list where the audit stopped trusting it. _prev is
/// the last knight the walk accepted, or undefined when the very first link
/// was the bad one - then the building's own head pointer is what goes.
///
/// Stopping the walk was never enough on its own: the list is still there
/// afterwards, and every other walker in the game - update_military, the
/// defender call-out, knight_occupy - follows it with no such check, so a
/// loop that the audit had merely noticed would be the same hang a few
/// seconds later. Whatever sat past the cut was unreachable as a knight
/// anyway; if it is a real serf he is still in the collection, still typed
/// as a knight, and the count corrected below no longer claims him.
function savegame_sever_knight_link(_b, _prev) {
    if (_prev == undefined) {
        _b.set_first_knight(0);
        return;
    }
    _prev.set_next(0);
}

/// Saves from before 1.2.7 kept a burning building's clock in u, which is
/// now only the levelling height; the clock has its own burn_tick. This is
/// restoring what the save meant rather than mending it, so it runs even
/// when the repairs below are skipped.
function savegame_split_building_ticks(_game) {
    var _buildings = _game.buildings.objects;
    for (var _i = 0; _i < array_length(_buildings); _i++) {
        var _b = _buildings[_i];
        if (_b != undefined && _b.is_burning() && _b.burn_tick == 0) {
            _b.burn_tick = _b.u;
        }
    }
}

function savegame_audit_garrisons(_game) {
    var _buildings = _game.buildings.objects;
    var _serfs = _game.serfs.objects;
    var _bn = array_length(_buildings);
    var _sn = array_length(_serfs);
    var _fixed = 0;

    for (var _i = 0; _i < _bn; _i++) {
        var _b = _buildings[_i];
        if (_b == undefined) {
            continue;
        }
        if (!_b.is_military() || _b.is_burning() || !_b.is_done()) {
            continue;
        }
        if (_b.has_inventory()) {
            continue;       /* the castle counts its knights another way */
        }

        /* Knights actually inside, from the list the rest of the game uses.
           A link that names a serf who is gone ends the walk: the rest of that
           list is unreachable anyway, and the count has to match what everybody
           else can see. */
        var _inside = 0;
        var _in_list = [];
        var _prev = undefined;
        var _index = _b.get_first_knight();
        while (_index != 0) {
            var _serf = _game.get_serf(_index);
            if (_serf == undefined) {
                fault_note("garrison.knight_list.broken",
                           "building " + string(_b.get_index()) +
                           " link to serf " + string(_index) + " - severed");
                savegame_sever_knight_link(_b, _prev);
                break;
            }

            /* A knight who names somebody already on this list - himself, most
               likely - is a loop, and following it is a hang at the loading
               screen with no way out. This runs on files that are damaged by
               definition, so the one thing it must not do is trust them. */
            var _seen = false;
            for (var _v = 0; _v < array_length(_in_list); _v++) {
                if (_in_list[_v] == _index) {
                    _seen = true;
                    break;
                }
            }
            if (_seen) {
                fault_note("garrison.knight_list.loop",
                           "building " + string(_b.get_index()) +
                           " serf " + string(_index) + " appears twice - severed");
                savegame_sever_knight_link(_b, _prev);
                break;
            }

            _inside += 1;
            array_push(_in_list, _index);
            _prev = _serf;
            _index = _serf.get_next();
        }

        /* Knights on their way here. Anyone already counted as inside is not
           also on his way in - the arrival clears the field, but a save from an
           older build may not have, and counting him twice would leave the
           garrison expecting a knight who is standing in it. */
        var _coming = 0;
        for (var _s = 0; _s < _sn; _s++) {
            var _k = _serfs[_s];
            if (_k == undefined) {
                continue;
            }

            if (_k.knight_dest_building == _b.get_index()) {
                var _already_in = false;
                for (var _l = 0; _l < array_length(_in_list); _l++) {
                    if (_in_list[_l] == _k.get_index()) {
                        _already_in = true;
                        break;
                    }
                }
                if (!_already_in) {
                    _coming += 1;
                }
                continue;
            }

            /* Halfway through the door, and neither in the list nor carrying a
               destination any more: the arrival cleared the field and
               requested_knight_arrived has not run yet, so his place is still
               booked in requested and this is the moment he is invisible to
               both counts. A save taken on that tick used to lose his booking
               on load, and the garrison would call for a replacement it did not
               need. He is standing on the building's own tile - that is what
               the entering-building handler itself looks him up by. */
            if (!serf_is_knight(_k)) {
                continue;
            }
            if (_k.get_state() != SerfState.entering_building) {
                continue;
            }
            var _at = _game.get_building_at_pos(_k.get_pos());
            if (_at != undefined && _at.get_index() == _b.get_index()) {
                _coming += 1;
            }
        }

        var _was_available = _b.get_res_count_in_stock(0);
        var _was_requested = _b.get_requested_in_stock(0);

        if (_was_available != _inside || _was_requested != _coming) {
            fault_note("garrison.knight_count",
                       "building " + string(_b.get_index()) +
                       " available " + string(_was_available) + "->" +
                       string(_inside) +
                       ", requested " + string(_was_requested) + "->" +
                       string(_coming));
            _b.set_knight_counts(_inside, _coming);
            _fixed += 1;
        }
    }

    if (_fixed > 0) {
        show_debug_message("savegame: corrected the knight counts of " +
                           string(_fixed) + " garrison(s)");
    }
}

/// Get every travelling knight moving again the moment a game is loaded.
///
/// A save can hold knights standing still for reasons that no longer apply:
/// a knight queued on a road behind traffic from before knights left the
/// roads, one waiting at a door for a tile that a stale entry says is taken,
/// one whose road walk was cancelled by an older build and never restarted.
/// Rather than wait KNIGHT_STUCK_TICKS for the watchdog to notice each of
/// them, every knight in a travelling state is kicked here, once: the tiles
/// around him are healed and he is sent off again, to the building that is
/// expecting him if there is one, otherwise home. Knights indoors, fighting,
/// or besieging are not touched.
///
/// Deterministic - it runs the same on every machine that loads the file.
function savegame_kick_knights(_game) {
    var _serfs = _game.serfs.objects;
    var _n = array_length(_serfs);
    var _kicked = 0;

    for (var _i = 0; _i < _n; _i++) {
        var _serf = _serfs[_i];
        if (_serf == undefined) {
            continue;
        }
        if (!serf_is_knight(_serf)) {
            continue;
        }
        if (_serf.pos < 0) {
            continue;
        }
        if (!knight_is_travelling(_serf) || knight_is_attacking(_serf)) {
            continue;
        }

        knight_kick(_serf, "loaded");
        _kicked += 1;
    }

    if (_kicked > 0) {
        show_debug_message("savegame: kicked " + string(_kicked) +
                           " travelling knights into motion");
    }
}

/// Put every serf named by the map on the occupancy layer his type calls for.
///
/// The map carries two of them - see MAP_KNIGHTS_PHANTOM in scr_map.gml - and
/// which one a serf belongs on follows from his type, so it can always be
/// recomputed rather than trusted. That matters in two cases:
///
///   - A file written before the knight layer existed has every knight on the
///     ordinary layer. Left alone they would block traffic as they used to,
///     and worse, the first knight to step off a tile would clear the wrong
///     layer and leave a tile naming somebody who has gone.
///
///   - A file written with MAP_KNIGHTS_PHANTOM set the other way round from
///     the build now loading it.
///
/// Cheap enough to do unconditionally: one pass over the tiles, no allocation,
/// and it runs once per load. Doing it every time rather than on a version
/// check means there is no way to load a file into the wrong arrangement.
function savegame_fix_serf_layers(_game) {
    var _map = _game.map;
    if (_map == undefined) {
        return;
    }

    var _count = _map.geom.tile_count;
    var _moved = 0;
    var _dropped = 0;

    for (var _pos = 0; _pos < _count; _pos++) {
        /* Read both layers before writing either. */
        var _si = _map.serf[_pos];
        var _ki = _map.knight[_pos];

        if (_si == 0 && _ki == 0) {
            continue;
        }

        /* Index 0 is the NULL-serf, a real object - Game allocates it so
           that 0 can mean "nobody" in the map arrays. serfs.get(0) therefore
           returns a struct, not undefined, and asking for it here made every
           occupied tile look like it held a second serf. */
        var _a = undefined;
        if (_si != 0) {
            _a = _game.serfs.get(_si);
        }
        var _b = undefined;
        if (_ki != 0) {
            _b = _game.serfs.get(_ki);
        }

        /* An index naming a serf who no longer exists is dropped here rather
           than carried forward to crash the first reader that trips over it. */
        if (_si != 0 && _a == undefined) {
            _dropped += 1;
        }
        if (_ki != 0 && _b == undefined && _ki != _si) {
            _dropped += 1;
        }

        _map.clear_tile_occupancy(_pos);

        if (_a != undefined) {
            /* He was on the ordinary layer, so he has moved if he now wants
               the knight one. */
            if (map_serf_is_phantom(_a)) {
                _moved += 1;
            }
            _map.claim_serf_index(_pos, _a);
        }

        /* Skip when both layers named the same serf: the claim above already
           placed him once, correctly. */
        if (_b != undefined && _ki != _si) {
            if (!map_serf_is_phantom(_b)) {
                _moved += 1;
            }

            /* Two different serfs wanting the same layer cannot both stand
               here. Keep the one already placed and let the other be found by
               the ordinary stale-tile healing; silently overwriting would lose
               a serf from the map without anybody noticing. */
            if (_map.blocked_for(_b, _pos)) {
                show_debug_message("savegame: serf #" + string(_ki) +
                                   " and serf #" + string(_si) +
                                   " both claim tile " + string(_pos) +
                                   " on the same layer - keeping #" + string(_si));
            } else {
                _map.claim_serf_index(_pos, _b);
            }
        }
    }

    if (_moved > 0) {
        show_debug_message("savegame: moved " + string(_moved) +
                           " serfs onto the occupancy layer their type calls for");
    }
    if (_dropped > 0) {
        show_debug_message("savegame: dropped " + string(_dropped) +
                           " map tiles naming serfs that no longer exist");
    }
}

/// Every per-tile array must be present and the right length. Reporting here
/// turns a crash somewhere far away into one line naming the field.
/// Print what an array looks like as saved and as applied, so a bad entry can
/// be pinned on the encoder or the decoder rather than guessed at.
function savegame_report_array(_name, _applied, _data) {
    show_debug_message("  applied: length " + string(array_length(_applied)));

    var _shown = "";
    var _limit = min(8, array_length(_applied));
    for (var _i = 0; _i < _limit; _i++) {
        _shown += string(_applied[_i]) + " ";
    }
    show_debug_message("  applied first " + string(_limit) + ": " + _shown);

    var _saved = undefined;
    if (is_struct(_data) && variable_struct_exists(_data, "map")) {
        if (variable_struct_exists(_data.map, _name)) {
            _saved = variable_struct_get(_data.map, _name);
        }
    }

    if (!is_array(_saved)) {
        show_debug_message("  saved: not an array (" + string(_saved) + ")");
        return;
    }

    var _undefined_count = 0;
    var _n = array_length(_saved);
    for (var _j = 0; _j < _n; _j++) {
        if (is_undefined(_saved[_j])) {
            _undefined_count += 1;
        }
    }

    var _saved_shown = "";
    var _saved_limit = min(8, _n);
    for (var _k = 0; _k < _saved_limit; _k++) {
        _saved_shown += string(_saved[_k]) + " ";
    }

    show_debug_message("  saved: length " + string(_n) + ", " +
                       string(_undefined_count) + " undefined");
    show_debug_message("  saved first " + string(_saved_limit) + ": " + _saved_shown);
}

function savegame_check_map(_game, _data) {
    var _map = _game.map;
    if (_map == undefined || !is_struct(_map) || !variable_struct_exists(_map, "geom")) {
        savegame_fail("loaded game has no map geometry");
        return false;
    }

    var _expected = _map.geom.tile_count;
    var _n = array_length(SAVEGAME_MAP_ARRAYS);

    for (var _i = 0; _i < _n; _i++) {
        var _name = SAVEGAME_MAP_ARRAYS[_i];

        if (!variable_struct_exists(_map, _name)) {
            savegame_fail("map." + _name + " is missing");
            return false;
        }

        var _array = variable_struct_get(_map, _name);
        if (!is_array(_array)) {
            savegame_fail("map." + _name + " is not an array");
            return false;
        }

        // idle_serf is the only non-numeric one.
        var _default = 0;
        if (_name == "idle_serf") {
            _default = false;
        }

        if (array_length(_array) == 0) {
            savegame_fail("map." + _name + " is empty, expected " + string(_expected));
            savegame_report_array(_name, _array, _data);
            return false;
        }

        if (array_length(_array) != _expected) {
            show_debug_message("savegame: map." + _name + " had " +
                               string(array_length(_array)) + " entries, padding to " +
                               string(_expected));
            savegame_report_array(_name, _array, _data);
            array_resize(_array, _expected);
        }

        var _repaired = 0;
        for (var _j = 0; _j < _expected; _j++) {
            if (is_undefined(_array[_j])) {
                _array[_j] = _default;
                _repaired += 1;
            }
        }

        if (_repaired > 0) {
            show_debug_message("savegame: map." + _name + " filled " + string(_repaired) +
                               " of " + string(_expected) + " missing entries with " +
                               string(_default));
            savegame_report_array(_name, _array, _data);
        }

        variable_struct_set(_map, _name, _array);
    }

    return true;
}

// ---------------------------------------------------------------- files

function savegame_slot_path(_slot) {
    return "settlers_save_" + string(_slot) + ".json";
}

/// Write a snapshot to an arbitrary path. Returns true on success.
/// Is this one of the numbered slot files, rather than a name the player typed?
/// Used to tell a deliberate "save it as this" from the F5 quicksave.
function savegame_is_slot_path(_path) {
    var _name = filename_name(_path);
    for (var _i = 0; _i < SAVEGAME_SLOTS; _i++) {
        if (_name == filename_name(savegame_slot_path(_i))) {
            return true;
        }
    }
    return false;
}

function savegame_save_path(_path, _game, _label = "") {
    if (_game == undefined) {
        show_debug_message("savegame: no game to save");
        return false;
    }

    /* "borntodie": the save NAME is the switch, and it works both ways. A save
       called borntodie arms the cheat; saving under any other name turns it off
       again and hands the game back to ordinary knights.

       Only a name the player actually CHOSE counts. Both deliberate routes are
       covered - the label typed into the save popup's slot row, and the file
       name typed into its name field - but the F5 quicksave supplies neither: it
       writes a numbered slot under a generated "Tick 1234 ..." label. Nobody
       named that, so a quicksave leaves the cheat exactly as it is rather than
       silently disarming it mid-assault.

       This runs BEFORE the snapshot is taken, on purpose. Standing the lads down
       changes serf state, and a save written from a snapshot taken beforehand
       would come back with cf_active off but soldiers still flagged mid-siege. */
    var _typed_name = _label;
    if (_typed_name == "" && !savegame_is_slot_path(_path)) {
        _typed_name = filename_name(_path);
    }
    if (_typed_name != "") {
        var _armed = cf_name_is_cheat(_typed_name);
        if (!_armed && cf_is_active()) {
            cf_stand_down(_game);
        }
        cf_set_active(_armed);
    }

    var _data = savegame_encode_game(_game);
    if (_label == "") {
        _data.label = SAVEGAME_DEFAULT_PREFIX + string(_game.tick) + "  " +
                      date_datetime_string(date_current_datetime());
    } else {
        _data.label = _label;
    }
    _data.cf_active = cf_is_active();

    var _text = json_stringify(_data);
    var _buffer = buffer_create(string_byte_length(_text) + 1, buffer_grow, 1);
    buffer_write(_buffer, buffer_text, _text);
    buffer_save(_buffer, _path);
    buffer_delete(_buffer);

    // Sidecar so the slot list can show a label without parsing the whole
    // snapshot: the save popup redraws every frame, and ten json_parse calls
    // over a few hundred KB each would make it unusable.
    var _label_buffer = buffer_create(string_byte_length(_data.label) + 1, buffer_grow, 1);
    buffer_write(_label_buffer, buffer_text, _data.label);
    buffer_save(_label_buffer, _path + ".label");
    buffer_delete(_label_buffer);

    show_debug_message("savegame: wrote " + string(_path) + " (" +
                       string(string_length(_text)) + " chars)");
    save_reminder_reset();
    return true;
}


/* ---------------------------------------------------------------------------
   The original's "since the last saving" reminders.

   The two messages have always been in the port - text and icon, from the
   original's own message table: "30 min. passed since the last saving" and
   "One hour passed since the last saving". Nothing ever sent them. Freeserf
   never did either, and the port inherited the gap.

   Timed on the REAL clock, not the game's. The reminder protects the player's
   time, and at 10x a game-time half hour would come round every three minutes.
   The pause does not stop it either: a paused game is still unsaved.

   At 30 minutes, then the hour message at 60, 120, 180 and so on. Reset by
   any save the player makes - both the save box and F5 come through
   savegame_save_path - and by any game being set up, whether new or loaded.
   NOT by the crash save, which is written straight through game_store_save:
   that is a snapshot of a broken world, not the player's work being kept.

   Raised on the player's own notification queue. Safe in multiplayer: the
   net checksum skips the message bit and never reads the message list, so a
   reminder on one machine is invisible to lockstep. */
#macro SAVE_REMINDER_FIRST_MS  (30 * 60 * 1000)
#macro SAVE_REMINDER_REPEAT_MS (60 * 60 * 1000)

function save_reminder_init() {
    global.save_reminder_since = current_time;
    global.save_reminder_sent = 0;   /* how many reminders since that time */
}

function save_reminder_reset() {
    global.save_reminder_since = current_time;
    global.save_reminder_sent = 0;
}

/// Called once a frame. Cheap: one subtraction until a reminder is due.
function save_reminder_step(_interface) {
    if (_interface == undefined) {
        return;
    }
    /* The start screen is not a game anybody could lose. */
    if (_interface.init_box != undefined && _interface.init_box.is_displayed()) {
        return;
    }
    var _player = _interface.get_player();
    if (_player == undefined) {
        return;
    }

    /* 30 minutes, then 60, 120, 180 ... - each message on the time it
       states, so "One hour passed" is never said at ninety minutes. */
    var _due = SAVE_REMINDER_FIRST_MS;
    if (global.save_reminder_sent > 0) {
        _due = global.save_reminder_sent * SAVE_REMINDER_REPEAT_MS;
    }
    if (current_time - global.save_reminder_since < _due) {
        return;
    }

    var _type = MessageType.one_h_since_save;
    if (global.save_reminder_sent == 0) {
        _type = MessageType.thirty_m_since_save;
    }
    _player.add_notification(_type, 0, 0);
    global.save_reminder_sent += 1;
}

/// Read a snapshot back. Returns a Game, or undefined.
function savegame_load_path(_path) {
    savegame_init_tables();
    global.savegame_last_error = "";

    if (!file_exists(_path)) {
        return savegame_fail("no file at " + string(_path));
    }

    var _buffer = buffer_load(_path);
    if (_buffer < 0) {
        return savegame_fail("could not open " + string(_path));
    }
    var _text = buffer_read(_buffer, buffer_text);
    buffer_delete(_buffer);

    var _data = undefined;
    try {
        _data = json_parse(_text);
    } catch (_e) {
        return savegame_fail("file is not valid JSON");
    }

    /* "borntodie": a save comes back exactly as it was written - on if the cheat
       was on when it was saved, off if it was not. variable_struct_get returns
       undefined for a key an older save does not have; those predate the flag,
       so fall back to reading the name the same way saving does.

       Effects in flight belong to the game being replaced, and their map
       positions mean nothing in the one coming in. */
    var _cf_flag = variable_struct_get(_data, "cf_active");
    if (_cf_flag != undefined) {
        cf_set_active(_cf_flag == true);
    } else {
        cf_set_active(cf_name_is_cheat(variable_struct_get(_data, "label")) ||
                      cf_name_is_cheat(filename_name(_path)));
    }
    global.cf_fx = [];
    global.cf_fx_count = 0;

    return savegame_decode_game(_data);
}

function savegame_slot_exists(_slot) {
    return file_exists(savegame_slot_path(_slot));
}

/// The typed name for a slot, or "" when the label was generated. Used to keep
/// a name on screen when an existing save is selected, so pressing SAVE writes
/// over it under the same name instead of a blank one.
function savegame_slot_name(_slot) {
    var _label = savegame_slot_label(_slot);
    var _prefix_length = string_length(SAVEGAME_DEFAULT_PREFIX);

    if (string_copy(_label, 1, _prefix_length) == SAVEGAME_DEFAULT_PREFIX) {
        return "";
    }
    if (string_char_at(_label, 1) == "-") {
        return "";   // "- empty -" and friends
    }

    return _label;
}

/// Short label for a slot, read from the sidecar written alongside the save.
/// Cheap enough to call from a draw handler.
function savegame_slot_label(_slot) {
    if (!savegame_slot_exists(_slot)) {
        return L("- empty -");
    }

    var _label_path = savegame_slot_path(_slot) + ".label";
    if (!file_exists(_label_path)) {
        return L("saved game");
    }

    var _buffer = buffer_load(_label_path);
    if (_buffer < 0) {
        return L("saved game");
    }
    var _text = buffer_read(_buffer, buffer_text);
    buffer_delete(_buffer);

    return _text;
}

function savegame_save_slot(_slot, _game, _label = "") {
    return savegame_save_path(savegame_slot_path(_slot), _game, _label);
}

function savegame_load_slot(_slot) {
    return savegame_load_path(savegame_slot_path(_slot));
}

// ---------------------------------------------------------------- self test

/// Encode, decode, re-encode and compare. Catches fields that do not survive
/// the round trip without needing a save file or a restart.
///
/// Decoded WITHOUT the load-time repairs. They mend the game they are given -
/// knights sent on their way again, occupancy rebuilt, garrison counts
/// corrected - so with them running this test compares a file against a game
/// that has moved on since, and reports a serialisation failure that is really
/// the repairs doing their job. A save can only be judged against what it says,
/// which is what the second encode reads.
function savegame_self_test(_game) {
    var _first = json_stringify(savegame_encode_game(_game));

    var _copy = savegame_decode_game(json_parse(_first), false);
    if (_copy == undefined) {
        show_debug_message("savegame self test: decode returned nothing");
        return false;
    }

    var _second = json_stringify(savegame_encode_game(_copy));
    if (_first == _second) {
        show_debug_message("savegame self test: PASSED (" +
                           string(string_length(_first)) + " chars)");
        return true;
    }

    show_debug_message("savegame self test: FAILED, lengths " +
                       string(string_length(_first)) + " vs " +
                       string(string_length(_second)));

    var _limit = min(string_length(_first), string_length(_second));
    for (var _i = 1; _i <= _limit; _i++) {
        if (string_char_at(_first, _i) != string_char_at(_second, _i)) {
            var _from = max(1, _i - 120);
            show_debug_message("  first difference at char " + string(_i));
            show_debug_message("  before: ..." + string_copy(_first, _from, 240));
            show_debug_message("  after:  ..." + string_copy(_second, _from, 240));
            break;
        }
    }

    return false;
}

// ---------------------------------------------------------- mission progress
// Not in Freeserf, which never recorded what you had finished. Which missions
// have been won is kept in an ini beside the save slots, so the start screen can
// mark them off and you can see where you got to.
//
// Deliberately its own file rather than part of a save: progress belongs to the
// player, not to one game, and it has to survive starting a new mission.
//
// An ini rather than JSON in a buffer. GameMaker's ini_* functions read and
// write the sandboxed save area as one operation, with no separate load step to
// get wrong, and ini_close() is what commits the file - so a write cannot end up
// somewhere the next read does not look. The section is named so other settings
// can move in later without disturbing this one.

#macro PROGRESS_PATH    "settlers.ini"
#macro PROGRESS_SECTION "missions"

/// The lower bound on how many flags to keep, whatever the mission table says.
/// If the table were ever empty or not yet built when progress is first asked
/// about, an array sized from it would be empty AND CACHED THAT WAY - after
/// which every mission reads as not done and every attempt to record one is
/// dropped, silently and permanently. This makes that unreachable.
#macro PROGRESS_MIN_SLOTS 64

function progress_key(_index) {
    return "mission_" + string(_index);
}

/// Which mission is in play, recorded by GameInitBox the moment it starts one
/// and -1 for anything that is not a numbered mission. Game.mission_index is
/// still the primary record - it serialises, so a mission resumed from a save
/// knows what it is - but this does not travel through the Game at all, so
/// nothing that copies, resets or re-creates the Game can lose it.
function progress_set_current_mission(_index) {
    global.current_mission_index = _index;
    show_debug_message("progress: current mission index is now " + string(_index));
}

function progress_get_current_mission() {
    if (!variable_global_exists("current_mission_index")) {
        return -1;
    }
    return global.current_mission_index;
}

/// The index a finished game should tick off: what the Game says if it knows,
/// otherwise what the start screen last launched.
function progress_index_for_game(_game) {
    if (_game != undefined && _game.mission_index >= 0) {
        return _game.mission_index;
    }
    return progress_get_current_mission();
}

/// Everything this knows, to the output log. Bound to F12 alongside the save
/// slot dump, so the state can be read off in one key rather than inferred.
function progress_dump(_game) {
    progress_load();
    show_debug_message("--- mission progress ---");
    show_debug_message("  file: " + game_save_id + PROGRESS_PATH +
                       "  exists=" + string(file_exists(PROGRESS_PATH)));
    show_debug_message("  start screen last launched index: " +
                       string(progress_get_current_mission()));
    if (_game == undefined) {
        show_debug_message("  no game running");
    } else {
        show_debug_message("  this game: mission_index=" + string(_game.mission_index) +
                           " game_over=" + string(_game.game_over) +
                           " game_over_shown=" + string(_game.game_over_shown));
        show_debug_message("  would tick index: " + string(progress_index_for_game(_game)));
    }
    var _list = "";
    for (var _i = 0; _i < array_length(global.progress_done); _i++) {
        if (global.progress_done[_i]) {
            _list += string(_i + 1) + " ";
        }
    }
    if (_list == "") {
        _list = "(none)";
    }
    show_debug_message("  missions recorded complete: " + _list);
}

/// Read the ini into memory once. The start screen asks about the selected
/// mission on every frame it draws, so this must not touch the disk each time.
function progress_load() {
    if (variable_global_exists("progress_done")) {
        return;
    }

    var _count = game_info_get_mission_count();
    if (_count < PROGRESS_MIN_SLOTS) {
        _count = PROGRESS_MIN_SLOTS;
    }
    global.progress_done = array_create(_count, false);

    ini_open(PROGRESS_PATH);
    var _found = 0;
    for (var _i = 0; _i < _count; _i++) {
        if (ini_read_real(PROGRESS_SECTION, progress_key(_i), 0) != 0) {
            global.progress_done[_i] = true;
            _found++;
        }
    }
    ini_close();

    show_debug_message("progress: " + string(_found) + " mission(s) recorded as " +
                       "complete, from " + game_save_id + PROGRESS_PATH);
}

/// Has this mission been won? Index is 0-based, as game_mission is.
function progress_mission_is_done(_index) {
    progress_load();
    if (_index < 0 || _index >= array_length(global.progress_done)) {
        return false;
    }
    return global.progress_done[_index];
}

/// Record a win and commit it at once. Writing immediately rather than at
/// shutdown is the point: the game can be closed from the window's X, and a
/// mission won but not recorded is exactly the thing a player would notice.
/// Safe to call more than once for the same mission - the callers deliberately
/// do, so that every path to a victory records it.
function progress_mark_mission_done(_index) {
    if (_index < 0) {
        show_debug_message("progress: asked to record mission index " + string(_index) +
                           ", which is not a mission - nothing written");
        return;
    }

    progress_load();

    /* Writing past the end of a GML array extends it, so an index beyond what
       the mission table admitted to is still stored rather than dropped. */
    global.progress_done[_index] = true;

    ini_open(PROGRESS_PATH);
    ini_write_real(PROGRESS_SECTION, progress_key(_index), 1);
    ini_close();   /* ini_close is what actually writes the file out */

    /* Read it straight back. This separates the two ways the mark can fail -
       never called, or called and not persisted - which from the start screen
       look identical, and which is what made this hard to pin down. */
    ini_open(PROGRESS_PATH);
    var _check = ini_read_real(PROGRESS_SECTION, progress_key(_index), 0);
    ini_close();

    var _note = "";
    if (_check == 0) {
        _note = "  *** WRITE DID NOT STICK ***";
    }
    show_debug_message("progress: mission " + string(_index + 1) +
                       " marked complete in " + game_save_id + PROGRESS_PATH +
                       " - read back as " + string(_check) + _note);
}
