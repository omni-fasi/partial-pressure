class_name Defs
extends RefCounted
## Shared constants. Units everywhere: metres, seconds, kelvin, moles, kPa, watts, joules, m3.

const CELL := 2.5                         ## building grid cell edge, m
const CELL_VOL := CELL * CELL * CELL      ## 15.625 m3
const FACE_AREA := CELL * CELL

enum Gas { O2, N2, CO2, HE, H2 }
const GAS_COUNT := 5
const GAS_NAMES: Array[String] = ["O2", "N2", "CO2", "He", "H2"]
const GAS_CV: Array[float] = [21.1, 20.8, 28.5, 12.5, 20.4]             ## J/(mol K)
const GAS_MASS: Array[float] = [0.032, 0.028, 0.044, 0.004, 0.002]      ## kg/mol
const GAS_COLORS: Array[Color] = [Color("6fd3ff"), Color("9aa7ff"), Color("ffb14a"), Color("ff8fd0"), Color("ff6257")]

const R := 0.008314462                    ## kPa m3 / (mol K)
const ATM := 101.325
const RHO := 1025.0                       ## seawater, kg/m3
const G := 9.81
const RHO_G := RHO * G / 1000.0           ## kPa per metre of seawater
const WATER_CP := 3990.0                  ## J/(kg K)
const VAPOUR := 1.5                       ## kPa left when a wet room is pumped to vacuum
const ZERO_C := 273.15

const SIM_DT := 0.1                       ## simulation step, s
const METABOLIC_SCALE := 60.0             ## metabolism runs this much faster than real life
const DAY_LENGTH := 1440.0                ## seconds per in-game day

const L_TERRAIN := 1
const L_STRUCTURE := 2
const L_PLAYER := 4
const L_DEVICE := 8
const L_ITEM := 16
const L_CREATURE := 32
const L_RESOURCE := 64
const L_LINE := 128
const L_SOLID := L_TERRAIN | L_STRUCTURE | L_DEVICE | L_RESOURCE
## Render layer of creatures and swaying plants. A shadow caster that moves (fish) or sways in its shader (kelp) within a shadowed lamp's
## reach makes the engine draw that lamp's whole shadow map again every frame: six passes of the base per omni lamp. Fixed lamps take
## no shadows from NOT_LIFE (shadow_caster_mask) and indoor ones do not light it either (light_cull_mask), so their maps are drawn once.
const R_LIFE := 1 << 13
const NOT_LIFE := 0xFFFFF & ~R_LIFE

const NET_GAS := "gas"
const NET_WATER := "water"
const NET_POWER := "power"
const NET_DATA := "data"

static func c_to_k(c: float) -> float: return c + ZERO_C
static func k_to_c(k: float) -> float: return k - ZERO_C
