# Coptic (Alexandrian) calendar and Orthodox Easter. Pure functions, no engine state.
const COPTIC_EPOCH = 1825030
const MONTHS = ["توت", "بابه", "هاتور", "كيهك", "طوبه", "أمشير", "برمهات", "برمودة", "بشنس", "بؤونة", "أبيب", "مسرى", "نسئ"]
static func jdn(y, m, d):
	var a = (14 - m) / 12; var yy = y + 4800 - a; var mm = m + 12 * a - 3
	return d + (153 * mm + 2) / 5 + 365 * yy + yy / 4 - yy / 100 + yy / 400 - 32045
static func _fixed(y, m, d): return COPTIC_EPOCH - 1 + 365 * (y - 1) + y / 4 + 30 * (m - 1) + d
static func coptic_from_jdn(j):
	var y = int(floor((4.0 * (j - COPTIC_EPOCH) + 1463) / 1461))
	var m = 1 + int(floor((j - _fixed(y, 1, 1)) / 30.0))
	return [y, m, j + 1 - _fixed(y, m, 1)]
static func coptic_to_jdn(y, m, d): return _fixed(y, m, d)
static func orthodox_easter_jdn(y):
	var a = y % 4; var b = y % 7; var c = y % 19; var d = (19 * c + 15) % 30; var e = (2 * a + 4 * b - d + 34) % 7
	var t = d + e + 114
	return jdn(y, t / 31, t % 31 + 1) + 13   # Julian date as if Gregorian, then +13 days (valid 1900-2099)
static func rule_matches(rule, j, gy):
	var cy = coptic_from_jdn(j); var easter = orthodox_easter_jdn(gy)
	match rule.get("type", ""):
		"coptic":
			var f = rule["from"]; var t = rule["to"]
			var k = cy[1] * 100 + cy[2]
			var kf = f[0] * 100 + f[1]; var kt = t[0] * 100 + t[1]
			return k >= kf and k <= kt
		"easter":
			var off = j - easter
			for rg in rule["ranges"]:
				if off >= rg[0] and off <= rg[1]: return true
			return false
		"easter_to_coptic":
			if j - easter < rule["from"]: return false
			var ey = coptic_from_jdn(easter)[0]
			var end_j = coptic_to_jdn(ey, rule["to"][0], rule["to"][1])
			return j <= end_j
		"monthly":
			var ex = false
			for em in rule.get("except_months", []):
				if int(em) == cy[1]: ex = true
			return cy[2] == int(rule["day"]) and not ex
	return false
static func seasons_for(rules, y, m, d):
	var j = jdn(y, m, d); var out = []
	for s in rules:
		if rule_matches(s["rule"], j, y): out.append(s)
	return out
