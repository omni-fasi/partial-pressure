class_name Forecast
extends RefCounted
## What runs out first, and the power of a base at a glance (docs/ROUND4.md 4E and 5). Not filled in yet: both answers are empty but complete.

## [{id, label, eta (s, INF = fine), level 0..2, advice}], soonest first. Empty for now.
static func base(_s: Structure) -> Array[Dictionary]: return []
## W, J and s; eta + to full, - to flat, INF steady. makers [{device, w}], users [{device, w, priority, shed}]. All zero for now.
static func power(_s: Structure) -> Dictionary: return {"made": 0.0, "used": 0.0, "stored": 0.0, "stored_max": 0.0, "eta": INF, "makers": [], "users": []}
