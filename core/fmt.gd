class_name Fmt
extends RefCounted
## One way to print every quantity. Total pressure and depth in bar and m, partial pressures in kPa.
static func bar(kpa: float) -> String: return "%.2f bar" % (kpa / 100.0) if kpa < 2000.0 else "%.1f bar" % (kpa / 100.0)
static func kpa(v: float) -> String: return "%.1f kPa" % v if v < 100.0 else "%d kPa" % int(v)
static func watts(w: float) -> String: return "%d W" % int(w) if absf(w) < 1000.0 else "%.1f kW" % (w / 1000.0)
static func energy(j: float) -> String: return "%.2f kWh" % (j / 3.6e6) if j < 3.6e7 else "%.1f kWh" % (j / 3.6e6)
static func temp(k: float) -> String: return "%.0f °C" % Defs.k_to_c(k)
static func depth(y: float) -> String: return "%d m" % int(roundf(maxf(0.0, -y)))
static func litres(m3: float) -> String: return "%d L" % int(m3 * 1000.0) if m3 < 10.0 else "%.1f m³" % m3
static func time(s: float) -> String: return "%d:%02d" % [int(s) / 60, int(s) % 60] if s < 3600.0 else "%dh %02dm" % [int(s) / 3600, int(s) / 60 % 60]
## A name in the middle of a sentence: "Motor" becomes "motor", but "O2 ampoule", "ROV dock" and "24 L" keep their capitals.
static func low(t: String) -> String:
	var w := t.get_slice(" ", 0); var name_ := w.length() > 1 and w.substr(1) == w.substr(1).to_lower() and not (w[1] >= "0" and w[1] <= "9")
	return t.left(1).to_lower() + t.substr(1) if name_ else t
static func cost(c: Dictionary) -> String:
	var out := []
	for id in c: out.append("%d %s" % [c[id], low(Registry.item_name(id))])
	return ", ".join(out)
