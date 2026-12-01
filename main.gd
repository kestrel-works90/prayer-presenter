extends Control
const Cal = preload("res://calendar.gd")
const ROLE_COL = {"priest": Color("FFFFFF"), "deacon": Color("CCECFF"), "people": Color("FFFF99"), "title": Color("000000"), "plain": Color("FFFFFF")}
const AMBER = Color("FFC000")

# Coptic keyboard: physical QWERTY layer and on-screen panel, matching the Gboard Coptic
# layout the user sent (row 1 ⲑⲱⲉⲣⲧⲯⲩⲓⲟⲡⲝϣ, row 2 ⲁϭⲇϥⲅⲏϫⲕⲗϯϩϧ, row 3 ⲍⲭⲥⲫⲃⲛⲙⲋ + jinkim).
# The last two keys of rows 1-2 sit on the punctuation keys: [ ] ; ' \ and , . on row 3.
class CopEdit extends TextEdit:
	const JINKIM = "\u0300"   # combining grave accent, the jinkim key
	const KEYMAP = {
		KEY_Q: "ⲑ", KEY_W: "ⲱ", KEY_E: "ⲉ", KEY_R: "ⲣ", KEY_T: "ⲧ", KEY_Y: "ⲯ", KEY_U: "ⲩ", KEY_I: "ⲓ", KEY_O: "ⲟ", KEY_P: "ⲡ", KEY_BRACKETLEFT: "ⲝ", KEY_BRACKETRIGHT: "ϣ",
		KEY_A: "ⲁ", KEY_S: "ϭ", KEY_D: "ⲇ", KEY_F: "ϥ", KEY_G: "ⲅ", KEY_H: "ⲏ", KEY_J: "ϫ", KEY_K: "ⲕ", KEY_L: "ⲗ", KEY_SEMICOLON: "ϯ", KEY_APOSTROPHE: "ϩ", KEY_BACKSLASH: "ϧ",
		KEY_Z: "ⲍ", KEY_X: "ⲭ", KEY_C: "ⲥ", KEY_V: "ⲫ", KEY_B: "ⲃ", KEY_N: "ⲛ", KEY_M: "ⲙ", KEY_COMMA: "ⲋ", KEY_PERIOD: JINKIM,
	}
	const UPPER = {"ⲑ": "Ⲑ", "ⲱ": "Ⲱ", "ⲉ": "Ⲉ", "ⲣ": "Ⲣ", "ⲧ": "Ⲧ", "ⲯ": "Ⲯ", "ⲩ": "Ⲩ", "ⲓ": "Ⲓ", "ⲟ": "Ⲟ", "ⲡ": "Ⲡ", "ⲝ": "Ⲝ", "ϣ": "Ϣ", "ⲁ": "Ⲁ", "ϭ": "Ϭ", "ⲇ": "Ⲇ", "ϥ": "Ϥ", "ⲅ": "Ⲅ", "ⲏ": "Ⲏ", "ϫ": "Ϫ", "ⲕ": "Ⲕ", "ⲗ": "Ⲗ", "ϯ": "Ϯ", "ϩ": "Ϩ", "ϧ": "Ϧ", "ⲍ": "Ⲍ", "ⲭ": "Ⲭ", "ⲥ": "Ⲥ", "ⲫ": "Ⲫ", "ⲃ": "Ⲃ", "ⲛ": "Ⲛ", "ⲙ": "Ⲙ", "ⲋ": "Ⲋ"}
	const PANEL_ROWS = [["ⲑ", "ⲱ", "ⲉ", "ⲣ", "ⲧ", "ⲯ", "ⲩ", "ⲓ", "ⲟ", "ⲡ", "ⲝ", "ϣ"], ["ⲁ", "ϭ", "ⲇ", "ϥ", "ⲅ", "ⲏ", "ϫ", "ⲕ", "ⲗ", "ϯ", "ϩ", "ϧ"], ["ⲍ", "ⲭ", "ⲥ", "ⲫ", "ⲃ", "ⲛ", "ⲙ", "ⲋ"]]
	var kbd_on = true
	func _gui_input(e):
		if not kbd_on: return
		if e is InputEventKey and e.pressed and not e.echo and not e.ctrl_pressed and not e.alt_pressed and not e.meta_pressed:
			var base = KEYMAP.get(e.physical_keycode, "")
			if base == "": return   # unmapped keys behave normally
			insert_text_at_caret(UPPER.get(base, base) if (e.shift_pressed and base != JINKIM) else base)
			accept_event()
var show_label = true
const SIDE_FRAC = 0.22
var label_mode = "auto"   # auto | above | side
var data = []
var page = 0
var pages = []            # each page = array of row dicts
var pts = {"ar": 60, "mo": 60, "cop": 28}   # font size per language, in points, as PowerPoint shows it
var show = {"ar": true, "mo": true, "cop": true}
var ratio = 0.61          # share of width for the left (Arabic-letters) column
var fonts = {}
var cop_face = "csu"   # csu | noto | legacy
var cop_uni = false
var cop_kbd = true   # physical-key Coptic typing in the row editor   # true when the Coptic line is drawn from Unicode text (cop_u)
var cop_ok = false   # the legacy Coptic font is not shipped; it is loaded from the user's own file or an installed font
var content: Control
var bar: PanelContainer
var bar_force = false
var handle: ColorRect
var lbl_page: Label
var dragging = false
var rowratio = {}   # per-row divider set by dragging, keyed by the row's stable key, saved in user://dividers.json
var drag_key = ""
var drag_x0 = 0.0
var drag_r0 = 0.5
var drag_f = 1.0
var _divs = []
var _jumps = []   # clickable hymn-jump buttons on the current page: {node, jumps}
var args = []
const MARGIN = 28.0
const FOOTER = 34.0   # reserved strip for the page counter
const GAP = 8.0

func _ready():
	args = OS.get_cmdline_user_args()
	data = JSON.parse_string(FileAccess.get_file_as_string("res://long.json" if "--long" in args else ("res://cmp3.json" if "--cmp3" in args else "res://cmp2.json" if "--cmp2" in args else ("res://cmp.json" if "--cmp" in args else "res://data.json"))))
	if typeof(data) == TYPE_DICTIONARY: data = [data]
	_profile_load(); _load_corrections(); _load_dividers(); keys = _key_defaults()
	_resolve_coptic_font()
	var base_font = load("res://fonts/arabic.ttf")
	if base_font == null:   # a source checkout without the bundled font uses an Arabic-capable system font
		var sf = SystemFont.new(); sf.font_names = PackedStringArray(["Noto Naskh Arabic", "Segoe UI", "Arial", "DejaVu Sans", "Tahoma"])
		base_font = sf
	var fv = FontVariation.new(); fv.base_font = base_font; fv.variation_embolden = 0.5; fonts["ar"] = fv; fonts["mo"] = fv
	var bg = ColorRect.new(); bg.color = Color.BLACK; bg.set_anchors_preset(Control.PRESET_FULL_RECT); bg.mouse_filter = Control.MOUSE_FILTER_IGNORE; add_child(bg)
	content = Control.new(); content.set_anchors_preset(Control.PRESET_FULL_RECT); content.mouse_filter = Control.MOUSE_FILTER_IGNORE; add_child(content)
	handle = ColorRect.new(); handle.color = Color(1, 1, 1, 0.0); handle.mouse_default_cursor_shape = Control.CURSOR_HSPLIT; add_child(handle)
	lbl_page = Label.new(); lbl_page.modulate = Color(1, 1, 1, 0.5); add_child(lbl_page)
	_build_bar()
	resized.connect(func(): if is_node_ready(): _repaginate())
	_load_settings()
	if lang != "en": _build_bar()
	if "--font" in args:
		var ff = FontFile.new(); ff.load_dynamic_font(args[args.find("--font") + 1])
		var fv2 = FontVariation.new(); fv2.base_font = ff; fv2.variation_embolden = float(args[args.find("--embold") + 1]) if "--embold" in args else 0.0
		fonts["ar"] = fv2; fonts["mo"] = fv2
	if "--pitch" in args: pitchk = float(args[args.find("--pitch") + 1])
	if "--noauto" in args: auto_split = false
	if "--noalign" in args: align_slide = false
	if "--ratio" in args: ratio = float(args[args.find("--ratio") + 1])
	if "--tscale" in args:
		var s = float(args[args.find("--tscale") + 1]); pts = {"ar": int(60 * s), "mo": int(60 * s), "cop": int(28 * s)}
	if "--nolabel" in args: show_label = false
	if "--bar" in args: bar_force = true
	if "--nocop" in args: show["cop"] = false
	if "--edit" in args: edit_mode = true
	if "--open" in args: _load_file(args[args.find("--open") + 1])
	elif FileAccess.file_exists("user://last_file.txt") and not "--cmp" in args and not "--nosettings" in args:
		var lp = FileAccess.get_file_as_string("user://last_file.txt")
		if FileAccess.file_exists(lp): _load_file(lp)
	if pages.is_empty(): _paginate()
	if "--page" in args: page = int(args[args.find("--page") + 1])
	_render()
	if edit_mode: _open_review()
	if "--st1" in args:
		_open_review(); await get_tree().process_frame; await get_tree().process_frame
		for step in [[0, 0], [1, 1], [2, 2]]:
			var btns = []
			for hb in review_win.find_children("*", "HBoxContainer", true, false):
				if hb.is_queued_for_deletion(): continue
				var bs = hb.get_children().filter(func(c): return c is Button)
				if bs.size() == 3: btns.append(bs)
			btns[step[0]][step[1]].pressed.emit()
			await get_tree().process_frame; await get_tree().process_frame
		var te = get_children().filter(func(c): return c is Window and c.title == "Edit row")[0]
		var tes = te.find_children("*", "TextEdit", true, false)
		tes[0].text = "EDITED-LABEL"; tes[3].text = "نص معدل"
		te.find_children("*", "Button", true, false)[0].pressed.emit()
		await get_tree().process_frame
		print("ST1 ", JSON.stringify(corrections))
		get_tree().quit()
		return
	if "--sa1" in args:
		_open_settings(); await get_tree().process_frame
		var sl = settings_win.find_children("*", "HSlider", true, false)
		sl[0].value = 1.4; sl[3].value = 0.5
		await get_tree().process_frame
		var cbs = settings_win.find_children("*", "CheckBox", true, false)
		cbs[4].button_pressed = false   # hide plain Coptic
		await get_tree().process_frame
		print("SA1 ", FileAccess.get_file_as_string("user://settings.json"))
		get_tree().quit(); return
	if "--calall" in args:
		for yy in [2026, 2027]:
			for mm in range(1, 13):
				for dd in range(1, 32):
					if dd > [31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31][mm - 1]: continue
					var ds2 = "%04d-%02d-%02d" % [yy, mm, dd]; var i2 = _season_info(ds2)
					print("CAL ", ds2, " ", i2.coptic, " ", ",".join(i2.matches.map(func(x): return x.folder + ("c" if x.confirmed else "u"))))
		get_tree().quit(); return
	if "--svc" in args:
		lib_dir = args[args.find("--svc") + 2]; var ds = args[args.find("--svc") + 1]
		_open_service(ds); await get_tree().process_frame; await get_tree().process_frame
		var inf = _season_info(ds)
		print("SVC ", ds, " coptic=", inf.coptic, " easter_jdn_offset=", Cal.jdn(int(ds.substr(0, 4)), int(ds.substr(5, 2)), int(ds.substr(8, 2))) - inf.easter, " suggested=", ",".join(inf.matches.map(func(x): return x.folder)))
		var fl2 = svc_win.find_child("FolderList", true, false); var pl2 = svc_win.find_child("FileList", true, false)
		print("SVC folders listed ", fl2.item_count, " first=", fl2.get_item_text(0))
		fl2.select(0); fl2.item_selected.emit(0)
		print("SVC files in first ", pl2.item_count)
		if pl2.item_count > 0 and not "--svcnoopen" in args:
			pl2.select(0); pl2.item_selected.emit(0)
			var ok = _svc_open(fl2, pl2)
			print("SVC opened ", ok, " rows ", data.size(), " pages ", pages.size())
		if "--svchelp" in args: _calendar_help()
		if "--svcquit" in args: get_tree().quit(); return
	if "--rb1" in args:
		_open_review(); await get_tree().process_frame; await get_tree().process_frame
		var bb = review_win.find_children("*", "Button", true, false).filter(func(b): return b.text == "Show on presentation")
		print("RB1 unplaced buttons ", bb.size(), " pages_before ", pages.size())
		bb[0].pressed.emit(); await get_tree().process_frame
		print("RB1 pages_after ", pages.size(), " corrections ", JSON.stringify(corrections).substr(0, 160))
		get_tree().quit(); return
	if "--rb2" in args:
		var n = 0
		for d in data: if d.get("role", "") == "review": n += 1
		print("RB2 review rows remaining ", n, " of ", data.size())
	if "--kp1" in args:
		_open_settings(); await get_tree().process_frame
		var kt = settings_win.find_child("KeepEdit", true, false); kt.text = "\u0627\u0644\u0633\u0644\u0627\u0645 \u0644\u0644\u0643\u0644\nTEST PHRASE"
		var bs = settings_win.find_children("*", "Button", true, false)
		for b in bs:
			if b.text == T("Save phrases"): b.pressed.emit()
		await get_tree().process_frame
		print("KP1 ", FileAccess.get_file_as_string("user://keep_phrases.txt").replace("\n", " / "))
		get_tree().quit(); return
	if "--kp2" in args:
		_load_keep(); print("KP2 ", keep_phrases.size(), " ", keep_phrases)
	if "--fontnone" in args:
		print("FONT cop_ok=", cop_ok, " show_cop=", show["cop"], " font=", fonts["cop"], " sysname=", (fonts["cop"].get_font_name() if fonts["cop"] != null and fonts["cop"] is SystemFont else ""))
		_open_settings(); await get_tree().process_frame
		print("FONT settings notice=", settings_win.find_children("*", "Label", true, false).map(func(l): return l.text).filter(func(t): return t.begins_with("Coptic font:")))
	if "--fontpick" in args:
		var srcp = args[args.find("--fontpick") + 1]
		var w = FileAccess.open("user://coptic_font.ttf", FileAccess.WRITE); w.store_buffer(FileAccess.get_file_as_bytes(srcp))
		_resolve_coptic_font(); _repaginate(); print("FONT picked cop_ok=", cop_ok)
	if "--sa2" in args:
		print("SA2 ", JSON.stringify(_settings_dict()))
	if "--st2" in args:
		for d in data: print("ST2 ", d.get("ar", ""), " | ", d.get("mo", ""), " | ", d.get("label", ""), " | ", d.get("conf", "ok"))
	if "--dbg" in args:
		await get_tree().process_frame
		var vv = content.get_child(0); print("DBG v pos ", vv.position, " size ", vv.size, " min ", vv.get_combined_minimum_size(), " viewport ", size)
		for c in vv.get_children():
			print("DBG child ", c.get_class(), " min ", c.get_combined_minimum_size(), " size ", c.size)
			for h in c.get_children():
				for g in h.get_children(): print("DBG   ", g.get_class(), g.get_combined_minimum_size(), g.size, g.get_child_count())
	if "--pastetest" in args:
		_open_paste(); await get_tree().process_frame
		paste_win.find_child("Paste_ar", true, false).text = "نص عربي للصلاة"
		paste_win.find_child("Paste_mo", true, false).text = "كيريي اليسون"
		paste_win.find_child("PastePresent", true, false).pressed.emit()
		print("PASTE rows=", data.size(), " saved=", FileAccess.file_exists("user://pasted_prayer.json"))
	if "--lazyswitch" in args:
		for ii in 10: await get_tree().process_frame
		_go(1); pts["ar"] = int(pts["ar"] + 4); _repaginate()
		print("LAZYSWITCH pending=", _pg_pending, " rows=", data.size(), " page=", page)
	if "--sourcehelp" in args:
		_calendar_help()
	if "--lazyverify" in args:
		while _pg_pending: await get_tree().process_frame
	if "--verify" in args:
		var bad = 0
		for k in ["ar", "mo", "cop"]:
			var got = {}
			for pg in pages:
				for pr in pg:
					got[pr.src] = str(got.get(pr.src, "")) + " " + str(pr.get(k, ""))
			for i in data.size():
				if data[i].get("role", "") == "review": continue
				var a = " ".join(str(data[i].get(k, "")).split(" ", false)).replace("\n", " ")
				var b = " ".join(str(got.get(i, "")).replace("\n", " ").split(" ", false))
				if " ".join(a.split(" ", false)) != b: bad += 1; print("MISMATCH ", k, " row ", i)
		print("PAGEHASH ", JSON.stringify(pages).sha256_text()); print("VERIFY rows=", data.size(), " pages=", pages.size(), " mismatches=", bad, " max_fill=", max_fill, " at_page_index=", max_page)
	if "--kbdtest" in args:
		_edit_row(0); await get_tree().process_frame; await get_tree().process_frame
		var ew = get_children().filter(func(c): return c is Window and c.title == "Edit row")[0]
		var ce: TextEdit = ew.find_child("CopU", true, false)
		var seq = [[KEY_Q, false], [KEY_W, false], [KEY_PERIOD, false], [KEY_A, true], [KEY_BRACKETRIGHT, false], [KEY_M, false], [KEY_SEMICOLON, true]]
		for pr in seq:
			var e2 = InputEventKey.new(); e2.physical_keycode = pr[0]; e2.pressed = true; e2.shift_pressed = pr[1]
			ce._gui_input(e2)
		var cbt = ew.find_children("*", "CheckButton", true, false)
		print("KBD toggle=", cbt[0].button_pressed if cbt.size() > 0 else "none", " kbd_on=", ce.kbd_on)
		print("KBD physical=", JSON.stringify(ce.text))
		for b in ew.find_children("*", "Button", true, false):
			if b.get_meta("ch", "") == "ϣ": b.pressed.emit()
			elif b.tooltip_text == "jinkim": b.pressed.emit()
		print("KBD panel=", JSON.stringify(ce.text))
		for b in ew.find_children("*", "Button", true, false):
			if b.text == T("Backspace"): b.pressed.emit()
		print("KBD backspace=", JSON.stringify(ce.text))
		for b in ew.find_children("*", "Button", true, false):
			if b.text == "Save": b.pressed.emit()
		await get_tree().process_frame; await get_tree().process_frame
		print("KBD saved=", JSON.stringify(corrections))
		print("KBD settings=", FileAccess.get_file_as_string("user://settings.json") if FileAccess.file_exists("user://settings.json") else "(none)")
		get_tree().quit(); return
	if "--jumptest" in args:
		while _pg_pending: await get_tree().process_frame
		var jn = 0; var jr = null
		for d in data:
			if d.has("jumps"): jn += 1
			if jr == null and typeof(d.get("src", null)) == TYPE_DICTIONARY and d.has("jumps") and d.get("role", "") != "review": jr = d
		print("JUMP rows=", jn, " first=", jr != null and str(jr.get("jumps", [])), " slide=", jr != null and str(jr["src"].get("slide", -1)), " pages=", pages.size())
		var p37 = _page_of_slide(str(jr["src"]["file"]) if jr != null else "", int(jr["src"]["slide"]) if jr != null else -1)
		print("JUMP page_of_src=", p37)
		if p37 >= 0:
			page = p37; _render()
			await get_tree().process_frame; await get_tree().process_frame
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("/tmp/jump_before.png")
			print("JUMP page rects=", _jumps.size(), " page=", page)
			_jump_click({"file": str(jr["src"]["file"]), "jumps": [jr["jumps"][0]]})
			await get_tree().process_frame; await get_tree().process_frame
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("/tmp/jump_after.png")
			print("JUMP after page=", page)
		get_tree().quit(); return
	if "--proftest" in args:
		while _pg_pending: await get_tree().process_frame
		var ppath = ""
		if "--open" in args: ppath = args[args.find("--open") + 1]
		var idx = int(args[args.find("--proftest") + 1])
		var k0 = _key(data[idx])
		data[idx]["ar"] = "اختبار تعديل"; _save_row(data[idx])
		var ni = _row_add(idx, true)
		data[ni]["ar"] = "صف جديد تجريبي"; data[ni]["mo"] = "صف جديد"; _save_row(data[ni])
		var knew = _key(data[ni])
		var mi = _row_move(ni, -1)
		var kdel = _key(data[idx + 3]); data[idx + 3]["_del"] = true; _save_row(data[idx + 3])
		print("PROF pack=", pack_file, " fp=", pack_fp, " k0=", k0, " knew=", knew, " kdel=", kdel)
		var pf = FileAccess.open(_profile_path(), FileAccess.READ)
		print("PROF saved=", pf.get_as_text() if pf != null else "NONE")
		if ppath != "":
			_load_file(ppath)
			while _pg_pending: await get_tree().process_frame
			var byk = {}
			for d2 in data: byk[_key(d2)] = d2
			print("PROF after reload: edited=", str(byk.get(k0, {}).get("ar", "MISSING")))
			print("PROF after reload: added at=", data.find(byk.get(knew, {})), " ar=", str(byk.get(knew, {}).get("ar", "MISSING")))
			print("PROF after reload: deleted _del=", str(byk.get(kdel, {}).get("_del", "MISSING")))
			print("PROF order head=", str([_key(data[0]), _key(data[1]), _key(data[2])]))
		get_tree().quit(); return
	if "--imptest" in args:
		while _pg_pending: await get_tree().process_frame
		_profile_export("/tmp/prof_export.json")
		var ej = JSON.parse_string(FileAccess.get_file_as_string("/tmp/prof_export.json"))
		ej["packs"][pack_file]["entries"]["b0gus|1|0"] = {"ar": "x", "mo": "y"}
		var fw = FileAccess.open("/tmp/prof_export.json", FileAccess.WRITE); fw.store_string(JSON.stringify(ej)); fw = null
		profile = {"name": "My edits", "app": APP_VER, "packs": {}}; _profile_save()
		var ierr = _profile_import("/tmp/prof_export.json")
		var pe = profile["packs"].get(pack_file, {}).get("entries", {})
		print("IMP err='", ierr, "' entries=", pe.size(), " has_bogus=", pe.has("b0gus|1|0"), " needs_review=", needs_review.size(), " warn_empty=", pack_warn == "")
		get_tree().quit(); return
	if "--kbdshot" in args:
		_edit_row(int(args[args.find("--kbdshot") + 1]))
		await get_tree().process_frame; await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(args[args.find("--out") + 1])
		get_tree().quit(); return
	if "--out" in args:
		print("STATE cop_ok=", cop_ok, " show_cop=", show["cop"], " pages=", pages.size(), " page=", page)
		await get_tree().create_timer(0.8).timeout
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(args[args.find("--out") + 1])
		print("PAGES=", pages.size(), " MAXFILL=", max_fill)
		get_tree().quit()

func _resolve_coptic_font():
	# Unicode faces are bundled: CSU Avva Shenouda (default) and Noto Sans Coptic. "legacy" draws the
	# old CS-encoded text with a CS font that is already installed on this computer (none is bundled).
	cop_ok = false; cop_uni = false; fonts["cop"] = null
	if "--nocopfont" in args: show["cop"] = false; return
	var order = [cop_face] if cop_face == "legacy" else [cop_face, "noto" if cop_face == "csu" else "csu", "legacy"]
	for face in order:
		if face == "legacy":
			var want = ["CS New Athanasius", "CS Avva Shenouda", "CS Copt", "CS Coptic Manuscript", "CS Pishoi", "CS Koptos Manuscript"]
			for wn in want:
				var sf = SystemFont.new(); sf.font_names = PackedStringArray([wn])
				var got = str(sf.get_font_name()).strip_edges().to_lower()   # a missing family resolves to a default font, so the name must match exactly
				if got == wn.to_lower(): fonts["cop"] = sf; cop_ok = true; break
		else:
			var path = "res://fonts/CSUAvvaShenouda-Regular.ttf" if face == "csu" else "res://fonts/NotoSansCoptic-Regular.ttf"
			if ResourceLoader.exists(path):
				var bf = load(path)
				if bf != null:
					var fv = FontVariation.new(); fv.base_font = bf; fv.variation_embolden = 0.35; fonts["cop"] = fv; cop_ok = true; cop_uni = true
		if cop_ok: break
	if not cop_ok: show["cop"] = false
	else: show["cop"] = true
# Which text the Coptic line shows: the Unicode text (cop_u) when a Unicode face is in use, else the legacy CS text.
func _has_coptic_block(t):
	for i in t.length():
		var c = t.unicode_at(i)
		if (c >= 0x2C80 and c <= 0x2CFF) or (c >= 0x3E2 and c <= 0x3EF): return true
	return false
func _cop_apply(r):
	if not r.has("cop_src"): r["cop_src"] = str(r.get("cop", ""))
	var src = str(r["cop_src"])
	r.erase("cop_hidden")
	if not cop_uni: r["cop"] = src; return
	var u = str(r.get("cop_u", ""))
	if u != "": r["cop"] = u
	elif src == "" or _has_coptic_block(src): r["cop"] = src
	else: r["cop"] = ""; r["cop_hidden"] = true   # legacy text with no converted version: kept in the data, not drawn
func _set_cop_face(f):
	cop_face = f; _resolve_coptic_font()
	for r in data: _cop_apply(r)
	_grp_sig = -1; _ar_cache = {}; _repaginate(); _build_bar(); _save_settings()
func _build_bar():
	bar = PanelContainer.new(); bar.set_anchors_preset(Control.PRESET_TOP_WIDE)
	var sb = StyleBoxFlat.new(); sb.bg_color = Color(0.1, 0.1, 0.12, 0.96); sb.content_margin_left = 10; sb.content_margin_right = 10; sb.content_margin_top = 6; sb.content_margin_bottom = 6
	bar.add_theme_stylebox_override("panel", sb)
	var h = HBoxContainer.new(); h.layout_direction = Control.LAYOUT_DIRECTION_RTL if lang == "ar" else Control.LAYOUT_DIRECTION_INHERITED; bar.add_child(h)
	for pair in ([["ar", "Arabic"], ["mo", "Coptic (Arabic letters)"], ["cop", "Coptic"]] if cop_ok else [["ar", "Arabic"], ["mo", "Coptic (Arabic letters)"]]):
		var cb = CheckBox.new(); cb.text = T(pair[1]); cb.button_pressed = true; cb.toggled.connect(func(on): show[pair[0]] = on; _repaginate())
		h.add_child(cb)
		for dd in [["A-", -0.1], ["A+", 0.1]]:
			var b = Button.new(); b.text = dd[0]; b.pressed.connect(func(): _step_pt(pair[0], dd[1])); h.add_child(b)
		var pl = Label.new(); pl.text = str(pts[pair[0]]); pl.custom_minimum_size = Vector2(30, 0); h.add_child(pl)
		h.add_child(VSeparator.new())
	var sp = Control.new(); sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL; h.add_child(sp)
	var info = Label.new(); info.text = "%s %s | %s %s | %s %s | %s %s | %s %s" % [_key_name(_first_key("open")), T("Open"), _key_name(_first_key("service")), T("Library"), _key_name(_first_key("paste")), T("Paste"), _key_name(_first_key("edit")), T("Review"), _key_name(_first_key("settings")), T("Settings")] + ("" if cop_ok else "   |   " + T("Coptic font: not loaded.")); h.add_child(info)
	add_child(bar)

func _process(_d):
	if _pg_pending:
		var had = pages.size()
		_paginate_step(8)
		if (had == 0 and pages.size() > 0) or not _pg_pending: _render()
		lbl_page.text = "%d / %d%s" % [page + 1, pages.size(), "+" if _pg_pending else ""]
	var want = bar_force or get_viewport().get_mouse_position().y < 48 or (bar.modulate.a > 0.5 and bar.get_global_rect().has_point(get_viewport().get_mouse_position()))
	bar.modulate.a = move_toward(bar.modulate.a, 1.0 if want else 0.0, 0.12 if not bar_force else 1.0)
	bar.mouse_filter = Control.MOUSE_FILTER_STOP if want else Control.MOUSE_FILTER_IGNORE
	if not want and Input.mouse_mode == Input.MOUSE_MODE_VISIBLE: pass

func _rcol(r):
	if r.role == "plain" and str(r.get("color", "")) != "":
		var c = Color(str(r["color"]))   # unknown color: keep the deck's own color, no invented speaker
		if c.get_luminance() < 0.2: return Color("FFFFFF")   # dark text was written for a light slide picture; on the black screen it would be invisible
		return c
	return ROLE_COL[r.role]
# ---------- operator review / edit (never shown in the presentation view except the thin amber marker in edit mode) ----------
var edit_mode = false
var corrections = {}
var profile = {}          # "My edits" profile: overlay JSON, never writes to library packs
var base_rows = {}        # key -> pristine pack row, captured before any overlay
var pack_file = ""        # basename of the open pack ("" for pasted text)
var pack_fp = ""          # md5 fingerprint of the open pack file
var needs_review = []     # imported overlay keys with no matching row in the open pack
var pack_warn = ""        # fingerprint mismatch warning for the open pack
const APP_VER = "v0.44"
const PROFILE_FIELDS = ["ar", "mo", "cop", "cop_u", "label", "en", "role", "conf"]
var review_win: Window
func _key(d): return str(d["_k"]) if d.has("_k") else str(d["key"]) if d.has("key") else (str(d.get("ar", "")) + "|" + str(d.get("mo", ""))).md5_text()
func _profile_path(): return "user://profiles/My edits.json"
func _profile_load():
	profile = {}
	var f = FileAccess.open(_profile_path(), FileAccess.READ) if FileAccess.file_exists(_profile_path()) else null
	if f != null:
		var v = JSON.parse_string(f.get_as_text())
		if typeof(v) == TYPE_DICTIONARY: profile = v
	if not profile.has("name"): profile = {"name": "My edits", "created": Time.get_datetime_string_from_system(true, true), "app": APP_VER, "packs": {}}
	if not profile.has("packs") or typeof(profile["packs"]) != TYPE_DICTIONARY: profile["packs"] = {}
func _profile_save():
	profile["modified"] = Time.get_datetime_string_from_system(true, true)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://profiles"))
	var f = FileAccess.open(_profile_path(), FileAccess.WRITE)
	if f != null: f.store_string(JSON.stringify(profile, "  "))
func _profile_pack(create = true):
	if pack_file == "": return {}
	if not profile.has("packs"): profile["packs"] = {}
	var p = profile["packs"].get(pack_file, null)
	if p == null:
		if not create: return {}
		p = {"fingerprint": pack_fp, "entries": {}}
		profile["packs"][pack_file] = p
	if not p.has("entries") or typeof(p["entries"]) != TYPE_DICTIONARY: p["entries"] = {}
	return p
func _profile_entry_set(k, entry):
	var p = _profile_pack()
	if p.is_empty(): return
	if entry.is_empty(): p["entries"].erase(k)
	else: p["entries"][k] = entry
func _diff_row(base, d):
	# only the fields that differ from the pristine pack row
	var out = {}
	for k in PROFILE_FIELDS:
		var bv = str(base.get(k, "")); var dv = str(d.get("cop_src", d.get("cop", ""))) if k == "cop" else str(d.get(k, ""))
		if bv != dv: out[k] = dv
	return out
func _profile_apply():
	needs_review = []; pack_warn = ""
	if pack_file == "": return
	var p = _profile_pack(false)
	if p.is_empty(): return
	if str(p.get("fingerprint", "")) != "" and pack_fp != "" and str(p["fingerprint"]) != pack_fp:
		pack_warn = "This pack changed since the profile was saved (fingerprint mismatch). Edits were applied by row key; check the flagged rows."
	var by_key = {}
	for i in data.size(): by_key[_key(data[i])] = i
	for k in p["entries"]:
		var e = p["entries"][k]
		if typeof(e) != TYPE_DICTIONARY: continue
		if e.get("added", false):
			if not by_key.has(k):
				var nr = {"role": "plain", "color": "", "label": "", "cop": "", "cop_u": "", "mo": "", "ar": "", "en": "", "conf": "ok", "key": k, "_k": k, "_added": true, "src": {}}
				for kk in e:
					if kk != "added": nr[kk] = e[kk]
				data.append(nr); by_key[k] = data.size() - 1; base_rows[k] = {"key": k, "_k": k}
			continue
		if not by_key.has(k): needs_review.append(k); continue
		if e.get("deleted", false): data[by_key[k]]["_del"] = true; continue
		for kk in e: data[by_key[k]][kk] = e[kk]
	var order = p.get("order", [])
	if typeof(order) == TYPE_ARRAY and order.size() > 0:
		var pos = {}
		for i2 in order.size(): pos[str(order[i2])] = i2
		var in_list = []; var rest = []
		for d2 in data:
			if pos.has(_key(d2)): in_list.append(d2)
			else: rest.append(d2)
		in_list.sort_custom(func(a, b): return pos[_key(a)] < pos[_key(b)])
		data = in_list + rest
func _load_corrections():
	base_rows = {}
	for d in data:
		if not d.has("_k"): d["_k"] = _key(d)
		base_rows[_key(d)] = d.duplicate(true)
	var f = FileAccess.open("user://corrections.json", FileAccess.READ) if FileAccess.file_exists("user://corrections.json") else null
	corrections = {}
	if f != null:
		var v = JSON.parse_string(f.get_as_text())
		if typeof(v) == TYPE_DICTIONARY: corrections = v
	# migrate this pack's legacy corrections into the profile, then drop them from corrections.json
	var migrated = false
	for d in data:
		var c = corrections.get(_key(d))
		if c != null:
			for k in c: d[k] = c[k]
			_profile_entry_set(_key(d), _diff_row(base_rows[_key(d)], d)); corrections.erase(_key(d)); migrated = true
	if migrated:
		var f2 = FileAccess.open("user://corrections.json", FileAccess.WRITE)
		if f2 != null: f2.store_string(JSON.stringify(corrections))
		_profile_save()
	_profile_apply()
func _save_row(d):
	var k = _key(d)
	if pack_file != "" and base_rows.has(k):
		corrections.erase(k)   # fully moved to the profile
		var f = FileAccess.open("user://corrections.json", FileAccess.WRITE)
		if f != null: f.store_string(JSON.stringify(corrections))
		if d.get("_del", false): _profile_entry_set(k, {"deleted": true})
		elif d.get("_added", false):
			var e2 = {"added": true}
			for kk in PROFILE_FIELDS: e2[kk] = str(d.get("cop_src", d.get("cop", ""))) if kk == "cop" else str(d.get(kk, ""))
			_profile_entry_set(k, e2)
		else: _profile_entry_set(k, _diff_row(base_rows[k], d))
		_profile_save(); return
	corrections[k] = {"ar": d.get("ar", ""), "mo": d.get("mo", ""), "cop": d.get("cop_src", d.get("cop", "")), "cop_u": d.get("cop_u", ""), "label": d.get("label", ""), "conf": d.get("conf", "ok"), "role": d.get("role", "plain"), "en": d.get("en", "")}
	var f = FileAccess.open("user://corrections.json", FileAccess.WRITE)
	if f != null: f.store_string(JSON.stringify(corrections))
func _row_revert(d):
	var k = _key(d)
	if base_rows.has(k):
		var b = base_rows[k]
		for kk in PROFILE_FIELDS: d[kk] = b.get(kk, "")
		d["cop_src"] = d.get("cop", ""); _cop_apply(d)
	d["_del"] = false
	corrections.erase(k)
	var f = FileAccess.open("user://corrections.json", FileAccess.WRITE)
	if f != null: f.store_string(JSON.stringify(corrections))
	_profile_entry_set(k, {}); _profile_save()
func _row_add(i, below):
	# a brand-new row; key gets an "a"-suffixed index so it never collides with pack rows
	var d0 = data[i]; var sr = d0.get("src", {})
	var file = str(sr.get("file", "custom")) if typeof(sr) == TYPE_DICTIONARY else "custom"
	var slide = str(int(sr.get("slide", 0))) if typeof(sr) == TYPE_DICTIONARY else "0"
	var n = 1; var k = ""
	while true:
		k = file + "|" + slide + "|a" + str(n)
		var clash = false
		for d2 in data:
			if _key(d2) == k: clash = true; break
		if not clash: break
		n += 1
	var nr = {"role": "plain", "color": "", "label": "", "cop": "", "cop_u": "", "mo": "", "ar": "", "en": "", "conf": "ok", "key": k, "_k": k, "_added": true, "src": sr if typeof(sr) == TYPE_DICTIONARY else {}}
	data.insert(i + (1 if below else 0), nr); base_rows[k] = {"key": k, "_k": k}
	var e = {"added": true}
	for kk in PROFILE_FIELDS: e[kk] = str(nr.get(kk, ""))
	_profile_entry_set(k, e); _order_save()
	return i + (1 if below else 0)
func _row_move(i, delta):
	var j = i + delta
	if j < 0 or j >= data.size(): return i
	var t = data[i]; data[i] = data[j]; data[j] = t
	_order_save()
	return j
func _order_save():
	var p = _profile_pack(false)
	if p.is_empty(): return
	var order = []
	for d in data:
		if not d.get("_del", false): order.append(_key(d))
	p["order"] = order; _profile_save()
func _profile_export(path):
	var f = FileAccess.open(path, FileAccess.WRITE)
	if f != null: f.store_string(JSON.stringify(profile, "  "))
func _profile_import(path):
	var v = JSON.parse_string(FileAccess.get_file_as_string(path))
	if typeof(v) != TYPE_DICTIONARY or typeof(v.get("packs", null)) != TYPE_DICTIONARY: return T("Not a profile file")
	for pk in v["packs"]:
		var ip = v["packs"][pk]
		if typeof(ip) != TYPE_DICTIONARY: continue
		var lp = profile["packs"].get(pk, null)
		if lp == null: profile["packs"][pk] = ip
		else:
			if not lp.has("entries"): lp["entries"] = {}
			for k in ip.get("entries", {}): lp["entries"][k] = ip["entries"][k]
			if ip.has("order"): lp["order"] = ip["order"]
			if str(ip.get("fingerprint", "")) != "": lp["fingerprint"] = ip["fingerprint"]
	_profile_save(); _profile_apply(); _repaginate(); _review_refresh()
	return ""
func _profile_export_dialog():
	var fd = FileDialog.new(); fd.file_mode = FileDialog.FILE_MODE_SAVE_FILE; fd.access = FileDialog.ACCESS_FILESYSTEM
	fd.add_filter("*.json", "Profile JSON"); fd.current_file = "My edits.json"; fd.size = Vector2i(900, 560)
	fd.file_selected.connect(func(p): _profile_export(p)); add_child(fd); fd.popup()
func _profile_import_dialog():
	var fd = FileDialog.new(); fd.file_mode = FileDialog.FILE_MODE_OPEN_FILE; fd.access = FileDialog.ACCESS_FILESYSTEM
	fd.add_filter("*.json", "Profile JSON"); fd.size = Vector2i(900, 560)
	fd.file_selected.connect(func(p): _profile_import(p)); add_child(fd); fd.popup()
func _row_op(i, op):
	var d = data[i]
	if op == "swap":
		var t = d.get("ar", ""); d["ar"] = d.get("mo", ""); d["mo"] = t; d["conf"] = "ok"
	elif op == "confirm": d["conf"] = "ok"
	elif op == "show": d["role"] = "plain"; d["conf"] = "ok"
	elif op == "hide": d["role"] = "review"
	_save_row(d); _repaginate(); _review_refresh()
func _review_refresh():
	if review_win == null or not is_instance_valid(review_win): return
	for c in review_win.get_children(): c.queue_free()
	var sc = ScrollContainer.new(); sc.set_anchors_preset(Control.PRESET_FULL_RECT); sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED; review_win.add_child(sc)
	var v = VBoxContainer.new(); v.custom_minimum_size = Vector2(1060, 0); v.size_flags_horizontal = Control.SIZE_EXPAND_FILL; sc.add_child(v)
	var hd = Label.new(); hd.text = "Rows on this page (page %d). Corrections are saved and kept next time." % (page + 1); v.add_child(hd)
	var phb = HBoxContainer.new(); v.add_child(phb)
	var exb = Button.new(); exb.text = T("Export profile"); exb.pressed.connect(_profile_export_dialog); phb.add_child(exb)
	var imb = Button.new(); imb.text = T("Import profile"); imb.pressed.connect(_profile_import_dialog); phb.add_child(imb)
	if pack_warn != "":
		var wl = Label.new(); wl.text = T(pack_warn); wl.modulate = Color("FFC000"); wl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; v.add_child(wl)
	if needs_review.size() > 0:
		var nl2 = Label.new(); nl2.text = T("Needs review: %d saved edit(s) whose row is not in this pack anymore" % needs_review.size()) + ": " + " ; ".join(needs_review.slice(0, 4)); nl2.modulate = Color("FFC000"); nl2.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; v.add_child(nl2)
	if pages.size() == 0: return
	for pr in pages[page]:
		var i = pr.src; var d = data[i]
		var hb = HBoxContainer.new(); v.add_child(hb)
		var st = Label.new(); st.text = ("UNVERIFIED  " if d.get("conf", "ok") == "check" else "ok          ") + ("[" + str(d.get("cop_u_why", "")) + "]  " if d.has("cop_u_why") else "") + ("[Coptic text not converted: shown only with the legacy font]  " if d.has("cop_hidden") else ""); st.modulate = Color("FFC000") if d.get("conf", "ok") == "check" else Color(0.6, 1, 0.6); hb.add_child(st)
		var tx = Label.new(); tx.text = (str(d.get("ar", "")) + " / " + str(d.get("mo", ""))).substr(0, 50).replace("\n", " "); tx.custom_minimum_size = Vector2(300, 0); tx.size_flags_horizontal = Control.SIZE_EXPAND_FILL; tx.clip_text = true; hb.add_child(tx)
		for op in [["Swap translation / letters", "swap"], ["Confirm as is", "confirm"], ["Edit text", "edit"]]:
			var b = Button.new(); b.text = op[0]
			if op[1] == "edit": b.pressed.connect(func(): _edit_row(i))
			else: b.pressed.connect(func(): _row_op(i, op[1]))
			hb.add_child(b)
	var slides = {}
	for pr in pages[page]:
		var sr = data[pr.src].get("src", {})
		if typeof(sr) == TYPE_DICTIONARY: slides[str(sr.get("file", "")) + "|" + str(sr.get("slide", ""))] = true
	var h2 = Label.new(); h2.text = "Unplaced source text from these slides (hidden from the presentation until you show it)"; h2.modulate = Color("FFC000"); v.add_child(h2)
	for i in data.size():
		var d = data[i]
		if d.get("role", "") != "review": continue
		var sr = d.get("src", {})
		if typeof(sr) != TYPE_DICTIONARY or not slides.has(str(sr.get("file", "")) + "|" + str(sr.get("slide", ""))): continue
		var hb2 = HBoxContainer.new(); v.add_child(hb2)
		var t2 = Label.new(); t2.text = "slide %s [%s]  %s" % [str(int(sr.get("slide", 0))), str(d.get("why", "")).replace("unplaced:", ""), (str(d.get("ar", "")) + str(d.get("en", "")) + str(d.get("cop", ""))).substr(0, 60).replace("\n", " ")]; t2.custom_minimum_size = Vector2(700, 0); t2.size_flags_horizontal = Control.SIZE_EXPAND_FILL; t2.clip_text = true; hb2.add_child(t2)
		if str(d.get("ar", "")) + str(d.get("mo", "")) + str(d.get("cop", "")) != "":
			var sb = Button.new(); sb.text = "Show on presentation"; sb.pressed.connect(func(): _row_op(i, "show")); hb2.add_child(sb)
		else:
			var nl = Label.new(); nl.text = "(English only, not shown by the app)"; hb2.add_child(nl)
		var eb = Button.new(); eb.text = "Edit text"; eb.pressed.connect(func(): _edit_row(i)); hb2.add_child(eb)
func _edit_row(i):
	var d = data[i]
	var w = Window.new(); w.title = "Edit row"; w.position = Vector2i(140, 8)
	var scr = DisplayServer.screen_get_size(); w.size = Vector2i(mini(1000, scr.x - 160), mini(780, scr.y - 16)); w.close_requested.connect(func(): w.queue_free()); add_child(w)
	var esc = ScrollContainer.new(); esc.set_anchors_preset(Control.PRESET_FULL_RECT); w.add_child(esc)
	var v = VBoxContainer.new(); v.size_flags_horizontal = Control.SIZE_EXPAND_FILL; esc.add_child(v)
	var edits = {}
	var cop_te: TextEdit = null
	for pair in [["label", "Speaker label (only if it is in the deck)"], ["cop_u", "Coptic (Coptic letters, shown in the presentation)"], ["cop", "Coptic (legacy font text)"], ["mo", "Coptic in Arabic letters"], ["ar", "Arabic"]]:
		var l = Label.new(); l.text = pair[1]; v.add_child(l)
		var te = CopEdit.new() if pair[0] == "cop_u" else TextEdit.new()
		te.text = str(d.get(pair[0], "")); te.custom_minimum_size = Vector2(960, 56); te.size_flags_vertical = Control.SIZE_EXPAND_FILL; v.add_child(te); edits[pair[0]] = te
		if pair[0] == "cop_u":
			te.name = "CopU"; te.kbd_on = cop_kbd; cop_te = te
			var kf = fonts.get("cop") if fonts.get("cop") != null else load("res://fonts/NotoSansCoptic-Regular.ttf")
			if kf != null: te.add_theme_font_override("font", kf)
	# on-screen Coptic keyboard, same letter placement as the Gboard Coptic keyboard
	var kb_toggle = CheckButton.new(); kb_toggle.text = T("Coptic keyboard (type Coptic with the QWERTY keys)"); kb_toggle.button_pressed = cop_kbd
	kb_toggle.toggled.connect(func(on): cop_kbd = on; cop_te.kbd_on = on; _save_settings()); v.add_child(kb_toggle)
	var kf2 = fonts.get("cop") if fonts.get("cop") != null else load("res://fonts/NotoSansCoptic-Regular.ttf")
	var shift = {"on": false}
	var letter_btns = []
	for row in CopEdit.PANEL_ROWS:
		var hb = HBoxContainer.new(); hb.alignment = BoxContainer.ALIGNMENT_CENTER; v.add_child(hb)
		if row == CopEdit.PANEL_ROWS[2]:
			var sh = Button.new(); sh.text = T("Shift"); sh.toggle_mode = true; sh.custom_minimum_size = Vector2(76, 40)
			sh.toggled.connect(func(on): shift.on = on; for b in letter_btns: b.text = CopEdit.UPPER.get(b.get_meta("ch"), b.get_meta("ch")) if on else b.get_meta("ch")); hb.add_child(sh)
		for ch in row:
			var b = Button.new(); b.text = ch; b.set_meta("ch", ch); b.custom_minimum_size = Vector2(62, 40)
			if kf2 != null: b.add_theme_font_override("font", kf2)
			b.pressed.connect(func(): cop_te.insert_text_at_caret(CopEdit.UPPER.get(ch, ch) if shift.on else ch); cop_te.grab_focus())
			hb.add_child(b); letter_btns.append(b)
		if row == CopEdit.PANEL_ROWS[2]:
			var jk = Button.new(); jk.text = "\u25cc" + CopEdit.JINKIM; jk.tooltip_text = "jinkim"; jk.custom_minimum_size = Vector2(62, 40)
			if kf2 != null: jk.add_theme_font_override("font", kf2)
			jk.pressed.connect(func(): cop_te.insert_text_at_caret(CopEdit.JINKIM); cop_te.grab_focus()); hb.add_child(jk)
			var bs = Button.new(); bs.text = T("Backspace"); bs.custom_minimum_size = Vector2(96, 40)
			bs.pressed.connect(func(): cop_te.backspace(); cop_te.grab_focus()); hb.add_child(bs)
	var hb4 = HBoxContainer.new(); hb4.alignment = BoxContainer.ALIGNMENT_CENTER; v.add_child(hb4)
	var sp = Button.new(); sp.text = T("Space"); sp.custom_minimum_size = Vector2(320, 40)
	sp.pressed.connect(func(): cop_te.insert_text_at_caret(" "); cop_te.grab_focus()); hb4.add_child(sp)
	var ok = Button.new(); ok.text = "Save"; ok.pressed.connect(func():
		for k in edits: d[k] = edits[k].text
		d["cop_src"] = d.get("cop", ""); _cop_apply(d)
		d["conf"] = "ok"; _save_row(d); w.queue_free(); _repaginate(); _review_refresh()); v.add_child(ok)
	var hb5 = HBoxContainer.new(); hb5.alignment = BoxContainer.ALIGNMENT_CENTER; v.add_child(hb5)
	var rv = Button.new(); rv.text = T("Revert row"); rv.tooltip_text = "Back to the pack text; drops this row's edits"
	rv.pressed.connect(func(): _row_revert(d); w.queue_free(); _repaginate(); _review_refresh()); hb5.add_child(rv)
	var dl = Button.new(); dl.text = T("Delete row"); dl.tooltip_text = "Hidden from the presentation; the pack file is never changed"
	dl.pressed.connect(func(): d["_del"] = true; _save_row(d); w.queue_free(); _repaginate(); _review_refresh()); hb5.add_child(dl)
	var aa = Button.new(); aa.text = T("Add row above")
	aa.pressed.connect(func(): var ni = _row_add(i, false); w.queue_free(); _repaginate(); _review_refresh(); _edit_row(ni)); hb5.add_child(aa)
	var ab = Button.new(); ab.text = T("Add row below")
	ab.pressed.connect(func(): var ni = _row_add(i, true); w.queue_free(); _repaginate(); _review_refresh(); _edit_row(ni)); hb5.add_child(ab)
	var mu = Button.new(); mu.text = T("Move up")
	mu.pressed.connect(func(): var ni = _row_move(i, -1); w.queue_free(); _repaginate(); _review_refresh(); _edit_row(ni)); hb5.add_child(mu)
	var md = Button.new(); md.text = T("Move down")
	md.pressed.connect(func(): var ni = _row_move(i, 1); w.queue_free(); _repaginate(); _review_refresh(); _edit_row(ni)); hb5.add_child(md)
func _open_review():
	if review_win != null and is_instance_valid(review_win): review_win.queue_free()
	review_win = Window.new(); review_win.title = "Review rows"; review_win.size = Vector2i(1120, 360); review_win.position = Vector2i(40, 340)
	review_win.close_requested.connect(func(): review_win.queue_free()); add_child(review_win); _review_refresh()
var keys = {}
var lang = "en"   # interface language: en | ar (more can be added)
const STR_AR = {'Settings (saved automatically)': 'الإعدادات (تُحفظ تلقائيًا)', 'Arabic text size': 'حجم النص العربي', 'Coptic (Arabic letters) text size': 'حجم القبطي بالحروف العربية', 'Coptic text size': 'حجم النص القبطي', 'Width of the letters column': 'عرض عمود الحروف', 'Line spacing': 'تباعد الأسطر', 'Divide each row automatically': 'تقسيم كل سطر تلقائيًا', 'Same divider and label position for all rows of a slide': 'نفس الفاصل وموضع العنوان لكل سطور الشريحة', 'Show speaker labels': 'إظهار أسماء المتكلمين', 'Show Arabic': 'إظهار العربية', 'Show Coptic in Arabic letters': 'إظهار القبطي بالحروف العربية', 'Show Coptic': 'إظهار القبطي', 'Reset all saved row dividers': 'إعادة ضبط كل الفواصل المحفوظة', 'Keyboard shortcuts (click a key name to change it, then press the new key)': 'اختصارات لوحة المفاتيح (اضغط على اسم المفتاح ثم اضغط المفتاح الجديد)', 'Reset shortcuts to defaults': 'إعادة الاختصارات إلى الافتراضي', 'Mouse: left click on the page = next, wheel down = next, wheel up = previous': 'الفأرة: ضغطة يسار = التالي، عجلة لأسفل = التالي، عجلة لأعلى = السابق', 'Phrases that are never split across lines (one per line)': 'عبارات لا تُقسم بين سطرين (عبارة في كل سطر)', 'Save phrases': 'حفظ العبارات', 'Reset to defaults': 'إعادة الكل إلى الافتراضي', 'Interface language': 'لغة الواجهة', 'Next page': 'الصفحة التالية', 'Previous page': 'الصفحة السابقة', 'Open a prayer pack': 'فتح حزمة صلوات', 'Service (date and files)': 'الخدمة (التاريخ والملفات)', 'Paste prayer text': 'لصق نص صلاة', 'Edit mode': 'وضع التحرير', 'Settings': 'الإعدادات', 'Full screen': 'ملء الشاشة', 'Press a key...': 'اضغط مفتاحًا...', '(none)': '(لا شيء)', 'Shortcut change cancelled.': 'أُلغي تغيير الاختصار.', 'Shortcuts reset to defaults.': 'أُعيدت الاختصارات إلى الافتراضي.', 'Arabic': 'العربية', 'Coptic (Arabic letters)': 'القبطي بالحروف العربية', 'Coptic': 'القبطي', 'Open': 'فتح', 'Library': 'المكتبة', 'Paste': 'لصق', 'Review': 'المراجعة', 'Coptic font: loaded': 'الخط القبطي: محمّل', 'Coptic font: not loaded. The Coptic line stays hidden until a legacy Coptic font (for example CS New Athanasius) is installed on this computer.': 'الخط القبطي غير محمّل. يبقى السطر القبطي مخفيًا حتى يُثبَّت خط قبطي قديم (مثل CS New Athanasius) على هذا الجهاز.', 'English': 'الإنجليزية', 'Coptic keyboard (type Coptic with the QWERTY keys)': 'لوحة مفاتيح قبطية (اكتب القبطي بمفاتيح QWERTY)', 'Shift': 'أحرف كبيرة', 'Backspace': 'مسح', 'Space': 'مسافة', 'Revert row': 'استرجاع السطر', 'Delete row': 'حذف السطر', 'Add row above': 'إضافة سطر أعلى', 'Add row below': 'إضافة سطر أسفل', 'Move up': 'تحريك لأعلى', 'Move down': 'تحريك لأسفل', 'Export profile': 'تصدير الملف الشخصي', 'Import profile': 'استيراد ملف شخصي', 'Not a profile file': 'الملف ليس ملفًا شخصيًا صالحًا', 'Needs review: %d saved edit(s) whose row is not in this pack anymore': 'يحتاج مراجعة: %d تعديلًا محفوظًا لأسطر لم تعد موجودة في هذه الحزمة', 'This pack changed since the profile was saved (fingerprint mismatch). Edits were applied by row key; check the flagged rows.': 'تغيّرت هذه الحزمة منذ حفظ الملف الشخصي. طُبقت التعديلات بمفاتيح الأسطر؛ راجع الأسطر المعلَّمة.'}
func T(k):
	if lang == "ar" and STR_AR.has(k): return STR_AR[k]
	return k
var capture_action = ""
var key_msg = ""
const KEY_ACTIONS = ["next", "prev", "open", "service", "paste", "edit", "settings", "fullscreen"]
const ACTION_NAMES_RAW = {"next": "Next page", "prev": "Previous page", "open": "Open a prayer pack", "service": "Service (date and files)", "paste": "Paste prayer text", "edit": "Edit mode", "settings": "Settings", "fullscreen": "Full screen"}
func _action_name(a): return T(str(ACTION_NAMES_RAW.get(a, a)))
func _key_defaults():
	# PowerPoint-style navigation, with the arrows the way they work on an Arabic (right-to-left) deck:
	# the left arrow advances and the right arrow goes back.
	return {"next": [KEY_DOWN, KEY_LEFT, KEY_PAGEDOWN, KEY_SPACE, KEY_ENTER],
		"prev": [KEY_UP, KEY_RIGHT, KEY_PAGEUP, KEY_BACKSPACE],
		"open": [KEY_O], "service": [KEY_L], "paste": [KEY_P],
		"edit": [KEY_E], "settings": [KEY_S], "fullscreen": [KEY_F]}
func _first_key(a):
	var l = keys.get(a, [])
	return int(l[0]) if l.size() > 0 else 0
func _keymap():
	var m = {}
	for a in keys:
		for k in keys[a]: m[int(k)] = a
	return m
func _key_name(code):
	var s = OS.get_keycode_string(int(code))
	return s if s != "" else str(code)
func _keys_text(a):
	var out = []
	for k in keys.get(a, []): out.append(_key_name(k))
	return " / ".join(out) if out.size() > 0 else T("(none)")
func _assign_key(action, code):
	for a in keys:
		if a != action and keys[a].has(code):
			keys[a].erase(code)
			key_msg = "%s was removed from \"%s\"." % [_key_name(code), _action_name(a)]
	if not keys.has(action): keys[action] = []
	if not keys[action].has(code): keys[action].append(code)
	_save_settings()
func _op_windows_open():
	for c in get_children():
		if c is Window and c.visible: return true
	return false

func _input(e):
	# Child operator windows own their typing; shortcuts must not fire while editing.
	if get_viewport().gui_get_focus_owner() is TextEdit or get_viewport().gui_get_focus_owner() is LineEdit: return
	if capture_action != "" and e is InputEventKey and e.pressed:
		var kc = e.keycode
		if kc == KEY_ESCAPE:
			capture_action = ""; key_msg = T("Shortcut change cancelled."); _open_settings(); return
		_assign_key(capture_action, kc); capture_action = ""; _open_settings(); return
	if e is InputEventKey and e.pressed:
		if e.keycode == KEY_F11:
			get_window().mode = Window.MODE_WINDOWED if get_window().mode == Window.MODE_FULLSCREEN else Window.MODE_FULLSCREEN
			return
		if e.keycode == KEY_ESCAPE and get_window().mode == Window.MODE_FULLSCREEN:
			get_window().mode = Window.MODE_WINDOWED; return
		var act = _keymap().get(int(e.keycode), "")
		if act == "next": _go(1)
		elif act == "prev": _go(-1)
		elif act == "open": _open_dialog()
		elif act == "service": _open_service()
		elif act == "paste": _open_paste()
		elif act == "settings" and not e.ctrl_pressed: _open_settings()
		elif act == "fullscreen" and not e.ctrl_pressed:
			get_window().mode = Window.MODE_WINDOWED if get_window().mode == Window.MODE_FULLSCREEN else Window.MODE_FULLSCREEN
		elif act == "edit" and not e.ctrl_pressed:
			edit_mode = not edit_mode; _repaginate()
			if edit_mode: _open_review()
			elif review_win != null and is_instance_valid(review_win): review_win.queue_free()
	if e is InputEventMouseButton and e.pressed:
		if e.button_index == MOUSE_BUTTON_WHEEL_DOWN: _go(1)
		elif e.button_index == MOUSE_BUTTON_WHEEL_UP: _go(-1)
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		if e.pressed:
			var hit = _div_hit(e.position)
			if hit != null:
				if e.double_click:   # double-click on a divider: that row goes back to the automatic divider
					rowratio.erase(hit.key); _save_dividers(); _repaginate(); drag_key = ""
				else:
					drag_key = hit.key; drag_x0 = e.position.x; drag_r0 = hit.ratio; drag_f = hit.f
			elif not edit_mode and not _op_windows_open():
				var j = _jump_hit(e.position)
				if j != null: _jump_click(j)
				else: _go(1)   # a plain left click on the page moves to the next page, as PowerPoint does
		elif drag_key != "":
			drag_key = ""; _save_dividers(); _repaginate()
	if e is InputEventMouseMotion:
		if drag_key != "":
			rowratio[drag_key] = clamp(drag_r0 + (e.position.x - drag_x0) / (drag_f * _colw_total()), 0.2, 0.8)
			_render()
		else:
			Input.set_default_cursor_shape(Input.CURSOR_HSPLIT if _div_hit(e.position) != null else (Input.CURSOR_POINTING_HAND if _jump_hit(e.position) != null else Input.CURSOR_ARROW))

func _go(d):
	if pages.is_empty(): return
	page = clamp(page + d, 0, pages.size() - 1); _render()
func _repaginate():
	_save_settings()
	_ar_cache = {}; _doc_ratio = -1.0
	var firstrow = pages[page][0].src if pages.size() > 0 and pages[page].size() > 0 else 0
	_paginate()
	page = 0
	for i in pages.size():
		if pages[i].size() > 0 and pages[i][0].src >= firstrow: page = i; break
		page = i
	_render()
func _colw_total(): return size.x - 2 * MARGIN - 2 * GAP - 3.0
var manual = {}
func _load_dividers():
	rowratio = {}
	if "--nosettings" in args or not FileAccess.file_exists("user://dividers.json"): return
	var v = JSON.parse_string(FileAccess.get_file_as_string("user://dividers.json"))
	if typeof(v) == TYPE_DICTIONARY: rowratio = v
func _save_dividers():
	if "--nosettings" in args: return
	var f = FileAccess.open("user://dividers.json", FileAccess.WRITE)
	if f != null: f.store_string(JSON.stringify(rowratio))
func _div_hit(pos):
	for d in _divs:
		if is_instance_valid(d.sep) and d.sep.is_inside_tree():
			var rc = d.sep.get_global_rect()
			if abs(pos.x - (rc.position.x + rc.size.x * 0.5)) < 18.0 and pos.y >= rc.position.y - 4.0 and pos.y <= rc.end.y + 4.0: return d
	return null
func _jump_hit(pos):
	for j in _jumps:
		if is_instance_valid(j.node) and j.node.is_inside_tree() and j.node.get_global_rect().grow(4.0).has_point(pos): return j
	return null
func _page_of_slide(file, n):   # first page that shows a row from this source slide
	var best = -1
	for i in data.size():
		var sr = data[i].get("src", {})
		if typeof(sr) == TYPE_DICTIONARY and str(sr.get("file", "")) == file and int(sr.get("slide", -1)) == n and data[i].get("role", "") != "review":
			best = i; break
	if best < 0: return -1
	for p in pages.size():
		for pr in pages[p]:
			if pr.src == best: return p
	# the row exists but is not on any page (empty text): take the page of the nearest shown row before it
	for p in range(pages.size() - 1, -1, -1):
		for pr in pages[p]:
			if pr.src < best: return p
	return -1
func _jump_to(file, n):
	var p = _page_of_slide(file, n)
	if p >= 0: page = p; _render()
func _jump_click(j):
	var tg = j["jumps"]
	if tg.size() == 1: _jump_to(j["file"], int(tg[0])); return
	var pm = PopupMenu.new()
	for n in tg:   # label each target with the first text of its slide
		var lbl = T("Slide") + " " + str(n)
		for d in data:
			var sr = d.get("src", {})
			if typeof(sr) == TYPE_DICTIONARY and str(sr.get("file", "")) == j["file"] and int(sr.get("slide", -1)) == int(n):
				var t2 = str(d.get("ar", "")).strip_edges().substr(0, 40)
				if t2 != "": lbl = t2
				break
		pm.add_item(lbl, int(n))
	pm.id_pressed.connect(func(id): _jump_to(j["file"], id); pm.queue_free())
	add_child(pm); pm.popup(Rect2(get_viewport().get_mouse_position(), Vector2(1, 1)))
var auto_split = true
var align_slide = true   # rows of one slide share a divider and one label position; off = every row decides alone
var _fast_tokens = {}
func _cnt_fast(text, w, key):
	var ck = key + "|" + str(_fs(key)) + "|" + text
	if not _fast_tokens.has(ck):
		var pars = []
		for p in text.split("\n", false):
			var widths = []
			for t in _toks(p): widths.append(_wsz(t, key))
			pars.append(widths)
		_fast_tokens[ck] = pars
	var sp = _wsz(" ", key); var n = 0
	for widths in _fast_tokens[ck]:
		var lines = 1; var cur = 0.0
		for tw in widths:
			if cur > 0.0 and cur + sp + tw > w: lines += 1; cur = tw
			else: cur = tw if cur == 0.0 else cur + sp + tw
		n += lines
	return max(1, n)
var _ar_cache = {}
var _grp = {}
var _grp_sig = -1
func _grp_rows(r):   # rows of the same source slide share one divider, as the deck's own tables do
	var s = r.get("gsrc", r.get("src", null))
	if typeof(s) != TYPE_DICTIONARY: return [r]
	if _grp_sig != data.size(): 
		_grp = {}; _grp_sig = data.size(); _ar_cache = {}
		for q in data:
			var qs = q.get("src", null)
			if typeof(qs) == TYPE_DICTIONARY:
				var g = str(qs.get("file", "")) + "|" + str(qs.get("slide", ""))
				if not _grp.has(g): _grp[g] = []
				_grp[g].append(q)
	var rows = _grp.get(str(s.get("file", "")) + "|" + str(s.get("slide", "")), [r])
	return rows if rows.size() > 0 else [r]
func _auto_ratio(r):
	# One divider for the whole document: columns line up from page to page, not only inside one source slide.
	if align_slide: return _doc_auto()
	var ck = str([(str(r.get("mo", "")) + "\u0001" + str(r.get("ar", ""))).hash(), r.get("mo", "") != "" and r.get("ar", "") != "", show["mo"], show["ar"], ratio, _colw_total(), pts["ar"], pts["mo"]])
	if _ar_cache.has(ck): return _ar_cache[ck]
	var v = _auto_ratio_raw(r, [r]); _ar_cache[ck] = v; return v

var _doc_ratio = -1.0
var _doc_sig = ""
func _doc_auto():
	var sig = str([data.size(), ratio, _colw_total(), pts["ar"], pts["mo"], show["mo"], show["ar"], keep_phrases.size()])
	if _doc_ratio >= 0.0 and _doc_sig == sig: return _doc_ratio
	var step = max(1, int(data.size() / 240))
	var sample = []
	for i in range(0, data.size(), step):
		var q = data[i]
		if q.get("role", "") == "review": continue
		if str(q.get("mo", "")) == "" or str(q.get("ar", "")) == "": continue
		sample.append(q)
	_doc_ratio = _auto_ratio_raw(sample[0], sample) if sample.size() > 0 else ratio
	_doc_sig = sig
	return _doc_ratio
func _auto_ratio_raw(r, g):
	if not (show["mo"] and show["ar"]) or r.get("mo", "") == "" or r.get("ar", "") == "": return ratio
	var tot = _colw_total()
	var best = ratio; var bs = [1e9, 1e9, 1e9]
	for i in range(25, 76):
		var rt = i / 100.0
		var d = 0; var mx = 0
		for q in g:
			if str(q.get("mo", "")) == "" or str(q.get("ar", "")) == "" or q.get("role", "") == "review": continue
			var a = _cnt_fast(q.mo, tot * rt - 14.0, "mo"); var b = _cnt_fast(q.ar, tot * (1.0 - rt) - 14.0, "ar")
			d += abs(a - b); mx += max(a, b)
		var sc = [d, mx, abs(rt - ratio)]
		if sc[0] < bs[0] or (sc[0] == bs[0] and (sc[1] < bs[1] or (sc[1] == bs[1] and sc[2] < bs[2]))): bs = sc; best = rt
	return best
func _r_ratio(r):
	var rk = _key(r)
	if rowratio.has(rk): return clamp(float(rowratio[rk]), 0.2, 0.8)
	return _auto_ratio(r) if auto_split else ratio
func _wd_r(r):
	var tot = _colw_total(); var rt = _r_ratio(r)
	if show["mo"] and show["ar"] and r.get("mo", "") != "" and r.get("ar", "") != "": return {"mo": tot * rt, "ar": tot * (1.0 - rt)}
	return {"mo": tot, "ar": tot}
func _widths():
	var tot = _colw_total()
	if show["mo"] and show["ar"]: return {"mo": tot * ratio, "ar": tot * (1.0 - ratio)}
	return {"mo": tot, "ar": tot}

# ---------- measuring ----------
var _meas_cache = {}
func _meas(text, key, w, rtl):
	var ck = key + "|" + str(w) + "|" + str(rtl) + "|" + str(_fs(key)) + "|" + text
	if _meas_cache.has(ck): return _meas_cache[ck]
	var v = _meas_raw(text, key, w, rtl); _meas_cache[ck] = v; return v
func _meas_raw(text, key, w, rtl):
	return _meas_raw2(text, key, w, rtl)
func _meas_raw2(text, key, w, rtl):
	var p = TextParagraph.new(); p.width = w
	p.direction = TextServer.DIRECTION_RTL if rtl else TextServer.DIRECTION_LTR
	p.alignment = HORIZONTAL_ALIGNMENT_CENTER
	p.add_string(text, fonts[key], int(_fs(key)), "ar" if rtl else "cop")
	return p.get_size().y - 12.0 * p.get_line_count()
# Points to pixels: the design page is 720 px tall, a 1080p screen is the reference, 1 pt = 4/3 px.
func _fs(key): return float(pts[key]) * (size.y / 1080.0) * (4.0 / 3.0)
const PT_STEPS = [8, 9, 10, 11, 12, 14, 16, 18, 20, 24, 28, 32, 36, 40, 44, 48, 54, 60, 66, 72, 80, 88, 96, 104, 120, 140, 160]
func _step_pt(key, dir):
	var cur = int(pts[key]); var nx = cur
	if dir > 0:
		for v in PT_STEPS:
			if v > cur: nx = v; break
		if nx == cur: nx = cur + 10
	else:
		for i in range(PT_STEPS.size() - 1, -1, -1):
			if PT_STEPS[i] < cur: nx = PT_STEPS[i]; break
		if nx == cur: nx = max(8, cur - 10)
	pts[key] = nx; _repaginate(); _build_bar()
var _rh_cache = {}
func _row_h(r, wd):
	var ck = str([r.get("ar", ""), r.get("mo", ""), r.get("cop", ""), r.get("label", ""), r.role, r.get("lp", ""), r.get("ad", false), wd["mo"], wd["ar"], edit_mode])
	if _rh_cache.has(ck): return _rh_cache[ck]
	var h = _row_h_raw(r, wd); _rh_cache[ck] = h; return h
func _row_h_raw(r, wd):
	var h = 0.0
	var lp = _lpos(r, wd)
	if lp == "above": h += _meas(r.label, "ar", size.x - 2 * MARGIN, true) * 0.95 + 14
	if lp == "side": wd = _side_widths(wd)
	elif r.get("ad", false): wd = _aligned_widths(wd)
	if r.role == "title": return _meas(r.ar, "ar", size.x - 2 * MARGIN, true) + 28
	if r.get("hymn", false): return _meas(r.ar, "ar", size.x - 2 * MARGIN, true) + 26
	if r.get("rub", false): return _meas(r.ar, "ar", size.x - 2 * MARGIN, true) + 18
	if _cop_shown(r): h += _meas(r.cop, "cop", size.x - 2 * MARGIN, false) + 8
	return h + _nlines(r, wd) * _pitch() + 8
const CS_FAMILY = ["cs new athanasius", "cs avva shenouda", "cs copt", "cs coptic manuscript", "cs copto manuscript", "cs koptos manuscript", "cs pishoi"]
func _cop_row_ok(r):
	var fl = r.get("cop_fonts", [])
	if fl.size() == 0: return true   # the deck gave no font name: nothing to compare
	for f in fl:
		if CS_FAMILY.has(str(f).strip_edges().to_lower()): return true
	return false   # source used another legacy Coptic font: its letters would print as the wrong characters in a CS font
func _cop_shown(r):
	if not (cop_ok and show["cop"] and r.cop != ""): return false
	return edit_mode or _cop_row_ok(r)   # unsafe rows are hidden in the presentation and visible (with the amber marker) when editing
func _chunks(txt, n):
	var words = txt.split(" ", false); var out = []; var per = ceil(float(words.size()) / n)
	for i in n: out.append(" ".join(words.slice(i * per, min((i + 1) * per, words.size()))))
	return out
var max_fill = 0.0
var max_page = 0
var _pg_i = 0
var _pg_cur = []
var _pg_used = 0.0
var _pg_pending = false
func _paginate():
	_rh_cache = {}; _meas_cache = {}; _cnt_cache = {}
	pages = []; _pg_i = 0; _pg_cur = []; _pg_used = 0.0; max_fill = 0.0; max_page = 0
	_pg_pending = true
	_paginate_step(data.size() if "--verify" in args or "--page" in args or "--svcquit" in args else 8)
func _paginate_step(count):
	var wd = _widths(); var avail = size.y - 2 * MARGIN - 24 - FOOTER
	var cur = _pg_cur; var used = _pg_used
	var stop = min(data.size(), _pg_i + count)
	var started = Time.get_ticks_msec()
	for i in range(_pg_i, stop):
		if i > _pg_i and count < data.size() and Time.get_ticks_msec() - started > 25:
			stop = i; break
		if data[i].get("role", "") == "review": continue   # unplaced source text lives in the review panel only
		if data[i].get("_del", false): continue   # deleted by the user's profile overlay
		var r = data[i].duplicate(); r["gsrc"] = data[i].get("src", null); r["src"] = i
		wd = _wd_r(r)
		var h = _row_h(r, wd)
		var parts = [r]
		if h > avail:
			var n = max(2, int(ceil(h / avail)))
			while n < 60:
				var cs = {"cop": _chunks(r.cop, n), "mo": _chunks(r.mo, n), "ar": _chunks(r.ar, n)}
				var ok = true; parts = []
				for k in n:
					var pr = r.duplicate(); pr.cop = cs.cop[k]; pr.mo = cs.mo[k]; pr.ar = cs.ar[k]
					if _row_h(pr, wd) > avail: ok = false
					parts.append(pr)
				if ok: break
				n += 1
		for pr0 in parts:
			var pr = pr0
			if label_mode == "auto" and align_slide and pr.get("label", "") != "" and pr.role != "title" and pr.get("lp", "") == "":
				var cur_side = false
				for q in cur:
					if q.get("lp", "") == "side": cur_side = true
				if cur_side and _label_w(pr.label) <= _colw_total() * SIDE_FRAC - 6.0:
					pr = pr0.duplicate(); pr["lp"] = "side"   # keep one label position per page so the dividers line up
			var ph = _row_h(pr, wd) + 6
			if used + ph > avail and cur.size() > 0:
				# fallback before a new page: put the labels beside the text (no extra line) if everything then fits
				var cand = cur.duplicate(); cand.append(pr); var tot2 = 0.0; var c2 = []
				if label_mode == "auto" and align_slide:
					# one label position for the whole page keeps every row's divider on the same line: try all beside first
					var all_ok = true; var tot3 = 0.0; var c3 = []
					for q in cand:
						var q3 = q.duplicate()
						if q3.get("label", "") != "" and q3.role != "title":
							if _label_w(q3.label) <= _colw_total() * SIDE_FRAC - 6.0: q3["lp"] = "side"
							else: all_ok = false
						elif q3.role != "title" and q3.get("mo", "") != "" and q3.get("ar", "") != "":
							q3["ad"] = true   # no label of its own: still keep this row's divider on the page line
						tot3 += _row_h(q3, _wd_r(q3)) + 6; c3.append(q3)
					if all_ok and tot3 <= avail:
						cur = c3; used = tot3; if used / avail > max_fill: max_fill = used / avail; max_page = pages.size()
						continue
				for q in cand:
					var q2 = q.duplicate()
					if label_mode == "auto" and q2.get("label", "") != "" and q2.role != "title":
						var wq = _wd_r(q2)
						if _nlines(q2, _side_widths(wq)) <= _nlines(q2, wq) and _label_w(q2.label) <= _colw_total() * SIDE_FRAC - 6.0: q2["lp"] = "side"
						elif _inline_ok(q2, wq): q2["lp"] = "inline"
						else: q2["lp"] = "above"
					tot2 += _row_h(q2, _wd_r(q2)) + 6; c2.append(q2)
				var has_side = false
				for q2 in c2:
					if q2.get("lp", "") == "side": has_side = true
				if has_side and align_slide:
					tot2 = 0.0
					for q2 in c2:
						if q2.get("lp", "") != "side" and q2.role != "title" and q2.get("mo", "") != "" and q2.get("ar", "") != "": q2["ad"] = true
						tot2 += _row_h(q2, _wd_r(q2)) + 6
				if label_mode == "auto" and tot2 <= avail:
					cur = c2; used = tot2; if used / avail > max_fill: max_fill = used / avail; max_page = pages.size()
					continue
				pages.append(_page_fix(cur)); cur = []; used = 0.0
			cur.append(pr); used += ph
			if used / avail > max_fill: max_fill = used / avail; max_page = pages.size()
	_pg_i = stop; _pg_cur = cur; _pg_used = used
	if stop >= data.size():
		if cur.size() > 0: pages.append(_page_fix(cur))
		_pg_cur = []; _pg_pending = false

# Every row on a page that puts labels beside the text keeps its divider on the same vertical line,
# including rows that have no label of their own.
func _page_fix(cur):
	if not align_slide: return cur
	var ps = false
	for q in cur:
		if q.get("lp", "") == "side": ps = true
	if not ps: return cur
	for q in cur:
		if q.get("lp", "") != "side" and q.role != "title" and q.get("mo", "") != "" and q.get("ar", "") != "":
			q["lp"] = "side"; q["nolabel"] = true   # same column widths and the same empty label slot, so the divider lands on the page line
	return cur

# ---------- drawing ----------
func _mk(text, key, w, color):
	var l = Label.new(); l.text = text; l.add_theme_font_override("font", fonts[key]); l.add_theme_font_size_override("font_size", int(_fs(key)))
	l.add_theme_constant_override("line_spacing", -28 if key != "cop" else -int(max(4.0, _fs("cop") * 0.25)))
	l.add_theme_color_override("font_color", color); l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; l.custom_minimum_size.x = w; l.size.x = w
	l.language = "cop" if key == "cop" else "ar"
	l.text_direction = Control.TEXT_DIRECTION_LTR if key == "cop" else Control.TEXT_DIRECTION_RTL
	return l
func _render():
	for c in content.get_children(): c.queue_free()
	if pages.size() == 0: return
	page = clamp(page, 0, pages.size() - 1)
	var wd = _widths(); var v = VBoxContainer.new(); v.add_theme_constant_override("separation", 6)
	v.position = Vector2(MARGIN, MARGIN + 20); v.size = Vector2(size.x - 2 * MARGIN, size.y - 2 * MARGIN - 30 - FOOTER); v.alignment = BoxContainer.ALIGNMENT_CENTER
	content.add_child(v)
	_divs = []; _jumps = []
	for r in pages[page]:
		var col = _rcol(r)
		wd = _wd_r(r)
		if r.role == "title":
			# Same treatment as the source deck: plain centered heading text with a rule under it, no filled banner.
			var tv = VBoxContainer.new(); tv.add_theme_constant_override("separation", 2); tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			var tl2 = _mk(r.ar, "ar", size.x - 2 * MARGIN, AMBER); tv.add_child(tl2)
			var ul2 = ColorRect.new(); ul2.color = AMBER; ul2.custom_minimum_size = Vector2(max(40.0, _tw(r.ar, "ar", _fs("ar"))), 3); ul2.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			tv.add_child(ul2); v.add_child(tv); continue
		if r.get("rub", false):
			# Deck rubric line: plain centered heading with a rule under it.
			var rvb = VBoxContainer.new(); rvb.add_theme_constant_override("separation", 2); rvb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			var rl = _mk(r.ar, "ar", size.x - 2 * MARGIN, Color.WHITE); rvb.add_child(rl)
			var rul = ColorRect.new(); rul.color = Color.WHITE; rul.custom_minimum_size = Vector2(max(40.0, _tw(r.ar, "ar", _fs("ar"))), 2); rul.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			rvb.add_child(rul); v.add_child(rvb); continue
		if r.get("hymn", false):
			# Deck hymn-name box: "لحن" in amber, the name in white, inside a thin border.
			var pc2 = PanelContainer.new(); var sb2 = StyleBoxFlat.new(); sb2.bg_color = Color(0, 0, 0, 0)
			sb2.border_color = AMBER; sb2.set_border_width_all(2); sb2.set_corner_radius_all(4); sb2.content_margin_left = 18; sb2.content_margin_right = 18
			sb2.content_margin_top = 6; sb2.content_margin_bottom = 6
			pc2.add_theme_stylebox_override("panel", sb2); pc2.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			var hb2 = HBoxContainer.new(); hb2.add_theme_constant_override("separation", 10)
			var txt2 = str(r.ar).strip_edges(); var rest = txt2.substr(3).strip_edges()
			var hl = _mk("لحن", "ar", 0.0, AMBER); hl.autowrap_mode = TextServer.AUTOWRAP_OFF; hl.custom_minimum_size.x = _tw("لحن", "ar", _fs("ar")) + 8; hl.size_flags_vertical = Control.SIZE_SHRINK_BEGIN; hb2.add_child(hl)
			if rest != "":
				var avail_hb = size.x - 2 * MARGIN - hl.custom_minimum_size.x - 46   # page width minus prefix, border padding, separation
				var rl2 = _mk(rest, "ar", 0.0, Color.WHITE)
				if _tw(rest, "ar", _fs("ar")) + 8 > avail_hb:
					# long name: box fills the page width and the text wraps inside it
					rl2.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
					rl2.custom_minimum_size.x = avail_hb
					rl2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
					pc2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				else:
					rl2.autowrap_mode = TextServer.AUTOWRAP_OFF; rl2.custom_minimum_size.x = _tw(rest, "ar", _fs("ar")) + 8
				hb2.add_child(rl2)
			pc2.add_child(hb2); v.add_child(pc2)
			if r.has("jumps") and r["jumps"].size() > 0:
				pc2.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
				_jumps.append({"node": pc2, "jumps": r["jumps"], "file": str(r.get("gsrc", {}).get("file", ""))})
			continue
		var rv = VBoxContainer.new(); rv.add_theme_constant_override("separation", 0)
		if edit_mode and r.get("conf", "ok") == "check":   # operator-only marker, zero layout size
			var mk = Control.new(); var bar2 = ColorRect.new(); bar2.color = Color("FFC000"); bar2.position = Vector2(-4, 4); bar2.size = Vector2(6, 46); mk.add_child(bar2); rv.add_child(mk)
		var lp = _lpos(r, wd)
		var side = lp == "side"
		var wdr = wd
		if side: wdr = _side_widths(wd)
		elif r.get("ad", false): wdr = _aligned_widths(wd)
		if lp == "above": rv.add_child(_label(r.label, col, size.x - 2 * MARGIN))
		if _cop_shown(r): rv.add_child(_mk(r.cop, "cop", size.x - 2 * MARGIN, col))
		var hb = HBoxContainer.new(); hb.add_theme_constant_override("separation", int(GAP)); hb.alignment = BoxContainer.ALIGNMENT_CENTER
		if show["mo"] and r.mo != "": hb.add_child(_col(r.mo, "mo", wdr["mo"], col, _nlines(r, wdr)))
		if show["mo"] and show["ar"] and r.mo != "" and r.ar != "":
			var sep = ColorRect.new(); sep.color = col; sep.custom_minimum_size = Vector2(3, 20); hb.add_child(sep)
			_divs.append({"key": _key(r), "sep": sep, "ratio": _r_ratio(r), "f": (((_colw_total() * (1.0 - SIDE_FRAC) - 4.0 * GAP) / _colw_total()) if (lp == "side" or r.get("ad", false)) else 1.0)})
		if show["ar"] and r.ar != "":
			var cc = _col(r.ar, "ar", wdr["ar"], col, _nlines(r, wdr))
			if lp == "inline":
				var lw = _label_w(r.label); cc.firstinset = lw + 14.0
				var lb = _label(r.label, col, lw); lb.position = Vector2(wdr["ar"] - lw - 6.0, 0); cc.add_child(lb)
			hb.add_child(cc)
		if side: hb.add_child(_label(r.label, col, _colw_total() * SIDE_FRAC))
		rv.add_child(hb); v.add_child(rv)
	handle.visible = false
	lbl_page.text = "%d / %d%s" % [page + 1, pages.size(), "+" if _pg_pending else ""]; lbl_page.position = Vector2(size.x - 130, size.y - 34)

func _tw(text, key, fs):
	var tl = TextLine.new(); tl.direction = TextServer.DIRECTION_RTL if key != "cop" else TextServer.DIRECTION_LTR
	tl.add_string(text, fonts[key], int(fs), "ar" if key != "cop" else "cop"); return tl.get_size().x
func _label_w(text): return _tw(text, "ar", _fs("ar") * 0.95)
func _inline_ok(r, wd):
	if r.get("ar", "") == "" or not show["ar"]: return false
	var ls = _para_lines(r.ar, _nlines(r, wd), wd["ar"], "ar")
	return _wsz(ls[0], "ar") + _label_w(r.label) + 20.0 <= wd["ar"] - 14.0
func _label(text, col, w):
	var fs = int(_fs("ar") * 0.95)
	var box = VBoxContainer.new(); box.add_theme_constant_override("separation", 0); box.custom_minimum_size.x = w
	var l = Label.new(); l.text = text; l.add_theme_font_override("font", fonts["ar"]); l.add_theme_font_size_override("font_size", fs)
	l.add_theme_constant_override("line_spacing", -28)
	l.add_theme_color_override("font_color", col); l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; l.text_direction = Control.TEXT_DIRECTION_RTL; l.language = "ar"
	box.add_child(l)
	var tw = _tw(text, "ar", fs)
	var ul = ColorRect.new(); ul.color = col; ul.custom_minimum_size = Vector2(tw, 4); ul.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	box.add_child(ul)
	box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return box

func _side_widths(wd):
	var tot = _colw_total(); var f = (tot * (1.0 - SIDE_FRAC) - 4.0 * GAP) / tot   # leaves room for the label box and the row gaps
	return {"mo": wd["mo"] * f, "ar": wd["ar"] * f}
func _aligned_widths(wd):   # a label-above row on a page that also has label-beside rows: same divider position as those rows
	var sw = _side_widths(wd); var extra = (wd["mo"] + wd["ar"]) - (sw["mo"] + sw["ar"])
	return {"mo": sw["mo"], "ar": sw["ar"] + extra}
func _body_h(r, wd):
	var c = 0.0
	c = _nlines(r, wd) * _pitch() + 8
	return c
func _lpos(r, wd):
	if r.get("nolabel", false): return "side"   # kept on the page's divider line, with an empty label slot
	if not (show_label and r.get("label", "") != "") or r.role == "title": return ""
	if label_mode != "auto": return label_mode
	if r.get("lp", "") != "": return r["lp"]   # fallback chosen by pagination
	# short text (at most 2 lines when the label sits on the right) -> side, otherwise above
	if data.size() > 1: return "above"   # several rows on the slide: label above for all rows
	return "side" if _body_h(r, _side_widths(wd)) <= _pitch() * 2.0 + 10.0 and _label_w(r.label) <= _colw_total() * SIDE_FRAC - 6.0 else "above"

func _line_h(): return _meas("ا", "ar", 2000.0, true)

# ---------- balanced, justified column lines ----------
var _wcache = {}
func _wsz(t, key):
	var ck = key + "|" + str(_fs(key)) + "|" + t
	if _wcache.has(ck): return _wcache[ck]
	var w = fonts[key].get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, int(_fs(key))).x
	_wcache[ck] = w; return w
var pitchk = 1.2
func _pitch(): return _fs("ar") * pitchk
func _greedy(words, w, key):
	var n = 1; var cur = ""
	for wd in words:
		if _wsz(wd, key) > w: n += 3   # a kept-together unit wider than the column: penalize so such widths are avoided
		var t = wd if cur == "" else cur + " " + wd
		if cur != "" and _wsz(t, key) > w: n += 1; cur = wd
		else: cur = t
	return n
func _nlines(r, wd):
	var n = 1
	if show["mo"] and r.mo != "": n = max(n, _cnt(r.mo, wd["mo"], "mo"))
	if show["ar"] and r.ar != "": n = max(n, _cnt(r.ar, wd["ar"], "ar"))
	return n
func _balance(text, n, w0, key):
	return _balance_raw(text, n, w0, key)
func _balance_raw(text, n, w0, key):
	var w = w0 - 14.0
	var words = _toks(text); var m = words.size()
	n = min(n, m)
	if n <= 1: return [" ".join(words)]
	var INF = 1e18
	# cost[k][i]: best cost placing first i words in k lines
	var cost = []; var back = []
	for k in n + 1:
		cost.append([]); back.append([])
		for i in m + 1: cost[k].append(INF); back[k].append(0)
	cost[0][0] = 0.0
	for k in range(1, n + 1):
		for i in range(k, m + 1):
			var line = ""
			for j in range(i - 1, k - 2, -1):
				line = words[j] if line == "" else words[j] + " " + line
				var lw = _wsz(line, key)
				if lw > w: break
				if cost[k - 1][j] >= INF: continue
				var slack = (w - lw) / w
				var c = cost[k - 1][j] + (slack * slack if k < n or i < m else 0.0)
				if c < cost[k][i]: cost[k][i] = c; back[k][i] = j
	if cost[n][m] >= INF: return _greedy_lines(words, w, key)
	var out = []; var i = m
	for k in range(n, 0, -1):
		var j = back[k][i]; out.push_front(" ".join(words.slice(j, i))); i = j
	return out

# ---- keep-together phrases and explicit breaks ----
const NB = "\u00A0"
var keep_phrases = []   # each entry: array of normalized words; seeds below, user-editable (user://keep_phrases.txt, one phrase per line)
func _norm(t):
	var o = ""
	for ch in t:
		var c = ch.unicode_at(0)
		if (c >= 0x64B and c <= 0x65F) or c == 0x670 or c == 0x640: continue
		if ch in "()[]{}.,:;\u060C\u061B\"'!?-": continue
		o += ch
	return o
func _load_keep():
	keep_phrases = []; _toks_cache = {}; _fast_tokens = {}; _ar_cache = {}
	var seeds = []
	for a in ["\u0643\u064A\u0631\u064A\u0649", "\u0643\u064A\u0631\u064A\u064A", "\u0643\u064A\u0631\u064A\u0647"]:
		for b in ["\u0625\u0644\u064A\u0633\u0648\u0646", "\u0627\u0644\u064A\u0633\u0648\u0646", "\u0644\u064A\u0633\u0648\u0646"]: seeds.append(a + " " + b)
	seeds.append("\u064A\u0627 \u0631\u0628 \u0627\u0631\u062D\u0645")
	var f = FileAccess.open("user://keep_phrases.txt", FileAccess.READ)
	var lines = seeds
	if f != null: lines = f.get_as_text().split("\n", false)
	else:
		var w = FileAccess.open("user://keep_phrases.txt", FileAccess.WRITE)
		if w != null: w.store_string("\n".join(seeds))
	for l in lines:
		var ws = _norm(l.strip_edges()).split(" ", false)
		if ws.size() > 1: keep_phrases.append(Array(ws))
	keep_phrases.sort_custom(func(a, b): return a.size() > b.size())
func _is_num(t):
	var n = _norm(t)
	return n != "" and n.is_valid_int()
var _toks_cache = {}
var _norm_cache = {}
func _toks(text):
	if keep_phrases.is_empty(): _load_keep()
	if _toks_cache.has(text): return _toks_cache[text]
	var r = _toks_raw(text); _toks_cache[text] = r; return r
func _toks_raw(text):
	var ws = text.split(" ", false); var nw = []
	for w in ws:
		if not _norm_cache.has(w): _norm_cache[w] = _norm(w)
		nw.append(_norm_cache[w])
	var out = []; var i = 0
	while i < ws.size():
		var take = 1
		for p in keep_phrases:
			if i + p.size() <= ws.size():
				var ok = true
				for k in p.size():
					if nw[i + k] != p[k]: ok = false; break
				if ok: take = p.size(); break
		var tok = NB.join(ws.slice(i, i + take))
		if not out.is_empty() and _is_num(ws[i]): out[out.size() - 1] += NB + tok
		else: out.append(tok)
		i += take
	return out
var _cnt_cache = {}
func _cnt(text, w, key):
	var ck = key + "|" + str(w) + "|" + str(_fs(key)) + "|" + text
	if _cnt_cache.has(ck): return _cnt_cache[ck]
	var res = _cnt_raw(text, w, key); _cnt_cache[ck] = res; return res
func _cnt_raw(text, w, key):
	return _cnt_raw2(text, w, key)
func _cnt_raw2(text, w, key):
	var n = 0
	for p in text.split("\n", false): n += _greedy(_toks(p), w, key)
	return max(1, n)
func _para_lines(text, n, w, key):
	var ps = text.split("\n", false)
	if ps.size() <= 1: return _balance(text, n, w, key)
	var out = []
	for p in ps: out.append_array(_balance(p, _greedy(_toks(p), w - 14.0, key), w, key))
	return out
func _greedy_lines(words, w, key):
	var out = []; var cur = ""
	for wd in words:
		var t = wd if cur == "" else cur + " " + wd
		if cur != "" and _wsz(t, key) > w: out.append(cur); cur = wd
		else: cur = t
	out.append(cur); return out
func _col(text, key, w, color, n):
	var c = Control.new(); c.set_script(load("res://lines_ctl.gd"))
	c.lines = _para_lines(text, n, w, key); c.font = fonts[key]; c.fsize = int(_fs(key)); c.color = color; c.colw = w; c.pitch = _pitch(); c.justify = "--just" in OS.get_cmdline_user_args(); c.centerlast = c.justify
	c.custom_minimum_size = Vector2(w, c.lines.size() * _pitch() + 8)
	return c


# ---------- remembered settings + settings page ----------
const SETTINGS_DEFAULT = {"ts_ar": 1.0, "ts_mo": 1.0, "ts_cop": 1.0, "ratio": 0.61, "pitch": 1.2, "auto_split": true, "align_slide": true, "show_label": true, "show_ar": true, "show_mo": true, "show_cop": true}
func _settings_dict():
	return {"pts": pts, "ts_ar": pts["ar"] / 80.0, "ts_mo": pts["mo"] / 80.0, "ts_cop": pts["cop"] / 28.0, "ratio": ratio, "pitch": pitchk, "auto_split": auto_split, "align_slide": align_slide, "show_label": show_label, "show_ar": show["ar"], "show_mo": show["mo"], "show_cop": show["cop"], "keys": keys, "lang": lang, "cop_face": cop_face, "cop_kbd": cop_kbd}
func _apply_settings(d):
	if d.has("pts") and typeof(d["pts"]) == TYPE_DICTIONARY:
		pts = {"ar": int(d["pts"].get("ar", 60)), "mo": int(d["pts"].get("mo", 60)), "cop": int(d["pts"].get("cop", 28))}
	elif d.has("ts_ar"):
		pts = {"ar": int(round(float(d["ts_ar"]) * 80.0)), "mo": int(round(float(d["ts_mo"]) * 80.0)), "cop": int(round(float(d["ts_cop"]) * 28.0))}
	ratio = float(d["ratio"]); pitchk = float(d["pitch"]); auto_split = bool(d["auto_split"]); align_slide = bool(d.get("align_slide", true)); show_label = bool(d["show_label"])
	show = {"ar": bool(d["show_ar"]), "mo": bool(d["show_mo"]), "cop": bool(d["show_cop"])}
	lang = str(d.get("lang", "en"))
	cop_face = str(d.get("cop_face", "csu"))
	if cop_face not in ["csu", "noto", "legacy"]: cop_face = "csu"
	cop_kbd = bool(d.get("cop_kbd", true))
	if d.has("keys") and typeof(d["keys"]) == TYPE_DICTIONARY:
		var kk = {}
		for a in d["keys"]:
			var lst = []
			for k in d["keys"][a]: lst.append(int(k))
			kk[str(a)] = lst
		keys = kk
func _load_settings():
	if "--nosettings" in args: return
	if not FileAccess.file_exists("user://settings.json"): return
	var f = FileAccess.open("user://settings.json", FileAccess.READ)
	if f == null: return
	var v = JSON.parse_string(f.get_as_text())
	if typeof(v) != TYPE_DICTIONARY: return
	var d = SETTINGS_DEFAULT.duplicate(); d.merge(v, true); _apply_settings(d)
func _save_settings():
	if "--nosettings" in args: return
	var f = FileAccess.open("user://settings.json", FileAccess.WRITE)
	if f != null: f.store_string(JSON.stringify(_settings_dict()))
var settings_win: Window
func _start_capture():
	_open_settings()
	_start_capture_focus()

func _start_capture_focus():
	if settings_win == null or not is_instance_valid(settings_win): return
	var cap = settings_win.find_child("KeyCapture", true, false)
	if cap != null and capture_action != "": cap.grab_focus()

func _open_settings():
	if settings_win != null and is_instance_valid(settings_win): settings_win.queue_free()
	settings_win = Window.new(); settings_win.title = T("Settings (saved automatically)"); settings_win.size = Vector2i(560, 640); settings_win.position = Vector2i(40, 40)
	settings_win.close_requested.connect(func(): settings_win.queue_free()); add_child(settings_win)
	var sc = ScrollContainer.new(); sc.set_anchors_preset(Control.PRESET_FULL_RECT); sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED; settings_win.add_child(sc)
	var v = VBoxContainer.new(); v.size_flags_horizontal = Control.SIZE_EXPAND_FILL; v.size_flags_vertical = Control.SIZE_EXPAND_FILL; sc.add_child(v)
	v.layout_direction = Control.LAYOUT_DIRECTION_RTL if lang == "ar" else Control.LAYOUT_DIRECTION_INHERITED
	for pr in [["Arabic text size", "ar"], ["Coptic (Arabic letters) text size", "mo"], ["Coptic text size", "cop"]]:
		var ph = HBoxContainer.new(); ph.add_theme_constant_override("separation", 8)
		var pl0 = Label.new(); pl0.text = T(pr[0]); pl0.custom_minimum_size = Vector2(230, 0); ph.add_child(pl0)
		var bm = Button.new(); bm.text = "A-"; bm.pressed.connect(func(): _step_pt(pr[1], -1); _open_settings()); ph.add_child(bm)
		var sb = SpinBox.new(); sb.min_value = 8; sb.max_value = 200; sb.step = 1; sb.value = pts[pr[1]]; sb.custom_minimum_size = Vector2(90, 0)
		sb.value_changed.connect(func(x): pts[pr[1]] = int(x); _repaginate(); _build_bar()); ph.add_child(sb)
		var bp = Button.new(); bp.text = "A+"; bp.pressed.connect(func(): _step_pt(pr[1], 1); _open_settings()); ph.add_child(bp)
		var pu = Label.new(); pu.text = "pt"; ph.add_child(pu)
		v.add_child(ph)
	for r in [["Width of the letters column", "ratio", 0.25, 0.75, 0.01], ["Line spacing", "pitch", 0.9, 1.6, 0.02]]:
		var l = Label.new(); l.text = T(r[0]); v.add_child(l)
		var hs = HSlider.new(); hs.min_value = r[2]; hs.max_value = r[3]; hs.step = r[4]; hs.custom_minimum_size = Vector2(500, 20); hs.value = _settings_dict()[r[1]]
		hs.value_changed.connect(func(x): var d = _settings_dict(); d[r[1]] = x; _apply_settings(d); _repaginate()); v.add_child(hs)
	for r in [[T("Divide each row automatically"), "auto_split"], [T("Same divider and label position for all rows of a slide"), "align_slide"], [T("Show speaker labels"), "show_label"], [T("Show Arabic"), "show_ar"], [T("Show Coptic in Arabic letters"), "show_mo"], [T("Show Coptic"), "show_cop"]]:
		var cb = CheckBox.new(); cb.text = r[0]; cb.button_pressed = _settings_dict()[r[1]]
		cb.toggled.connect(func(on): var d = _settings_dict(); d[r[1]] = on; _apply_settings(d); _repaginate()); v.add_child(cb)
	var rdb = Button.new(); rdb.text = T("Reset all saved row dividers"); rdb.pressed.connect(func(): rowratio = {}; _save_dividers(); _repaginate()); v.add_child(rdb)
	var ksl = Label.new(); ksl.text = T("Keyboard shortcuts (click a key name to change it, then press the new key)"); v.add_child(ksl)
	# The settings panel is its own window, so a key press lands here, not on the main viewport:
	# a focused hidden LineEdit receives it and hands it to the rebinding.
	var cap = LineEdit.new(); cap.name = "KeyCapture"; cap.custom_minimum_size = Vector2(1, 1); cap.modulate = Color(1, 1, 1, 0)
	cap.gui_input.connect(func(ev):
		if capture_action != "" and ev is InputEventKey and ev.pressed:
			if ev.keycode == KEY_ESCAPE:
				capture_action = ""; key_msg = T("Shortcut change cancelled.")
			else:
				var act = capture_action; capture_action = ""; _assign_key(act, ev.keycode)
			_open_settings(); _start_capture_focus())
	v.add_child(cap)
	if key_msg != "":
		var km = Label.new(); km.text = key_msg; km.add_theme_color_override("font_color", Color("FFC000")); v.add_child(km)
	for a in KEY_ACTIONS:
		var hbk = HBoxContainer.new()
		var nm = Label.new(); nm.text = _action_name(a); nm.custom_minimum_size = Vector2(190, 0); hbk.add_child(nm)
		var kb = Button.new(); kb.text = (T("Press a key...") if capture_action == a else _keys_text(a)); kb.custom_minimum_size = Vector2(300, 0)
		kb.pressed.connect(func(): capture_action = a; key_msg = ""; _start_capture())
		hbk.add_child(kb); v.add_child(hbk)
	var rkb = Button.new(); rkb.text = T("Reset shortcuts to defaults"); rkb.pressed.connect(func(): keys = _key_defaults(); key_msg = T("Shortcuts reset to defaults."); _save_settings(); _open_settings()); v.add_child(rkb)
	var msl = Label.new(); msl.text = T("Mouse: left click on the page = next, wheel down = next, wheel up = previous"); v.add_child(msl)
	var kl = Label.new(); kl.text = T("Phrases that are never split across lines (one per line)"); v.add_child(kl)
	var kt = TextEdit.new(); kt.name = "KeepEdit"; kt.custom_minimum_size = Vector2(500, 66)
	kt.text = FileAccess.get_file_as_string("user://keep_phrases.txt") if FileAccess.file_exists("user://keep_phrases.txt") else ""
	v.add_child(kt)
	var kb = Button.new(); kb.text = T("Save phrases"); kb.pressed.connect(func(): _save_keep(kt.text)); v.add_child(kb)
	var fh = HBoxContainer.new(); var fl0 = Label.new(); fl0.text = T("Coptic font"); fh.add_child(fl0)
	var ob = OptionButton.new(); ob.name = "CopFace"
	for fp in [["csu", "CSU Avva Shenouda (traditional)"], ["noto", "Noto Sans Coptic"], ["legacy", "Legacy CS font installed on this computer"]]:
		ob.add_item(fp[1]); ob.set_item_metadata(ob.item_count - 1, fp[0])
		if fp[0] == cop_face: ob.select(ob.item_count - 1)
	ob.item_selected.connect(func(ix): _set_cop_face(str(ob.get_item_metadata(ix))); _open_settings()); fh.add_child(ob); v.add_child(fh)
	var fl = Label.new(); fl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; fl.custom_minimum_size = Vector2(480, 0)
	fl.text = T("Coptic font: loaded") if cop_ok else "Coptic font: not loaded. Choose a bundled Unicode face above, or install a legacy CS font (for example CS New Athanasius) for the legacy option."
	v.add_child(fl)
	var rb = Button.new(); rb.text = T("Reset to defaults"); rb.pressed.connect(func(): _apply_settings(SETTINGS_DEFAULT); keys = _key_defaults(); _save_settings(); _repaginate(); _open_settings()); v.add_child(rb)


# ---------- open a deck / pack file ----------
func _load_file(path):
	var txt = FileAccess.get_file_as_string(path)
	var v = JSON.parse_string(txt)
	if typeof(v) == TYPE_DICTIONARY: v = v.get("rows", [v]) if v.has("rows") else [v]
	if typeof(v) != TYPE_ARRAY or v.size() == 0:
		print("OPEN FAILED ", path); return false
	var t0 = Time.get_ticks_msec()
	pack_file = path.get_file() if path.ends_with(".json") else ""
	pack_fp = FileAccess.get_md5(path) if pack_file != "" else ""
	data = _tidy_rows(v); _grp_sig = -1; _ar_cache = {}; _doc_ratio = -1.0; _load_corrections(); manual = {}; _paginate(); page = 0; _render()

	print("LOAD rows=", data.size(), " pages=", pages.size(), " ms=", Time.get_ticks_msec() - t0)
	var f = FileAccess.open("user://last_file.txt", FileAccess.WRITE)
	if f != null: f.store_string(path)
	return true
# A label with no text of its own belongs to the next row: it was split off by a page break.
# Empty rows are dropped so a page never shows a lone speaker title or a blank line.
func _tidy_rows(rows):
	var out = []
	for i in rows.size():
		var r = rows[i]
		if typeof(r) != TYPE_DICTIONARY: continue
		# a bare speaker word sitting in the text column ("الكاهن:") is a label, not body text
		var ar0 = str(r.get("ar", "")).strip_edges()
		if str(r.get("mo", "")).strip_edges() == "" and str(r.get("cop", "")).strip_edges() == "" and ar0.ends_with(":") and ar0.length() <= 22 and ar0.split(" ", false).size() <= 2:
			if str(r.get("label", "")) == "": r["label"] = ar0
			r["ar"] = ""
		# Hymn names ("لحن (...)") are real source labels the deck shows in a box; they are not unplaced text.
		var arx = str(r.get("ar", "")).strip_edges()
		if arx.begins_with("لحن") and str(r.get("mo", "")).strip_edges() == "":
			r["hymn"] = true   # a link button in the deck, not a label: kept in the review bucket until jumps are imported
		if r.has("jumps") and str(r.get("why", "")).begins_with("unplaced"):
			r["role"] = "plain"; r.erase("why"); r["conf"] = "ok"   # a deck jump button is placed text: show it as a button
		if r.has("jumps") and r.get("role", "") != "review": r["hymn"] = true   # imported slide-jump button: draw it as a clickable box
		# A short Arabic-only instruction line is a rubric heading in the deck ("... قائلاً:").
		elif str(r.get("mo", "")).strip_edges() == "" and str(r.get("cop", "")).strip_edges() == "" and arx.ends_with(":") and arx.length() <= 120 and str(r.get("role", "")) != "title":
			r["rub"] = true
		_cop_apply(r)
		var txt = str(r.get("mo", "")) + str(r.get("ar", "")) + str(r.get("cop", ""))
		if txt.strip_edges() == "" and not r.has("cop_hidden"):
			if i + 1 < rows.size() and typeof(rows[i + 1]) == TYPE_DICTIONARY and str(rows[i + 1].get("label", "")) == "" and str(r.get("label", "")) != "":
				rows[i + 1]["label"] = r.get("label")
			continue   # never draw a speaker title with nothing under it
		out.append(r)
	return out

func _open_dialog():
	var fd = FileDialog.new(); fd.file_mode = FileDialog.FILE_MODE_OPEN_FILE; fd.access = FileDialog.ACCESS_FILESYSTEM
	fd.use_native_dialog = true; fd.filters = PackedStringArray(["*.json ; Prayer pack"]); fd.title = "Open prayer pack"
	fd.file_selected.connect(func(p): _load_file(p)); add_child(fd); fd.popup_centered(Vector2i(900, 600))

func _save_keep(txt):
	var w = FileAccess.open("user://keep_phrases.txt", FileAccess.WRITE)
	if w != null: w.store_string(txt)
	_load_keep(); _repaginate()


# ---------- service organization: date -> Coptic date -> suggested folders (always overridable) ----------
var lib_dir = ""
var lib_index = {}
var svc_win: Window
var svc_folders = []   # [{key, folder dict}]
var svc_date = ""
func _load_library():
	if lib_dir == "" and FileAccess.file_exists("user://library_dir.txt"): lib_dir = FileAccess.get_file_as_string("user://library_dir.txt").strip_edges()
	lib_index = {}
	if lib_dir == "" or not FileAccess.file_exists(lib_dir.path_join("index.json")): return false
	var v = JSON.parse_string(FileAccess.get_file_as_string(lib_dir.path_join("index.json")))
	if typeof(v) != TYPE_DICTIONARY: return false
	lib_index = v; return true
func _today_str():
	var d = Time.get_date_dict_from_system(); return "%04d-%02d-%02d" % [d.year, d.month, d.day]
func _season_info(datestr):
	var p = datestr.split("-")
	if p.size() != 3 or not p[0].is_valid_int() or not p[1].is_valid_int() or not p[2].is_valid_int(): return null
	var y = int(p[0]); var m = int(p[1]); var d = int(p[2])
	if m < 1 or m > 12 or d < 1 or d > 31 or y < 1900 or y > 2099: return null
	var md = [31, 29 if y % 4 == 0 and (y % 100 != 0 or y % 400 == 0) else 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31]
	if d > md[m-1]: return null
	var rules = JSON.parse_string(FileAccess.get_file_as_string("res://seasons.json"))
	var c = Cal.coptic_from_jdn(Cal.jdn(y, m, d))
	return {"coptic": "%d %s %d" % [c[2], Cal.MONTHS[c[1] - 1], c[0]], "matches": Cal.seasons_for(rules, y, m, d), "easter": Cal.orthodox_easter_jdn(y)}
func _folder_by_id(id):
	for k in lib_index.get("folders", {}):
		if lib_index["folders"][k].get("id", "") == id: return lib_index["folders"][k]
	return null
func _open_service(datestr = ""):
	if svc_win != null and is_instance_valid(svc_win): svc_win.queue_free()
	svc_date = datestr if datestr != "" else (svc_date if svc_date != "" else _today_str())
	_load_library()
	svc_win = Window.new(); svc_win.title = "Service"; svc_win.size = Vector2i(900, 660); svc_win.position = Vector2i(80, 30)
	svc_win.close_requested.connect(func(): svc_win.queue_free()); add_child(svc_win)
	var v = VBoxContainer.new(); v.set_anchors_preset(Control.PRESET_FULL_RECT); svc_win.add_child(v)
	var hb = HBoxContainer.new(); v.add_child(hb)
	var dl = Label.new(); dl.text = "Date (YYYY-MM-DD):"; hb.add_child(dl)
	var le = LineEdit.new(); le.name = "DateEdit"; le.text = svc_date; le.custom_minimum_size = Vector2(160, 0); hb.add_child(le)
	var ub = Button.new(); ub.text = "Use this date"; ub.pressed.connect(func(): _open_service(le.text.strip_edges())); hb.add_child(ub)
	var tb = Button.new(); tb.text = "Today"; tb.pressed.connect(func(): svc_date = ""; _open_service(_today_str())); hb.add_child(tb)
	var info = _season_info(svc_date)
	var il = Label.new(); il.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; il.custom_minimum_size = Vector2(860, 0); v.add_child(il)
	var sugg = []
	if info == null: il.text = "Enter a date between 1900 and 2099 as YYYY-MM-DD."
	else:
		var names = []
		for sm in info.matches: names.append(sm.name + (" [calendar date]" if sm.get("confirmed", false) else " [local folder range, review]")); sugg.append(sm.folder)
		il.text = "Coptic date: %s\nSuggested for this date: %s\nDates are computed (Coptic calendar and Orthodox Easter). Which folder holds each feast is matched by folder name. Any folder below can be opened." % [info.coptic, ", ".join(names) if names.size() > 0 else "nothing matched, choose a folder"]
	if lib_index.is_empty():
		var nl = Label.new(); nl.text = "No library folder set. Choose the folder that holds index.json (made by build_library.py)."; v.add_child(nl)
	var src = Button.new(); src.text = "Calendar sources and limits"; src.pressed.connect(_calendar_help); v.add_child(src)
	var cb = Button.new(); cb.text = "Choose library folder"; cb.pressed.connect(func(): _choose_lib()); v.add_child(cb)
	var cols = HBoxContainer.new(); cols.size_flags_vertical = Control.SIZE_EXPAND_FILL; v.add_child(cols)
	var fl = ItemList.new(); fl.name = "FolderList"; fl.custom_minimum_size = Vector2(420, 300); fl.size_flags_horizontal = Control.SIZE_EXPAND_FILL; cols.add_child(fl)
	var pl = ItemList.new(); pl.name = "FileList"; pl.custom_minimum_size = Vector2(420, 300); pl.size_flags_horizontal = Control.SIZE_EXPAND_FILL; cols.add_child(pl)
	svc_folders = []
	var keys = lib_index.get("folders", {}).keys(); keys.sort()
	var ordered = []
	for sid in sugg:
		var f = _folder_by_id(sid)
		if f != null and not ordered.has(f): ordered.append(f)
	var annual = _folder_by_id("00")
	if annual != null and not ordered.has(annual): ordered.append(annual)
	for k in keys:
		var f = lib_index["folders"][k]
		if not ordered.has(f): ordered.append(f)
	for f in ordered:
		var tag = "\u2605 " if sugg.has(f.get("id", "")) else ("\u25CF " if f == annual else "")
		fl.add_item(tag + str(f.name).strip_edges()); fl.set_item_text_direction(fl.item_count - 1, Control.TEXT_DIRECTION_RTL); fl.set_item_language(fl.item_count - 1, "ar"); svc_folders.append(f)
	fl.item_selected.connect(func(i): _svc_fill_files(pl, svc_folders[i]))
	var inf2 = Label.new(); inf2.name = "FileInfo"; inf2.text = "\u2605 suggested for the date    \u25CF annual order"; v.add_child(inf2)
	pl.item_selected.connect(func(i): inf2.text = pl.get_item_tooltip(i))
	var ob = Button.new(); ob.text = "Open selected file"; ob.name = "OpenBtn"; ob.pressed.connect(func(): _svc_open(fl, pl)); v.add_child(ob)
	var nb = Label.new(); nb.text = "Files in a folder are listed by name, which follows the deck's own order (evening, morning, liturgy, distribution)."; v.add_child(nb)
func _svc_fill_files(pl, folder):
	pl.clear()
	var fs = folder.get("files", []).duplicate()
	fs.sort_custom(func(a, b): return a.file < b.file)
	for f in fs:
		pl.add_item(("[from old .ppt, unverified] " if f.get("src", "") == "ppt" else ("[slideshow .ppsx] " if f.get("src", "") == "ppsx" else "")) + str(f.file).get_file().get_basename()); pl.set_item_text_direction(pl.item_count - 1, Control.TEXT_DIRECTION_RTL); pl.set_item_language(pl.item_count - 1, "ar")
		pl.set_item_metadata(pl.item_count - 1, f.pack); pl.set_item_tooltip(pl.item_count - 1, "%d rows, %d unverified, %d unplaced, %d with a non-CS Coptic font (hidden when presenting)%s" % [f.rows, f.check, f.review, int(f.get("copflag", 0)), ("; converted from an old .ppt, every row is unverified" if f.get("src", "") == "ppt" else "")])
func _svc_open(fl, pl):
	var sel = pl.get_selected_items()
	if sel.size() == 0: return false
	var ok = _load_file(lib_dir.path_join(pl.get_item_metadata(sel[0])))
	if ok: svc_win.queue_free()
	return ok
func _choose_lib():
	var fd = FileDialog.new(); fd.file_mode = FileDialog.FILE_MODE_OPEN_DIR; fd.access = FileDialog.ACCESS_FILESYSTEM; fd.use_native_dialog = true; fd.title = "Choose library folder"
	fd.dir_selected.connect(func(p):
		lib_dir = p; var f = FileAccess.open("user://library_dir.txt", FileAccess.WRITE)
		if f != null: f.store_string(p)
		_open_service(svc_date)); add_child(fd); fd.popup_centered(Vector2i(900, 600))

func _calendar_help():
	var w = AcceptDialog.new(); w.title = "Calendar sources and limits"
	w.dialog_text = "Calendar dates are calculated. Folder matches are suggestions, not a service order.\nLocal folder ranges are not externally verified. Overlapping suggestions are not priorities.\nAll folders remain available for manual choice.\n\nFeasts and 2026 calendar: https://katameros.app/en/feasts/\nCoptic feast rules: https://mvwcopts.ca/coptic-orthodox/coptic-feasts-fasts/\nPascha comparison 2026-2030: https://www.oca.org/fs/paschal-cycle\n\nOnly calendar anchors were checked, not all service-order exceptions.\nParamoun and overlapping feast choices need the local service order."
	add_child(w); w.popup_centered(Vector2i(860, 360))

var paste_win: Window
func _open_paste():
	if paste_win != null and is_instance_valid(paste_win): paste_win.queue_free()
	paste_win = Window.new(); paste_win.title = T("Paste prayer text"); paste_win.size = Vector2i(950, 650)
	paste_win.close_requested.connect(func(): paste_win.queue_free()); add_child(paste_win)
	var v = VBoxContainer.new(); v.set_anchors_preset(Control.PRESET_FULL_RECT); paste_win.add_child(v)
	var edits = {}
	for pair in [["ar", "Arabic translation (right column)"], ["mo", "Coptic in Arabic letters (left column, optional)"], ["cop", "Coptic (optional)"]]:
		var l = Label.new(); l.text = pair[1]; v.add_child(l)
		var te = TextEdit.new(); te.name = "Paste_" + pair[0]; te.custom_minimum_size = Vector2(900, 145); te.size_flags_vertical = Control.SIZE_EXPAND_FILL; te.text_direction = Control.TEXT_DIRECTION_LTR if pair[0] == "cop" else Control.TEXT_DIRECTION_RTL
		v.add_child(te); edits[pair[0]] = te
	var b = Button.new(); b.text = "Present pasted text"; b.name = "PastePresent"
	b.pressed.connect(func():
		if edits.ar.text.strip_edges() == "" and edits.mo.text.strip_edges() == "" and edits.cop.text.strip_edges() == "": return
		_grp_sig = -1; data = [{"ar": edits.ar.text, "mo": edits.mo.text, "cop": edits.cop.text, "label": "", "role": "plain", "color": "FFFFFF", "conf": "ok"}]
		manual = {}; page = 0; _paginate(); _render(); paste_win.queue_free()
		var f = FileAccess.open("user://pasted_prayer.json", FileAccess.WRITE)
		if f != null: f.store_string(JSON.stringify(data))
		var lp = FileAccess.open("user://last_file.txt", FileAccess.WRITE)
		if lp != null: lp.store_string(ProjectSettings.globalize_path("user://pasted_prayer.json")))
	v.add_child(b); paste_win.popup_centered()
