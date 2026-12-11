// scr_gfx.gml - Port of the Freeserf Frame drawing API (src/gfx.cc, GPL-3.0,
// original copyright (C) 2013-2018 Jon Lund Steffensen) onto GameMaker drawing.
// Coordinates are local to the current GUI object; global.gfx_ox/global.gfx_oy
// hold the object's screen position (set by GuiObject.draw()).

enum Asset {
    none = 0,
    art_landscape,
    animation,
    serf_shadow,
    dotted_lines,
    art_flag,
    art_box,
    credits_bg,
    logo,
    symbol,
    map_mask_up,
    map_mask_down,
    path_mask,
    map_ground,
    path_ground,
    game_object,
    frame_top,
    map_border,
    map_waves,
    frame_popup,
    indicator,
    font,
    font_shadow,
    icon,
    map_object,
    map_shadow,
    panel_button,
    frame_bottom,
    serf_torso,
    serf_head,
    frame_split,
    sound,
    music,
    cursor
}

function gfx_init() {
    global.gfx_ox = 0;
    global.gfx_oy = 0;
    // Asset -> [sprite, mask sprite (or -1), meta rows]
    global.gfx_assets = array_create(Asset.cursor + 1, undefined);
    global.gfx_assets[Asset.serf_shadow] = [spr_serf_shadow, -1, global.sprite_meta.serf_shadow];
    global.gfx_assets[Asset.art_box] = [spr_art_box, -1, global.sprite_meta.art_box];
    global.gfx_assets[Asset.credits_bg] = [spr_credits_bg, -1, global.sprite_meta.credits_bg];
    global.gfx_assets[Asset.logo] = [spr_logo, -1, global.sprite_meta.logo];
    global.gfx_assets[Asset.symbol] = [spr_symbol, -1, global.sprite_meta.symbol];
    global.gfx_assets[Asset.map_mask_up] = [spr_map_mask_up, -1, global.sprite_meta.map_mask_up];
    global.gfx_assets[Asset.map_mask_down] = [spr_map_mask_down, -1, global.sprite_meta.map_mask_down];
    global.gfx_assets[Asset.path_mask] = [spr_path_mask, -1, global.sprite_meta.path_mask];
    global.gfx_assets[Asset.map_ground] = [spr_map_ground, -1, global.sprite_meta.map_ground];
    global.gfx_assets[Asset.path_ground] = [spr_path_ground, -1, global.sprite_meta.path_ground];
    global.gfx_assets[Asset.game_object] = [spr_game_object, -1, global.sprite_meta.game_object];
    global.gfx_assets[Asset.frame_top] = [spr_frame_top, -1, global.sprite_meta.frame_top];
    global.gfx_assets[Asset.map_border] = [spr_map_border, -1, global.sprite_meta.map_border];
    global.gfx_assets[Asset.map_waves] = [spr_map_waves, -1, global.sprite_meta.map_waves];
    global.gfx_assets[Asset.frame_popup] = [spr_frame_popup, -1, global.sprite_meta.frame_popup];
    global.gfx_assets[Asset.indicator] = [spr_indicator, -1, global.sprite_meta.indicator];
    global.gfx_assets[Asset.font] = [-1, spr_font_mask, global.sprite_meta.font];
    global.gfx_assets[Asset.font_shadow] = [-1, spr_font_shadow_mask, global.sprite_meta.font_shadow];
    global.gfx_assets[Asset.icon] = [spr_icon, -1, global.sprite_meta.icon];
    global.gfx_assets[Asset.map_object] = [spr_map_object, spr_map_object_mask, global.sprite_meta.map_object];
    global.gfx_assets[Asset.map_shadow] = [spr_map_shadow, -1, global.sprite_meta.map_shadow];
    global.gfx_assets[Asset.panel_button] = [spr_panel_button, -1, global.sprite_meta.panel_button];
    global.gfx_assets[Asset.frame_bottom] = [spr_frame_bottom, -1, global.sprite_meta.frame_bottom];
    global.gfx_assets[Asset.serf_torso] = [spr_serf_torso, spr_serf_torso_mask, global.sprite_meta.serf_torso];
    global.gfx_assets[Asset.serf_head] = [spr_serf_head, -1, global.sprite_meta.serf_head];
    global.gfx_assets[Asset.cursor] = [spr_cursor, -1, global.sprite_meta.cursor];

    // ASCII -> font sprite index (Frame::draw_char_sprite)
    global.gfx_font_map = array_create(256, -1);
    var _tbl = [
        -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1,
        -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1,
        -1, -1, -1, -1, -1, 43, -1, -1, -1, -1, -1, -1, -1, 40, 39, -1,
        29, 30, 31, 32, 33, 34, 35, 36, 37, 38, 41, -1, -1, -1, -1, 42,
        -1,  0,  1,  2,  3,  4,  5,  6,  7,  8,  9, 10, 11, 12, 13, 14,
        15, 16, 17, 18, 19, 20, 21, 22, 23, 24, 25, -1, -1, -1, -1, -1,
        -1,  0,  1,  2,  3,  4,  5,  6,  7,  8,  9, 10, 11, 12, 13, 14,
        15, 16, 17, 18, 19, 20, 21, 22, 23, 24, 25, -1, -1, -1, -1, -1
    ];
    for (var _i = 0; _i < 128; _i++) {
        global.gfx_font_map[_i] = _tbl[_i];
    }

    /* The Amiga font has three glyphs Freeserf's ASCII table never reaches:
       Ä, Ö and Ü at 26, 27 and 28, between Z and the digits. The German text
       in scr_locale.gml needs them. Both cases map to the one glyph, as the
       Latin letters do above; the code points are Latin-1, which is what
       string_ord_at hands back for them and what the & 0xFF in
       gfx_draw_char_sprite keeps whole. There is no ß - it is written ss. */
    global.gfx_font_map[0xC4] = 26;   /* Ä */
    global.gfx_font_map[0xE4] = 26;   /* ä */
    global.gfx_font_map[0xD6] = 27;   /* Ö */
    global.gfx_font_map[0xF6] = 27;   /* ö */
    global.gfx_font_map[0xDC] = 28;   /* Ü */
    global.gfx_font_map[0xFC] = 28;   /* ü */
}

function gfx_set_origin(_x, _y) {
    global.gfx_ox = _x;
    global.gfx_oy = _y;
}

/// Sprite meta row for an asset index: [present, ox, oy, dx, dy, w, h]
function gfx_meta(_asset, _index) {
    var _a = global.gfx_assets[_asset];
    if (_a == undefined) {
        return [0, 0, 0, 0, 0, 0, 0];
    }
    var _rows = _a[2];
    if (_index < 0 || _index >= array_length(_rows)) {
        return [0, 0, 0, 0, 0, 0, 0];
    }
    return _rows[_index];
}

function gfx_get_sprite_width(_asset, _index) {
    var _m = gfx_meta(_asset, _index);
    return _m[5];
}

function gfx_get_sprite_height(_asset, _index) {
    var _m = gfx_meta(_asset, _index);
    return _m[6];
}

/// Full form: Frame::draw_sprite(x, y, res, index, use_off, color, progress)
/// _alpha defaults to 1, which takes the same path this always took - every
/// existing caller is unaffected. Below 1 the sprite goes through
/// draw_sprite_ext instead, which is the only way to get alpha on it.
function gfx_draw_sprite_full(_x, _y, _asset, _index, _use_off, _color, _progress,
                              _alpha = 1) {
    var _a = global.gfx_assets[_asset];
    if (_a == undefined) {
        return;
    }
    var _m = gfx_meta(_asset, _index);
    if (_m[0] == 0) {
        return;
    }
    var _sx = global.gfx_ox + _x;
    var _sy = global.gfx_oy + _y;
    // GameMaker origins already include the offset; undo it when use_off is false.
    if (!_use_off) {
        _sx -= _m[1];
        _sy -= _m[2];
    }
    var _spr = _a[0];
    var _mask = _a[1];
    if (_progress >= 1) {
        if (_spr != -1) {
            if (_alpha >= 1) {
                draw_sprite(_spr, _index, _sx, _sy);
            } else {
                draw_sprite_ext(_spr, _index, _sx, _sy, 1, 1, 0, c_white, _alpha);
            }
        }
        if (_mask != -1 && _color != -1) {
            draw_sprite_ext(_mask, _index, _sx, _sy, 1, 1, 0, _color, _alpha);
        }
    } else {
        // Only the lower `progress` part of the sprite is drawn (building construction).
        var _h = _m[6];
        var _y_off = _h - floor(_h * _progress);
        var _ox = sprite_get_xoffset(_spr);
        var _oy = sprite_get_yoffset(_spr);
        var _left = _ox + _m[1];       // frame-local x of the image
        var _top = _oy + _m[2] + _y_off;
        var _ih = _h - _y_off;
        if (_spr != -1 && _ih > 0) {
            draw_sprite_part(_spr, _index, _left, _top, _m[5], _ih, _sx - _ox + _left, _sy - _oy + _top);
        }
        if (_mask != -1 && _color != -1 && _ih > 0) {
            draw_sprite_part_ext(_mask, _index, _left, _top, _m[5], _ih, _sx - _ox + _left, _sy - _oy + _top, 1, 1, _color, 1);
        }
    }
}

function gfx_draw_sprite(_x, _y, _asset, _index) {
    gfx_draw_sprite_full(_x, _y, _asset, _index, false, -1, 1);
}

/// Draw an arbitrary sub-rect of a sprite. Lets a tiled run take its last
/// piece from the END of the art, so the carved cap lands on the corner
/// instead of a stud appearing partway along.
function gfx_draw_sprite_region(_x, _y, _asset, _index, _rx, _ry, _w, _h) {
    var _a = global.gfx_assets[_asset];
    if (_a == undefined) {
        return;
    }
    var _m = gfx_meta(_asset, _index);
    if (_m[0] == 0) {
        return;
    }

    var _cw = min(_w, _m[5] - _rx);
    var _ch = min(_h, _m[6] - _ry);
    if (_cw <= 0 || _ch <= 0) {
        return;
    }

    var _spr = _a[0];
    if (_spr == -1) {
        return;
    }

    draw_sprite_part(_spr, _index,
                     sprite_get_xoffset(_spr) + _m[1] + _rx,
                     sprite_get_yoffset(_spr) + _m[2] + _ry,
                     _cw, _ch,
                     global.gfx_ox + _x, global.gfx_oy + _y);
}

/// Tile a frame_popup piece for _len px, taking the final piece from the END of
/// the art so both carved caps land on the corners rather than a joint showing
/// partway along the run.
function gfx_draw_frame_run_h(_x0, _y, _index, _len, _sw, _sh) {
    var _done = 0;
    while (_done < _len) {
        var _left = _len - _done;
        if (_left >= _sw) {
            gfx_draw_sprite_region(_x0 + _done, _y, Asset.frame_popup, _index, 0, 0, _sw, _sh);
            _done += _sw;
        } else {
            gfx_draw_sprite_region(_x0 + _done, _y, Asset.frame_popup, _index,
                                   _sw - _left, 0, _left, _sh);
            _done += _left;
        }
    }
}

function gfx_draw_frame_run_v(_x, _y0, _index, _len, _sw, _sh) {
    var _done = 0;
    while (_done < _len) {
        var _left = _len - _done;
        if (_left >= _sh) {
            gfx_draw_sprite_region(_x, _y0 + _done, Asset.frame_popup, _index, 0, 0, _sw, _sh);
            _done += _sh;
        } else {
            gfx_draw_sprite_region(_x, _y0 + _done, Asset.frame_popup, _index,
                                   0, _sh - _left, _sw, _left);
            _done += _left;
        }
    }
}

/// Wooden surround for a box of any size. Uses the plain rail top and bottom:
/// frame_popup piece 0 carries a crest centred for a 144 wide popup, which
/// would repeat across anything wider.
function gfx_draw_frame_box(_x, _y, _w, _h) {
    gfx_draw_frame_run_h(_x, _y, 1, _w, 144, 7);
    gfx_draw_frame_run_h(_x, _y + _h - 7, 1, _w, 144, 7);
    gfx_draw_frame_run_v(_x, _y, 2, _h, 8, 144);
    gfx_draw_frame_run_v(_x + _w - 8, _y, 3, _h, 8, 144);
}

/// Draw only the top-left _w x _h of a sprite. Used to tile the wooden frame
/// without the last piece overhanging the corner it is running into.
function gfx_draw_sprite_part(_x, _y, _asset, _index, _w, _h) {
    var _a = global.gfx_assets[_asset];
    if (_a == undefined) {
        return;
    }
    var _m = gfx_meta(_asset, _index);
    if (_m[0] == 0) {
        return;
    }

    var _cw = min(_w, _m[5]);
    var _ch = min(_h, _m[6]);
    if (_cw <= 0 || _ch <= 0) {
        return;
    }

    var _spr = _a[0];
    if (_spr == -1) {
        return;
    }

    draw_sprite_part(_spr, _index,
                     sprite_get_xoffset(_spr) + _m[1],
                     sprite_get_yoffset(_spr) + _m[2],
                     _cw, _ch,
                     global.gfx_ox + _x, global.gfx_oy + _y);
}

function gfx_draw_sprite_off(_x, _y, _asset, _index, _use_off) {
    gfx_draw_sprite_full(_x, _y, _asset, _index, _use_off, -1, 1);
}

function gfx_draw_sprite_color(_x, _y, _asset, _index, _use_off, _color) {
    gfx_draw_sprite_full(_x, _y, _asset, _index, _use_off, _color, 1);
}

function gfx_draw_sprite_progress(_x, _y, _asset, _index, _use_off, _progress) {
    gfx_draw_sprite_full(_x, _y, _asset, _index, _use_off, -1, _progress);
}

function gfx_draw_sprite_relatively(_x, _y, _asset, _index, _rel_asset, _rel_index) {
    var _m = gfx_meta(_rel_asset, _rel_index);
    gfx_draw_sprite_full(_x + _m[3], _y + _m[4], _asset, _index, true, -1, 1);
}

function gfx_draw_rect(_x, _y, _w, _h, _color) {
    draw_set_color(_color);
    draw_rectangle(global.gfx_ox + _x, global.gfx_oy + _y, global.gfx_ox + _x + _w - 1, global.gfx_oy + _y + _h - 1, true);
    draw_set_color(c_white);
}

function gfx_fill_rect(_x, _y, _w, _h, _color) {
    /* draw_rectangle with a zero or negative size still paints a stray pixel
       or a flipped box; Freeserf's fill_rect draws nothing. */
    if (_w <= 0 || _h <= 0) {
        return;
    }
    draw_set_color(_color);
    draw_rectangle(global.gfx_ox + _x, global.gfx_oy + _y, global.gfx_ox + _x + _w - 1, global.gfx_oy + _y + _h - 1, false);
    draw_set_color(c_white);
}

function gfx_draw_line(_x, _y, _x1, _y1, _color) {
    draw_set_color(_color);
    draw_line(global.gfx_ox + _x, global.gfx_oy + _y, global.gfx_ox + _x1, global.gfx_oy + _y1);
    draw_set_color(c_white);
}

function gfx_draw_char_sprite(_x, _y, _c, _color, _shadow, _alpha = 1) {
    var _s = global.gfx_font_map[_c & 0xFF];
    if (_s < 0) {
        return;
    }
    if (_shadow != -1) {
        gfx_draw_sprite_full(_x, _y, Asset.font_shadow, _s, false, _shadow, 1, _alpha);
    }
    gfx_draw_sprite_full(_x, _y, Asset.font, _s, false, _color, 1, _alpha);
}

function gfx_draw_string(_x, _y, _str, _color, _shadow, _alpha = 1) {
    var _cx = _x;
    var _n = string_length(_str);
    for (var _i = 1; _i <= _n; _i++) {
        var _c = string_ord_at(_str, _i);
        if (_c == 9) {
            _cx += 8 * 2;
        } else if (_c == 10) {
            _y += 8;
            _cx = _x;
        } else {
            gfx_draw_char_sprite(_cx, _y, _c, _color, _shadow, _alpha);
            _cx += 8;
        }
    }
}

function gfx_draw_number(_x, _y, _value, _color, _shadow) {
    if (_value < 0) {
        gfx_draw_char_sprite(_x, _y, ord("-"), _color, _shadow);
        _x += 8;
        _value = -_value;
    }
    if (_value == 0) {
        gfx_draw_char_sprite(_x, _y, ord("0"), _color, _shadow);
        return;
    }
    var _digits = 0;
    for (var _i = _value; _i > 0; _i = _i div 10) {
        _digits += 1;
    }
    for (var _i = _digits - 1; _i >= 0; _i--) {
        gfx_draw_char_sprite(_x + 8 * _i, _y, ord("0") + (_value mod 10), _color, _shadow);
        _value = _value div 10;
    }
}


/// The game's own font with a dropped shadow: black, one pixel right and two
/// down, at 0.8 of whatever alpha the text itself is drawn at.
///
/// This is not Asset.font_shadow, which is a separate outline sprite drawn in
/// register with the glyph. Over the map an outline is not enough - the shadow
/// has to be offset to lift the words off whatever terrain is behind them.
///
/// Fixed width, 8 pixels a character, so a caller wanting to know how wide a
/// line came out can just multiply.
#macro GFX_TEXT_SHADOW_ALPHA 0.8
#macro GFX_TEXT_CHAR_W       8

function gfx_draw_string_shadow(_x, _y, _str, _color, _alpha = 1) {
    gfx_draw_string(_x + 1, _y + 2, _str, c_black, -1,
                    _alpha * GFX_TEXT_SHADOW_ALPHA);
    gfx_draw_string(_x, _y, _str, _color, -1, _alpha);
}

/// Break a string into lines of at most _cols characters, on spaces where it
/// can. The font is fixed width, so _cols is just pixels div 8.
function gfx_wrap_string(_str, _cols) {
    var _lines = [];
    var _line = "";
    var _word = "";
    var _n = string_length(_str);

    for (var _i = 1; _i <= _n + 1; _i++) {
        var _c = "";
        if (_i <= _n) {
            _c = string_char_at(_str, _i);
        }

        if (_c == " " || _c == "" || _c == "\n") {
            if (string_length(_line) == 0) {
                _line = _word;
            } else if (string_length(_line) + 1 + string_length(_word) <= _cols) {
                _line += " " + _word;
            } else {
                array_push(_lines, _line);
                _line = _word;
            }
            _word = "";

            if (_c == "\n") {
                array_push(_lines, _line);
                _line = "";
            }
        } else {
            _word += _c;
            /* A single word longer than the line has to break somewhere. */
            if (string_length(_word) >= _cols) {
                if (string_length(_line) > 0) {
                    array_push(_lines, _line);
                    _line = "";
                }
                array_push(_lines, _word);
                _word = "";
            }
        }
    }

    if (string_length(_line) > 0) {
        array_push(_lines, _line);
    }
    return _lines;
}

/* ---------------------------------------------------------------------------
   Fullscreen - as a borderless window the size of the display, NOT the
   runtime's own fullscreen mode.

   window_set_fullscreen(true) makes the runtime tear down and recreate its
   swap chain, and if the window is not in the foreground at that moment it
   faults inside that recreation:

     Fullscreen state changed (was: 0, want: 1) - need to recreate swap chain
     Runner.exe exited with non-zero status (-1073741819)

   0xC0000005, every time the game was launched and then clicked away from
   before it finished loading. Waiting for window_has_focus() before asking
   was not enough: the focus can go again during the recreation itself, and
   the same fault came back as a heavy flicker followed by the crash.

   A window with no border, moved to the top-left corner and sized to the
   display, looks the same to the player and never touches the swap chain: it
   is an ordinary resize, which the runtime already survives while
   unfocused. The application surface stays SCREEN_W x SCREEN_H and is fitted
   into the window by display_draw, in the shape the Screen setting asks for,
   exactly as it is for a dragged window edge. The platform's "start fullscreen" option and
   "allow fullscreen switching" stay off on every target, so nothing else can
   ask for the real thing.

   Two more rules, both learned from building and then alt-tabbing away:

   - The window is one pixel SHORT of the display. A borderless window that
     covers the monitor exactly is promoted by DXGI to its "fullscreen
     optimisation" path - the same swap-chain dance as real fullscreen, with
     the same fault when the window is in the background. One pixel short and
     it stays an ordinary window.
   - The switch only happens on a frame when this window has the focus. It
     costs nothing - the game just stays windowed until the player comes back
     to it - and it means the resize never lands on a window that Windows is
     in the middle of pushing behind something else. */
#macro FULLSCREEN_AT_START      true
#macro FULLSCREEN_SETTLE_FRAMES 8
// Bottom-taskbar workaround for the current Windows setup (48px taskbar).
// This is a configurable reserve, not automatic work-area detection.
// Keep 64px clear; if the taskbar is taller, increase this setting.
#macro FULLSCREEN_TASKBAR_RESERVE 64

function fullscreen_init() {
    /* FULLSCREEN_AT_START unless the player has said otherwise - the
       options row and F10 both save it (scr_settings). */
    global.fullscreen_wanted = settings_load_fullscreen(FULLSCREEN_AT_START);
    global.fullscreen_delay = FULLSCREEN_SETTLE_FRAMES;
    global.fullscreen_on = false;
}

/* What the options popup and F10 read. window_get_fullscreen() would answer
   false here forever, because the runtime's own mode is never entered. */
function fullscreen_is_on() {
    return global.fullscreen_on;
}

/* Called once a frame from obj_game's Step. The settling frames let the Create
   event's window_set_size and Alarm 0's window_center land first, so the
   restore path below has a real windowed size to go back to. */
function fullscreen_step() {
    if (!global.fullscreen_wanted) {
        return;
    }
    if (!window_has_focus()) {
        /* Somebody else has the foreground. The count does not run down while
           we are in the background, so the window still gets its settling
           frames after the player comes back to it. */
        return;
    }
    global.fullscreen_delay -= 1;
    if (global.fullscreen_delay > 0) {
        return;
    }
    global.fullscreen_wanted = false;
    fullscreen_set(true);
}

/* Go full-window, or back to the pixel-scaled window in the middle of the
   display. */
function fullscreen_set(_on) {
    global.fullscreen_on = _on;
    if (os_type == os_linux) {
        /* Linux gets the runtime's real fullscreen. The borderless-window
           trick below works around DXGI swap-chain faults that only Windows
           has, and on a Linux desktop it does not work: GNOME (Wayland or X)
           keeps the window's title bar and pushes the window below its own
           top bar, so the control panel at the bottom ends up off screen.
           Real fullscreen asks the window manager for it properly - no
           border, top bar covered. */
        window_set_fullscreen(_on);
        if (!_on) {
            var _lsize = display_window_size();
            window_set_size(_lsize[0], _lsize[1]);
            with (obj_game) {
                alarm[0] = 1;
            }
        }
        return;
    }
    if (_on) {
        window_set_showborder(false);
        var _reserve = 1;
        if (os_type == os_windows) {
            _reserve = FULLSCREEN_TASKBAR_RESERVE;
        }
        // Set size and position together. The game surface scales to fit,
        // bringing the entire control panel above the reserved bottom strip.
        window_set_rectangle(0, 0, display_get_width(),
                             max(1, display_get_height() - _reserve));
        return;
    }
    window_set_showborder(true);
    var _size = display_window_size();
    window_set_size(_size[0], _size[1]);
    /* Centre next frame, the same way Create does: the size change has to
       settle before window_center measures it. */
    with (obj_game) {
        alarm[0] = 1;
    }
}

/* F10 and the options popup's Fullscreen row both come through here. */
function fullscreen_toggle() {
    /* A deliberate toggle cancels the pending start-up switch: if the player
       got there first, honour what they asked for rather than overriding it a
       few frames later. */
    global.fullscreen_wanted = false;
    fullscreen_set(!global.fullscreen_on);
    settings_save(obj_game.interface);
}

/* ---------------------------------------------------------------------------
   Screen shape - how the 640 x 400 picture fills the window.

   640 x 400 is 16:10. Left to the runtime it is scaled to fit with its shape
   kept, which on a 4:3 monitor leaves a black band top and bottom. But the
   original was never seen that way: it ran on 4:3 CRTs, which stretched
   those 400 lines over the whole tube, so every pixel stood about a fifth
   taller than it was wide. Three choices, on the options popup's Screen row:

     Pixel  square pixels, the whole picture, bands where the shapes differ
     4:3    the CRT's shape - fills a 4:3 monitor, as the original did
     Fill   whatever shape the window is, no bands at all

   The game draws the application surface itself, in obj_game's Post-Draw,
   rather than leaving it to the runtime, because the runtime only knows how
   to keep the shape. That moves the picture, so the mouse has to be mapped
   back by the same rectangle - which is what display_mouse_x/_y are, and why
   nothing reads mouse_x/mouse_y directly any more.

   Scaling is "sharp bilinear": point-sampled up to the next whole multiple,
   then smoothed down to the real size. 400 lines over 1200 is a clean 3, but
   over 1136 or 768 it is not, and plain point sampling then makes some rows
   a pixel taller than their neighbours - very visible on text. This keeps the
   pixels crisp and their sizes even, softening only the edge pixel between
   two. At an exact multiple it is point sampling, unchanged. */
enum DisplayAspect {
    pixel = 0,
    crt = 1,
    fill = 2,
    count = 3
}

#macro DISPLAY_INI_SECTION "display"
#macro DISPLAY_INI_KEY     "aspect"

/* Before the window is first sized: Create sizes it from this. */
function display_init() {
    global.display_aspect = DisplayAspect.pixel;
    ini_open(PROGRESS_PATH);
    var _saved = ini_read_real(DISPLAY_INI_SECTION, DISPLAY_INI_KEY, DisplayAspect.pixel);
    ini_close();
    if (_saved >= 0 && _saved < DisplayAspect.count) {
        global.display_aspect = floor(_saved);
    }
    global.display_sharp = -1;
    application_surface_draw_enable(false);
}

/* The options popup's Screen value. Remembered in settlers.ini. */
function display_aspect_cycle() {
    global.display_aspect = (global.display_aspect + 1) mod DisplayAspect.count;
    ini_open(PROGRESS_PATH);
    ini_write_real(DISPLAY_INI_SECTION, DISPLAY_INI_KEY, global.display_aspect);
    ini_close();
    /* A window gets the new shape too. Full-window keeps its size - the
       picture is fitted into it afresh every frame. */
    if (!fullscreen_is_on()) {
        fullscreen_set(false);
    }
}

function display_aspect_name() {
    switch (global.display_aspect) {
        case DisplayAspect.crt:  return "4:3";
        case DisplayAspect.fill: return L("Fill");
    }
    return L("Pixel");
}

/* Width over height of the picture as shown, in a window of this size. */
function display_aspect_ratio(_ww, _wh) {
    switch (global.display_aspect) {
        case DisplayAspect.crt:  return 4 / 3;
        case DisplayAspect.fill: return _ww / max(1, _wh);
    }
    return SCREEN_W / SCREEN_H;
}

/* Where the picture goes in the window: [x, y, w, h], centred. Worked out
   afresh each time - it is a few multiplications, and a cached one would be
   a frame stale after every resize. */
function display_rect() {
    var _ww = max(1, window_get_width());
    var _wh = max(1, window_get_height());
    var _aspect = display_aspect_ratio(_ww, _wh);
    var _w = _ww;
    var _h = _ww / _aspect;
    if (_h > _wh) {
        _h = _wh;
        _w = _wh * _aspect;
    }
    _w = max(1, round(_w));
    _h = max(1, round(_h));
    return [(_ww - _w) div 2, (_wh - _h) div 2, _w, _h];
}

/* The windowed size: SCREEN_SCALE wide, as tall as the shape asks, shrunk
   just enough to fit on the display with room for a title bar and taskbar.
   Not in whole steps: x2 at 4:3 is 1280 x 960, which a 1280 x 1024 monitor
   cannot hold, and the next whole step down is a postage stamp. The picture
   is smoothed to any size, so 1258 x 944 is as good as 1280 x 960. */
function display_window_size() {
    var _dw = display_get_width();
    var _dh = display_get_height();
    var _aspect = display_aspect_ratio(_dw, _dh);
    var _scale = min(SCREEN_SCALE, _dw / SCREEN_W, (_dh - 80) * _aspect / SCREEN_W);
    _scale = max(1, _scale);
    var _w = floor(SCREEN_W * _scale);
    return [_w, round(_w / _aspect)];
}

/* mouse_x / mouse_y as the game means them: a pixel of the 640 x 400
   picture, wherever and however large it is drawn. Not rounded, as mouse_x
   was not: 1:1 map dragging needs the fraction. Outside the picture these run
   past 0 or SCREEN_W / SCREEN_H, as mouse_x did over the bands. */
function display_mouse_x() {
    var _r = display_rect();
    /* + 0.5: the pointer is over the middle of a window pixel, and the middle
       is what the drawing sampled. From the left edge instead, one boundary
       in every few at an uneven scale reads as the game pixel next door. */
    return (window_mouse_get_x() + 0.5 - _r[0]) * SCREEN_W / _r[2];
}

function display_mouse_y() {
    var _r = display_rect();
    return (window_mouse_get_y() + 0.5 - _r[1]) * SCREEN_H / _r[3];
}

/* obj_game Post-Draw: put the application surface in the window. */
function display_draw() {
    var _r = display_rect();
    draw_clear(c_black);
    gpu_set_blendenable(false);

    var _kx = max(1, ceil(_r[2] / SCREEN_W));
    var _ky = max(1, ceil(_r[3] / SCREEN_H));
    if (_r[2] == SCREEN_W * _kx && _r[3] == SCREEN_H * _ky) {
        /* A whole multiple both ways: nothing to smooth. */
        gpu_set_texfilter(false);
        draw_surface_stretched(application_surface, _r[0], _r[1], _r[2], _r[3]);
    } else {
        var _sw = SCREEN_W * _kx;
        var _sh = SCREEN_H * _ky;
        if (surface_exists(global.display_sharp) &&
            (surface_get_width(global.display_sharp) != _sw ||
             surface_get_height(global.display_sharp) != _sh)) {
            surface_free(global.display_sharp);
        }
        if (!surface_exists(global.display_sharp)) {
            global.display_sharp = surface_create(_sw, _sh);
        }
        surface_set_target(global.display_sharp);
        gpu_set_texfilter(false);
        draw_surface_stretched(application_surface, 0, 0, _sw, _sh);
        surface_reset_target();

        gpu_set_texfilter(true);
        draw_surface_stretched(global.display_sharp, _r[0], _r[1], _r[2], _r[3]);
    }

    gpu_set_texfilter(false);
    gpu_set_blendenable(true);
}

/* ---------------------------------------------------------------------------
   Profiler - where a frame's time goes, on the F3 overlay.

   Measures at the boundaries that matter, which are not all inside
   Game.update:

     frame   wall time between one Step and the next. Includes the runner's
             own vsync wait, so it reads ~20 ms at 50 fps whatever the game
             is doing; a frame OVER the budget is the only interesting kind.
     step    Step event start to Draw event start: every tick that ran this
             frame, input, networking bookkeeping.
     draw    the interface's draw event, viewport included.
     tick    one simulation tick, measured in the Step loop around
             net_before_tick + Game.update + cf_fx_update + net_after_tick.
             Reported PER TICK, separately from the frame, because a frame
             that catches up runs several and would otherwise look slow.
     sections inside a tick: map, players, ai, flags, buildings, serfs,
             stats (morale / inventories / game stats / game over), net
             (turn boundary: commands, hashes, digests), fx.

   Lockstep waiting is not CPU work. A frame that wanted ticks and was given
   none by net_ticks_available is counted as WAIT and shown as a percentage of
   frames, never folded into any timing.

   Sampling remains on with the overlay hidden so F3 can export recent data. Samples live
   in bounded rings, and the text is rebuilt PROF_REFRESH_FRAMES apart, not
   every frame. File logging happens only on an F3 request. */
#macro PROF_SAMPLES        300   // six seconds of frames at 50 fps
#macro PROF_REFRESH_FRAMES 15    // rebuild the overlay text ~3 times a second

enum ProfSec {
    map = 0,
    players = 1,
    ai = 2,
    flags = 3,
    buildings = 4,
    serfs = 5,
    stats = 6,
    net = 7,
    fx = 8,
    count = 9
}

function prof_init() {
    // Sampling disabled along with the F3/FPS UI; keep globals initialised.
    // global.prof_on = true;
    global.prof_on = false;
    global.prof_dump_pending = false;
    global.prof_notice_until = 0;
    global.prof_notice = "";
    global.prof_placement = array_create(PROF_SAMPLES, 0);
    global.prof_placement_us = 0;
    global.prof_pending_step = 0;
    global.prof_pending_draw = 0;
    global.prof_session_frames = 0;
    global.prof_session_wait = 0;
    global.prof_sec_ring = [];
    global.prof_sec_tick_sum = array_create(ProfSec.count, 0);
    for (var _sec = 0; _sec < ProfSec.count; _sec++) {
        array_push(global.prof_sec_ring, array_create(PROF_SAMPLES, 0));
    }
    global.prof_sec_names = ["map", "players", "ai", "flags", "bld", "serfs",
                             "stats", "net", "fx"];
    global.prof_sec_start = array_create(ProfSec.count, 0);
    global.prof_sec_sum   = array_create(ProfSec.count, 0);   // us, since refresh
    global.prof_sec_ticks = 0;                                 // ticks since refresh

    global.prof_frame = array_create(PROF_SAMPLES, 0);   // ms, wall
    global.prof_step  = array_create(PROF_SAMPLES, 0);   // ms
    global.prof_draw  = array_create(PROF_SAMPLES, 0);   // ms
    global.prof_tick  = array_create(PROF_SAMPLES, 0);   // ms per tick
    global.prof_frame_n = 0;     // samples written (capped at PROF_SAMPLES)
    global.prof_tick_n  = 0;
    global.prof_frame_head = 0;
    global.prof_tick_head  = 0;

    global.prof_frame_start = 0;   // get_timer at the top of this Step
    global.prof_draw_start  = 0;
    global.prof_tick_start  = 0;
    global.prof_ticks_frame = 0;   // ticks run this frame

    global.prof_win_frames = 0;    // frames since refresh
    global.prof_win_wait   = 0;    // of which lockstep-starved
    global.prof_win_ticks  = 0;
    global.prof_refresh    = 0;
    global.prof_lines      = [];
}

function prof_set(_on) {
    if (_on == global.prof_on) {
        return;
    }
    prof_init();
    global.prof_on = _on;
}

/// Push a value on to a ring; returns the new count.
function prof_push(_ring, _head, _n, _v) {
    _ring[@ _head] = _v;
    if (_n < PROF_SAMPLES) {
        return _n + 1;
    }
    return _n;
}

/// Top of Step. The gap since the previous Step is the last frame's wall time.
function prof_frame_begin() {
    if (!global.prof_on) {
        return;
    }
    var _now = get_timer();
    if (global.prof_frame_start > 0) {
        var _ms = (_now - global.prof_frame_start) / 1000;
        global.prof_step[@ global.prof_frame_head] = global.prof_pending_step;
        global.prof_draw[@ global.prof_frame_head] = global.prof_pending_draw;
        global.prof_placement[@ global.prof_frame_head] = global.prof_placement_us / 1000;
        global.prof_session_frames += 1;
        global.prof_frame_n = prof_push(global.prof_frame, global.prof_frame_head,
                                        global.prof_frame_n, _ms);
        global.prof_frame_head = (global.prof_frame_head + 1) mod PROF_SAMPLES;
        global.prof_win_frames += 1;
    }
    global.prof_frame_start = _now;
    global.prof_placement_us = 0;
    global.prof_ticks_frame = 0;
}

/// Called from Step with what real time wanted and what lockstep allowed.
function prof_note_ticks(_wanted, _allowed) {
    if (!global.prof_on) {
        return;
    }
    if (_wanted > 0 && _allowed == 0) {
        global.prof_win_wait += 1;
        global.prof_session_wait += 1;
    }
}

function prof_tick_begin() {
    if (!global.prof_on) {
        return;
    }
    for (var _s = 0; _s < ProfSec.count; _s++) {
        global.prof_sec_tick_sum[@ _s] = 0;
    }
    global.prof_tick_start = get_timer();
}

function prof_tick_end() {
    if (!global.prof_on) {
        return;
    }
    var _ms = (get_timer() - global.prof_tick_start) / 1000;
    for (var _s = 0; _s < ProfSec.count; _s++) {
        var _ring = global.prof_sec_ring[_s];
        _ring[@ global.prof_tick_head] = global.prof_sec_tick_sum[_s] / 1000;
    }
    global.prof_tick_n = prof_push(global.prof_tick, global.prof_tick_head,
                                   global.prof_tick_n, _ms);
    global.prof_tick_head = (global.prof_tick_head + 1) mod PROF_SAMPLES;
    global.prof_sec_ticks += 1;
    global.prof_win_ticks += 1;
    global.prof_ticks_frame += 1;
}

/// Top of Draw: closes the step measurement and opens the draw one.
function prof_draw_begin() {
    if (!global.prof_on) {
        return;
    }
    var _now = get_timer();
    if (global.prof_frame_start > 0) {
        global.prof_pending_step = (_now - global.prof_frame_start) / 1000;
    }
    global.prof_draw_start = _now;
}

function prof_draw_end() {
    if (!global.prof_on) {
        return;
    }
    global.prof_pending_draw = (get_timer() - global.prof_draw_start) / 1000;
}

/// A section inside a tick. Cheap enough to leave in place: one comparison
/// when the overlay is off.
function prof_begin(_sec) {
    if (!global.prof_on) {
        return;
    }
    global.prof_sec_start[@ _sec] = get_timer();
}

function prof_end(_sec) {
    if (!global.prof_on) {
        return;
    }
    var _elapsed = get_timer() - global.prof_sec_start[_sec];
    global.prof_sec_sum[@ _sec] += _elapsed;
    global.prof_sec_tick_sum[@ _sec] += _elapsed;
}

/// avg / 95th / max of the first _n entries of a ring, as one string.
function prof_stat_line(_ring, _n) {
    if (_n <= 0) {
        return "-";
    }
    var _copy = array_create(_n, 0);
    var _sum = 0;
    for (var _i = 0; _i < _n; _i++) {
        _copy[_i] = _ring[_i];
        _sum += _ring[_i];
    }
    array_sort(_copy, true);
    var _p95 = _copy[min(_n - 1, ceil(_n * 0.95) - 1)];
    return string_format(_sum / _n, 1, 2) + " / " +
           string_format(_p95, 1, 2) + " / " +
           string_format(_copy[_n - 1], 1, 2) + " ms";
}

/// Rebuild the overlay text every PROF_REFRESH_FRAMES frames. The section
/// totals and the wait count are windowed - they cover the frames since the
/// last rebuild - while the rings cover the last PROF_SAMPLES frames.
function prof_refresh(_game, _interface) {
    if (!global.prof_on) {
        return;
    }
    global.prof_refresh += 1;
    if (global.prof_refresh < PROF_REFRESH_FRAMES && array_length(global.prof_lines) > 0) {
        return;
    }
    global.prof_refresh = 0;

    var _lines = [];
    array_push(_lines, "avg / p95 / max   frame " + prof_stat_line(global.prof_frame, global.prof_frame_n)
               + "   step " + prof_stat_line(global.prof_step, global.prof_frame_n)
               + "   draw " + prof_stat_line(global.prof_draw, global.prof_frame_n));

    var _ticks_per_frame = 0;
    var _wait_pct = 0;
    if (global.prof_win_frames > 0) {
        _ticks_per_frame = global.prof_win_ticks / global.prof_win_frames;
        _wait_pct = 100 * global.prof_win_wait / global.prof_win_frames;
    }
    var _budget = string(TICK_LENGTH_MS) + " ms";
    array_push(_lines, "per tick " + prof_stat_line(global.prof_tick, global.prof_tick_n)
               + "   ticks/frame " + string_format(_ticks_per_frame, 1, 2)
               + "   budget " + _budget
               + "   lockstep wait " + string_format(_wait_pct, 1, 0) + "% of frames");

    var _sec = "per tick:";
    if (global.prof_sec_ticks > 0) {
        for (var _s = 0; _s < ProfSec.count; _s++) {
            var _avg_ms = (global.prof_sec_sum[_s] / global.prof_sec_ticks) / 1000;
            _sec += "  " + global.prof_sec_names[_s] + " " + string_format(_avg_ms, 1, 2);
        }
    }
    array_push(_lines, _sec);

    var _zoom = "-";
    var _vp = _interface.get_viewport();
    if (_vp != undefined) {
        _zoom = string(_vp.get_zoom());
    }
    var _net = "off";
    if (net_is_active()) {
        _net = "on";
        if (net_is_running()) {
            _net = "running";
        }
    }
    array_push(_lines, "serfs " + string(_game.serfs.size())
               + "  bld " + string(_game.buildings.size())
               + "  flags " + string(_game.flags.size())
               + "  inv " + string(_game.inventories.size())
               + "  zoom x" + _zoom
               + "  speed " + string(_game.game_speed)
               + "  net " + _net
               + "  samples " + string(global.prof_frame_n));
    global.prof_lines = _lines;

    /* Windowed counters start again; the rings keep rolling. */
    for (var _s2 = 0; _s2 < ProfSec.count; _s2++) {
        global.prof_sec_sum[_s2] = 0;
    }
    global.prof_sec_ticks = 0;
    global.prof_win_frames = 0;
    global.prof_win_wait = 0;
    global.prof_win_ticks = 0;
}

function prof_draw_overlay(_x, _y) {
    if (!global.prof_on) {
        return;
    }
    draw_set_color(c_white);
    for (var _i = 0; _i < array_length(global.prof_lines); _i++) {
        draw_text(_x, _y + _i * 12, global.prof_lines[_i]);
    }
}

// Placement timing is part of draw, not additional simulation time.
function prof_placement_end(_start) {
    global.prof_placement_us += get_timer() - _start;
}

function prof_live_count(_collection) {
    var _count = 0;
    for (var _i = 0; _i < array_length(_collection.objects); _i++) {
        if (_collection.objects[_i] != undefined && _collection.objects[_i].get_index() != 0) {
            _count += 1;
        }
    }
    return _count;
}

// One timestamped file per F3 press. A suffix preserves captures made in
// the same second, including files left by earlier runs of the game.
function prof_pad2(_value) {
    var _text = string(_value);
    if (_value < 10) {
        return "0" + _text;
    }
    return _text;
}

function prof_report_path(_when) {
    var _stem = "settlers_performance_" + string(date_get_year(_when)) + "-" +
        prof_pad2(date_get_month(_when)) + "-" + prof_pad2(date_get_day(_when)) + "_" +
        prof_pad2(date_get_hour(_when)) + "-" + prof_pad2(date_get_minute(_when)) + "-" +
        prof_pad2(date_get_second(_when));
    var _path = _stem + ".txt";
    var _suffix = 2;
    while (file_exists(_path)) {
        _path = _stem + "_" + string(_suffix) + ".txt";
        _suffix += 1;
    }
    return _path;
}

// No save data, player names, addresses, or automatic upload.
function prof_dump(_game, _interface) {
    var _when = date_current_datetime();
    var _path = prof_report_path(_when);
    var _file = file_text_open_write(_path);
    if (_file < 0) {
        global.prof_notice = "Could not write performance report";
        global.prof_notice_until = current_time + 5000;
        show_debug_message(global.prof_notice);
        return;
    }
    var _lines = [];
    array_push(_lines, "=== SettlersGM performance: " + date_datetime_string(_when) + " ===");
    array_push(_lines, "Patch perf-02-speed; base 48ca040a; game " + game_version() + "; OS " + string(os_type));
    array_push(_lines, "Map " + string(_game.map.geom.cols) + "x" + string(_game.map.geom.rows) +
        "; tick " + string(_game.get_tick()) + "; speed " + string(_game.game_speed));
    array_push(_lines, "Live serfs " + string(prof_live_count(_game.serfs)) +
        "; buildings " + string(prof_live_count(_game.buildings)) +
        "; flags " + string(prof_live_count(_game.flags)) +
        "; inventories " + string(prof_live_count(_game.inventories)));
    var _vp = _interface.get_viewport();
    if (_vp != undefined) {
        array_push(_lines, "Zoom " + string(_vp.get_zoom()) +
            "; placement overlay " + string((_vp.layers & ViewportLayer.builds) != 0));
    }
    array_push(_lines, "Network active " + string(net_is_active()) +
        "; lockstep-starved frames since startup " + string(global.prof_session_wait) +
        "/" + string(global.prof_session_frames));
    array_push(_lines, "Recent completed frames " + string(global.prof_frame_n) +
        "; recent ticks " + string(global.prof_tick_n) + "; budget 20 ms/frame");
    array_push(_lines, "Scheduler counters: inventory " + string(_game.inventory_schedule_counter) +
        "; morale " + string(_game.knight_morale_counter) +
        "; game-over " + string(_game.game_over_counter) +
        "; stats " + string(_game.game_stats_counter) +
        "; history " + string(_game.history_counter));
    array_push(_lines, "Offline catch-up: max 2 updates; stop adding updates after 10 ms.");
    array_push(_lines, "Times: average / p95 / maximum");
    array_push(_lines, "Frame wall (includes runner/vsync): " + prof_stat_line(global.prof_frame, global.prof_frame_n));
    array_push(_lines, "Step to draw: " + prof_stat_line(global.prof_step, global.prof_frame_n));
    array_push(_lines, "Interface draw CPU submission: " + prof_stat_line(global.prof_draw, global.prof_frame_n));
    array_push(_lines, "Placement overlay (subset of draw): " + prof_stat_line(global.prof_placement, global.prof_frame_n));
    array_push(_lines, "Simulation loop per tick: " + prof_stat_line(global.prof_tick, global.prof_tick_n));
    for (var _s = 0; _s < ProfSec.count; _s++) {
        array_push(_lines, "  " + global.prof_sec_names[_s] + ": " +
            prof_stat_line(global.prof_sec_ring[_s], global.prof_tick_n));
    }
    array_push(_lines, "Frame and tick samples have separate rolling windows (up to 300 each).");
    array_push(_lines, "Draw excludes profiler/status text; CPU timers do not measure GPU completion.");
    array_push(_lines, "First report may include loading. Wait 10 seconds in each test condition before F3.");
    array_push(_lines, "");
    for (var _i = 0; _i < array_length(_lines); _i++) {
        file_text_write_string(_file, _lines[_i]);
        file_text_writeln(_file);
    }
    file_text_close(_file);
    global.prof_notice = "Performance report saved";
    global.prof_notice_until = current_time + 5000;
    show_debug_message("Performance report: " + working_directory + _path);
}
