// scr_building.gml - Ported from Freeserf src/building.h and src/building.cc (GPL-3.0),
// original copyright (C) 2012-2013 Jon Lund Steffensen <jonlst@gmail.com>.
// Building class, BuildingType enum, construction/request tables and
// building_get_score_from_type().
//
// Notes on the port:
//  - Building.stock is an array of BUILDING_MAX_STOCK structs
//    {type, prio, available, requested, maximum} (C++ Building::Stock).
//  - The C++ union u {tick, level} is split: `u` is only the levelling
//    height (get_level/set_level), and the burning clock is `burn_tick`
//    (get_tick/set_tick). Sharing one field let a burning site's clock be
//    read as a target height. Saves from before the split are mended in
//    savegame_split_building_ticks.
//  - inventory is an Inventory struct or undefined (C++ nullptr).

// Max number of different types of resources accepted by buildings.
#macro BUILDING_MAX_STOCK 3

enum BuildingType {
    none = 0,
    fisher,
    lumberjack,
    boatbuilder,
    stonecutter,
    stone_mine,
    coal_mine,
    iron_mine,
    gold_mine,
    forester,
    stock,
    hut,
    farm,
    butcher,
    pig_farm,
    mill,
    baker,
    sawmill,
    steel_smelter,
    tool_maker,
    weapon_smith,
    tower,
    fortress,
    gold_smelter,
    castle
}

function building_init_tables() {
    if (variable_global_exists("building_tables_initialised")) {
        return;
    }
    global.building_tables_initialised = true;

    /* What each building is called, for the hover box over the map. English,
       and the English is the locale key - L() turns it into German at the
       moment it is drawn. Indexed by BuildingType, so it must have one entry
       per enumerator; building_type_display_name checks the bounds anyway. */
    global.building_type_display_name = [
        "",                 // none
        "Fisherman",        // fisher
        "Lumberjack",       // lumberjack
        "Boatbuilder",      // boatbuilder
        "Stonecutter",      // stonecutter
        "Stone mine",       // stone_mine
        "Coal mine",        // coal_mine
        "Iron mine",        // iron_mine
        "Gold mine",        // gold_mine
        "Forester",         // forester
        "Stock",            // stock
        "Hut",              // hut
        "Farm",             // farm
        "Butcher",          // butcher
        "Pig farm",         // pig_farm
        "Mill",             // mill
        "Baker",            // baker
        "Sawmill",          // sawmill
        "Steel smelter",    // steel_smelter
        "Toolmaker",        // tool_maker
        "Weaponsmith",      // weapon_smith
        "Tower",            // tower
        "Fortress",         // fortress
        "Gold smelter",     // gold_smelter
        "Castle"            // castle
    ];

    // ConstructionInfo const_info[] : {map_obj, planks, stones, phase_1, phase_2}
    global.building_const_info = [
        { map_obj: MapObject.none,           planks: 0, stones: 0, phase_1:    0, phase_2:    0 },  // BUILDING_NONE
        { map_obj: MapObject.small_building, planks: 2, stones: 0, phase_1: 4096, phase_2: 4096 },  // BUILDING_FISHER
        { map_obj: MapObject.small_building, planks: 2, stones: 0, phase_1: 4096, phase_2: 4096 },  // BUILDING_LUMBERJACK
        { map_obj: MapObject.small_building, planks: 3, stones: 0, phase_1: 4096, phase_2: 2048 },  // BUILDING_BOATBUILDER
        { map_obj: MapObject.small_building, planks: 2, stones: 0, phase_1: 4096, phase_2: 4096 },  // BUILDING_STONECUTTER
        { map_obj: MapObject.small_building, planks: 4, stones: 1, phase_1: 2048, phase_2: 1366 },  // BUILDING_STONEMINE
        { map_obj: MapObject.small_building, planks: 5, stones: 0, phase_1: 2048, phase_2: 1366 },  // BUILDING_COALMINE
        { map_obj: MapObject.small_building, planks: 5, stones: 0, phase_1: 2048, phase_2: 1366 },  // BUILDING_IRONMINE
        { map_obj: MapObject.small_building, planks: 5, stones: 0, phase_1: 2048, phase_2: 1366 },  // BUILDING_GOLDMINE
        { map_obj: MapObject.small_building, planks: 2, stones: 0, phase_1: 4096, phase_2: 4096 },  // BUILDING_FORESTER
        { map_obj: MapObject.large_building, planks: 4, stones: 3, phase_1: 1366, phase_2: 1024 },  // BUILDING_STOCK
        { map_obj: MapObject.small_building, planks: 1, stones: 1, phase_1: 4096, phase_2: 4096 },  // BUILDING_HUT
        { map_obj: MapObject.large_building, planks: 4, stones: 1, phase_1: 2048, phase_2: 1366 },  // BUILDING_FARM
        { map_obj: MapObject.large_building, planks: 2, stones: 1, phase_1: 4096, phase_2: 2048 },  // BUILDING_BUTCHER
        { map_obj: MapObject.large_building, planks: 4, stones: 1, phase_1: 2048, phase_2: 1366 },  // BUILDING_PIGFARM
        { map_obj: MapObject.small_building, planks: 3, stones: 1, phase_1: 2048, phase_2: 2048 },  // BUILDING_MILL
        { map_obj: MapObject.large_building, planks: 2, stones: 1, phase_1: 4096, phase_2: 2048 },  // BUILDING_BAKER
        { map_obj: MapObject.large_building, planks: 3, stones: 2, phase_1: 2048, phase_2: 1366 },  // BUILDING_SAWMILL
        { map_obj: MapObject.large_building, planks: 3, stones: 2, phase_1: 2048, phase_2: 1366 },  // BUILDING_STEELSMELTER
        { map_obj: MapObject.large_building, planks: 3, stones: 3, phase_1: 2048, phase_2: 1024 },  // BUILDING_TOOLMAKER
        { map_obj: MapObject.large_building, planks: 2, stones: 1, phase_1: 4096, phase_2: 2048 },  // BUILDING_WEAPONSMITH
        { map_obj: MapObject.large_building, planks: 2, stones: 3, phase_1: 2048, phase_2: 1366 },  // BUILDING_TOWER
        { map_obj: MapObject.large_building, planks: 5, stones: 5, phase_1: 1024, phase_2:  683 },  // BUILDING_FORTRESS
        { map_obj: MapObject.large_building, planks: 4, stones: 1, phase_1: 2048, phase_2: 1366 },  // BUILDING_GOLDSMELTER
        { map_obj: MapObject.castle,         planks: 0, stones: 0, phase_1:  256, phase_2:  256 }   // BUILDING_CASTLE
    ];

    // Request requests[] (request_serf_if_needed): {serf_type, res_type_1, res_type_2}
    global.building_requests = [
        { serf_type: SerfType.none,         res_type_1: ResourceType.none,    res_type_2: ResourceType.none   },
        { serf_type: SerfType.fisher,       res_type_1: ResourceType.rod,     res_type_2: ResourceType.none   },
        { serf_type: SerfType.lumberjack,   res_type_1: ResourceType.axe,     res_type_2: ResourceType.none   },
        { serf_type: SerfType.boat_builder, res_type_1: ResourceType.hammer,  res_type_2: ResourceType.none   },
        { serf_type: SerfType.stonecutter,  res_type_1: ResourceType.pick,    res_type_2: ResourceType.none   },
        { serf_type: SerfType.miner,        res_type_1: ResourceType.pick,    res_type_2: ResourceType.none   },
        { serf_type: SerfType.miner,        res_type_1: ResourceType.pick,    res_type_2: ResourceType.none   },
        { serf_type: SerfType.miner,        res_type_1: ResourceType.pick,    res_type_2: ResourceType.none   },
        { serf_type: SerfType.miner,        res_type_1: ResourceType.pick,    res_type_2: ResourceType.none   },
        { serf_type: SerfType.forester,     res_type_1: ResourceType.none,    res_type_2: ResourceType.none   },
        { serf_type: SerfType.none,         res_type_1: ResourceType.none,    res_type_2: ResourceType.none   },
        { serf_type: SerfType.none,         res_type_1: ResourceType.none,    res_type_2: ResourceType.none   },
        { serf_type: SerfType.farmer,       res_type_1: ResourceType.scythe,  res_type_2: ResourceType.none   },
        { serf_type: SerfType.butcher,      res_type_1: ResourceType.cleaver, res_type_2: ResourceType.none   },
        { serf_type: SerfType.pig_farmer,   res_type_1: ResourceType.none,    res_type_2: ResourceType.none   },
        { serf_type: SerfType.miller,       res_type_1: ResourceType.none,    res_type_2: ResourceType.none   },
        { serf_type: SerfType.baker,        res_type_1: ResourceType.none,    res_type_2: ResourceType.none   },
        { serf_type: SerfType.sawmiller,    res_type_1: ResourceType.saw,     res_type_2: ResourceType.none   },
        { serf_type: SerfType.smelter,      res_type_1: ResourceType.none,    res_type_2: ResourceType.none   },
        { serf_type: SerfType.toolmaker,    res_type_1: ResourceType.hammer,  res_type_2: ResourceType.saw    },
        { serf_type: SerfType.weapon_smith, res_type_1: ResourceType.hammer,  res_type_2: ResourceType.pincer },
        { serf_type: SerfType.none,         res_type_1: ResourceType.none,    res_type_2: ResourceType.none   },
        { serf_type: SerfType.none,         res_type_1: ResourceType.none,    res_type_2: ResourceType.none   },
        { serf_type: SerfType.smelter,      res_type_1: ResourceType.none,    res_type_2: ResourceType.none   },
        { serf_type: SerfType.none,         res_type_1: ResourceType.none,    res_type_2: ResourceType.none   }
    ];

    // update_military_flag_state
    global.building_border_check_offsets = [
        31,  32,  33,  34,  35,  36,  37,  38,  39,  40,  41,  42,
        100, 101, 102, 103, 104, 105, 106, 107, 108,
        259, 260, 261, 262, 263, 264,
        241, 242, 243, 244, 245, 246,
        217, 218, 219, 220, 221, 222, 223, 224, 225, 226, 227, 228,
        247, 248, 249, 250, 251, 252,
        -1,

        265, 266, 267, 268, 269, 270, 271, 272, 273, 274, 275, 276,
        -1,

        277, 278, 279, 280, 281, 282, 283, 284, 285, 286, 287, 288,
        289, 290, 291, 292, 293, 294,
        -1
    ];

    // update_military
    global.building_hut_occupants_from_level = [
        1, 1, 2, 2, 3,
        1, 1, 1, 1, 2
    ];

    global.building_tower_occupants_from_level = [
        1, 2, 3, 4, 6,
        1, 1, 2, 3, 4
    ];

    global.building_fortress_occupants_from_level = [
        1, 3, 6, 9, 12,
        1, 2, 4, 6, 8
    ];

    // building_get_score_from_type
    global.building_score_from_type = [
        2, 2, 2, 2, 5, 5, 5, 5, 2, 10,
        3, 6, 4, 6, 5, 4, 7, 7, 9, 4,
        8, 15, 6, 20
    ];
}

/// The name the player reads for a building type, in the current language.
/// "" for none or anything outside the table, so a caller can treat an empty
/// string as "nothing to show".
function building_type_display_name(_type) {
    building_init_tables();
    var _names = global.building_type_display_name;
    if (_type <= BuildingType.none || _type >= array_length(_names)) {
        return "";
    }
    return L(_names[_type]);
}

/// Port of the free function building_get_score_from_type(Building::Type type).
function building_get_score_from_type(_type) {
    building_init_tables();
    return global.building_score_from_type[_type - 1];
}

function Building(_game, _index) : GameObject(_game, _index) constructor {
    building_init_tables();

    type = BuildingType.none;
    constructing = true; /* Unfinished building */
    flag = 0;
    playing_sfx = false;
    threat_level = 0;
    owner = 0;
    serf_requested = false;
    serf_request_failed = false;
    burning = false;
    active = false;
    holder = false;
    pos = 0;
    progress = 0;
    /* Whether the owner has been told about the attack wave now on its way.
       See take_attack_warning. Not in the C++: saved with the rest. */
    attack_warned = false;
    u = 0;          /* levelling height (was union { tick; level; }) */
    burn_tick = 0;  /* tick the burning clock last ran, see update() */
    /* The serf this building's holder request was granted to (digger,
       builder or worker), 0 when none is on the way. requested_serf_reached
       takes in only that serf, so no second digger can arrive and dig
       unrecorded - see the note there. 0 also for requests made before
       1.2.7 saves, which are taken on trust. */
    requested_serf = 0;
    inventory = undefined;

    stock = array_create(BUILDING_MAX_STOCK, undefined);
    for (var _j = 0; _j < BUILDING_MAX_STOCK; _j++) {
        stock[_j] = {
            type: ResourceType.none,
            prio: 0,
            available: 0,
            requested: 0,
            maximum: 0
        };
    }

    first_knight = 0;
    burning_counter = 0;

    /* "borntodie" cheat: damage taken so far. It is stored as an accumulating
       total rather than a remaining-hitpoints count because how much a building
       can take depends on its TYPE, and type is not known here in the
       constructor - see cf_building_hp_for() in scr_cheat_cf.gml, which is a
       pure function of the type and is consulted at the moment of comparison.
       Inert unless the cheat is armed. */
    cf_damage = 0;

    // -----------------------------------------------------------------------
    // Inline getters/setters from building.h
    // -----------------------------------------------------------------------

    static get_position = function() {
        return pos;
    };
    static set_position = function(_position) {
        pos = _position;
    };

    static get_flag_index = function() {
        return flag;
    };
    static link_flag = function(_flag_index) {
        flag = _flag_index;
    };
    static unlink_flag = function() {
        flag = 0;
    };

    static has_knight = function() {
        return (first_knight != 0);
    };
    static get_first_knight = function() {
        return first_knight;
    };

    static get_burning_counter = function() {
        return burning_counter;
    };
    static set_burning_counter = function(_counter) {
        burning_counter = _counter;
    };
    static decrease_burning_counter = function(_delta) {
        burning_counter -= _delta;
    };

    /* Type of building. */
    static get_type = function() {
        return type;
    };
    static is_military = function() {
        return (type == BuildingType.hut) ||
               (type == BuildingType.tower) ||
               (type == BuildingType.fortress) ||
               (type == BuildingType.castle);
    };
    /* Owning player of the building. */
    static get_owner = function() {
        return owner;
    };
    static set_owner = function(_new_owner) {
        owner = _new_owner;
    };
    /* Whether construction of the building is finished. */
    static is_done = function() {
        return !constructing;
    };
    /* A burning site is not levelling any more: its digger has been sent
       away and the ground stays as far as he got. */
    static is_leveling = function() {
        return (!is_done() && progress == 0 && !burning);
    };
    static get_progress = function() {
        return progress;
    };
    static set_under_attack = function() {
        progress |= (1 << 0);
    };
    static is_under_attack = function() {
        return ((progress & (1 << 0)) != 0);
    };

    /* One "under attack" message per attack wave, not one per duel.

       The C++ sends the message every time an attacking knight reaches the
       building and calls a defender out, and the under-attack bit it tests
       is set by start_attack and never cleared - so once a building had been
       attacked at all, every fight at its door, from that wave or any later
       one, put another copy in the owner's message queue. A castle holding
       off twenty knights said so twenty times.

       Now the first knight of a wave to arrive raises it and the rest of
       that wave are quiet. start_attack re-arms it each time it sends knights
       at the building, so the next wave is reported again. */
    static rearm_attack_warning = function() {
        attack_warned = false;
    };
    static take_attack_warning = function() {
        if (!is_under_attack() || attack_warned) {
            return false;
        }
        attack_warned = true;
        return true;
    };

    /* The threat level of the building. Higher values mean that
     the building is closer to the enemy. */
    static get_threat_level = function() {
        return threat_level;
    };
    /* Building is currently playing back a sound effect. */
    static is_playing_sfx = function() {
        return playing_sfx;
    };
    static start_playing_sfx = function() {
        playing_sfx = true;
    };
    static stop_playing_sfx = function() {
        playing_sfx = false;
    };
    /* Building is active (specifics depend on building type). */
    static is_active = function() {
        return active;
    };
    static start_activity = function() {
        active = true;
    };
    static stop_activity = function() {
        active = false;
    };
    /* Building is burning. */
    static is_burning = function() {
        return burning;
    };
    /* Building has an associated serf. */
    static has_serf = function() {
        return holder;
    };
    /* Building has succesfully requested a serf. _serf is the one called
       out for it. */
    static serf_request_granted = function(_serf) {
        serf_requested = true;
        requested_serf = _serf.get_index();
    };
    /* Building has requested a serf but none was available. */
    static clear_serf_request_failure = function() {
        serf_request_failed = false;
    };

    /* Building has inventory and the inventory pointer is valid. */
    static has_inventory = function() {
        return (inventory != undefined);
    };
    static get_inventory = function() {
        return inventory;
    };
    static set_inventory = function(_inventory) {
        inventory = _inventory;
    };

    static get_level = function() {
        return u;
    };
    static set_level = function(_level) {
        u = _level;
    };

    static get_tick = function() {
        return burn_tick;
    };
    static set_tick = function(_tick) {
        burn_tick = _tick;
    };

    static get_knight_count = function() {
        return waiting_planks();
    };

    static waiting_stone = function() {
        return stock[1].available;  // Stone allways in stock #1
    };
    static waiting_planks = function() {
        return stock[0].available;  // Planks allways in stock #0
    };

    static is_stock_active = function(_stock_num) {
        return (stock[_stock_num].type > 0);
    };
    static get_res_count_in_stock = function(_stock_num) {
        return stock[_stock_num].available;
    };
    static get_res_type_in_stock = function(_stock_num) {
        return stock[_stock_num].type;
    };
    static get_maximum_in_stock = function(_stock_num) {
        return stock[_stock_num].maximum;
    };
    static get_requested_in_stock = function(_stock_num) {
        return stock[_stock_num].requested;
    };
    static set_priority_in_stock = function(_stock_num, _priority) {
        stock[_stock_num].prio = _priority;
    };
    static set_initial_res_in_stock = function(_stock_num, _count) {
        stock[_stock_num].available = _count;
    };
    static plank_used_for_build = function() {
        stock[0].available -= 1;
        stock[0].maximum -= 1;
    };
    static stone_used_for_build = function() {
        stock[1].available -= 1;
        stock[1].maximum -= 1;
    };
    static decrease_requested_for_stock = function(_stock_num) {
        stock[_stock_num].requested -= 1;
    };

    static pigs_count = function() {
        return stock[1].available;
    };
    static send_pig_to_butcher = function() {
        stock[1].available -= 1;
    };
    static place_new_pig = function() {
        stock[1].available += 1;
    };

    static boat_clear = function() {
        stock[1].available = 0;
    };
    static boat_do = function() {
        stock[1].available++;
    };

    static requested_knight_attacking_on_walk = function() {
        stock[0].requested -= 1;
    };
    static requested_knight_defeat_on_walk = function() {
        if (!has_inventory()) {
            stock[0].requested -= 1;
        }
    };

    // -----------------------------------------------------------------------
    // building.cc
    // -----------------------------------------------------------------------

    static start_building = function(_type) {
        type = _type;
        var _map_obj = global.building_const_info[type].map_obj;
        if (_map_obj == MapObject.large_building) {
            progress = 0;
        } else {
            progress = 1;
        }

        if (type == BuildingType.castle) {
            active = true;
            holder = true;

            stock[0].available = 0xff;
            stock[0].requested = 0xff;
            stock[1].available = 0xff;
            stock[1].requested = 0xff;
        } else {
            stock[0].type = ResourceType.plank;
            stock[0].prio = 0;
            stock[0].maximum = global.building_const_info[type].planks;
            stock[1].type = ResourceType.stone;
            stock[1].prio = 0;
            stock[1].maximum = global.building_const_info[type].stones;
        }

        return _map_obj;
    };

    static done_leveling = function() {
        progress = 1;
        holder = false;
        first_knight = 0;
    };

    static build_progress = function() {
        var _frame_finished = 0;
        if ((progress & (1 << 15)) != 0) {
            _frame_finished = 1;
        }
        if (_frame_finished == 0) {
            progress += global.building_const_info[type].phase_1;
        } else {
            progress += global.building_const_info[type].phase_2;
        }

        if (progress <= 0xffff) {
            // Not finished yet
            return false;
        }

        progress = 0;
        constructing = false; /* Building finished */
        first_knight = 0;

        if (type == BuildingType.castle) {
            return true;
        }

        holder = false;

        if (is_military()) {
            update_military_flag_state();
        }

        var _f = game.get_flag(get_flag_index());

        stock_init(0, ResourceType.none, 0);
        stock_init(1, ResourceType.none, 0);
        _f.clear_flags();

        /* Update player fields. */
        var _player = game.get_player(owner);
        _player.building_built(self);

        return true;
    };

    static increase_mining = function(_res) {
        active = true;

        if (progress == 0x8000) {
            /* Handle empty mine. */
            var _player = game.get_player(owner);
            if (_player.is_ai()) {
                /* TODO Burn building. */
            }

            _player.add_notification(MessageType.mine_empty, pos, type - BuildingType.stone_mine);
        }

        progress = (progress << 1) & 0xffff;
        if (_res > 0) {
            progress++;
        }
    };

    static set_first_knight = function(_serf) {
        first_knight = _serf;

        /* Test whether building is already occupied by knights */
        if (!active) {
            active = true;

            var _mil_type = -1;
            var _max_gold = -1;
            switch (type) {
                case BuildingType.hut:
                    _mil_type = 0;
                    _max_gold = 2;
                    break;
                case BuildingType.tower:
                    _mil_type = 1;
                    _max_gold = 4;
                    break;
                case BuildingType.fortress:
                    _mil_type = 2;
                    _max_gold = 8;
                    break;
                default:
                    /* Not a garrison, so there is no gold stock to set up and
                       no occupation to announce. */
                    fault_note("building.first_knight.type",
                               "building " + string(get_index()) +
                               " type " + string(type));
                    return;
            }

            game.get_player(owner).add_notification(MessageType.knight_occupied, pos,
                                                    _mil_type);

            var _f = game.get_flag_at_pos(game.get_map().move_down_right(pos));
            _f.clear_flags();
            stock_init(1, ResourceType.gold_bar, _max_gold);
            game.building_captured(self);
        }
    };

    static call_defender_out = function() {
        /* Remove knight from stats of defending building */
        if (has_inventory()) { /* Castle */
            game.get_player(get_owner()).decrease_castle_knights();
        } else {
            stock[0].available -= 1;
            stock[0].requested += 1;
        }

        /* The last knight in the list has to defend. */
        var _first_serf = game.get_serf(first_knight);
        var _def_serf = _first_serf.extract_last_knight_from_list();

        if (_def_serf.get_index() == first_knight) {
            first_knight = 0;
        }

        return _def_serf;
    };

    static call_attacker_out = function(_knight_index) {
        stock[0].available -= 1;

        /* Unlink the SELECTED knight, preserving the order of the others.

           This used to ignore _knight_index and take the last knight in the
           list (the old Freeserf code, since fixed upstream), so the
           strongest/weakest choice Player.start_attack makes was thrown away
           and attackers came out in whatever order they had arrived - which
           players read as "random". Current Freeserf unlinks the one asked
           for; so does this. */
        var _knight = game.get_serf(_knight_index);
        if (_knight == undefined) {
            /* Not in the list any more: fall back to the old behaviour rather
               than lose the attack. */
            fault_note("building.call_attacker_out.missing",
                       "building " + string(get_index()) +
                       " serf " + string(_knight_index));
            var _first_serf = game.get_serf(first_knight);
            var _def_serf = _first_serf.extract_last_knight_from_list();
            if (_def_serf.get_index() == first_knight) {
                first_knight = 0;
            }
            return _def_serf;
        }

        if (first_knight == _knight_index) {
            first_knight = _knight.get_next();
        } else {
            var _prev = game.get_serf(first_knight);
            while (_prev != undefined && _prev.get_next() != _knight_index) {
                _prev = (_prev.get_next() == 0) ? undefined
                                                : game.get_serf(_prev.get_next());
            }
            if (_prev != undefined) {
                _prev.set_next(_knight.get_next());
            }
        }
        /* He is out of the list: his own link must not keep pointing into it. */
        _knight.set_next(0);

        return _knight;
    };

    static military_gold_count = function() {
        var _count = 0;

        if (get_type() == BuildingType.hut ||
            get_type() == BuildingType.tower ||
            get_type() == BuildingType.fortress) {
            for (var _j = 0; _j < BUILDING_MAX_STOCK; _j++) {
                if (stock[_j].type == ResourceType.gold_bar) {
                    _count += stock[_j].available;
                }
            }
        }

        return _count;
    };

    static cancel_transported_resource = function(_res) {
        var _res_ = _res;
        if (_res_ == ResourceType.fish ||
            _res_ == ResourceType.meat ||
            _res_ == ResourceType.bread) {
            _res_ = ResourceType.group_food;
        }

        var _in_stock = -1;
        for (var _i = 0; _i < BUILDING_MAX_STOCK; _i++) {
            if (stock[_i].type == _res_) {
                _in_stock = _i;
                break;
            }
        }

        if (_in_stock >= 0) {
            stock[_in_stock].requested -= 1;
            if (stock[_in_stock].requested < 0) {
                /* Same family as requested_resource_delivered above: the
                   count was already wrong when we got here, and throwing
                   only decides that the game ends now rather than later.
                   Clamp, log, carry on. */
                show_debug_message("building: #" + string(get_index()) +
                                   " type " + string(type) +
                                   " at " + string(pos) +
                                   " had delivery of resource " + string(_res) +
                                   " (stock " + string(_in_stock) +
                                   ") cancelled with none requested - clamped");
                stock[_in_stock].requested = 0;
            }
        }
    };

    static add_requested_resource = function(_res, _fix_priority) {
        for (var _j = 0; _j < BUILDING_MAX_STOCK; _j++) {
            if (stock[_j].type == _res) {
                if (_fix_priority) {
                    var _prio = stock[_j].prio;
                    if ((_prio & 1) == 0) {
                        _prio = 0;
                    }
                    stock[_j].prio = _prio >> 1;
                } else {
                    stock[_j].prio = 0;
                }
                stock[_j].requested += 1;
                return true;
            }
        }

        return false;
    };

    static stock_init = function(_stock_num, _res_type, _maximum) {
        stock[_stock_num].type = _res_type;
        stock[_stock_num].prio = 0;
        stock[_stock_num].maximum = _maximum;
    };

    /// Take a resource a serf has just carried in.
    ///
    /// Returns TRUE if the building took it. FALSE means nothing here has a
    /// place for it and the caller still owns it - see the serf's delivering
    /// state, which puts it back on the flag rather than into nowhere.
    ///
    /// It used to return nothing and throw on that case, which is what Freeserf
    /// does, and a player lost a game to it:
    ///
    ///   Unable to find a handler for exception Delivered unexpected resource.
    ///   in requested_resource_delivered ... handle_serf_delivering_state
    ///
    /// A finished building has a window where an unexpected resource is not
    /// even surprising. When construction completes, build_progress() resets
    /// BOTH stock slots to ResourceType.none, and the production types are not
    /// set until the worker walks over and enters - see the stock_init calls in
    /// the serf's enter-building handling. Between those two moments the
    /// building has no slot for anything at all, and that gap is as long as the
    /// walk from the castle. Anything still on its way from the construction -
    /// a plank or a stone one flag behind the last one - lands in it.
    static requested_resource_delivered = function(_resource) {
        if (burning) {
            /* Lost, as in the original: a building on fire is not somewhere to
               put a plank back. */
            return true;
        }
        if (has_inventory()) {
            inventory.push_resource(_resource);
            return true;
        } else {
            var _resource_ = _resource;
            if (_resource_ == ResourceType.fish ||
                _resource_ == ResourceType.meat ||
                _resource_ == ResourceType.bread) {
                _resource_ = ResourceType.group_food;
            }

            /* Add to building stock */
            for (var _i = 0; _i < BUILDING_MAX_STOCK; _i++) {
                if (stock[_i].type == _resource_) {
                    stock[_i].available += 1;
                    stock[_i].requested -= 1;
                    if (stock[_i].requested < 0) {
                        /* Freeserf throws here ("Delivered more resources
                           than requested"), and so did this port until it
                           took a running game down. A resource that arrives
                           unannounced is still a resource: keep it, clamp the
                           request count, and say so loudly enough to be found
                           in the log. The count can only have gone wrong
                           upstream - a request cancelled for a delivery that
                           was still on its way is the usual shape - and one
                           extra item in stock delays the next request, which
                           is harmless. */
                        show_debug_message("building: #" + string(get_index()) +
                                           " type " + string(type) +
                                           " at " + string(pos) +
                                           " was delivered resource " +
                                           string(_resource) +
                                           " (stock " + string(_i) +
                                           ") with none requested - kept it; " +
                                           "available now " +
                                           string(stock[_i].available));
                        stock[_i].requested = 0;
                    }
                    return true;
                }
            }

            /* Nothing here takes it. Everything the caller needs to identify
               which of the shapes this was is in the line: a building still
               constructing means the delivery raced ahead of the build; done
               with no holder and two empty stock types is the completion window
               described above; anything else is new and wants looking at. */
            show_debug_message("building: #" + string(get_index()) +
                               " type " + string(type) +
                               " at " + string(pos) +
                               " was delivered resource " + string(_resource) +
                               " which it has no stock for" +
                               " (constructing " + string(constructing) +
                               ", holder " + string(holder) +
                               ", stock types " + string(stock[0].type) +
                               "/" + string(stock[1].type) +
                               ") - handed back to the flag");
            return false;
        }
    };

    static requested_knight_arrived = function() {
        stock[0].available += 1;
        stock[0].requested -= 1;
        if (stock[0].requested < 0) {
            /* Somebody arrived that this garrison had stopped expecting. The
               count is what decides whether it asks for another, so a negative
               one asks for ever. */
            fault_note("building.knight_requested.underflow",
                       "building " + string(get_index()));
            stock[0].requested = 0;
        }
    };

    /// Put this garrison's knight counts back to what they really are. Only
    /// savegame_audit_garrisons calls this, and only when it has just counted
    /// both - see the note there for why a garrison's books are worth
    /// checking at all.
    static set_knight_counts = function(_available, _requested) {
        stock[0].available = _available;
        stock[0].requested = _requested;
    };

    /// How many knights this garrison actually WANTS right now.
    ///
    /// Not the same number as its capacity, and the difference is the whole
    /// point of this function. A hut holds three, but what it asks for comes
    /// from the player's knight-occupation setting for its threat level - one
    /// for a hut well inside the country, three for one on a contested border -
    /// and update_military turns a knight out again the moment it is holding
    /// more than this.
    ///
    /// Anything that decides to SEND a knight somewhere has to read this rather
    /// than the capacity, or it sends him to a garrison that will put him
    /// straight back out of the door. Factored out of update_military, which is
    /// where it used to be spelled out, so there is one answer to the question
    /// rather than two that can drift apart.
    ///
    /// 0 for anything that is not a garrison.
    static get_needed_occupants = function() {
        var _player = game.get_player(get_owner());
        var _max_occ_level = (_player.get_knight_occupation(threat_level) >> 4) & 0xf;
        if (_player.reduced_knight_level()) {
            _max_occ_level += 5;
        }
        if (_max_occ_level > 9) {
            _max_occ_level = 9;
        }

        switch (get_type()) {
            case BuildingType.hut:
                return global.building_hut_occupants_from_level[_max_occ_level];
            case BuildingType.tower:
                return global.building_tower_occupants_from_level[_max_occ_level];
            case BuildingType.fortress:
                return global.building_fortress_occupants_from_level[_max_occ_level];
        }

        return 0;
    };

    /// Would this garrison take one more knight and keep him? Knights already
    /// on their way count, or two of them arrive for the same bunk.
    static wants_another_knight = function() {
        if (is_burning() || !is_done()) {
            return false;
        }
        return ((stock[0].requested + stock[0].available) <
                get_needed_occupants());
    };

    /// Is this garrison still expecting the knight who has a place booked here?
    ///
    /// His booking is already sitting in stock[0].requested - that is what
    /// knight_request_granted put there when it called him out - so it has to
    /// come back out before the question is asked, or the last booking made
    /// would always look like one too many and every knight would turn round
    /// at the door he was invited to.
    static still_expecting_knight = function() {
        if (is_burning() || !is_done()) {
            return false;
        }
        var _counted = stock[0].requested + stock[0].available - 1;
        return (_counted < get_needed_occupants());
    };

    static is_enough_place_for_knight = function() {
        var _max_capacity = -1;
        switch (get_type()) {
            case BuildingType.hut:
                _max_capacity = 3;
                break;
            case BuildingType.tower:
                _max_capacity = 6;
                break;
            case BuildingType.fortress:
                _max_capacity = 12;
                break;
            default:
                /* Not a garrison: no room for a knight, which is what a
                   capacity of zero says below. */
                fault_note("building.knight_capacity.type",
                           "building " + string(get_index()) +
                           " type " + string(type));
                _max_capacity = 0;
                break;
        }

        var _total_knights = stock[0].requested + stock[0].available;
        return (_total_knights < _max_capacity);
    };

    static knight_come_back_from_fight = function(_knight) {
        if (is_enough_place_for_knight()) {
            stock[0].available += 1;
            var _serf = game.get_serf(first_knight);
            _knight.insert_before(_serf);
            first_knight = _knight.get_index();
            return true;
        }

        return false;
    };

    static knight_occupy = function() {
        if (!has_knight()) {
            stock[0].available = 0;
            stock[0].requested = 1;
        } else {
            stock[0].requested += 1;
        }
    };

    static burnup = function() {
        if (is_burning()) {
            return true;
        }

        burning = true;

        /* Remove lost gold stock from total count. */
        if (!constructing &&
            (get_type() == BuildingType.hut ||
             get_type() == BuildingType.tower ||
             get_type() == BuildingType.fortress ||
             get_type() == BuildingType.gold_smelter)) {
            var _gold_stock = get_res_count_in_stock(1);
            game.add_gold_total(-_gold_stock);
        }

        /* Update land owner ship if the building is military. */
        if (!constructing && active && is_military()) {
            game.update_land_ownership(pos);
        }

        if (!constructing && (type == BuildingType.castle || type == BuildingType.stock)) {
            /* Cancel resources in the out queue and remove gold from map total. */
            if (active) {
                game.delete_inventory(inventory);
                inventory = undefined;

                /* The flag has to stop advertising an inventory at the same
                   moment the inventory goes. bld_flags carries only
                   has_inventory / accepts_serfs and bld2_flags only
                   accepts_resources, so clear_flags() clears exactly those and
                   nothing else - the same call the code already makes when a
                   building is finished or captured.

                   Without this the flag keeps claiming an inventory for the
                   whole burn, which for a castle is 8191 ticks (over two
                   minutes), and send_serf_to_flag_search_cb walks past its
                   has_inventory() guard straight into
                   building.get_inventory() == undefined. Burning a castle
                   killed the game a second or two later, as soon as anything
                   asked for a serf. */
                var _burnt_flag = game.get_flag(get_flag_index());
                if (_burnt_flag != undefined) {
                    _burnt_flag.clear_flags();
                }
            }

            /* Let some serfs escape while the building is burning. */
            var _escaping_serfs = 0;
            var _serfs = game.get_serfs_at_pos(pos);
            for (var _i = 0; _i < array_length(_serfs); _i++) {
                var _serf = _serfs[_i];
                if (_serf.building_deleted(pos, _escaping_serfs < 12)) {
                    _escaping_serfs++;
                }
            }
        } else {
            active = false;
        }

        /* Remove stock from building. */
        remove_stock();

        stop_playing_sfx();

        var _serf_index = first_knight;
        burning_counter = 2047;
        burn_tick = game.get_tick();

        var _player = game.get_player(owner);
        _player.building_demolished(self);

        if (holder) {
            holder = false;

            if (!constructing && (type == BuildingType.castle)) {
                set_burning_counter(8191);

                var _serfs2 = game.get_serfs_at_pos(pos);
                for (var _i = 0; _i < array_length(_serfs2); _i++) {
                    var _serf2 = _serfs2[_i];
                    _serf2.castle_deleted(pos, true);
                }
            }

            if (!constructing && is_military()) {
                while (_serf_index != 0) {
                    var _serf3 = game.get_serf(_serf_index);
                    _serf_index = _serf3.get_next();

                    _serf3.castle_deleted(pos, false);
                }
            } else {
                var _serf4 = game.get_serf(_serf_index);
                if (_serf4.get_type() == SerfType.transporter_inventory) {
                    _serf4.set_type(SerfType.transporter);
                }

                _serf4.castle_deleted(pos, false);
            }
        }

        var _map = game.get_map();
        var _flag_pos = _map.move_down_right(pos);
        if (_map.get_paths(_flag_pos) == 0 &&
            _map.get_obj(_flag_pos) == MapObject.flag) {
            game.demolish_flag(_flag_pos, _player);
        }

        return true;
    };

    /* Calculate the flag state of military buildings (distance to enemy). */
    static update_military_flag_state = function() {
        var _border_check_offsets = global.building_border_check_offsets;

        var _f = 0;
        var _k = 0;
        var _map = game.get_map();
        _f = 3;
        _k = 0;
        // C++: for (f = 3, k = 0; f > 0; f--) { while ((offset = tbl[k++]) >= 0) {...} }
        while (_f > 0) {
            var _offset = _border_check_offsets[_k];
            _k++;
            while (_offset >= 0) {
                var _check_pos = _map.pos_add_spirally(get_position(), _offset);
                if (_map.has_owner(_check_pos) && _map.get_owner(_check_pos) != owner) {
                    threat_level = _f;
                    return;
                }
                _offset = _border_check_offsets[_k];
                _k++;
            }
            _f--;
        }
    };

    /// C++ Building::update(unsigned int tick). The private no-arg update()
    /// is update_() in GML.
    static update = function(_tick) {
        if (burning) {
            var _delta = (_tick - burn_tick) & 0xFFFF;
            burn_tick = _tick;
            if (burning_counter >= _delta) {
                burning_counter -= _delta;
            } else {
                game.delete_building(self);
            }
        } else {
            update_();
        }
    };

    /* Freeserf had one requested_serf_lost for both kinds of request: it
       cancelled the holder request if one was pending and otherwise took a
       knight off stock[0].requested. Any serf lost on the way in went
       through it - a knight was taken off once there and again by
       knight_drop_dest, a stray serf heading for a rebuilt site cancelled
       the new building's digger request. The knight count then ran below
       the knights really coming (building.knight_requested.underflow), and
       a digger whose request had been cancelled arrived unrecorded: holder
       was set but first_knight was not, so burning the site never told him
       and he kept digging (the 1.2.6 pathfinder crash on a height step of
       5). Now each kind has its own call and each only undoes what that
       serf was booked for. */

    /// The holder request granted to _serf will not arrive.
    static holder_request_lost = function(_serf) {
        if (!serf_requested) {
            return;
        }
        /* requested_serf 0: a request from a save made before it was
           recorded, so whoever is lost may well be the one. */
        if (requested_serf != 0 && requested_serf != _serf.get_index()) {
            return;
        }
        serf_requested = false;
        requested_serf = 0;
    };

    /// A knight booked for this garrison (knight_request_granted) will not
    /// arrive. Only knight_drop_dest calls this, and only for a knight whose
    /// booking it has just cleared, so each booking is handed back once.
    static knight_request_lost = function() {
        stock[0].requested -= 1;
        if (stock[0].requested < 0) {
            fault_note("building.knight_requested.lost_underflow",
                       "building " + string(get_index()));
            stock[0].requested = 0;
        }
    };

    /// _serf has walked up to the door. Returns false when this building
    /// was not expecting him, and he must not go in.
    static requested_serf_reached = function(_serf) {
        if (is_done() && is_military()) {
            /* A knight for the garrison: counted in stock[0], listed in
               first_knight once he is through the door. */
            holder = true;
            return true;
        }
        var _index = _serf.get_index();
        if (is_done() && has_inventory()) {
            /* A warehouse takes in every serf of its owner: most come home
               unasked (lost, freed from a road or a pulled-down building)
               and walk in through here. 1.2.7 turned those away, so they
               went lost, found the same warehouse again and circled it for
               ever. Only the warehouse's own requested holder is recorded. */
            if (serf_requested &&
                (requested_serf == 0 || requested_serf == _index)) {
                holder = true;
                first_knight = _index;
                serf_requested = false;
                requested_serf = 0;
            }
            return true;
        }
        if (!serf_requested ||
            (requested_serf != 0 && requested_serf != _index)) {
            /* Not the serf this building sent for. Taking him in would make
               him a second holder that nothing here records. */
            fault_note("building.unrequested_serf",
                       "building " + string(get_index()) + " serf " +
                       string(_index));
            return false;
        }
        holder = true;
        first_knight = _index;
        serf_requested = false;
        requested_serf = 0;
        return true;
    };

    static knight_request_granted = function() {
        stock[0].requested += 1;
        serf_requested = false;
    };

    static remove_stock = function() {
        stock[0].available = 0;
        stock[0].requested = 0;
        stock[1].available = 0;
        stock[1].requested = 0;
    };

    /// C++ default argument minimum = 0: GML callers must pass it explicitly.
    static get_max_priority_for_resource = function(_resource, _minimum) {
        var _max_prio = -1;

        for (var _i = 0; _i < BUILDING_MAX_STOCK; _i++) {
            if (stock[_i].type == _resource &&
                stock[_i].prio >= _minimum &&
                stock[_i].prio > _max_prio) {
                _max_prio = stock[_i].prio;
            }
        }

        return _max_prio;
    };

    static use_resource_in_stock = function(_stock_num) {
        if (stock[_stock_num].available > 0) {
            stock[_stock_num].available -= 1;
            return true;
        }
        return false;
    };

    static use_resources_in_stocks = function() {
        if (stock[0].available > 0 && stock[1].available > 0) {
            stock[0].available -= 1;
            stock[1].available -= 1;
            return true;
        }
        return false;
    };

    /// Let go of a worker who has left for good. Only for the huts whose
    /// worker goes outside: one sent lost out there walks to a stock, while
    /// the hut kept counting him as its holder and stood idle until it was
    /// rebuilt. Also frees huts already stuck like that in older saves.
    static release_missing_worker = function() {
        if (!holder || first_knight == 0) {
            return;
        }
        switch (type) {
            case BuildingType.fisher:
            case BuildingType.lumberjack:
            case BuildingType.stonecutter:
            case BuildingType.forester:
            case BuildingType.farm:
                break;
            default:
                return;
        }
        var _serf = game.get_serf(first_knight);
        if (_serf != undefined &&
            _serf.get_type() == global.building_requests[type].serf_type &&
            _serf.get_owner() == owner) {
            var _state = _serf.get_state();
            if (_state != SerfState.lost && _state != SerfState.walking &&
                _state != SerfState.idle_in_stock) {
                return;
            }
        }
        fault_note("building.worker_gone",
                   "building " + string(get_index()) + " serf " +
                   string(first_knight));
        holder = false;
        first_knight = 0;
    };

    static request_serf_if_needed = function() {
        var _requests = global.building_requests;

        release_missing_worker();

        if (!serf_request_failed && !holder && !serf_requested) {
            if (_requests[type].serf_type != SerfType.none) {
                serf_request_failed = !send_serf_to_building(_requests[type].serf_type,
                                                             _requests[type].res_type_1,
                                                             _requests[type].res_type_2);
            }
        }
    };

    /// Port of the private C++ Building::update() (no args).
    static update_ = function() {
        var _player = undefined;
        var _total_tree = 0;
        var _total_food = 0;
        var _total_stock = 0;
        var _total_coal = 0;
        var _total_ironore = 0;
        var _total_steel = 0;
        var _total_goldore = 0;
        var _inv = undefined;
        var _map = undefined;
        var _flag_pos = 0;
        var _serf = undefined;
        if (!constructing) {
            request_serf_if_needed();

            switch (get_type()) {
                case BuildingType.boatbuilder:
                    if (holder) {
                        _player = game.get_player(get_owner());
                        _total_tree = stock[0].requested + stock[0].available;
                        if (_total_tree < stock[0].maximum) {
                            stock[0].prio =
                                _player.get_planks_boatbuilder() >> (8 + _total_tree);
                        } else {
                            stock[0].prio = 0;
                        }
                    }
                    break;
                case BuildingType.stone_mine:
                    if (holder) {
                        _total_food = stock[0].requested + stock[0].available;
                        if (_total_food < stock[0].maximum) {
                            _player = game.get_player(get_owner());
                            stock[0].prio = _player.get_food_stonemine() >> (8 + _total_food);
                        } else {
                            stock[0].prio = 0;
                        }
                    }
                    break;
                case BuildingType.coal_mine:
                    if (holder) {
                        _total_food = stock[0].requested + stock[0].available;
                        if (_total_food < stock[0].maximum) {
                            _player = game.get_player(get_owner());
                            stock[0].prio = _player.get_food_coalmine() >> (8 + _total_food);
                        } else {
                            stock[0].prio = 0;
                        }
                    }
                    break;
                case BuildingType.iron_mine:
                    if (holder) {
                        _total_food = stock[0].requested + stock[0].available;
                        if (_total_food < stock[0].maximum) {
                            _player = game.get_player(get_owner());
                            stock[0].prio = _player.get_food_ironmine() >> (8 + _total_food);
                        } else {
                            stock[0].prio = 0;
                        }
                    }
                    break;
                case BuildingType.gold_mine:
                    if (holder) {
                        _total_food = stock[0].requested + stock[0].available;
                        if (_total_food < stock[0].maximum) {
                            _player = game.get_player(get_owner());
                            stock[0].prio = _player.get_food_goldmine() >> (8 + _total_food);
                        } else {
                            stock[0].prio = 0;
                        }
                    }
                    break;
                case BuildingType.stock:
                    if (!is_active()) {
                        _inv = game.create_inventory();
                        if (_inv == undefined) {
                            return;
                        }

                        _inv.set_owner(get_owner());
                        _inv.set_building_index(get_index());
                        _inv.set_flag_index(flag);

                        inventory = _inv;
                        stock[0].requested = 0xff;
                        stock[0].available = 0xff;
                        stock[1].requested = 0xff;
                        stock[1].available = 0xff;
                        active = true;

                        game.get_player(get_owner()).add_notification(
                            MessageType.new_stock, pos, 0);
                    } else {
                        if (!serf_request_failed && !holder && !serf_requested) {
                            send_serf_to_building(SerfType.transporter,
                                                  ResourceType.none,
                                                  ResourceType.none);
                        }

                        _player = game.get_player(get_owner());
                        if (holder &&
                            (!inventory.have_any_out_mode()) == 0 &&  // Not serf or
                                                                      // res OUT mode
                            inventory.free_serf_count() == 0) {
                            if (_player.tick_send_generic_delay()) {
                                send_serf_to_building(SerfType.generic,
                                                      ResourceType.none,
                                                      ResourceType.none);
                            }
                        }

                        /* TODO Following code looks like a hack */
                        _map = game.get_map();
                        _flag_pos = _map.move_down_right(pos);
                        if (_map.has_serf(_flag_pos)) {
                            _serf = game.get_serf_at_pos(_flag_pos);
                            if (_serf == undefined || _serf.get_pos() != _flag_pos) {
                                _map.clear_serf_index_by_index(
                                    _flag_pos, _map.get_serf_index(_flag_pos));
                            }
                        }
                    }
                    break;
                case BuildingType.hut:
                case BuildingType.tower:
                case BuildingType.fortress:
                    update_military();
                    break;
                case BuildingType.butcher:
                    if (holder) {
                        /* Request more of that delicious meat. */
                        _total_stock = stock[0].requested + stock[0].available;
                        if (_total_stock < stock[0].maximum) {
                            stock[0].prio = (0xff >> _total_stock);
                        } else {
                            stock[0].prio = 0;
                        }
                    }
                    break;
                case BuildingType.pig_farm:
                    if (holder) {
                        /* Request more wheat. */
                        _total_stock = stock[0].requested + stock[0].available;
                        if (_total_stock < stock[0].maximum) {
                            _player = game.get_player(get_owner());
                            stock[0].prio = _player.get_wheat_pigfarm() >> (8 + _total_stock);
                        } else {
                            stock[0].prio = 0;
                        }
                    }
                    break;
                case BuildingType.mill:
                    if (holder) {
                        /* Request more wheat. */
                        _total_stock = stock[0].requested + stock[0].available;
                        if (_total_stock < stock[0].maximum) {
                            _player = game.get_player(get_owner());
                            stock[0].prio = _player.get_wheat_mill() >> (8 + _total_stock);
                        } else {
                            stock[0].prio = 0;
                        }
                    }
                    break;
                case BuildingType.baker:
                    if (holder) {
                        /* Request more flour. */
                        _total_stock = stock[0].requested + stock[0].available;
                        if (_total_stock < stock[0].maximum) {
                            stock[0].prio = 0xff >> _total_stock;
                        } else {
                            stock[0].prio = 0;
                        }
                    }
                    break;
                case BuildingType.sawmill:
                    if (holder) {
                        /* Request more lumber */
                        _total_stock = stock[1].requested + stock[1].available;
                        if (_total_stock < stock[1].maximum) {
                            stock[1].prio = 0xff >> _total_stock;
                        } else {
                            stock[1].prio = 0;
                        }
                    }
                    break;
                case BuildingType.steel_smelter:
                    if (holder) {
                        /* Request more coal */
                        _total_coal = stock[0].requested + stock[0].available;
                        if (_total_coal < stock[0].maximum) {
                            _player = game.get_player(get_owner());
                            stock[0].prio = _player.get_coal_steelsmelter() >> (8 + _total_coal);
                        } else {
                            stock[0].prio = 0;
                        }

                        /* Request more iron ore */
                        _total_ironore = stock[1].requested + stock[1].available;
                        if (_total_ironore < stock[1].maximum) {
                            stock[1].prio = 0xff >> _total_ironore;
                        } else {
                            stock[1].prio = 0;
                        }
                    }
                    break;
                case BuildingType.tool_maker:
                    if (holder) {
                        /* Request more planks. */
                        _player = game.get_player(get_owner());
                        _total_tree = stock[0].requested + stock[0].available;
                        if (_total_tree < stock[0].maximum) {
                            stock[0].prio = _player.get_planks_toolmaker() >> (8 + _total_tree);
                        } else {
                            stock[0].prio = 0;
                        }

                        /* Request more steel. */
                        _total_steel = stock[1].requested + stock[1].available;
                        if (_total_steel < stock[1].maximum) {
                            stock[1].prio = _player.get_steel_toolmaker() >> (8 + _total_steel);
                        } else {
                            stock[1].prio = 0;
                        }
                    }
                    break;
                case BuildingType.weapon_smith:
                    if (holder) {
                        /* Request more coal. */
                        _player = game.get_player(get_owner());
                        _total_coal = stock[0].requested + stock[0].available;
                        if (_total_coal < stock[0].maximum) {
                            stock[0].prio = _player.get_coal_weaponsmith() >> (8 + _total_coal);
                        } else {
                            stock[0].prio = 0;
                        }

                        /* Request more steel. */
                        _total_steel = stock[1].requested + stock[1].available;
                        if (_total_steel < stock[1].maximum) {
                            stock[1].prio =
                                _player.get_steel_weaponsmith() >> (8 + _total_steel);
                        } else {
                            stock[1].prio = 0;
                        }
                    }
                    break;
                case BuildingType.gold_smelter:
                    if (holder) {
                        /* Request more coal. */
                        _player = game.get_player(get_owner());
                        _total_coal = stock[0].requested + stock[0].available;
                        if (_total_coal < stock[0].maximum) {
                            stock[0].prio = _player.get_coal_goldsmelter() >> (8 + _total_coal);
                        } else {
                            stock[0].prio = 0;
                        }

                        /* Request more gold ore. */
                        _total_goldore = stock[1].requested + stock[1].available;
                        if (_total_goldore < stock[1].maximum) {
                            stock[1].prio = 0xff >> _total_goldore;
                        } else {
                            stock[1].prio = 0;
                        }
                    }
                    break;
                case BuildingType.castle:
                    update_castle();
                    break;
                default:
                    break;
            }
        } else { /* Unfinished */
            switch (type) {
                case BuildingType.none:
                case BuildingType.castle:
                    break;
                case BuildingType.fisher:
                case BuildingType.lumberjack:
                case BuildingType.boatbuilder:
                case BuildingType.stonecutter:
                case BuildingType.stone_mine:
                case BuildingType.coal_mine:
                case BuildingType.iron_mine:
                case BuildingType.gold_mine:
                case BuildingType.forester:
                case BuildingType.hut:
                case BuildingType.mill:
                    update_unfinished();
                    break;
                case BuildingType.stock:
                case BuildingType.farm:
                case BuildingType.butcher:
                case BuildingType.pig_farm:
                case BuildingType.baker:
                case BuildingType.sawmill:
                case BuildingType.steel_smelter:
                case BuildingType.tool_maker:
                case BuildingType.weapon_smith:
                case BuildingType.tower:
                case BuildingType.fortress:
                case BuildingType.gold_smelter:
                    update_unfinished_adv();
                    break;
                default:
                    /* A building type with no update case. It stands there and
                       does nothing, which is visible and survivable. */
                    fault_note("building.update.type",
                               "building " + string(get_index()) +
                               " type " + string(type));
                    break;
            }
        }
    };

    /* Update unfinished building as part of the game progression. */
    static update_unfinished = function() {
        var _player = game.get_player(get_owner());

        /* Request builder serf */
        if (!serf_request_failed && !holder && !serf_requested) {
            progress = 1;
            serf_request_failed = !send_serf_to_building(SerfType.builder,
                                                         ResourceType.hammer,
                                                         ResourceType.none);
        }

        /* Request planks */
        var _total_planks = stock[0].requested + stock[0].available;
        if (_total_planks < stock[0].maximum) {
            var _planks_prio = _player.get_planks_construction() >> (8 + _total_planks);
            if (!holder) {
                _planks_prio = _planks_prio >> 2;
            }
            stock[0].prio = _planks_prio & ~(1 << 0);
        } else {
            stock[0].prio = 0;
        }

        /* Request stone */
        var _total_stone = stock[1].requested + stock[1].available;
        if (_total_stone < stock[1].maximum) {
            var _stone_prio = 0xff >> _total_stone;
            if (!holder) {
                _stone_prio = _stone_prio >> 2;
            }
            stock[1].prio = _stone_prio & ~(1 << 0);
        } else {
            stock[1].prio = 0;
        }
    };

    static update_unfinished_adv = function() {
        if (progress > 0) {
            update_unfinished();
            return;
        }

        if (holder || serf_requested) {
            return;
        }

        /* Check whether building needs leveling */
        var _need_leveling = 0;
        var _height = game.get_leveling_height(pos);
        for (var _i = 0; _i < 7; _i++) {
            var _pos = game.get_map().pos_add_spirally(pos, _i);
            if (game.get_map().get_height(_pos) != _height) {
                _need_leveling = 1;
                break;
            }
        }

        if (_need_leveling == 0) {
            /* Already at the correct level, don't send digger */
            progress = 1;
            update_unfinished();
            return;
        }

        /* Request digger */
        if (!serf_request_failed) {
            serf_request_failed = !send_serf_to_building(SerfType.digger,
                                                         ResourceType.shovel,
                                                         ResourceType.none);
        }
    };

    /* Dispatch serf to building. */
    static send_serf_to_building = function(_serf_type, _res1, _res2) {
        var _dest = game.get_flag(flag);
        return game.send_serf_to_flag(_dest, _serf_type, _res1, _res2);
    };

    /* Update castle as part of the game progression. */
    static update_castle = function() {
        var _player = game.get_player(get_owner());
        if (_player.get_castle_knights() == _player.get_castle_knights_wanted()) {
            var _best_knight = undefined;
            var _last_knight = undefined;
            var _next_serf_index = first_knight;
            while (_next_serf_index != 0) {
                var _serf = game.get_serf(_next_serf_index);
                if (_serf == undefined) {
                    /* The knight list runs through serf indexes; one of them
                       points at a serf that is gone. The rest of the list is
                       unreachable from here, so the walk stops with whatever it
                       has - which is the same answer it would have given if the
                       list had ended there. */
                    fault_note("building.knight_queue.missing_serf",
                               "building " + string(get_index()) +
                               " serf " + string(_next_serf_index));
                    break;
                }
                if ((_best_knight == undefined) || _serf.get_type() < _best_knight.get_type()) {
                    _best_knight = _serf;
                }
                _last_knight = _serf;
                _next_serf_index = _serf.get_next();
            }

            if (_best_knight != undefined) {
                var _knight_type = _best_knight.get_type();
                for (var _t = SerfType.knight0; _t <= SerfType.knight4; _t++) {
                    if (_knight_type > _t) {
                        inventory.call_internal(_best_knight);
                    }
                }

                /* Switch types */
                var _tmp = _best_knight.get_type();
                _best_knight.set_type(_last_knight.get_type());
                _last_knight.set_type(_tmp);
            }
        } else if (_player.get_castle_knights() <
                   _player.get_castle_knights_wanted()) {
            var _knight_type2 = SerfType.none;
            for (var _t = SerfType.knight4; _t >= SerfType.knight0; _t--) {
                if (inventory.have_serf(_t)) {
                    _knight_type2 = _t;
                    break;
                }
            }

            if (_knight_type2 < 0) {
                /* None found */
                if (inventory.have_serf(SerfType.generic) &&
                    inventory.get_count_of(ResourceType.sword) != 0 &&
                    inventory.get_count_of(ResourceType.shield) != 0) {
                    var _serf2 = inventory.specialize_free_serf(SerfType.knight0);
                    inventory.call_internal(_serf2);

                    _serf2.add_to_defending_queue(first_knight, false);
                    first_knight = _serf2.get_index();
                    _player.increase_castle_knights();
                } else {
                    if (_player.tick_send_knight_delay()) {
                        send_serf_to_building(SerfType.none,
                                              ResourceType.none,
                                              ResourceType.none);
                    }
                }
            } else {
                /* Prepend to knights list */
                var _serf3 = inventory.call_internal(_knight_type2);
                _serf3.add_to_defending_queue(first_knight, true);
                first_knight = _serf3.get_index();
                _player.increase_castle_knights();
            }
        } else {
            _player.decrease_castle_knights();

            var _serf_index = first_knight;
            var _serf4 = game.get_serf(_serf_index);
            first_knight = _serf4.get_next();

            _serf4.stay_idle_in_stock(inventory.get_index());
        }

        if (holder &&
            !inventory.have_any_out_mode() && /* Not serf or res OUT mode */
            inventory.free_serf_count() == 0) {
            if (_player.tick_send_generic_delay()) {
                send_serf_to_building(SerfType.generic,
                                      ResourceType.none,
                                      ResourceType.none);
            }
        }

        var _map = game.get_map();
        var _flag_pos = _map.move_down_right(pos);
        if (_map.has_serf(_flag_pos)) {
            var _serf5 = game.get_serf_at_pos(_flag_pos);
            if (_serf5 == undefined || _serf5.get_pos() != _flag_pos) {
                _map.clear_serf_index_by_index(
                    _flag_pos, _map.get_serf_index(_flag_pos));
            }
        }
    };

    static update_military = function() {
        /* The occupancy this garrison is aiming at now lives in
           get_needed_occupants, because the knights deciding where to walk have
           to read the same number - see the comment there. */
        var _needed_occupants = get_needed_occupants();

        var _player = game.get_player(get_owner());
        var _max_gold = -1;
        switch (get_type()) {
            case BuildingType.hut:
                _max_gold = 2;
                break;
            case BuildingType.tower:
                _max_gold = 4;
                break;
            case BuildingType.fortress:
                _max_gold = 8;
                break;
            default:
                /* update_military on something that is not a garrison. Nothing
                   below applies to it. */
                fault_note("building.update_military.type",
                           "building " + string(get_index()) +
                           " type " + string(type));
                return;
        }

        /* A stale knight-layer entry on the door tile would stop this
           garrison ever turning a knight out. Heal it before asking. */
        var _door = game.get_map().move_down_right(pos);
        if (game.get_map().has_knight(_door)) {
            game.heal_tile(_door);
        }

        var _total_knights = stock[0].requested + stock[0].available;
        var _present_knights = stock[0].available;
        if (_total_knights < _needed_occupants) {
            if (!serf_request_failed) {
                serf_request_failed = !send_serf_to_building(SerfType.none,
                                                             ResourceType.none,
                                                             ResourceType.none);
            }
        } else if (_needed_occupants < _present_knights &&
                   !game.get_map().blocked_for_knight(
                       game.get_map().move_down_right(pos))) {
            /* Kick least trained knight out. */
            var _leaving_serf = undefined;
            var _serf_index = first_knight;
            while (_serf_index != 0) {
                var _serf = game.get_serf(_serf_index);
                if (_serf == undefined) {
                    fault_note("building.knight_queue.missing_serf_out",
                               "building " + string(get_index()) +
                               " serf " + string(_serf_index));
                    break;
                }
                if (_leaving_serf == undefined || _serf.get_type() < _leaving_serf.get_type()) {
                    _leaving_serf = _serf;
                }
                _serf_index = _serf.get_next();
            }

            if (_leaving_serf != undefined) {
                /* Remove leaving serf from list. */
                if (_leaving_serf.get_index() == first_knight) {
                    first_knight = _leaving_serf.get_next();
                } else {
                    _serf_index = first_knight;
                    while (_serf_index != 0) {
                        var _serf2 = game.get_serf(_serf_index);
                        if (_serf2.get_next() == _leaving_serf.get_index()) {
                            _serf2.set_next(_leaving_serf.get_next());
                            break;
                        }
                        _serf_index = _serf2.get_next();
                    }
                }

                /* Update serf state. */
                _leaving_serf.go_out_from_building(0, 0, -2);

                stock[0].available -= 1;
            }
        }

        /* Request gold */
        if (holder) {
            var _total_gold = stock[1].requested + stock[1].available;
            _player.increase_military_max_gold(_max_gold);

            if (_total_gold < _max_gold) {
                stock[1].prio = ((0xfe >> _total_gold) + 1) & 0xfe;
            } else {
                stock[1].prio = 0;
            }
        }
    };
}
