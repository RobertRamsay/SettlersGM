/// scr_ai - opponent AI, stage 1: territory expansion.
///
/// Freeserf never wrote one. game.cc:660 is an #if 0 block containing two
/// `/* TODO */` comments, so there is nothing upstream to port and this is new
/// code rather than a translation.
///
/// Stage 1 only does one thing: claim ground. Once every AI_UPDATE_INTERVAL
/// ticks an AI player looks for somewhere to put a knight hut, puts one there,
/// and connects it to its road network. Economy and attacking come later; the
/// point of this stage is to prove the update hook, the placement scoring and
/// the road building all work before anything is layered on top.
///
/// Difficulty comes from the mission table, which already carries per-opponent
/// intelligence / supply / reproduction values.

/// Ticks between decisions for one player. The original spread AI work out over
/// time rather than acting every tick, and so does this: it keeps the cost off
/// the critical path and stops all the opponents moving in lockstep.
#macro AI_UPDATE_INTERVAL 400

/// How far out from an existing military building to look for a site.
/// The spiral pattern holds 295 entries; 1 + 6 + 12 + 18 + 24 covers the first
/// four rings, which is roughly the radius a hut claims.
#macro AI_SCAN_POSITIONS 61

/// The same for a HUT, where four rings is not enough. can_build_military
/// refuses anything within two rings of another military building, so as the
/// border fills the legal ground moves outward faster than the search does -
/// and the AI reports "hut site none in reach" while sitting on plenty of its
/// own land. Seven rings (1 + 6 + 12 + ... + 42) is still well inside the
/// 295-entry pattern.
#macro AI_HUT_SCAN_POSITIONS 169

/// Cap on military buildings. Stage 1 held this at 8 because the AI could only
/// spend the castle's opening stock; with an economy behind it there is more
/// room, though it is still bounded so huts do not crowd out the industry.
#macro AI_MAX_MILITARY 24

/// The least number of AI DECISIONS between two military buildings.
///
/// This used to be a const_tick interval, and at speed it silently stopped
/// working: the thinking interval scales with the speed but the per-player
/// stagger (index * 37) does not, so at 80x a decision came every 42 ticks
/// while the expansion interval had shrunk to 15. The clock was therefore
/// always already expired and the AI placed a hut on EVERY decision - the
/// seven in a row at the end of a mission-1 run, most of them never
/// garrisoned. Counting decisions instead is speed-proof by construction.
///
/// Expansion is the fallback branch: ai_build_economy returns false both when
/// the plan is complete AND when it is merely blocked - no site for the next
/// mine, not enough planks yet, a placement refused. Blocked is the common
/// case, so without a pace of its own every decision from then on put up
/// another hut, and the AI ran to AI_MAX_MILITARY in a burst while its
/// industry stood still. That is the ring of knight huts on screen.
///
#macro AI_EXPAND_DECISIONS 3

/// The count used instead when the economy is behind its plan. Expansion is
/// slowed, never stopped - see ai_expand_wait.
#macro AI_EXPAND_SLOW_DECISIONS 12

/// Military buildings allowed to be standing empty - built, finished, and
/// still short of knights - before expansion pauses.
///
/// A hut only helps if somebody is in it. The AI was building to the cap
/// regardless of whether it had knights to fill them, which is what makes a
/// row of empty huts on the border: they claim no ground they can hold and
/// the weapons that would have manned them went into buildings nobody
/// reached either. Waiting until the ones already up are manned ties
/// expansion to the actual output of the weapon smith, which is what limits
/// it in the original.
#macro AI_EXPAND_UNMANNED 2

/// Military buildings allowed per civilian one, once past the opening few.
/// The original's opponents grew their economy and their border together;
/// this keeps the ratio honest without freezing expansion early, when there
/// is nothing built yet and the castle has to push out to find room.
///
/// The ratio SLOWS expansion; it does not stop it. As a veto it deadlocked a
/// player whose plan contained something its ground could not support - no
/// mountain inside the border for a coal mine, say. The plan then stayed
/// incomplete for ever, so the ratio applied for ever, and the AI could
/// neither finish the economy nor expand to find the ground that would let
/// it: it stalled at around a dozen military buildings and stopped, which is
/// the enemy that quietly gives up partway through a mission.
///
/// The pace limiter is AI_EXPAND_DECISIONS, which is what actually prevents
/// the burst of huts this was first written for. The ratio now only chooses
/// between the normal interval and the slow one, so an AI that is behind on
/// industry keeps growing, just more slowly - and growing is how it reaches
/// the resources it was missing.
#macro AI_EXPAND_FREE 3
#macro AI_CIVILIAN_PER_MILITARY 2

/// How far around a candidate site to count trees, stone and minerals when
/// deciding whether it is worth putting a woodcutter or a mine there.
#macro AI_RESOURCE_SCAN 37

/// A site with less than this nearby is not worth building on for the trades
/// that need a resource under them.
#macro AI_MIN_RESOURCE 4

/// How many entries of the build plan to try in one decision before giving
/// up for this round. The plan is an order of PREFERENCE, not a queue: an
/// entry that cannot be built yet - no trees left in reach for the second
/// lumberjack, no mountain inside the border for a coal mine - used to stop
/// everything behind it, so an AI whose territory lacked one resource built
/// its first woodcutter and then nothing else at all, for the rest of the
/// game. Each decision now walks down the plan until something is placeable.
#macro AI_PLAN_TRIES 6

/// Stone left within AI_RESOURCE_SCAN of a working quarry, below which that
/// quarry is treated as spent.
///
/// A quarry eats the stone around it and never grows any back, so one entry
/// in the plan means the AI has stone for the opening and none afterwards -
/// no towers, no large buildings, and a mason standing idle on a bare patch
/// for the rest of the game. When every quarry it owns is down to this, it
/// wants another somewhere with stone in it.
#macro AI_STONE_SPENT 3

/// Ceiling on quarries, so a stony map does not turn into nothing but.
#macro AI_MAX_STONECUTTERS 4

/// Civilian construction sites the AI keeps open at once.
///
/// The plan used to put down a new site on every decision it could, so an AI
/// with a full castle had fifteen or twenty sites going at the same time. The
/// starting planks and stone were then shared out a few at a time across all
/// of them, every site waited on a builder with a hammer, and nothing was
/// finished - including the sawmill and quarry that would have made more.
/// That is the settlement that "fails even with enough resources". Keeping
/// a few open at a time finishes them in plan order, so the producers come
/// first and pay for the rest.
#macro AI_MAX_OPEN_SITES 4

/// Knights come from swords and shields, and those come from one weapon
/// smith at the end of a long chain. When garrisons are standing empty and
/// the armoury is empty too, another smith is worth more than another hut -
/// so the AI asks for one. The cap keeps it from answering every shortage
/// this way when the real problem is upstream in coal or iron.
#macro AI_MAX_WEAPON_SMITHS 2

/// Idle serfs of no trade the AI keeps back when promoting.
///
/// Read off the Amiga executable (data/TheSettlers, code offset 0x292e8,
/// the knight phase of the AI loop): it totals the generic serfs in every
/// inventory it owns, does nothing with fewer than 10, and otherwise
/// promotes as many as it can arm while leaving 10 behind.
#macro AI_GENERIC_RESERVE 10

/// How many AI decisions apart the knight phase runs.
///
/// The original AI rotates through 16 phase slots (jump table at 0x27f26).
/// The knight phase (0x2b906) holds one of them; the building phase
/// (0x27f66), which is what one of our decisions corresponds to, holds six.
/// So the original promotes once for every six building actions.
#macro AI_KNIGHT_PHASE_DECISIONS 6

/// ai_intelligence of the brightest opponent: 1300 * 40 + 13535, capped to
/// the 16-bit roll it is compared against. See ai_update_interval.
#macro AI_INTELLIGENCE_FULL 65535

/// How many nearby flags to try joining a new one to before giving up for
/// now. One was not enough: the nearest flag can be unreachable - water or a
/// cliff between them, another flag sitting where the road would have to
/// pass - and the AI then left the building standing with no road at all,
/// which is why unconnected buildings appear on the map. The second-nearest
/// flag is usually a perfectly good join.
#macro AI_CONNECT_TRIES 5

/// Most positions one road search may expand before giving up. A connecting
/// road is a few dozen steps; the searches that ran into the thousands were
/// the ones with no answer, flooding the territory to say so.
#macro AI_PATH_MAX_NODES 1500

/// Whether the AI attacks, and builds towers on its front line, in the
/// campaign as well as in custom games. On since 1.2.8: the original's
/// campaign opponents attack, and each portrait's attack personality only
/// shows if they do. Custom games (mission_index -1) always get both.
#macro AI_ATTACK_IN_MISSIONS true

/// AI decisions between two looks for something to attack. Like the knight
/// phase it does not use up the decision: ordering knights out builds
/// nothing. The thinking interval already scales with intelligence, so a
/// brighter enemy also attacks more often.
#macro AI_ATTACK_DECISIONS 4

/// Knights beyond the defenders before the AI commits. Defenders come out
/// one at a time to fight at their own flag, so an even match loses as often
/// as it wins; one over makes it worth the knights. Not more: each border
/// hut can spare only one of its three, so a bigger margin meant an AI that
/// almost never found enough to go.
#macro AI_ATTACK_MARGIN 1

/// The margin for a castle: it is the whole game, and its garrison is
/// refilled from the stock behind it.
#macro AI_ATTACK_CASTLE_MARGIN 3

/// Enemy buildings weighed per attack phase, nearest the AI's castle first.
/// knights_available_for_attack walks 32 rings round each one, so this keeps
/// the phase cheap however big the enemy has grown.
#macro AI_ATTACK_CANDIDATES 6

/// Spiral positions round a new military site checked for enemy land. Seven
/// rings: a site this close to another player's ground is the front line,
/// and gets a tower rather than a hut when stock allows.
#macro AI_FRONT_SCAN 169

/// Stock to hold before choosing a tower over a hut - its cost (3 stone,
/// 2 planks) plus some left over, so a tower never takes the last stone the
/// economy was waiting for.
#macro AI_TOWER_STONE 6
#macro AI_TOWER_PLANKS 6

/// After the first report that an AI decision did nothing, say so again only
/// every this many further decisions.
#macro AI_STUCK_REPEAT 25

/// A candidate this far from the target or worse is not worth the walk.
#macro AI_SCORE_REJECT 999999

/// Positions sampled when looking for a castle site. Every mission preset in
/// the table passes -1, -1 for the castle position, so GameInfo.instantiate
/// never calls build_castle for anyone - the human places theirs by hand and
/// the AI has to choose its own or it never appears on the map at all.
#macro AI_CASTLE_SAMPLES 2048

/// Keep an AI castle at least this far from one already placed, so opponents
/// do not spawn on top of each other or of the player.
#macro AI_CASTLE_MIN_SPACING 12

/// In a custom game, how far (dist_x + dist_y) the AI aims to settle from the
/// nearest castle already standing.
///
/// It used to take the site FURTHEST from every castle. On a small map that
/// is a fair start; on a big one it is the far side of the world - the map
/// wraps, so on size 8 (512 x 256) that is a couple of hundred steps - and
/// the two sides could play a whole game without their borders meeting. That
/// is the custom game that "is more like PvE". A site near this distance is
/// still well clear of the player, and close enough that expansion meets in
/// the middle. On a map too small to reach it, the furthest site wins as
/// before. Missions keep the old rule: see ai_place_castle.
#macro AI_CASTLE_IDEAL_DISTANCE 40


/// The order an AI settlement is built in, and how many of each. Planks come
/// first because everything else needs them, then stone, then food to keep
/// miners working, then the ore chain that ends in weapons.
function ai_init_tables() {
    if (variable_global_exists("ai_build_plan")) {
        return;
    }

    /* `needs` is a building type that must already exist - standing or under
       construction - before this entry is worth anything.

       Without it the plan is only an ORDER, and order is not enough once an
       entry can be skipped for want of a site: the AI put up a third
       woodcutter while it still had no sawmill, so the logs piled up at the
       flags with nothing able to turn them into planks. Same shape further
       down the chain - a steel smelter with no iron mine, a baker with no
       mill - each one a building whose input nothing produces.

       BuildingType.none means no prerequisite. The FIRST woodcutter has
       none, deliberately: wood comes before the sawmill that cuts it. */
    global.ai_build_plan = [
        { type: BuildingType.lumberjack,    want: 2, needs: BuildingType.none },
        { type: BuildingType.sawmill,       want: 1, needs: BuildingType.lumberjack },
        /* The quarry ahead of the foresters: with only a few sites open at a
           time (AI_MAX_OPEN_SITES), whatever is late in the plan is late in
           the game, and stone is the other half of every building. */
        { type: BuildingType.stonecutter,   want: 1, needs: BuildingType.none },
        { type: BuildingType.forester,      want: 2, needs: BuildingType.lumberjack },
        { type: BuildingType.lumberjack,    want: 3, needs: BuildingType.sawmill },
        { type: BuildingType.sawmill,       want: 2, needs: BuildingType.lumberjack },
        { type: BuildingType.farm,          want: 2, needs: BuildingType.none },
        { type: BuildingType.mill,          want: 1, needs: BuildingType.farm },
        { type: BuildingType.baker,         want: 1, needs: BuildingType.mill },
        /* Food for the mines that does not wait on a farm, a mill and a
           bakery. Sited only where there are fish (ai_site_value), so a
           settlement with no water simply skips it. */
        { type: BuildingType.fisher,        want: 1, needs: BuildingType.none },
        { type: BuildingType.coal_mine,     want: 2, needs: BuildingType.baker },
        { type: BuildingType.iron_mine,     want: 1, needs: BuildingType.baker },
        { type: BuildingType.steel_smelter, want: 1, needs: BuildingType.iron_mine },
        { type: BuildingType.tool_maker,    want: 1, needs: BuildingType.sawmill },
        { type: BuildingType.weapon_smith,  want: 1, needs: BuildingType.steel_smelter },
        { type: BuildingType.farm,          want: 4, needs: BuildingType.mill },
        { type: BuildingType.fisher,        want: 2, needs: BuildingType.coal_mine },
        { type: BuildingType.coal_mine,     want: 3, needs: BuildingType.steel_smelter },
        { type: BuildingType.gold_mine,     want: 1, needs: BuildingType.baker },
        { type: BuildingType.gold_smelter,  want: 1, needs: BuildingType.gold_mine },
    ];
}


/// Called from Game.update, where Freeserf's disabled AI block sat.
/// How long to wait before this player thinks again, in const_ticks.
///
/// const_tick counts simulation ticks and never changes with the speed
/// setting, while the world runs on `tick`, which advances by game_speed. So
/// the AI used to think a fixed number of times per tick while everything it
/// reasons about moved up to 25 times faster between one decision and the
/// next - it placed a building and only connected it a world-age later, and
/// its expansion branch fired against a stock that had refilled many times
/// over. Disconnected roads and a rash of knight huts are what that looks
/// like on screen.
///
/// Dividing the interval by the speed multiple puts the AI back on game
/// time, so fast-forward compresses time rather than changing how the
/// enemies play. At DEFAULT_GAME_SPEED the division is by 1 and the result
/// is exactly AI_UPDATE_INTERVAL - normal play is byte-identical to before,
/// which is the point: the missions are balanced around the original's pace.
///
/// A paused game (game_speed 0) keeps the normal interval; nothing is
/// updating anyway.
function ai_update_interval(_game, _player) {
    return ai_scaled_interval(_game, ai_intelligence_interval(_player));
}


/// The thinking interval for this opponent's INTELLIGENCE.
///
/// Freeserf reads intelligence from the mission table, stores it as
/// 1300 * intelligence + 13535 and never uses it; its comment calls it
/// "AI only (unused)". The Amiga does use it, and for exactly this. Its
/// scheduler (0x9864) gives each AI player four slots in every 49 passes of
/// the main loop, and at each one draws a 16-bit random number (0x26826,
/// the game's generator) and lets the AI think ONLY IF the roll is below
/// that value (0x9912). So intelligence is how often the enemy thinks:
///
///     mission 1   intelligence 10   thinks on ~40% of its slots
///     mission 30  intelligence 40   thinks on every slot
///
/// That is the campaign's whole difficulty curve, and the port had every
/// opponent thinking at the top rate - the mission-1 enemy about two and a
/// half times as busy as the original's.
///
/// This uses the expected value of the roll rather than rolling: the same
/// average rate, without drawing from the game's generator, so turning it on
/// changes no map, no serf and no multiplayer checksum - only how often the
/// AI is consulted.
function ai_intelligence_interval(_player) {
    var _intel = _player.ai_intelligence;
    if (_intel <= 0) {
        return AI_UPDATE_INTERVAL;   // a player set up without one: old save
    }
    if (_intel > AI_INTELLIGENCE_FULL) {
        _intel = AI_INTELLIGENCE_FULL;
    }
    return floor(AI_UPDATE_INTERVAL * AI_INTELLIGENCE_FULL / _intel);
}

/// The same scaling for any AI interval measured in const_ticks.
function ai_scaled_interval(_game, _interval) {
    var _speed = _game.game_speed;
    if (_speed <= DEFAULT_GAME_SPEED) {
        return _interval;
    }
    return max(1, floor(_interval * DEFAULT_GAME_SPEED / _speed));
}

function ai_update_players(_game) {
    var _players = _game.players.objects;
    var _n = array_length(_players);

    for (var _i = 0; _i < _n; _i++) {
        var _player = _players[_i];
        if (_player == undefined) {
            continue;
        }
        if (!_player.is_ai()) {
            continue;
        }
        if (_game.const_tick < _player.ai_next_tick) {
            continue;
        }

        // Stagger the players so they do not all think on the same tick.
        _player.ai_next_tick = _game.const_tick + ai_update_interval(_game, _player) +
                               _player.get_index() * 37;

        // Knights first: arming men for the huts already standing costs
        // nothing and does not use up the decision.
        ai_manage_knights(_game, _player);

        // Nor does telling the tool maker what is short.
        ai_adjust_tool_priorities(_game, _player);

        // Nor does sending them out. Custom games only, unless
        // AI_ATTACK_IN_MISSIONS says otherwise.
        ai_attack(_game, _player);

        // A building with no road is worth less than no building at all, so
        // reconnecting one comes before putting up another.
        if (ai_repair_roads(_game, _player)) {
            continue;
        }

        // Economy first: a settlement that cannot make planks cannot expand
        // anyway. Only push the border when there is nothing to build.
        if (!ai_build_economy(_game, _player)) {
            if (!ai_expand(_game, _player)) {
                ai_report_stuck(_game, _player);
            }
        }
    }
}


/// Say why a decision did nothing at all.
///
/// Three unrelated gates produce the same symptom - an AI that builds four
/// things and then stops - and from the outside they are indistinguishable:
/// the plan may have nothing it can site, the hut search may find nowhere
/// legal, or expansion may simply be waiting out its interval. Rather than
/// guess, the AI now states the case the first time it happens and then
/// every AI_STUCK_REPEAT decisions, so a long game does not fill the log.
///
/// Reported per player: what the plan wants next and how many of the wanted
/// types had nowhere to go, the military count against the cap, whether a
/// hut site exists at all, and how long until expansion is allowed again.
function ai_report_stuck(_game, _player) {
    _player.ai_stuck_count += 1;
    if (_player.ai_stuck_count != 1 &&
        (_player.ai_stuck_count mod AI_STUCK_REPEAT) != 0) {
        return;
    }

    var _wanted = ai_wanted_building_types(_game, _player);
    var _wanted_n = array_length(_wanted);
    var _first = -1;
    if (_wanted_n > 0) {
        _first = _wanted[0];
    }

    var _military = array_length(ai_military_buildings(_game, _player));
    var _civilian = ai_civilian_count(_game, _player);
    var _orphans = array_length(ai_orphan_flags(_game, _player));

    var _home = ai_home_position(_game, _player);
    var _hut_site = BAD_MAP_POS;
    if (_home != BAD_MAP_POS) {
        _hut_site = ai_find_hut_site(_game, _player,
                                     ai_enemy_target(_game, _player), _home);
    }
    var _hut_text = "none in reach";
    if (_hut_site != BAD_MAP_POS) {
        _hut_text = string(_hut_site);
    }

    var _wait = ai_expand_wait(_game, _player) - _player.ai_decisions_since_expand;
    if (_wait < 0) {
        _wait = 0;
    }

    var _unmanned = ai_unmanned_count(_game, _player);

    show_debug_message("ai: player " + string(_player.get_index()) +
                       " did nothing (" + string(_player.ai_stuck_count) +
                       " in a row)" +
                       " - wants " + string(_wanted_n) + " types, first=" +
                       string(_first) +
                       "; civilian=" + string(_civilian) +
                       " military=" + string(_military) + "/" +
                       string(AI_MAX_MILITARY) +
                       "; hut site " + _hut_text +
                       "; expand in " + string(_wait) + " decisions" +
                       "; unmanned " + string(_unmanned) +
                       "; orphan flags " + string(_orphans));
}


/// Every military building this player owns, castle included. These are both
/// the places worth expanding from and the things we count against the cap.
function ai_military_buildings(_game, _player) {
    var _out = [];
    var _buildings = _game.buildings.objects;
    var _n = array_length(_buildings);

    for (var _i = 0; _i < _n; _i++) {
        var _building = _buildings[_i];
        if (_building == undefined) {
            continue;
        }
        if (_building.get_owner() != _player.get_index()) {
            continue;
        }
        if (_building.is_military()) {
            array_push(_out, _building);
        }
    }

    return _out;
}


/// Somewhere to expand towards: the nearest rival castle. Without one (single
/// player, or the rival has not built yet) there is no sensible direction, so
/// the caller falls back to expanding evenly outwards.
function ai_enemy_target(_game, _player) {
    var _buildings = _game.buildings.objects;
    var _n = array_length(_buildings);
    var _best = BAD_MAP_POS;
    var _best_dist = AI_SCORE_REJECT;

    var _home = ai_home_position(_game, _player);
    if (_home == BAD_MAP_POS) {
        return BAD_MAP_POS;
    }

    var _map = _game.get_map();

    for (var _i = 0; _i < _n; _i++) {
        var _building = _buildings[_i];
        if (_building == undefined) {
            continue;
        }
        if (_building.get_owner() == _player.get_index()) {
            continue;
        }
        if (_building.get_type() != BuildingType.castle) {
            continue;
        }

        var _pos = _building.get_position();
        var _dist = abs(_map.dist_x(_home, _pos)) + abs(_map.dist_y(_home, _pos));
        if (_dist < _best_dist) {
            _best_dist = _dist;
            _best = _pos;
        }
    }

    return _best;
}


/// The castle, or failing that the first military building we own.
function ai_home_position(_game, _player) {
    var _buildings = ai_military_buildings(_game, _player);
    var _n = array_length(_buildings);

    for (var _i = 0; _i < _n; _i++) {
        if (_buildings[_i].get_type() == BuildingType.castle) {
            return _buildings[_i].get_position();
        }
    }

    if (_n > 0) {
        return _buildings[0].get_position();
    }

    return BAD_MAP_POS;
}


/// Lower is better. Prefers ground that moves towards the enemy, and without an
/// enemy prefers ground furthest from home, which spreads the border outwards.
function ai_score_position(_game, _player, _pos, _target, _home) {
    var _map = _game.get_map();

    if (_target != BAD_MAP_POS) {
        return abs(_map.dist_x(_pos, _target)) + abs(_map.dist_y(_pos, _target));
    }

    return -(abs(_map.dist_x(_pos, _home)) + abs(_map.dist_y(_pos, _home)));
}


/// Look around each military building we own for the best legal hut site.
function ai_find_hut_site(_game, _player, _target, _home) {
    var _map = _game.get_map();
    var _sources = ai_military_buildings(_game, _player);
    var _source_count = array_length(_sources);

    var _best = BAD_MAP_POS;
    var _best_score = AI_SCORE_REJECT;

    for (var _s = 0; _s < _source_count; _s++) {
        var _origin = _sources[_s].get_position();

        for (var _i = 1; _i < AI_HUT_SCAN_POSITIONS; _i++) {
            var _pos = _map.pos_add_spirally(_origin, _i);

            // Must be ground we already hold, or the hut cannot be placed.
            if (_map.get_owner(_pos) != _player.get_index()) {
                continue;
            }
            if (!_game.can_build_military(_pos)) {
                continue;
            }
            if (!_game.can_build_building(_pos, BuildingType.hut, _player)) {
                continue;
            }

            var _score = ai_score_position(_game, _player, _pos, _target, _home);
            if (_score < _best_score) {
                _best_score = _score;
                _best = _pos;
            }
        }
    }

    return _best;
}


/// The closest flag this player owns, to connect a new building back to.
function ai_nearest_flag(_game, _player, _pos) {
    var _map = _game.get_map();
    var _flags = _game.flags.objects;
    var _n = array_length(_flags);

    var _best = BAD_MAP_POS;
    var _best_dist = AI_SCORE_REJECT;

    for (var _i = 0; _i < _n; _i++) {
        var _flag = _flags[_i];
        if (_flag == undefined) {
            continue;
        }
        if (_flag.get_owner() != _player.get_index()) {
            continue;
        }

        var _flag_pos = _flag.get_position();
        if (_flag_pos == _pos) {
            continue;
        }

        var _dist = abs(_map.dist_x(_pos, _flag_pos)) + abs(_map.dist_y(_pos, _flag_pos));
        if (_dist < _best_dist) {
            _best_dist = _dist;
            _best = _flag_pos;
        }
    }

    return _best;
}


/// Every flag of this player's that can be reached from one of its castles
/// or stocks by following roads. Returned as a struct of flag index -> true.
///
/// "Connected" has to mean connected TO THE NETWORK, not merely having a
/// road. ai_connect_flag joined each new flag to the nearest owned flag, and
/// the nearest owned flag is quite often another new one that is not itself
/// connected to anything - so two orphans join each other and form an island
/// of road serving nobody. Worse, both then report land_paths() != 0, so the
/// repair pass stopped seeing them and the island stayed on the map for the
/// rest of the game. Those are the stray roads.
///
/// A breadth-first walk from the inventory flags answers it properly, and
/// costs one pass over a few dozen flags. Returned as an array of bools
/// indexed by flag index, sized up front and read with ai_flag_on_network.
function ai_network_flags(_game, _player) {
    var _flags = _game.flags.objects;
    var _n = array_length(_flags);

    var _seen = array_create(_n + 1, false);
    var _queue = [];

    for (var _i = 0; _i < _n; _i++) {
        var _flag = _flags[_i];
        if (_flag == undefined) {
            continue;
        }
        if (_flag.get_owner() != _player.get_index()) {
            continue;
        }
        if (!_flag.has_inventory()) {
            continue;
        }
        var _root = _flag.get_index();
        if (_root <= _n) {
            _seen[_root] = true;
        }
        array_push(_queue, _flag);
    }

    var _head = 0;
    while (_head < array_length(_queue)) {
        var _at = _queue[_head];
        _head += 1;

        for (var _d = 0; _d < 6; _d++) {
            if (!_at.has_path(_d)) {
                continue;
            }
            if (_at.is_water_path(_d)) {
                continue;   // a carrier cannot walk a water path
            }
            /* get_other_end_flag hands back the Flag ITSELF, not its index -
               everywhere else in the port calls methods straight on it. Asking
               for its index is what the array is keyed by. Comparing the
               struct against a number does not throw in GML, it just answers
               false, so a guard written against the wrong type let a struct
               reference through as a subscript:

                   Variable Index [174334336] out of range [8]
                   in ai_network_flags, 21/09/2026 (crash report) */
            var _next = _at.get_other_end_flag(_d);
            if (_next == undefined) {
                continue;
            }
            var _next_index = _next.get_index();
            if (_next_index <= 0 || _next_index > _n) {
                continue;
            }
            if (_seen[_next_index]) {
                continue;
            }
            _seen[_next_index] = true;
            array_push(_queue, _next);
        }
    }

    return _seen;
}


/// Read a network array built above. Out-of-range answers false, which is
/// the safe way round: an unknown flag is treated as not connected, so the
/// repair pass looks at it rather than skipping it.
function ai_flag_on_network(_network, _index) {
    if (_index < 0 || _index >= array_length(_network)) {
        return false;
    }
    return _network[_index];
}


/// The closest flags to a position that are ON the network, nearest first,
/// up to _max of them.
/// Selection rather than a sort: _max is small and this avoids allocating a
/// comparator per call.
function ai_nearest_flags(_game, _player, _pos, _max) {
    var _map = _game.get_map();
    var _flags = _game.flags.objects;
    var _n = array_length(_flags);
    var _network = ai_network_flags(_game, _player);

    var _cand = [];
    var _dists = [];
    for (var _i = 0; _i < _n; _i++) {
        var _flag = _flags[_i];
        if (_flag == undefined) {
            continue;
        }
        if (_flag.get_owner() != _player.get_index()) {
            continue;
        }
        if (!ai_flag_on_network(_network, _flag.get_index())) {
            continue;   // joining this would only grow an island
        }
        var _flag_pos = _flag.get_position();
        if (_flag_pos == _pos) {
            continue;
        }
        array_push(_cand, _flag_pos);
        array_push(_dists, abs(_map.dist_x(_pos, _flag_pos)) +
                           abs(_map.dist_y(_pos, _flag_pos)));
    }

    var _out = [];
    var _count = array_length(_cand);
    for (var _k = 0; _k < _max; _k++) {
        var _best = -1;
        var _best_dist = AI_SCORE_REJECT;
        for (var _j = 0; _j < _count; _j++) {
            if (_dists[_j] < _best_dist) {
                _best_dist = _dists[_j];
                _best = _j;
            }
        }
        if (_best < 0) {
            break;
        }
        array_push(_out, _cand[_best]);
        _dists[_best] = AI_SCORE_REJECT;   // taken
    }

    return _out;
}


/// Join a flag to the existing network. Returns true on success.
function ai_connect_flag(_game, _player, _flag_pos) {
    var _map = _game.get_map();
    var _targets = ai_nearest_flags(_game, _player, _flag_pos, AI_CONNECT_TRIES);
    var _n = array_length(_targets);

    for (var _i = 0; _i < _n; _i++) {
        /* Own ground only, and a ceiling on the work: build_road refuses
           anything else, and an unreachable target used to cost a search of
           the whole map - see pathfinder_map. */
        var _road = pathfinder_map(_map, _flag_pos, _targets[_i], undefined,
                                   _player.get_index(), AI_PATH_MAX_NODES);
        if (_road.get_length() == 0) {
            continue;
        }
        if (_game.build_road(_road, _player)) {
            ai_flag_road(_game, _player, _road.get_source(), _road);
            return true;
        }
    }

    return false;
}


/// Put flags along a road the AI has just built, as many as it will take.
///
/// One road segment has one carrier, who walks the whole length for every
/// item, and the AI's roads were one segment each however long - often ten or
/// fifteen steps out to a woodcutter or a mine. Planks and stone then reached
/// a site at a fraction of the rate a player's flagged roads manage, the
/// flags at the castle end filled up, and the settlement stalled with its
/// starting stock still in the castle. The original AI flags its roads (see
/// Freeserf ai-core.cc, which splits a path with build_flag); a player does
/// the same thing by hand. build_flag splits the path and can_build_flag
/// already refuses a spot next to another flag, so trying every interior
/// position leaves a flag on every second step.
function ai_flag_road(_game, _player, _start, _road) {
    var _map = _game.get_map();
    var _dirs = _road.get_dirs();
    var _n = array_length(_dirs);
    var _pos = _start;

    // The last position is the destination flag itself.
    for (var _i = 0; _i < _n - 1; _i++) {
        _pos = _map.move(_pos, _dirs[_i]);
        if (_game.can_build_flag(_pos, _player)) {
            _game.build_flag(_pos, _player);
        }
    }
}


/// Every flag of this player's that cannot be reached from a castle or
/// stock. A building whose flag is in this list is standing idle: no carrier
/// can reach it, so it is never staffed and never delivers. They arise
/// whenever a road could not be built at the moment the building went up -
/// the ground was not ours yet, the only neighbour was across water - and
/// nothing used to go back for them.
///
/// Flags on an ISLAND of road are in here too, which the old "no path at
/// all" test missed entirely; a joined pair of orphans looked connected to
/// it and was left alone for good.
function ai_orphan_flags(_game, _player) {
    var _flags = _game.flags.objects;
    var _n = array_length(_flags);
    var _network = ai_network_flags(_game, _player);
    var _out = [];

    for (var _i = 0; _i < _n; _i++) {
        var _flag = _flags[_i];
        if (_flag == undefined) {
            continue;
        }
        if (_flag.get_owner() != _player.get_index()) {
            continue;
        }
        if (_flag.has_inventory()) {
            continue;   // the castle's own flag is the network's root
        }
        if (ai_flag_on_network(_network, _flag.get_index())) {
            continue;
        }
        array_push(_out, _flag.get_position());
    }

    return _out;
}


/// Try to rescue one orphaned flag. Runs before anything else the AI does,
/// because a building already standing and doing nothing is worth more than
/// a new one, and territory won since it was built often makes the road
/// possible now.
///
/// ONE flag per decision, taken in turn. This used to loop until one worked,
/// so when none could - an orphan across water, behind a border - every one
/// of them was tried, five road searches each, at every decision. The cost
/// grew with every orphan and arrived on the AI's beat: the regular one-
/// second freeze in 1.2.3, where invalid roads stopped crashing the game and
/// started failing quietly instead. Taking them in rotation still reaches
/// every orphan in time, and a decision costs at most AI_CONNECT_TRIES
/// bounded searches however many have built up.
function ai_repair_roads(_game, _player) {
    var _orphans = ai_orphan_flags(_game, _player);
    var _n = array_length(_orphans);
    if (_n == 0) {
        return false;
    }

    var _pos = _orphans[_player.ai_repair_cursor mod _n];
    _player.ai_repair_cursor += 1;

    if (ai_connect_flag(_game, _player, _pos)) {
        show_debug_message("ai: player " + string(_player.get_index()) +
                           " connected an orphaned flag at " + string(_pos));
        return true;
    }

    return false;
}


/// Has any human player put a castle down yet?
function ai_human_has_castle(_game) {
    var _players = _game.players.objects;
    var _n = array_length(_players);
    var _human_exists = false;

    for (var _i = 0; _i < _n; _i++) {
        var _player = _players[_i];
        if (_player == undefined) {
            continue;
        }
        if (_player.is_ai()) {
            continue;
        }
        _human_exists = true;
        if (_player.has_castle()) {
            return true;
        }
    }

    // All-AI game: nobody is waiting on anybody.
    return !_human_exists;
}


/// Distance from _pos to the closest castle already on the map, or a large
/// number when there are none.
function ai_castle_clearance(_game, _pos) {
    var _map = _game.get_map();
    var _buildings = _game.buildings.objects;
    var _n = array_length(_buildings);
    var _best = AI_SCORE_REJECT;

    for (var _i = 0; _i < _n; _i++) {
        var _building = _buildings[_i];
        if (_building == undefined) {
            continue;
        }
        if (_building.get_type() != BuildingType.castle) {
            continue;
        }

        var _other = _building.get_position();
        var _dist = abs(_map.dist_x(_pos, _other)) + abs(_map.dist_y(_pos, _other));
        if (_dist < _best) {
            _best = _dist;
        }
    }

    return _best;
}


/// Pick a castle site and build it. Sampling the map rather than walking every
/// tile: a good enough spot found quickly beats the best spot found slowly, and
/// this only runs until the castle exists.
function ai_place_castle(_game, _player) {
    var _map = _game.get_map();
    var _tile_count = _map.geom.tile_count;

    var _step = max(1, _tile_count div AI_CASTLE_SAMPLES);
    /* Not ai_fights: switching campaign attacks on must not also move every
       mission opponent's castle to 40 steps from the player. */
    var _near = (_game.mission_index < 0);
    if (_near && _step > 1 && (_step mod 2) == 0) {
        /* The map width is a power of two, so an even step that divides it
           lands on the same few columns in every row - on size 8, eight
           columns out of 512, and the rest of the map was never considered.
           An odd step walks across them. Custom games only, with the rest of
           this change, so a mission's castle lands where it always has. */
        _step += 1;
    }
    var _best = BAD_MAP_POS;
    var _best_score = -AI_SCORE_REJECT;

    for (var _pos = 0; _pos < _tile_count; _pos += _step) {
        if (!_game.can_build_castle(_pos, _player)) {
            continue;
        }

        var _clearance = ai_castle_clearance(_game, _pos);
        if (_clearance < AI_CASTLE_MIN_SPACING) {
            continue;
        }

        /* Missions: furthest wins. Custom games: closest to the ideal
           distance wins, which is the furthest site whenever none reaches
           it. */
        var _score = _clearance;
        if (_near) {
            _score = -abs(min(_clearance, AI_SCORE_REJECT) - AI_CASTLE_IDEAL_DISTANCE);
        }
        if (_score > _best_score) {
            _best_score = _score;
            _best = _pos;
        }
    }

    if (_best == BAD_MAP_POS) {
        show_debug_message("ai: player " + string(_player.get_index()) +
                           " found nowhere to put a castle");
        return false;
    }

    if (!_game.build_castle(_best, _player)) {
        return false;
    }

    show_debug_message("ai: player " + string(_player.get_index()) +
                       " built its castle at " + string(_best));
    return true;
}


/// How many finished-or-building of a type this player has.
function ai_building_count(_game, _player, _type) {
    var _buildings = _game.buildings.objects;
    var _n = array_length(_buildings);
    var _count = 0;

    for (var _i = 0; _i < _n; _i++) {
        var _building = _buildings[_i];
        if (_building == undefined) {
            continue;
        }
        if (_building.get_owner() != _player.get_index()) {
            continue;
        }
        if (_building.get_type() == _type) {
            _count += 1;
        }
    }

    return _count;
}


/// The next thing the plan says is missing, or none when it is all built.
function ai_next_building_type(_game, _player) {
    var _wanted = ai_wanted_building_types(_game, _player);
    if (array_length(_wanted) == 0) {
        return BuildingType.none;
    }
    return _wanted[0];
}


/// Buildings this player owns of one type, construction included.
function ai_buildings_of_type(_game, _player, _type) {
    var _buildings = _game.buildings.objects;
    var _n = array_length(_buildings);
    var _out = [];

    for (var _i = 0; _i < _n; _i++) {
        var _building = _buildings[_i];
        if (_building == undefined) {
            continue;
        }
        if (_building.get_owner() != _player.get_index()) {
            continue;
        }
        if (_building.is_burning()) {
            continue;
        }
        if (_building.get_type() != _type) {
            continue;
        }
        array_push(_out, _building);
    }

    return _out;
}


/// Has every quarry this player owns run out of stone within reach?
/// False when it owns none - the plan asks for the first one itself.
function ai_stone_exhausted(_game, _player) {
    var _quarries = ai_buildings_of_type(_game, _player, BuildingType.stonecutter);
    var _n = array_length(_quarries);

    if (_n == 0) {
        return false;
    }

    for (var _i = 0; _i < _n; _i++) {
        if (ai_count_stone(_game, _quarries[_i].get_position()) >= AI_STONE_SPENT) {
            return false;   // this one still has something to cut
        }
    }

    return true;
}


/// Finished military buildings with nobody in them. Unlike ai_unmanned_count
/// this ignores buildings still going up: those are empty because they are
/// not finished, not because there is nobody to send, and counting them
/// made "we are short of knights" true on every decision after every hut.
function ai_empty_garrisons(_game, _player) {
    var _military = ai_military_buildings(_game, _player);
    var _n = array_length(_military);
    var _count = 0;

    for (var _i = 0; _i < _n; _i++) {
        var _building = _military[_i];
        if (_building.is_burning()) {
            continue;
        }
        if (_building.get_type() == BuildingType.castle) {
            continue;
        }
        if (!_building.is_done()) {
            continue;
        }
        if (_building.get_knight_count() <= 0) {
            _count += 1;
        }
    }

    return _count;
}


/// This player's serfs idle in its castles and stocks: how many of no trade,
/// and how many knights. One walk over the serf list for both.
function ai_idle_serf_counts(_game, _player) {
    var _serfs = _game.get_player_serfs(_player);
    var _n = array_length(_serfs);
    var _generic = 0;
    var _knights = 0;

    for (var _i = 0; _i < _n; _i++) {
        var _serf = _serfs[_i];
        if (_serf.get_state() != SerfState.idle_in_stock) {
            continue;
        }
        var _type = _serf.get_type();
        if (_type == SerfType.generic) {
            _generic += 1;
        } else if (_type >= SerfType.knight0 && _type <= SerfType.knight4) {
            _knights += 1;
        }
    }

    return { generic: _generic, knights: _knights };
}


/// Knights this player could send to a garrison right now or very soon:
/// those idle in stock beyond what the castle keeps for itself, plus one per
/// sword-and-shield pair that has an idle serf to take it. A pair with nobody
/// to carry it is not a knight yet, however many of them there are.
function ai_knight_supply(_game, _player) {
    var _idle = ai_idle_serf_counts(_game, _player);
    var _spare = _idle.knights - _player.get_castle_knights_wanted();
    if (_spare < 0) {
        _spare = 0;
    }
    var _takers = _idle.generic - AI_GENERIC_RESERVE;
    if (_takers < 0) {
        _takers = 0;
    }
    return _spare + min(ai_weapon_stock(_game, _player), _takers);
}


/// The original AI's knight phase: promote every serf it can arm.
///
/// Confirmed against the Amiga executable rather than inferred. The AI's
/// knight phase (0x29242) totals generic serfs and armable ones across its
/// inventories and calls 0x16940 - which is promote_serfs_to_knights, the
/// same routine the knight panel's buttons call (from 0x16922). Field for
/// field it matches the port: serf state 1 (idle in stock), type 21
/// (generic), one sword and one shield taken, the serf becomes type 22.
///
/// Its rule: nothing to arm, or fewer than 10 generic serfs, do nothing;
/// otherwise promote all it can arm except enough to leave 10. It does not
/// look at whether any garrison is waiting and it has no per-call limit -
/// an earlier version of this function had both, and neither is original.
///
/// It runs one decision in AI_KNIGHT_PHASE_DECISIONS, as the knight phase
/// holds one slot of the original's sixteen to the building phase's six.
/// Does not use up the decision: pressing a button is not building anything.
function ai_manage_knights(_game, _player) {
    _player.ai_knight_phase_counter += 1;
    if (_player.ai_knight_phase_counter < AI_KNIGHT_PHASE_DECISIONS) {
        return;
    }
    _player.ai_knight_phase_counter = 0;

    var _pairs = ai_weapon_stock(_game, _player);
    if (_pairs <= 0) {
        return;
    }

    var _idle = ai_idle_serf_counts(_game, _player);
    if (_idle.generic < AI_GENERIC_RESERVE) {
        return;
    }

    var _can = min(_pairs, _idle.generic);
    var _spare = _idle.generic - _can;
    if (_spare < AI_GENERIC_RESERVE) {
        _can -= AI_GENERIC_RESERVE - _spare;
    }
    if (_can <= 0) {
        return;
    }

    var _done = _player.promote_serfs_to_knights(_can);
    if (_done > 0) {
        show_debug_message("ai: player " + string(_player.get_index()) +
                           " promoted " + string(_done) + " serf(s) to knights");
    }
}


/// Swords and shields sitting in this player's castles and stocks. Each pair
/// is one knight the moment a serf is free to take them.
function ai_weapon_stock(_game, _player) {
    var _inventories = _game.inventories.objects;
    var _n = array_length(_inventories);
    var _pairs = 0;

    for (var _i = 0; _i < _n; _i++) {
        var _inventory = _inventories[_i];
        if (_inventory == undefined) {
            continue;
        }
        if (_inventory.get_owner() != _player.get_index()) {
            continue;
        }
        _pairs += min(_inventory.get_count_of(ResourceType.sword),
                      _inventory.get_count_of(ResourceType.shield));
    }

    return _pairs;
}


/// What the plan does not know to ask for: replacements and top-ups decided
/// from what is actually happening on the map. These go at the FRONT of the
/// wanted list, because both of them describe something already broken - a
/// mason with nothing to cut, garrisons with nobody to put in them - rather
/// than the next step of a build-out.
function ai_dynamic_wants(_game, _player, _counts) {
    var _out = [];

    if (_counts[BuildingType.stonecutter] < AI_MAX_STONECUTTERS &&
        ai_stone_exhausted(_game, _player)) {
        array_push(_out, BuildingType.stonecutter);
    }

    /* Empty garrisons AND an empty armoury: the huts are not the problem. */
    if (_counts[BuildingType.weapon_smith] >= 1 &&
        _counts[BuildingType.weapon_smith] < AI_MAX_WEAPON_SMITHS &&
        ai_empty_garrisons(_game, _player) > 0 &&
        ai_weapon_stock(_game, _player) == 0) {
        array_push(_out, BuildingType.weapon_smith);
    }

    return _out;
}


/// What may still be built with AI_MAX_OPEN_SITES reached: the dynamic
/// wants, plus a first producer of planks or stone when the stock is out of
/// it. Building any of these is what lets the waiting sites finish.
function ai_unblocking_types(_game, _player) {
    var _counts = array_create(32, 0);
    var _buildings = _game.buildings.objects;
    for (var _b = 0; _b < array_length(_buildings); _b++) {
        var _building = _buildings[_b];
        if (_building != undefined && _building.get_owner() == _player.get_index()) {
            _counts[_building.get_type()] += 1;
        }
    }

    var _out = ai_dynamic_wants(_game, _player, _counts);
    if (ai_stock_count(_game, _player, ResourceType.plank) == 0) {
        if (_counts[BuildingType.lumberjack] == 0) {
            array_push(_out, BuildingType.lumberjack);
        }
        if (_counts[BuildingType.sawmill] == 0) {
            array_push(_out, BuildingType.sawmill);
        }
    }
    if (ai_stock_count(_game, _player, ResourceType.stone) == 0 &&
        _counts[BuildingType.stonecutter] == 0) {
        array_push(_out, BuildingType.stonecutter);
    }
    return _out;
}


/// Every building type the plan still wants, in plan order and without
/// repeats. The caller tries them in turn, so a type that cannot be sited
/// costs one decision's search rather than the rest of the game.
function ai_wanted_building_types(_game, _player) {
    ai_init_tables();

    var _plan = global.ai_build_plan;
    var _n = array_length(_plan);

    // One snapshot of counts per decision, including construction exactly
    // as ai_building_count does. No persistent state or cache invalidation.
    var _counts = array_create(32, 0);
    var _buildings = _game.buildings.objects;
    for (var _b = 0; _b < array_length(_buildings); _b++) {
        var _building = _buildings[_b];
        if (_building != undefined && _building.get_owner() == _player.get_index()) {
            _counts[_building.get_type()] += 1;
        }
    }

    // What the plan asks for, minus what is already standing or going up.
    // A type appears once however many plan entries mention it, because the
    // count is compared against the largest want for that type either way.
    var _out = ai_dynamic_wants(_game, _player, _counts);
    var _added = array_create(32, false);
    for (var _d = 0; _d < array_length(_out); _d++) {
        _added[_out[_d]] = true;
    }
    for (var _i = 0; _i < _n; _i++) {
        var _entry = _plan[_i];
        if (_added[_entry.type]) {
            continue;
        }
        if (_counts[_entry.type] >= _entry.want) {
            continue;
        }
        /* Nothing produces this one's input yet. Skipped WITHOUT marking the
           type as added, so a later entry for the same type - with a
           prerequisite that is met - can still offer it. */
        if (_entry.needs != BuildingType.none && _counts[_entry.needs] <= 0) {
            continue;
        }
        _added[_entry.type] = true;
        array_push(_out, _entry.type);
    }

    return _out;
}


/// Trees near a position, for siting a woodcutter.
function ai_count_trees(_game, _pos) {
    var _map = _game.get_map();
    var _count = 0;

    for (var _i = 0; _i < AI_RESOURCE_SCAN; _i++) {
        var _obj = _map.get_obj(_map.pos_add_spirally(_pos, _i));
        if (_obj >= MapObject.tree0 && _obj <= MapObject.water_tree3) {
            _count += 1;
        }
    }

    return _count;
}


/// Stone near a position, for siting a quarry.
function ai_count_stone(_game, _pos) {
    var _map = _game.get_map();
    var _count = 0;

    for (var _i = 0; _i < AI_RESOURCE_SCAN; _i++) {
        var _obj = _map.get_obj(_map.pos_add_spirally(_pos, _i));
        if (_obj >= MapObject.stone0 && _obj <= MapObject.stone7) {
            _count += 1;
        }
    }

    return _count;
}


/// Buried mineral of one kind near a position, for siting a mine.
function ai_count_mineral(_game, _pos, _mineral) {
    var _map = _game.get_map();
    var _total = 0;

    for (var _i = 0; _i < AI_RESOURCE_SCAN; _i++) {
        var _p = _map.pos_add_spirally(_pos, _i);
        if (_map.get_res_type(_p) == _mineral) {
            _total += _map.get_res_amount(_p);
        }
    }

    return _total;
}


/// Fish in the water near a position, for siting a fisherman. The wider
/// scan matches how far a fisherman walks to the shore.
function ai_count_fish(_game, _pos) {
    var _map = _game.get_map();
    var _total = 0;

    for (var _i = 0; _i < AI_SCAN_POSITIONS; _i++) {
        var _p = _map.pos_add_spirally(_pos, _i);
        if (_map.is_in_water(_p)) {
            /* A catch needs (rand & 63) + 4 < fish, so a tile with 4 or
               fewer never yields anything. */
            _total += max(0, _map.get_res_fish(_p) - 4);
        }
    }

    return _total;
}


/// What a given trade actually cares about being near. Higher is better, and
/// a return of 0 means "do not build here at all".
function ai_site_value(_game, _player, _pos, _type) {
    switch (_type) {
        case BuildingType.lumberjack: {
            // A thin wood still beats no wood at all. AI_MIN_RESOURCE used to
            // REJECT anything below it, and because the plan is tried in
            // order and skipped when it cannot be sited, an opening position
            // with no dense stand meant the lumberjack was passed over
            // entirely - the AI built a sawmill, two foresters, a stonecutter
            // and two farms before its first woodcutter, and ran out of
            // planks. The threshold now only decides the SCORE, so a dense
            // stand still wins wherever one exists.
            var _trees = ai_count_trees(_game, _pos);
            if (_trees <= 0) {
                return 0;
            }
            if (_trees < AI_MIN_RESOURCE) {
                return 1;
            }
            return _trees;
        }
        case BuildingType.forester: {
            // Wants room to plant, so the opposite: open ground.
            return AI_RESOURCE_SCAN - ai_count_trees(_game, _pos);
        }
        case BuildingType.stonecutter: {
            var _stone = ai_count_stone(_game, _pos);
            if (_stone < 1) {
                return 0;
            }
            /* A REPLACEMENT quarry must have more to cut than the threshold
               that retires one. Otherwise a patch of one or two stones is
               accepted, counts as spent the moment it is up, and asks for
               yet another - marching to AI_MAX_STONECUTTERS on sites that
               were never worth it. The first quarry keeps the old rule, so a
               stone-poor start still gets something. */
            if (_stone < AI_STONE_SPENT &&
                array_length(ai_buildings_of_type(_game, _player,
                                                  BuildingType.stonecutter)) > 0) {
                return 0;
            }
            return _stone;
        }
        case BuildingType.coal_mine:
            return ai_count_mineral(_game, _pos, Minerals.coal);
        case BuildingType.iron_mine:
            return ai_count_mineral(_game, _pos, Minerals.iron);
        case BuildingType.gold_mine:
            return ai_count_mineral(_game, _pos, Minerals.gold);
        case BuildingType.stone_mine:
            return ai_count_mineral(_game, _pos, Minerals.stone);
        case BuildingType.fisher:
            return ai_count_fish(_game, _pos);
        case BuildingType.farm:
            // Fields need open flat ground, same test as the forester.
            return AI_RESOURCE_SCAN - ai_count_trees(_game, _pos);
        default:
            // Workshops just need to be somewhere legal and connected.
            return 1;
    }
}


/// Best legal site for a given building inside our own territory.
function ai_find_site(_game, _player, _type) {
    var _map = _game.get_map();
    var _sources = ai_military_buildings(_game, _player);
    var _source_count = array_length(_sources);

    var _best = BAD_MAP_POS;
    var _best_value = 0;

    for (var _s = 0; _s < _source_count; _s++) {
        var _origin = _sources[_s].get_position();

        for (var _i = 1; _i < AI_SCAN_POSITIONS; _i++) {
            var _pos = _map.pos_add_spirally(_origin, _i);

            if (_map.get_owner(_pos) != _player.get_index()) {
                continue;
            }
            if (!_game.can_build_building(_pos, _type, _player)) {
                continue;
            }

            var _value = ai_site_value(_game, _player, _pos, _type);
            if (_value > _best_value) {
                _best_value = _value;
                _best = _pos;
            }
        }
    }

    return _best;
}


/// Place a building and join it to the road network. Shared by the economy and
/// the military expansion, because a building with no road is never staffed.
function ai_place_building(_game, _player, _pos, _type) {
    var _map = _game.get_map();

    if (!_game.build_building(_pos, _type, _player)) {
        return false;
    }

    var _flag_pos = _map.move_down_right(_pos);
    if (!_map.has_flag(_flag_pos)) {
        _game.build_flag(_flag_pos, _player);
    }

    if (!ai_connect_flag(_game, _player, _flag_pos)) {
        /* The building stays: demolishing it would waste what it cost, and
           ai_repair_roads goes back for the flag on a later decision, by
           which time the border has usually moved. */
        show_debug_message("ai: player " + string(_player.get_index()) +
                           " could not connect " + string(_flag_pos) +
                           " yet - left for the road repair pass");
    }
    return true;
}


/// One economy step: build whatever the plan says is next. Returns true if it
/// managed to place something.
function ai_build_economy(_game, _player) {
    // Finish what is going up before starting more. See AI_MAX_OPEN_SITES.
    // Over the cap, only what unblocks those sites may still go up: a
    // replacement quarry, or the first woodcutter, sawmill or quarry when
    // the stock has none of what it makes. Otherwise four sites waiting on
    // stone that nobody can cut would stop the economy for good.
    var _wanted;
    if (ai_open_sites(_game, _player) >= AI_MAX_OPEN_SITES) {
        _wanted = ai_unblocking_types(_game, _player);
        if (array_length(_wanted) == 0) {
            return false;
        }
    } else {
        _wanted = ai_wanted_building_types(_game, _player);
    }
    var _n = array_length(_wanted);
    if (_n > AI_PLAN_TRIES) {
        _n = AI_PLAN_TRIES;
    }

    for (var _i = 0; _i < _n; _i++) {
        var _type = _wanted[_i];

        var _pos = ai_find_site(_game, _player, _type);
        if (_pos == BAD_MAP_POS) {
            continue;   // nowhere for this one yet; the next entry may fit
        }

        if (!ai_place_building(_game, _player, _pos, _type)) {
            continue;
        }

        _player.ai_stuck_count = 0;

        show_debug_message("ai: player " + string(_player.get_index()) +
                           " built type " + string(_type) + " at " + string(_pos));
        return true;
    }

    // Nothing in the plan could be placed. Either it is finished or the
    // territory is too tight for what is left, and both are answered the
    // same way: let the caller push the border out.
    return false;
}


/// Civilian construction sites this player has open that can actually be
/// worked on: not finished, not burning, and with a flag on the road network.
/// A site the roads do not reach yet is the repair pass's business, and
/// counting it here would let a few orphans stop the economy for good.
function ai_open_sites(_game, _player) {
    var _map = _game.get_map();
    var _network = ai_network_flags(_game, _player);
    var _buildings = _game.buildings.objects;
    var _n = array_length(_buildings);
    var _count = 0;

    for (var _i = 0; _i < _n; _i++) {
        var _building = _buildings[_i];
        if (_building == undefined) {
            continue;
        }
        if (_building.get_owner() != _player.get_index()) {
            continue;
        }
        if (_building.is_military() || _building.is_done() ||
            _building.is_burning()) {
            continue;
        }
        var _flag_pos = _map.move_down_right(_building.get_position());
        if (_map.get_obj(_flag_pos) != MapObject.flag) {
            continue;
        }
        if (!ai_flag_on_network(_network, _map.get_obj_index(_flag_pos))) {
            continue;
        }
        _count += 1;
    }

    return _count;
}


/// Tool maker priorities, as the original AI sets them (Freeserf
/// ai-core.cc, adjust_priorities, read off the Amiga executable): a tool the
/// stock has none of gets the top weight, otherwise the weight falls as the
/// stock covers what the size of the territory calls for.
///
/// The port's AI never touched these, so its tool maker worked from the
/// defaults a human starts with - hammers first, then picks - whatever was
/// actually short. An AI out of axes or rods kept making hammers while its
/// woodcutter and fisher stood unstaffed, which is one of the ways a
/// settlement with a full castle still never got going.
function ai_adjust_tool_priorities(_game, _player) {
    var _shift = [2, 0, 2, 3, 2, 2, 3, 1, 3];

    var _base = _player.get_land_area();
    if (_base >= 4096) {
        _base = 4095;
    }
    if (_base < 1024) {
        _base = 1024;
    }
    _base = _base >> 8;

    for (var _i = 0; _i < 9; _i++) {
        var _stock = ai_stock_count(_game, _player, ResourceType.shovel + _i);
        var _v;
        if (_stock == 0) {
            _v = 16;
        } else {
            _v = max(0, ((_base >> _shift[_i]) + 1) - _stock);
        }
        _player.set_tool_prio(_i, _v * 4095);
    }
}


/// Civilian buildings this player owns, construction included. The castle is
/// military and is not counted here, which is what makes AI_EXPAND_FREE the
/// allowance a player starts with rather than a number it already meets.
function ai_civilian_count(_game, _player) {
    var _buildings = _game.buildings.objects;
    var _n = array_length(_buildings);
    var _count = 0;

    for (var _i = 0; _i < _n; _i++) {
        var _building = _buildings[_i];
        if (_building == undefined) {
            continue;
        }
        if (_building.get_owner() != _player.get_index()) {
            continue;
        }
        if (_building.is_military()) {
            continue;
        }
        _count += 1;
    }

    return _count;
}


/// Whether another military building is allowed at all. The hard cap is the
/// only veto; how fast they go up is ai_expand_wait's business.
function ai_may_expand(_game, _player) {
    var _military = array_length(ai_military_buildings(_game, _player));

    if (_military >= AI_MAX_MILITARY) {
        return false;
    }

    return true;
}


/// How long to wait after placing a military building before placing the
/// next. Normal pace while the economy keeps up with its plan; the slow one
/// while it is behind, so industry gets the output without expansion ever
/// coming to a halt. See AI_EXPAND_FREE.
function ai_expand_wait(_game, _player) {
    // Plan finished: nothing else to spend on, so grow at full pace.
    if (array_length(ai_wanted_building_types(_game, _player)) == 0) {
        return AI_EXPAND_DECISIONS;
    }

    var _military = array_length(ai_military_buildings(_game, _player));
    var _allowed = AI_EXPAND_FREE +
                   floor(ai_civilian_count(_game, _player) / AI_CIVILIAN_PER_MILITARY);
    if (_military >= _allowed) {
        return AI_EXPAND_SLOW_DECISIONS;
    }

    return AI_EXPAND_DECISIONS;
}


/// Military buildings of this player's that are not yet holding the border:
/// still being built, or finished with NOBODY INSIDE.
///
/// Both halves were wrong in the first version, and between them they let the
/// brake off almost always:
///
///  - Buildings under construction were skipped, on the grounds that they had
///    not asked for anybody yet. But that is exactly the window the AI builds
///    in: at three decisions per hut it can put up half a dozen before the
///    first one is finished, and none of them counted.
///  - It asked wants_another_knight(), which is (requested + available) <
///    needed - so a hut with a knight merely BOOKED reads as manned. A
///    booking that never arrives, because there is no knight to send or he
///    cannot get there, leaves the hut empty for good while still counting as
///    satisfied.
///
/// Counting what is actually in the building answers the question the
/// screenshot asks: is anyone in these huts? get_knight_count() is the
/// occupancy (stock 0 holds planks while building and knights afterwards),
/// so it is only meaningful once the building is done - which is why the
/// unfinished ones are counted separately above it rather than measured.
function ai_unmanned_count(_game, _player) {
    var _military = ai_military_buildings(_game, _player);
    var _n = array_length(_military);
    var _count = 0;

    for (var _i = 0; _i < _n; _i++) {
        var _building = _military[_i];
        if (_building.is_burning()) {
            continue;
        }
        if (_building.get_type() == BuildingType.castle) {
            continue;
        }
        if (!_building.is_done()) {
            _count += 1;   // still going up, and already spoken for
            continue;
        }
        if (_building.get_knight_count() <= 0) {
            _count += 1;   // finished and empty
        }
    }

    return _count;
}


/// One expansion step: place a hut and wire it up. Returns true if it built
/// something, so the caller can tell a decision that acted from one that
/// found every door closed.
function ai_expand(_game, _player) {
    var _map = _game.get_map();

    if (!_player.has_castle()) {
        // Let the human choose their spot first, then settle away from it.
        if (ai_human_has_castle(_game)) {
            return ai_place_castle(_game, _player);
        }
        return false;
    }

    var _home = ai_home_position(_game, _player);
    if (_home == BAD_MAP_POS) {
        return false;
    }

    // Its own pace and its own ratio against the economy. Both are here
    // rather than in the caller so the placement below is the only thing that
    // spends either of them: a decision that finds nowhere to build must not
    // use up the wait, or a player hemmed in on one side would stop
    // expanding altogether.
    _player.ai_decisions_since_expand += 1;
    if (_player.ai_decisions_since_expand < ai_expand_wait(_game, _player)) {
        return false;
    }

    if (!ai_may_expand(_game, _player)) {
        return false;
    }

    // Man what is already built before building more.
    var _unmanned = ai_unmanned_count(_game, _player);
    if (_unmanned > AI_EXPAND_UNMANNED) {
        return false;
    }

    // And only build a hut there is a knight for. Every hut already waiting
    // has a claim on the supply first, so the new one needs one more than
    // that. Without this the AI pushed its border toward the enemy with
    // huts it had nobody to put in: each one claims ground it cannot hold,
    // stands empty in the enemy's view, and is the first thing taken.
    if (ai_knight_supply(_game, _player) <= _unmanned) {
        return false;
    }

    var _target = ai_enemy_target(_game, _player);
    var _pos = ai_find_hut_site(_game, _player, _target, _home);
    if (_pos == BAD_MAP_POS) {
        return false;
    }

    var _type = ai_military_type_for_site(_game, _player, _pos);
    if (!ai_place_building(_game, _player, _pos, _type)) {
        return false;
    }

    _player.ai_decisions_since_expand = 0;
    _player.ai_stuck_count = 0;

    var _what = "a hut";
    if (_type == BuildingType.tower) {
        _what = "a tower";
    }
    show_debug_message("ai: player " + string(_player.get_index()) +
                       " placed " + _what + " at " + string(_pos));

    return true;
}
/* ---------------------------------------------------------------------------
   Fighting back.

   Up to 1.2.3 the AI never attacked: it built, expanded and manned its huts,
   and a custom game against it was a race with nobody in the way. It also
   only ever built huts, so its border was a line of one- to three-knight
   buildings that the player could take one after another.

   The attack below goes through exactly the player's own route - the same
   checks the viewport makes before opening the attack box, then
   knights_available_for_attack and start_attack - so the AI fights by the
   rules the player does: only buildings on the border (threat level 3) with
   somebody in them, only from its own military buildings within reach, and
   leaving each of those its minimum garrison. It is decided from the game
   state alone, without the random generator, so two machines running the
   same game agree on it.

   This is not read off the Amiga executable. The per-character values the
   original keeps (Player.ai_value_0..5) are still unused; what they mean -
   one of them is very likely how aggressive each face is - is the next
   thing to find there.
   --------------------------------------------------------------------------- */

/* ---------------------------------------------------------------------------
   Character.

   Each opponent's portrait comes with six values (Player.ai_value_0..5, set
   by init_ai_values from the face). Freeserf has since ported the Amiga
   computer player and names them (ai-controller.cc, init_character):

     0 max_occupation    how full it may set its garrisons (occupation row)
     1 attack_strength   how big a force it commits against a defender
     2 attack_chance     how readily it attacks at all, out of 65536
     3 attack targets    which enemy buildings it prefers to go for
     4 strongest_chance  how likely it is to send its best knights
     5 max_hut_want      cap on how much it wants another military building

   Three of them are used here, where they map onto what this AI already
   does: how often it attacks (2), whether it sends its strongest knights
   (4), and which targets it prefers (3, by face - the stored value is the
   original's own bit layout). Lady Amalie (chance 10000, strongest 0) attacks
   about a fifth as often as Homen Doublehorn (50000, 65000), always with her
   weakest; Kallina goes for food, Kumpy for gold, Rolph for wood and stone.
   --------------------------------------------------------------------------- */

/// The attack_chance the plain AI_ATTACK_DECISIONS pace corresponds to.
#macro AI_ATTACK_CHANCE_BASE 40000

/// Extra ranking an attack target gets per preferred enemy building near it.
#macro AI_PREFERRED_TARGET_BONUS 2

/// Decisions between two looks for something to attack, by character.
function ai_attack_wait(_player) {
    var _chance = _player.ai_value_2;
    if (_chance <= 0) {
        return AI_ATTACK_DECISIONS;   // no face: the old fixed pace
    }
    return clamp(round(AI_ATTACK_DECISIONS * AI_ATTACK_CHANCE_BASE / _chance), 2, 20);
}

/// Whether this character sends its strongest knights. The original rolls
/// strongest_chance each time; this takes the likelier answer so it needs no
/// draw from the game's generator (see ai_intelligence_interval).
function ai_sends_strongest(_player) {
    return _player.ai_value_4 >= 32768;
}

/// Enemy building types this character prefers to attack near, by face, from
/// Freeserf's preferences[] table. Categories: steel/weapons, tools, gold,
/// food, wood/stone, and the gold, iron, coal and stone deposits (mines).
function ai_preferred_target_types(_face) {
    var _out = [];
    var _steel = false, _tools = false, _gold = false, _food = false, _wood = false;
    var _gold_dep = false, _iron_dep = false, _coal_dep = false, _stone_dep = false;
    switch (_face) {
        case 2:  _gold = true; _gold_dep = true; break;
        case 4:  _steel = true; _tools = true; _gold = true; _food = true; _wood = true; break;
        case 5:  _food = true; break;
        case 6:  _gold_dep = true; _iron_dep = true; _coal_dep = true; _stone_dep = true; break;
        case 7:  _steel = true; _tools = true; break;
        case 8:  _wood = true; break;
        case 10: _steel = true; _iron_dep = true; _coal_dep = true; break;
        case 11: _steel = true; _tools = true; _gold = true; _gold_dep = true; break;
    }
    if (_steel) {
        array_push(_out, BuildingType.steel_smelter, BuildingType.weapon_smith);
    }
    if (_tools) {
        array_push(_out, BuildingType.tool_maker);
    }
    if (_gold) {
        array_push(_out, BuildingType.gold_smelter);
    }
    if (_food) {
        array_push(_out, BuildingType.farm, BuildingType.mill, BuildingType.baker,
                   BuildingType.fisher, BuildingType.butcher, BuildingType.pig_farm);
    }
    if (_wood) {
        array_push(_out, BuildingType.lumberjack, BuildingType.sawmill,
                   BuildingType.stonecutter, BuildingType.forester);
    }
    if (_gold_dep)  { array_push(_out, BuildingType.gold_mine); }
    if (_iron_dep)  { array_push(_out, BuildingType.iron_mine); }
    if (_coal_dep)  { array_push(_out, BuildingType.coal_mine); }
    if (_stone_dep) { array_push(_out, BuildingType.stone_mine); }
    return _out;
}

/// How many of the target owner's buildings of a preferred type stand near
/// the target - what taking it would burn or cut off.
function ai_preferred_near(_game, _player, _target) {
    var _types = ai_preferred_target_types(_player.get_face());
    var _nt = array_length(_types);
    if (_nt == 0) {
        return 0;
    }

    var _map = _game.get_map();
    var _owner = _target.get_owner();
    var _origin = _target.get_position();
    var _count = 0;

    for (var _i = 1; _i < AI_SCAN_POSITIONS; _i++) {
        var _p = _map.pos_add_spirally(_origin, _i);
        var _obj = _map.get_obj(_p);
        if (_obj < MapObject.small_building || _obj > MapObject.large_building) {
            continue;
        }
        var _b = _game.buildings.get(_map.get_obj_index(_p));
        if (_b == undefined || _b.get_owner() != _owner) {
            continue;
        }
        var _type = _b.get_type();
        for (var _k = 0; _k < _nt; _k++) {
            if (_types[_k] == _type) {
                _count += 1;
                break;
            }
        }
    }

    return _count;
}


/// Whether this game gets the AI's attacks and front-line towers.
function ai_fights(_game) {
    return AI_ATTACK_IN_MISSIONS || _game.mission_index < 0;
}

/// Planks, stone, swords... of one type across this player's castles and
/// stocks.
function ai_stock_count(_game, _player, _res) {
    var _inventories = _game.inventories.objects;
    var _n = array_length(_inventories);
    var _count = 0;

    for (var _i = 0; _i < _n; _i++) {
        var _inventory = _inventories[_i];
        if (_inventory == undefined) {
            continue;
        }
        if (_inventory.get_owner() != _player.get_index()) {
            continue;
        }
        _count += _inventory.get_count_of(_res);
    }

    return _count;
}

/// Whether another player's land is within AI_FRONT_SCAN of a position.
function ai_site_on_front(_game, _player, _pos) {
    var _map = _game.get_map();
    var _me = _player.get_index();

    for (var _i = 1; _i < AI_FRONT_SCAN; _i++) {
        var _p = _map.pos_add_spirally(_pos, _i);
        if (_map.has_owner(_p) && _map.get_owner(_p) != _me) {
            return true;
        }
    }

    return false;
}

/// A hut, or a tower when the site faces the enemy, is large enough, and the
/// stock can pay for it without starving the economy. A tower holds up to
/// six knights to a hut's three and claims more ground, which is what the
/// original's opponents put on a contested border.
function ai_military_type_for_site(_game, _player, _pos) {
    if (!ai_fights(_game)) {
        return BuildingType.hut;
    }
    if (ai_stock_count(_game, _player, ResourceType.stone) < AI_TOWER_STONE ||
        ai_stock_count(_game, _player, ResourceType.plank) < AI_TOWER_PLANKS) {
        return BuildingType.hut;
    }
    if (!_game.can_build_building(_pos, BuildingType.tower, _player)) {
        return BuildingType.hut;
    }
    if (!ai_site_on_front(_game, _player, _pos)) {
        return BuildingType.hut;
    }
    return BuildingType.tower;
}

/// Most knights the attack box offers against this type of building - the
/// same caps as the viewport's.
function ai_attack_max_knights(_type) {
    switch (_type) {
        case BuildingType.hut:      return 3;
        case BuildingType.tower:    return 6;
        case BuildingType.fortress: return 12;
        case BuildingType.castle:   return 20;
    }
    return 0;
}

/// Knights inside an enemy military building. A castle's defenders are its
/// owner's castle knights, not a building stock.
function ai_defender_count(_game, _building) {
    if (_building.get_type() == BuildingType.castle) {
        var _owner = _game.get_player(_building.get_owner());
        if (_owner == undefined) {
            return 0;
        }
        return _owner.castle_knights;
    }
    return _building.get_knight_count();
}

/// Whether this player may attack the building at all: the viewport's rules.
/// Finished, military, occupied, on the border (threat level 3), and some of
/// the attacker's land within the spiral the viewport searches.
function ai_can_attack(_game, _player, _building) {
    if (_building.get_owner() == _player.get_index()) {
        return false;
    }
    if (!_building.is_military() || !_building.is_done() ||
        _building.is_burning() || !_building.is_active()) {
        return false;
    }
    if (_building.get_threat_level() != 3) {
        return false;
    }

    var _map = _game.get_map();
    var _pos = _building.get_position();
    var _me = _player.get_index();
    for (var _i = 7; _i <= 7 + 257; _i++) {
        var _spos = _map.pos_add_spirally(_pos, _i);
        if (_map.has_owner(_spos) && _map.get_owner(_spos) == _me) {
            return true;
        }
    }
    return false;
}

/// The attack phase. Picks the enemy building where its spare knights most
/// outnumber the defenders, and sends them. Returns true if it attacked.
function ai_attack(_game, _player) {
    if (!ai_fights(_game)) {
        return false;
    }
    if (!_player.has_castle()) {
        return false;
    }

    _player.ai_decisions_since_attack += 1;
    if (_player.ai_decisions_since_attack < ai_attack_wait(_player)) {
        return false;
    }

    var _home = ai_home_position(_game, _player);
    if (_home == BAD_MAP_POS) {
        return false;
    }
    var _map = _game.get_map();

    /* Every building it could legally attack, with its distance from home. */
    var _cand = [];
    var _dists = [];
    var _buildings = _game.buildings.objects;
    var _n = array_length(_buildings);
    for (var _i = 0; _i < _n; _i++) {
        var _building = _buildings[_i];
        if (_building == undefined) {
            continue;
        }
        if (!ai_can_attack(_game, _player, _building)) {
            continue;
        }
        var _pos = _building.get_position();
        array_push(_cand, _building);
        array_push(_dists, abs(_map.dist_x(_home, _pos)) + abs(_map.dist_y(_home, _pos)));
    }

    /* The nearest few, weighed nearest first, so on a tie the closer one
       wins: its knights have less far to walk and the border it opens is
       the one already being fought over. */
    var _count = array_length(_cand);
    var _best = undefined;
    var _best_spare = 0;
    for (var _k = 0; _k < AI_ATTACK_CANDIDATES; _k++) {
        var _pick = -1;
        var _pick_dist = AI_SCORE_REJECT;
        for (var _j = 0; _j < _count; _j++) {
            if (_dists[_j] < _pick_dist) {
                _pick_dist = _dists[_j];
                _pick = _j;
            }
        }
        if (_pick < 0) {
            break;
        }
        _dists[_pick] = AI_SCORE_REJECT;   // taken

        var _target = _cand[_pick];
        var _available = min(_player.knights_available_for_attack(_target.get_position()),
                             ai_attack_max_knights(_target.get_type()));
        var _margin = AI_ATTACK_MARGIN;
        if (_target.get_type() == BuildingType.castle) {
            _margin = AI_ATTACK_CASTLE_MARGIN;
        }
        var _spare = _available - ai_defender_count(_game, _target) - _margin;
        if (_spare < 0) {
            continue;
        }
        /* The character's favourite targets rank ahead, without lowering
           the margin it needs to go at all. */
        _spare += AI_PREFERRED_TARGET_BONUS * ai_preferred_near(_game, _player, _target);
        if (_best == undefined || _spare > _best_spare) {
            _best = _target;
            _best_spare = _spare;
        }
    }

    if (_best == undefined) {
        return false;
    }

    /* Worked out again for the one chosen: knights_available_for_attack
       leaves the list of buildings to send from in the player, and
       start_attack reads that list. */
    _player.building_attacked = _best.get_index();
    var _knights = min(_player.knights_available_for_attack(_best.get_position()),
                       ai_attack_max_knights(_best.get_type()));
    if (_knights <= 0 || _player.attacking_building_count <= 0) {
        return false;
    }
    _player.knights_attacking = _knights;
    if (ai_sends_strongest(_player)) {
        _player.set_send_strongest();
    } else {
        _player.drop_send_strongest();
    }
    _player.start_attack();

    _player.ai_decisions_since_attack = 0;

    show_debug_message("ai: player " + string(_player.get_index()) +
                       " attacked building " + string(_best.get_index()) +
                       " (type " + string(_best.get_type()) +
                       ", owner " + string(_best.get_owner()) +
                       ", " + string(ai_defender_count(_game, _best)) +
                       " defending) with " + string(_knights) + " knights");
    return true;
}
