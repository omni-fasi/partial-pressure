class_name Sets
extends RefCounted
## Ready-made rooms and kept boat designs (docs/ROUND4.md 4J and 5). Signatures only for now: no set is known and nothing is kept.
## A plan has the format of vehicles/templates.gd: {cells, lo, hi, parts: [["panel", key, type] | ["device", name, id, xf, settings] |
## ["line", type, tier, from, port, to, port, len]], cost}. A job is plain data (the structure by uid): the builder steps it and saves it.
const NAMES: Array[String] = []            ## set ids, in menu order
const TITLES := {}                         ## id -> shown name
const ABOUT := {}                          ## id -> one line for the menu
const PARTS_PER_S := 9.0

static func title(id: String) -> String: return TITLES.get(id, id)
## An empty plan for an unknown id.
static func plan(_id: String) -> Dictionary: return {"cells": [], "lo": Vector3.ZERO, "hi": Vector3.ZERO, "parts": [], "cost": {}}
static func cost(id: String) -> Dictionary: return plan(id).cost
## "" when it fits, else why not. Nothing fits yet.
static func fits(_s: Structure, _id: String, _at: Vector3i, _turns: int) -> String: return "Not a known set."
## The job that builds it, {} when it cannot start. Paying is the caller's part. Hand it to builder.add_job().
static func begin(_s: Structure, _id: String, _at: Vector3i, _turns: int) -> Dictionary: return {}
## Places the next n parts; true when finished (an empty job is).
static func step(_job: Dictionary, _n: int) -> bool: return true
## The plan of a whole hull. Empty for now.
static func capture(_s: Structure) -> Dictionary: return plan("")
static func kept() -> Array[String]: return []
## False when it could not be kept. Always, for now.
static func keep(_name: String, _plan: Dictionary) -> bool: return false
static func forget(_name: String) -> void: pass
static func kept_plan(_name: String) -> Dictionary: return plan("")
