extends Control
var lines: Array = []
var font: Font
var fsize := 80
var color := Color.WHITE
var colw := 600.0
var pitch := 96.0
var maxper := 0.0
var justify := false
var centerlast := false
var ralign := true
var firstinset := 0.0
const NOJOIN := "اأإآدذرزوةىؤئء"
func _tl(s: String) -> TextLine:
	var t := TextLine.new()
	t.direction = TextServer.DIRECTION_RTL
	t.add_string(s, font, fsize, "ar")
	return t
func _kashida_pos(w: String) -> int:
	# index to insert tatweel after (between two joining letters), -1 if none
	for c in w:
		var u := c.unicode_at(0)
		if u >= 0x64B and u <= 0x652: return -1
	var best := -1
	var mid := w.length() / 2
	for i in range(0, w.length() - 1):
		var a := w[i]; var b := w[i + 1]
		var ua := a.unicode_at(0); var ub := b.unicode_at(0)
		if ua < 0x600 or ua > 0x6FF or ub < 0x600 or ub > 0x6FF: continue
		if NOJOIN.contains(a): continue
		if best == -1 or abs(i - mid) < abs(best - mid): best = i
	return best
func _draw():
	var y := 0.0
	var spw := _tl(" ").get_line_width()
	var twd := _tl("ـ").get_line_width()
	for i in lines.size():
		var words: Array = Array(str(lines[i]).split(" ", false)).map(func(x): return x.replace("\u00A0", " "))
		var n := words.size()
		var last: bool = i == lines.size() - 1
		var cnt: Array = []; var pos: Array = []; var ww: Array = []
		var nat := 0.0
		for w in words:
			cnt.append(0); pos.append(_kashida_pos(w))
			var wl := _tl(w).get_line_width(); ww.append(wl); nat += wl
		nat += spw * (n - 1)
		var gap := spw
		var target := colw - 6.0
		var do_just: bool = justify and not last and n >= 1 and nat < target
		var txt: Array = words.duplicate()
		if do_just:
			var slack := target - nat
			# small gap growth first, rest by kashida on longer words first
			var gapgrow: float = 0.0 if n < 2 else min(slack, (n - 1) * 0.10 * fsize)
			var ks := slack - gapgrow
			var total_k := int(floor(ks / max(1.0, twd)))
			var order: Array = range(n)
			order.sort_custom(func(a, b): return ww[a] > ww[b])
			var given := 0
			var progress := true
			while given < total_k and progress:
				progress = false
				for idx in order:
					if given >= total_k: break
					if pos[idx] < 0 or cnt[idx] >= 7: continue
					cnt[idx] += 1; given += 1; progress = true
			# build words, measure real widths, then shrink if too wide
			var tot := 0.0
			while true:
				tot = 0.0
				for k in n:
					var w: String = words[k]
					txt[k] = w if cnt[k] == 0 else w.substr(0, pos[k] + 1) + "ـ".repeat(cnt[k]) + w.substr(pos[k] + 1)
					ww[k] = _tl(txt[k]).get_line_width(); tot += ww[k]
				tot += spw * (n - 1)
				if tot <= target or given == 0: break
				for idx in order:
					if cnt[idx] > 0: cnt[idx] -= 1; given -= 1; break
			if n > 1: gap = spw + max(0.0, target - tot) / (n - 1)
		else:
			for k in n: ww[k] = _tl(words[k]).get_line_width()
		var total := 0.0
		for v in ww: total += v
		total += gap * (n - 1)
		var x: float
		if last and centerlast: x = colw - (colw - total) * 0.5
		else: x = colw - 6.0 - (firstinset if i == 0 else 0.0)
		for k in n:
			x -= ww[k]
			_tl(txt[k]).draw(get_canvas_item(), Vector2(x, y), color)
			x -= gap
		y += pitch
