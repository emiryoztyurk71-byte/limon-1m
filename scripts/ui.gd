class_name Ui extends CanvasLayer
## Menü, oyun içi ekran, mağaza ve ayarlar.

const INK := Color(0.13, 0.21, 0.15)
const CREAM := Color(1.0, 0.975, 0.89)
const LEMON := Color(1.0, 0.82, 0.18)
const GREEN := Color(0.17, 0.47, 0.32)
const RED := Color(0.80, 0.26, 0.22)
const CFG := "user://ayar.cfg"
static var cfg := {sens = 1.0, fov = 75.0, efekt = 0.9, muzik = 0.6, kalite = 1, tam = true, ad = "", ip = ""}
static var _fonts := {}

var goal_pos := Vector3.INF
var _root: Control
var _hud: Control
var _panel: Control          # açık olan menü / mağaza
var _panel_kind := ""
var _count: Label
var _count_sub: Label
var _bar: ProgressBar
var _money: Label
var _stock: Label
var _goal: Label
var _goal_bar: ProgressBar
var _slots: Array = []
var _carry: Label
var _carry_bar: ProgressBar
var _prompt: Label
var _toasts: VBoxContainer
var _fps: Label
var _cards := {}
var _tab := "Toplama"
var _t := 0.0
var _shown_money := 0.0
var _shown_count := 0.0

static func font(w: int) -> Font:
	if not _fonts.has(w):
		var v := FontVariation.new()
		v.base_font = load("res://assets/font/Baloo2.ttf")
		v.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): w}
		_fonts[w] = v
	return _fonts[w]

static func load_cfg() -> void:
	var c := ConfigFile.new()
	if c.load(CFG) == OK:
		for k in cfg:
			var v: Variant = c.get_value("ayar", k, cfg[k])
			if typeof(v) == typeof(cfg[k]): cfg[k] = v
	cfg.kalite = clampi(cfg.kalite, 0, 2)

static func save_cfg() -> void:
	var c := ConfigFile.new()
	for k in cfg: c.set_value("ayar", k, cfg[k])
	c.save(CFG)

func apply_cfg() -> void:
	Sfx.set_volume("Efekt", cfg.efekt)
	Sfx.set_volume("Muzik", cfg.muzik)
	G.world.quality(cfg.kalite)
	if DisplayServer.get_name() != "headless" and not OS.get_cmdline_user_args().has("--pencere"):
		var m := DisplayServer.WINDOW_MODE_FULLSCREEN if cfg.tam else DisplayServer.WINDOW_MODE_WINDOWED
		if DisplayServer.window_get_mode() != m: DisplayServer.window_set_mode(m)

func busy() -> bool: return _panel != null

# ---------------------------------------------------------------- yapı taşları

static func _sb(c: Color, r := 14, pad := 14) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = c
	s.set_corner_radius_all(r)
	s.set_content_margin_all(pad)
	s.content_margin_top = pad * 0.6
	s.content_margin_bottom = pad * 0.6
	return s

func _theme() -> Theme:
	var t := Theme.new()
	t.default_font = font(600)
	t.default_font_size = 20
	t.set_color("font_color", "Label", INK)
	t.set_constant("line_spacing", "Label", -7)
	for st in [["normal", LEMON], ["hover", LEMON.lightened(0.3)], ["pressed", LEMON.darkened(0.12)], ["disabled", Color(0.86, 0.84, 0.76)]]:
		var s := _sb(st[1], 12, 18)
		s.border_width_bottom = 0 if st[0] == "pressed" else 4
		s.border_color = (st[1] as Color).darkened(0.25)
		t.set_stylebox(st[0], "Button", s)
	var f := _sb(Color(0, 0, 0, 0), 12, 0)
	f.set_border_width_all(3)
	f.border_color = GREEN
	f.draw_center = false
	t.set_stylebox("focus", "Button", f)
	for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]: t.set_color(k, "Button", INK)
	t.set_color("font_disabled_color", "Button", Color(0.45, 0.45, 0.40))
	t.set_stylebox("background", "ProgressBar", _sb(Color(0.13, 0.21, 0.15, 0.25), 6, 0))
	t.set_stylebox("fill", "ProgressBar", _sb(LEMON, 6, 0))
	var le := _sb(Color.WHITE, 10, 14)
	le.set_border_width_all(2)
	le.border_color = Color(0.13, 0.21, 0.15, 0.35)
	t.set_stylebox("normal", "LineEdit", le)
	var lf := le.duplicate()
	lf.border_color = GREEN
	t.set_stylebox("focus", "LineEdit", lf)
	t.set_color("font_color", "LineEdit", INK)
	t.set_color("caret_color", "LineEdit", INK)
	t.set_color("font_placeholder_color", "LineEdit", Color(0.13, 0.21, 0.15, 0.5))
	t.set_color("font_color", "CheckButton", INK)
	t.set_color("font_hover_color", "CheckButton", INK)
	t.set_color("font_pressed_color", "CheckButton", INK)
	t.set_color("font_hover_pressed_color", "CheckButton", INK)
	var sl := _sb(Color(0.13, 0.21, 0.15, 0.25), 5, 0)
	sl.content_margin_top = 5
	sl.content_margin_bottom = 5
	t.set_stylebox("slider", "HSlider", sl)
	t.set_stylebox("grabber_area", "HSlider", _sb(GREEN, 5, 0))
	t.set_stylebox("grabber_area_highlight", "HSlider", _sb(GREEN, 5, 0))
	return t

func _lbl(p: Node, text: String, size := 20, w := 600, c := INK) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", font(w))
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", c)
	p.add_child(l)
	return l

func _out(l: Label, n := 10) -> Label:
	l.add_theme_constant_override("outline_size", n)
	l.add_theme_color_override("font_outline_color", INK)
	return l

func _btn(p: Node, text: String, f: Callable, size := 24) -> Button:
	var b := Button.new()
	b.text = text
	b.add_theme_font_size_override("font_size", size)
	b.pressed.connect(func(): Sfx.play("click"); f.call())
	b.mouse_entered.connect(func(): if not b.disabled: Sfx.play("hover"))
	p.add_child(b)
	return b

func _pbar(p: Node, h := 10) -> ProgressBar:
	var b := ProgressBar.new()
	b.show_percentage = false
	b.custom_minimum_size.y = h
	b.max_value = 1.0
	b.step = 0.0001
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(b)
	return b

func _box(p: Node, vertical := true, sep := 8) -> BoxContainer:
	var b: BoxContainer = VBoxContainer.new() if vertical else HBoxContainer.new()
	b.add_theme_constant_override("separation", sep)
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(b)
	return b

func _card(p: Node, c := CREAM, pad := 16) -> PanelContainer:
	var n := PanelContainer.new()
	n.add_theme_stylebox_override("panel", _sb(c, 16, pad))
	n.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(n)
	return n

func _anchor(c: Control, preset: int, off: Vector2) -> void:
	c.set_anchors_and_offsets_preset(preset, Control.PRESET_MODE_MINSIZE)
	c.position += off
	c.grow_horizontal = Control.GROW_DIRECTION_BOTH if preset in [Control.PRESET_CENTER_TOP, Control.PRESET_CENTER_BOTTOM, Control.PRESET_CENTER] else (Control.GROW_DIRECTION_BEGIN if preset in [Control.PRESET_TOP_RIGHT, Control.PRESET_BOTTOM_RIGHT] else Control.GROW_DIRECTION_END)
	c.grow_vertical = Control.GROW_DIRECTION_BEGIN if preset in [Control.PRESET_CENTER_BOTTOM, Control.PRESET_BOTTOM_RIGHT, Control.PRESET_BOTTOM_LEFT] else (Control.GROW_DIRECTION_BOTH if preset == Control.PRESET_CENTER else Control.GROW_DIRECTION_END)

# ---------------------------------------------------------------- kurulum

func _ready() -> void:
	load_cfg()
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.theme = _theme()
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	_build_hud()
	_toasts = _box(_root, true, 6)
	_anchor(_toasts, Control.PRESET_TOP_RIGHT, Vector2(-20, 20))
	G.toast.connect(_toast)
	G.left.connect(func(why: String): show_menu(); _toast(why, false))
	apply_cfg()
	show_menu()
	if OS.get_cmdline_user_args().has("--oda"): _start.call_deferred(G.has_save(), true)

func _build_hud() -> void:
	_hud = Control.new()
	_hud.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_hud)
	var top := _box(_hud, true, -10)
	_anchor(top, Control.PRESET_CENTER_TOP, Vector2(0, 4))
	_count = _out(_lbl(top, "1.000.000", 58, 800, LEMON), 14)
	_count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_count_sub = _out(_lbl(top, "limon kaldı", 20, 700, Color.WHITE), 8)
	_count_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_bar = _pbar(top, 8)
	_bar.custom_minimum_size.x = 340
	var left := _box(_hud, true, 10)
	_anchor(left, Control.PRESET_TOP_LEFT, Vector2(20, 18))
	var mc := _box(_card(left), true, -4)
	_money = _lbl(mc, "0 ₺", 36, 800, GREEN)
	_stock = _lbl(mc, "", 17, 500)
	var gc := _box(_card(left), true, 4)
	gc.custom_minimum_size.x = 270
	_goal = _lbl(gc, "", 19, 600)
	_goal.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_goal.custom_minimum_size.x = 270
	_goal_bar = _pbar(gc, 8)
	var tb := _box(_hud, false, 8)
	_anchor(tb, Control.PRESET_CENTER_BOTTOM, Vector2(0, -18))
	for i in 3:
		var c := _card(tb, CREAM, 14)
		var l := _lbl(c, "%d  %s" % [i + 1, ["El", "Kürek", "Vakum"][i]], 20, 700)
		_slots.append([c, l])
	var cr := _box(_hud, true, 0)
	_anchor(cr, Control.PRESET_BOTTOM_RIGHT, Vector2(-22, -18))
	_carry = _out(_lbl(cr, "", 28, 800, Color.WHITE), 9)
	_carry.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_carry_bar = _pbar(cr, 12)
	_carry_bar.custom_minimum_size.x = 210
	var keys := _out(_lbl(_hud, "Tab  Yükseltmeler     Q  Fırlat     Esc  Menü", 16, 600, Color.WHITE), 6)
	_anchor(keys, Control.PRESET_BOTTOM_LEFT, Vector2(20, -16))
	_prompt = _out(_lbl(_hud, "", 26, 700, Color.WHITE), 9)
	_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_anchor(_prompt, Control.PRESET_CENTER, Vector2(0, 110))
	var dot := Panel.new()
	var ds := _sb(Color.WHITE, 4, 0)
	ds.set_border_width_all(1)
	ds.border_color = INK
	dot.add_theme_stylebox_override("panel", ds)
	dot.custom_minimum_size = Vector2(7, 7)
	dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud.add_child(dot)
	_anchor(dot, Control.PRESET_CENTER, Vector2.ZERO)
	_fps = _out(_lbl(_hud, "", 14, 600, Color.WHITE), 5)
	_anchor(_fps, Control.PRESET_TOP_RIGHT, Vector2(-14, 4))
	_hud.visible = false

func _toast(text: String, good: bool) -> void:
	if text == "": return
	if _toasts.get_child_count() > 5: _toasts.get_child(0).free()
	var c := _card(_toasts, GREEN if good else INK, 16)
	c.size_flags_horizontal = Control.SIZE_SHRINK_END
	_lbl(c, text, 19, 600, Color.WHITE)
	if not good: Sfx.play("hata")
	var tw := c.create_tween()
	tw.tween_interval(3.2)
	tw.tween_property(c, "modulate:a", 0.0, 0.4)
	tw.tween_callback(c.queue_free)

# ---------------------------------------------------------------- paneller

func _open(kind: String, dim := 0.45) -> Control:
	close(false)
	_panel_kind = kind
	_hud.visible = G.playing
	var p := ColorRect.new()
	p.color = Color(0.08, 0.14, 0.10, dim)
	p.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(p)
	_root.move_child(_toasts, -1)
	_panel = p
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	return p

func close(capture := true) -> void:
	if _panel: _panel.queue_free()
	_panel = null
	_panel_kind = ""
	_cards.clear()
	if capture and G.playing: Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func show_game() -> void:
	_hud.visible = true
	_shown_money = G.money
	_shown_count = G.world.mount[0].remaining
	close()

func _side(kind: String, title := "") -> BoxContainer:
	var p := _open(kind, 0.0 if not G.playing else 0.45)
	var c := _card(p, CREAM, 28)
	c.custom_minimum_size.x = 440
	c.set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT, Control.PRESET_MODE_MINSIZE)
	c.grow_vertical = Control.GROW_DIRECTION_BOTH
	c.position.x = 70
	var b := _box(c, true, 12)
	if title != "": _lbl(b, title, 34, 800)
	return b

func show_menu() -> void:
	_hud.visible = false
	var b := _side("menu")
	var tt := _box(b, true, -38)
	_lbl(tt, "1.000.000", 76, 800, Color(0.86, 0.58, 0.0))
	_lbl(tt, "LİMON", 60, 800, GREEN)
	var first: Button
	if G.has_save(): first = _btn(b, "Devam et", func(): _start(true, false))
	var n := _btn(b, "Yeni oyun", func(): _confirm_new(false))
	if not first: first = n
	_btn(b, "Arkadaşınla oyna", _friend)
	_btn(b, "Ayarlar", _settings)
	_btn(b, "Çıkış", func(): get_tree().quit())
	_lbl(b, "Sürüm %s · Poly Haven, Kenney (CC0), Microsoft Rocketbox (MIT)" % D.VERSION, 15, 500, Color(INK, 0.7))
	first.grab_focus()

func _confirm_new(net: bool) -> void:
	if not G.has_save():
		_start(false, net)
		return
	var b := _side("onay", "Yeni oyun")
	var l := _lbl(b, "Eski kaydının üzerine yazılır. Geri alınamaz.", 20, 500)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_btn(b, "Eski kaydı sil, baştan başla", func(): _start(false, net))
	_btn(b, "Vazgeç", _friend if net else show_menu).grab_focus()

func _start(load_save: bool, net: bool) -> void:
	G.my_name = cfg.ad if cfg.ad != "" else "Oyuncu"
	var err := G.start_host(load_save, net)
	if err != "":
		_toast(err, false)
		return
	G.world.enter()
	if net: _toast("Oyun açık. Adresin: %s" % address(), true)

## Tailscale adresi (100.64.0.0/10) varsa onu, yoksa yerel ağ adresini verir.
static func address() -> String:
	var lan := ""
	for a in IP.get_local_addresses():
		var q := a.split(".")
		if q.size() != 4: continue
		if q[0] == "100" and int(q[1]) >= 64 and int(q[1]) < 128: return a
		if a.begins_with("192.168.") or a.begins_with("10."): lan = a
	return lan if lan != "" else "bulunamadı"

func _friend() -> void:
	var b := _side("arkadas", "Arkadaşınla oyna")
	_lbl(b, "Adın", 17, 600)
	var nm := LineEdit.new()
	nm.text = cfg.ad
	nm.placeholder_text = "Oyuncu"
	nm.max_length = 16
	nm.text_changed.connect(func(t): cfg.ad = t.strip_edges(); save_cfg())
	b.add_child(nm)
	_lbl(b, "Oyunu sen kur", 24, 700, GREEN)
	var row := _box(b, false, 8)
	_lbl(row, "Adresin: %s" % address(), 20, 600).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn(row, "Kopyala", func(): DisplayServer.clipboard_set(address()); _toast("Adres kopyalandı", true), 17)
	var r2 := _box(b, false, 8)
	if G.has_save(): _btn(r2, "Kayıtla kur", func(): _start(true, true), 20).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn(r2, "Yeni oyun kur", func(): _confirm_new(true), 20).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_lbl(b, "Arkadaşına katıl", 24, 700, GREEN)
	var ip := LineEdit.new()
	ip.text = cfg.ip
	ip.placeholder_text = "Arkadaşının adresi (100.x.x.x)"
	b.add_child(ip)
	var join := func():
		if ip.text.strip_edges() == "":
			_toast("Önce arkadaşının adresini yaz", false)
			return
		cfg.ip = ip.text.strip_edges()
		save_cfg()
		G.my_name = cfg.ad if cfg.ad != "" else "Arkadaş"
		var err := G.start_join(cfg.ip)
		if err != "": _toast(err, false)
		else: _connecting()
	ip.text_submitted.connect(func(_t): join.call())
	_btn(b, "Katıl", join)
	_btn(b, "Geri", show_menu, 20)

func _connecting() -> void:
	var b := _side("baglan", "Bağlanıyor…")
	_lbl(b, cfg.ip, 22, 600)
	var l := _lbl(b, "İkinizin de Tailscale'i açık olmalı. Host önce oyunu kurmuş olmalı.", 18, 500)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_btn(b, "Vazgeç", func(): G.leave(); _friend())

func _settings() -> void:
	var b := _side("ayar", "Ayarlar")
	_slider(b, "Fare hassasiyeti", "sens", 0.2, 3.0)
	_slider(b, "Görüş açısı", "fov", 60.0, 100.0)
	_slider(b, "Efekt sesi", "efekt", 0.0, 1.0)
	_slider(b, "Müzik sesi", "muzik", 0.0, 1.0)
	_lbl(b, "Görüntü kalitesi", 18, 600)
	var r := _box(b, false, 8)
	for i in 3:
		var q := _btn(r, ["Düşük", "Orta", "Yüksek"][i], func(): cfg.kalite = i; save_cfg(); apply_cfg(); _settings(), 18)
		q.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		q.disabled = cfg.kalite == i
	var c := CheckButton.new()
	c.text = "Tam ekran"
	c.button_pressed = cfg.tam
	c.toggled.connect(func(v): cfg.tam = v; save_cfg(); apply_cfg())
	b.add_child(c)
	_btn(b, "Geri", _pause if G.playing else show_menu)

func _slider(p: Node, text: String, key: String, a: float, z: float) -> void:
	var l := _lbl(p, "", 18, 600)
	var s := HSlider.new()
	s.min_value = a
	s.max_value = z
	s.step = (z - a) / 100.0
	s.value = cfg[key]
	s.custom_minimum_size.y = 24
	var show := func(): l.text = "%s: %s" % [text, str(int(cfg[key])) if z > 10 else "%%%d" % roundi(cfg[key] * 100)]
	show.call()
	s.value_changed.connect(func(v): cfg[key] = v; show.call(); apply_cfg())
	s.drag_ended.connect(func(_c): save_cfg())
	p.add_child(s)

func _pause() -> void:
	var b := _side("dur", "Mola")
	if G.online:
		_lbl(b, "Adresin: %s" % address() if G.hosting else "Bağlı: %s" % cfg.ip, 20, 600)
		for id in G.players: _lbl(b, "• %s" % G.players[id].name, 19, 500)
	_lbl(b, "Süre %d:%02d   Altın %d" % [int(G.time) / 3600, int(G.time) / 60 % 60, G.gold], 18, 500)
	_btn(b, "Oyuna dön", close).grab_focus()
	_btn(b, "Ayarlar", _settings)
	_btn(b, "Kaydet ve menüye dön" if G.hosting else "Oyundan ayrıl", func(): G.leave(); G.world.exit(); show_menu())

func win(s: int) -> void:
	var b := _side("bitti", "%s DAĞI BİTTİ" % D.FRUIT[s].title)
	var l := _lbl(b, "%s %s. Tek bir tane bile kalmadı." % [D.num(D.FRUIT[s].total), D.FRUIT[s].name], 22, 600)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_lbl(b, "Süre %d saat %d dakika\nBulunan altın %d\nKasada %s ₺" % [int(G.time) / 3600, int(G.time) / 60 % 60, G.gold, D.num(G.money)], 20, 500)
	if G.won[0] and G.won[1] or (s == 1 and G.world.mount[0].remaining == 0): _lbl(b, "İki dağı da erittin. Teşekkürler!", 24, 800, GREEN)
	_btn(b, "Devam", close).grab_focus()

# ---------------------------------------------------------------- mağaza

func open_shop(tab := "") -> void:
	if tab != "": _tab = tab
	elif G.world.player and G.world.player.position.x > D.GATE.x and _tab == "Limon": _tab = "Karpuz"
	var p := _open("magaza")
	var c := _card(p, CREAM, 26)
	c.custom_minimum_size = Vector2(1010, 0)
	c.set_anchors_and_offsets_preset(Control.PRESET_CENTER, Control.PRESET_MODE_MINSIZE)
	c.grow_horizontal = Control.GROW_DIRECTION_BOTH
	c.grow_vertical = Control.GROW_DIRECTION_BOTH
	var b := _box(c, true, 14)
	var head := _box(b, false, 10)
	_lbl(head, "Yükseltmeler", 34, 800).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var m := _lbl(head, "", 32, 800, GREEN)
	_cards["_money"] = m
	var tabs := _box(b, false, 8)
	for t in ["Toplama", "Limon", "Karpuz"]:
		var q := _btn(tabs, t, func(): open_shop(t), 20)
		if t == _tab:
			for st in ["normal", "hover"]: q.add_theme_stylebox_override(st, _sb(GREEN, 12, 18))
			for fc in ["font_color", "font_hover_color", "font_focus_color"]: q.add_theme_color_override(fc, Color.WHITE)
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 12)
	g.add_theme_constant_override("v_separation", 12)
	b.add_child(g)
	for k in D.UP:
		var u: Array = D.UP[k]
		if u[0] != _tab and not (u[0] == "Satış" and _tab == "Toplama"): continue
		var row := _box(_card(g, Color(0.965, 0.925, 0.79), 16), false, 12)
		row.custom_minimum_size = Vector2(440, 74)
		var tx := _box(row, true, -4)
		tx.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var nm := _lbl(tx, "", 21, 700)
		var ds := _lbl(tx, u[2], 15, 500, Color(INK, 0.85))
		ds.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		var ef := _lbl(tx, "", 17, 700, GREEN)
		var buy := _btn(row, "", func(): G.ask_buy(k), 19)
		buy.custom_minimum_size = Vector2(130, 48)
		buy.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		_cards[k] = [nm, ef, buy]
	_btn(b, "Kapat (Tab)", close, 20)
	_refresh_shop()

static func effect(k: String, l: int) -> String:
	var kk := k.rstrip("01")
	match kk:
		"basket": return "%s birim" % D.num(D.BASKET[l])
		"hand": return "%d meyve/tık" % D.HAND[l]
		"shovel": return "%d meyve" % D.SHOVEL[l] if l else "yok"
		"vac": return "%d/sn" % D.VAC[l] if l else "yok"
		"shoes": return "%%%d hız" % roundi(D.SHOES[l] * 100)
		"recipe": return "x%s fiyat" % str(D.RECIPE[l]).replace(".", ",")
		"tokmak": return "%d vuruş" % D.HITS[l]
		"press": return "%d/sn" % (D.PRESS[l] / (4 if k == "press1" else 1)) if l else "elle"
		"stand": return "~%d bardak" % maxi(1, D.ORDER[l] / (4 if k == "stand1" else 1))
		"auto": return "%d/sn" % (D.AUTO[l] / (5 if k == "auto1" else 1)) if l else "yok"
	return ""

func _refresh_shop() -> void:
	for k in _cards:
		if k == "_money":
			_cards[k].text = "%s ₺" % D.num(G.money)
			continue
		var lv: int = G.up[k]
		var mx: int = D.UP[k][3].size()
		_cards[k][0].text = "%s  %d/%d" % [D.UP[k][1], lv, mx]
		var why := G.locked(k)
		var c := G.cost(k)
		var ef: Label = _cards[k][1]
		ef.add_theme_color_override("font_color", RED if why != "" and c >= 0 else GREEN)
		if why != "" and c >= 0: ef.text = why
		else: ef.text = effect(k, lv) + (" → " + effect(k, lv + 1) if c >= 0 and effect(k, lv) != "" else "")
		var b: Button = _cards[k][2]
		b.text = "Tamam" if c < 0 else "%s ₺" % D.num(c)
		b.disabled = c < 0 or why != "" or G.money < c

# ---------------------------------------------------------------- hedefler

## [metin, ilerleme 0-1 (yoksa -1), yer]
func _objective() -> Array:
	var u := G.up
	var N := Vector3.INF
	var foot := Vector3(0, 1, D.FRUIT[0].radius - 1.0)
	var c0 := G.collected(0)
	var me := G.me()
	if me.is_empty(): return ["", -1.0, N]
	if G.sold[0] == 0:
		if G.juice[0] > 0: return ["Limonatan hazır! Arabaya git, müşteriye sat (E)", -1.0, D.stand_pos(0)]
		if G.hopper[0] > 0: return ["Suyunu sık: sıkacakta E tuşuna basılı tut", -1.0, D.press_pos(0)]
		if me.carry[0] >= mini(10, G.cap()): return ["Limonları sıkacağa götür ve boşalt (E)", -1.0, D.press_pos(0)]
		return ["Dağdan 10 limon topla: limona bak, sol tık", me.carry[0] / 10.0, foot]
	for q in [["basket", 1, "Daha büyük bir sepet al (Tab)"], ["shovel", 1, "Kürek al, dağı kazmaya başla (Tab)"], ["press0", 1, "Elektrikli sıkacak al, eller serbest kalsın"], ["seller0", 1, "Satıcı tut, müşterilere o baksın"], ["vac", 1, "Vakum al, dağı içine çek"]]:
		if u[q[0]] < q[1]: return [q[2], float(G.money) / G.cost(q[0]), N]
	if u.auto0 == 0:
		if c0 < D.FRUIT[0].goal: return ["Toplayıcı dronlar için %s limon topla\n%s / %s" % [D.num(D.FRUIT[0].goal), D.num(c0), D.num(D.FRUIT[0].goal)], float(c0) / D.FRUIT[0].goal, N]
		return ["Toplayıcı dronları kur: dağ kendi kendine erisin", float(G.money) / G.cost("auto0"), N]
	if u.land == 0: return ["Karpuz arazisini al", float(G.money) / G.cost("land"), D.GATE]
	var c1 := G.collected(1)
	if G.sold[1] == 0:
		var there: bool = G.world.player and G.world.player.position.x > D.GATE.x
		return ["Karpuz dağına git ve ilk karpuzunu kır\nVurarak kırılır, suyu %d kat pahalı" % int(D.FRUIT[1].price), -1.0, Vector3(135, 1, 44) if there else (D.travel_pos(0) if G.world.player and G.world.player.position.x < 30 else D.GATE)]
	for q in [["press1", 1, "Karpuz presi al"], ["seller1", 1, "Karpuz satıcısı tut"], ["tokmak", 2, "Tokmağı 2. seviyeye çıkar, vakum karpuzu da çeksin"]]:
		if u[q[0]] < q[1]: return [q[2], float(G.money) / G.cost(q[0]), N]
	if u.auto1 == 0:
		if c1 < D.FRUIT[1].goal: return ["Ağır yük dronları için %s karpuz topla\n%s / %s" % [D.num(D.FRUIT[1].goal), D.num(c1), D.num(D.FRUIT[1].goal)], float(c1) / D.FRUIT[1].goal, N]
		return ["Ağır yük dronlarını kur", float(G.money) / G.cost("auto1"), N]
	if G.world.mount[0].remaining > 0: return ["Son limona kadar: dağı bitir", float(c0) / D.FRUIT[0].total, N]
	if G.world.mount[1].remaining > 0: return ["Son karpuza kadar: dağı bitir", float(c1) / D.FRUIT[1].total, N]
	return ["Bütün dağlar bitti. Efsanesin!", 1.0, N]

func _prompt_text() -> String:
	var p := G.world.player
	var me := G.me()
	if not p or me.is_empty() or p.spot == "": return ""
	var id := p.spot
	if id == "gate": return "" if G.up.land > 0 else "E  Karpuz arazisi (%s)" % (G.locked("land") if G.locked("land") != "" else D.num(G.cost("land")) + " ₺")
	var s := int(id.right(1))
	if not G.open(s): return ""
	if id.begins_with("press"):
		if me.carry[s] > 0: return "E  Boşalt (%s %s)" % [D.num(me.carry[s]), D.FRUIT[s].name]
		if G.hopper[s] > 0: return "E  Basılı tut, sık"
		return "Sıkacak boş"
	if id.begins_with("stand"):
		if G.juice[s] <= 0: return "Satacak %s yok" % D.FRUIT[s].juice
		for c in G.customers[s]:
			if c.st == 1: return "E  Sat (%s bardak, %s ₺)" % [D.num(mini(c.want, G.juice[s])), D.num(ceilf(mini(c.want, G.juice[s]) * G.price(s)))]
		return "Müşteri bekleniyor"
	if id.begins_with("kiosk"): return "E  Yükseltmeler"
	return "E  %s dağına ışınlan" % ["Karpuz", "Limon"][s] if G.up.land > 0 else "Işınlanma: karpuz arazisiyle açılır"

# ---------------------------------------------------------------- güncelleme

func _process(dt: float) -> void:
	if not G.playing or not _hud.visible: return
	var p := G.world.player
	var s := 1 if p and p.position.x > D.GATE.x else 0
	var rem: float = G.world.mount[s].remaining
	_shown_count = rem if absf(_shown_count - rem) < 1.0 or absf(_shown_count - rem) > 60000 else lerpf(_shown_count, rem, minf(1.0, dt * 14.0))
	_shown_money = G.money if absf(_shown_money - G.money) < 1.0 else lerpf(_shown_money, G.money, minf(1.0, dt * 10.0))
	_count.text = D.num(roundf(_shown_count))
	_count_sub.text = "%s kaldı" % D.FRUIT[s].name
	_bar.value = rem / D.FRUIT[s].total
	_money.text = "%s ₺" % D.num(roundf(_shown_money))
	_prompt.text = _prompt_text()
	_t -= dt
	if _t > 0.0: return
	_t = 0.12
	var st := "Limonata %s" % D.num(G.juice[0])
	if G.up.land > 0: st += "   Karpuz suyu %s" % D.num(G.juice[1])
	_stock.text = st
	var o := _objective()
	_goal.text = o[0]
	_goal_bar.visible = o[1] >= 0.0
	_goal_bar.value = clampf(o[1], 0.0, 1.0)
	goal_pos = o[2]
	if p:
		for i in 3:
			_slots[i][0].visible = Player.has_tool(i)
			_slots[i][0].self_modulate = Color.WHITE if p.tool == i else Color(1, 1, 1, 0.55)
			_slots[i][0].add_theme_stylebox_override("panel", _sb(LEMON if p.tool == i else CREAM, 12, 14))
	var me := G.me()
	if not me.is_empty():
		var w := G.weight(me)
		_carry.text = "%s / %s" % [D.num(w), D.num(G.cap())]
		_carry.add_theme_color_override("font_color", Color(1.0, 0.62, 0.45) if w >= G.cap() - 1 else Color.WHITE)
		_carry_bar.value = float(w) / G.cap()
	_fps.text = "%d FPS" % Engine.get_frames_per_second()
	if _panel_kind == "magaza": _refresh_shop()

func _input(e: InputEvent) -> void:
	if not (e is InputEventKey and e.pressed and not e.echo): return
	if e.physical_keycode == KEY_F11:
		cfg.tam = not cfg.tam
		save_cfg()
		apply_cfg()
	if not G.playing: return
	if e.physical_keycode == KEY_TAB:
		if _panel_kind == "magaza": close()
		elif not busy(): open_shop()
		get_viewport().set_input_as_handled()
	elif e.physical_keycode == KEY_ESCAPE:
		if busy(): close()
		else: _pause()
		get_viewport().set_input_as_handled()

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and G.playing and not busy() and DisplayServer.get_name() != "headless" and OS.get_cmdline_user_args() in [PackedStringArray(), PackedStringArray(["--oda"])]: _pause()
