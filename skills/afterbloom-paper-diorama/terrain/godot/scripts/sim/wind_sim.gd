extends RefCounted
class_name WindSim

const CityStateRef = preload("res://scripts/sim/city_state.gd")

## Pure Deterministic Intermittent Gusting Wind Simulation (Step 7).
## 100% RefCounted; zero scene-tree, rendering, UI, or audio references.
##
## Models a serene Ghibli valley wind lifecycle with genuine calm rest windows:
##   PHASE_CALM -> PHASE_ONSET -> PHASE_GUSTING (organic swells) -> PHASE_DECAY -> PHASE_CALM
##
## Maintains a coherent prevailing world wind direction (wind_dir), a smooth episode
## envelope (wind_strength), live swelled instantaneous gust (wind_gust), and a shared
## travelling gust-wave phase (wind_wave_phase) for coherent downwind propagation.

const PHASE_CALM: String = "calm"
const PHASE_ONSET: String = "onset"
const PHASE_GUSTING: String = "gusting"
const PHASE_DECAY: String = "decay"

const DEFAULT_WIND_DIR: Vector2 = Vector2(0.92, 0.39)
const BASE_WIND_ANGLE: float = 0.40094933 # atan2(0.39, 0.92), WNW -> ESE diagonal
const DIR_CORRIDOR_HALF_RAD: float = 0.42
const DIR_EPISODE_STEP_RAD: float = 0.20
const DIR_SLEW_RAD_PER_SEC: float = 0.18

const INITIAL_RNG_SEED: int = 13374209

# Seasonal clear-weather calm durations (seconds)
const CALM_SPRING_MIN: float = 10.0
const CALM_SPRING_MAX: float = 20.0
const CALM_SUMMER_MIN: float = 15.0
const CALM_SUMMER_MAX: float = 28.0
const CALM_AUTUMN_MIN: float = 10.0
const CALM_AUTUMN_MAX: float = 20.0
const CALM_WINTER_MIN: float = 9.0
const CALM_WINTER_MAX: float = 18.0

# Rainstorm calm durations (shortened sharply during active rain)
const RAIN_CALM_MIN: float = 3.5
const RAIN_CALM_MAX: float = 8.0

# Episode phase durations (seconds)
const ONSET_DUR_MIN: float = 2.5
const ONSET_DUR_MAX: float = 4.5
const RAIN_ONSET_DUR_MIN: float = 2.5
const RAIN_ONSET_DUR_MAX: float = 3.6

const GUST_DUR_MIN: float = 7.0
const GUST_DUR_MAX: float = 15.0
const RAIN_GUST_DUR_MIN: float = 9.0
const RAIN_GUST_DUR_MAX: float = 18.0

const DECAY_DUR_MIN: float = 3.0
const DECAY_DUR_MAX: float = 5.0

# Episode peak strengths (0..1)
const CLEAR_PEAK_MIN: float = 0.42
const CLEAR_PEAK_MAX: float = 0.76
const RAIN_PEAK_MIN: float = 0.72
const RAIN_PEAK_MAX: float = 1.00

# Organic swell & travelling wave kinematics
const SWELL_RATE_RAD_PER_SEC: float = 1.45
const WAVE_BASE_SPEED: float = 0.6
const WAVE_GUST_SPEED: float = 2.6
const WAVE_SPATIAL_FREQ: float = 0.022
const WAVE_PHASE_WRAP: float = 6283.185307 # 1000 * TAU
const WAVE_ACTIVE_THRESHOLD: float = 0.005
const OVERRIDE_ACTIVE_THRESHOLD: float = 0.01
const ACCUM_EPS: float = 1e-6

# Localized traveling gust patches and 69 px clump-wave kinematics (Step 14C)
const LOCAL_GUST_LOOP_SEC: float = 20.0
const CLUMP_WAVE_PERIOD_SEC: float = 1.54
const CLUMP_WAVE_LENGTH_PX: float = 69.0
const LOCAL_BREEZE_SPREAD: float = 2.2
const LOCAL_CROSS_SPAN_PX: float = 360.0
const LOCAL_GUST_MAX: float = 1.25
const MANUAL_LOCAL_GUST_SPEED: float = 62.0
const MANUAL_LOCAL_GUST_DURATION: float = 4.8
const MANUAL_LOCAL_GUST_FADE_SEC: float = 1.2
const MANUAL_LOCAL_GUST_DEFAULT_RADIUS: float = 48.0

# Precomputed Gaussian / wave constants for zero-pow, AABB-culled localized wind sampling
const _EXP_CUTOFF: float = 18.5
const _SQRT_EXP_CUTOFF: float = 4.301162633521313
const _INV_BREEZE_SPREAD_SQ: float = 1.0 / (LOCAL_BREEZE_SPREAD * LOCAL_BREEZE_SPREAD)
const _INV_BREEZE_HH_SQ: float = 1.0 / (1.6 * 1.6)
const _CLUMP_WAVE_T_SCALE: float = TAU / CLUMP_WAVE_PERIOD_SEC
const _CLUMP_WAVE_AP_SCALE: float = TAU / CLUMP_WAVE_LENGTH_PX
const _LOCAL_CROSS_HALF_PX: float = LOCAL_CROSS_SPAN_PX * 0.5

# Precomputed constants for the 6 deterministic traveling gust bands (matches LOCAL_GUST_PATCHES 1:1)
const _P0_ENTER: float = 18.6
const _P0_SPEED: float = 65.0
const _P0_PATH: float = 1300.0
const _P0_HALF: float = 650.0
const _P0_STR: float = 1.25
const _P0_INV_GL1_SQ: float = 1.0 / (44.0 * 44.0)
const _P0_CUT1: float = 44.0 * _SQRT_EXP_CUTOFF
const _P0_CUT2: float = 44.0 * LOCAL_BREEZE_SPREAD * _SQRT_EXP_CUTOFF

const _P1_ENTER: float = 19.8
const _P1_SPEED: float = 65.0
const _P1_PATH: float = 1300.0
const _P1_HALF: float = 650.0
const _P1_STR: float = 0.50
const _P1_INV_GL1_SQ: float = 1.0 / (26.0 * 26.0)
const _P1_CUT1: float = 26.0 * _SQRT_EXP_CUTOFF
const _P1_CUT2: float = 26.0 * LOCAL_BREEZE_SPREAD * _SQRT_EXP_CUTOFF

const _P2_ENTER: float = 1.5
const _P2_SPEED: float = 60.0
const _P2_PATH: float = 1200.0
const _P2_HALF: float = 600.0
const _P2_CC_OFF: float = 95.0 - _LOCAL_CROSS_HALF_PX
const _P2_STR: float = 0.60
const _P2_INV_GL1_SQ: float = 1.0 / (30.0 * 30.0)
const _P2_INV_HH1_SQ: float = 1.0 / (45.0 * 45.0)
const _P2_CUT1: float = 30.0 * _SQRT_EXP_CUTOFF
const _P2_CUT2: float = 30.0 * LOCAL_BREEZE_SPREAD * _SQRT_EXP_CUTOFF

const _P3_ENTER: float = 6.0
const _P3_SPEED: float = 55.0
const _P3_PATH: float = 1100.0
const _P3_HALF: float = 550.0
const _P3_CC_OFF: float = 150.0 - _LOCAL_CROSS_HALF_PX
const _P3_STR: float = 0.75
const _P3_INV_GL1_SQ: float = 1.0 / (34.0 * 34.0)
const _P3_INV_HH1_SQ: float = 1.0 / (60.0 * 60.0)
const _P3_CUT1: float = 34.0 * _SQRT_EXP_CUTOFF
const _P3_CUT2: float = 34.0 * LOCAL_BREEZE_SPREAD * _SQRT_EXP_CUTOFF

const _P4_ENTER: float = 7.3
const _P4_SPEED: float = 55.0
const _P4_PATH: float = 1100.0
const _P4_HALF: float = 550.0
const _P4_CC_OFF: float = 145.0 - _LOCAL_CROSS_HALF_PX
const _P4_STR: float = 0.90
const _P4_INV_GL1_SQ: float = 1.0 / (30.0 * 30.0)
const _P4_INV_HH1_SQ: float = 1.0 / (65.0 * 65.0)
const _P4_CUT1: float = 30.0 * _SQRT_EXP_CUTOFF
const _P4_CUT2: float = 30.0 * LOCAL_BREEZE_SPREAD * _SQRT_EXP_CUTOFF

const _P5_ENTER: float = 8.5
const _P5_SPEED: float = 50.0
const _P5_PATH: float = 1000.0
const _P5_HALF: float = 500.0
const _P5_CC_OFF: float = 50.0 - _LOCAL_CROSS_HALF_PX
const _P5_STR: float = 0.55
const _P5_INV_GL1_SQ: float = 1.0 / (30.0 * 30.0)
const _P5_INV_HH1_SQ: float = 1.0 / (55.0 * 55.0)
const _P5_CUT1: float = 30.0 * _SQRT_EXP_CUTOFF
const _P5_CUT2: float = 30.0 * LOCAL_BREEZE_SPREAD * _SQRT_EXP_CUTOFF

# Six deterministic traveling gust bands:
# [enter_time_s, speed_px_s, center_cross_px, half_height_px (0 = full band), length_px, strength]
const LOCAL_GUST_PATCHES: Array = [
	[18.6, 65.0, 0.0, 0.0, 44.0, 1.25],
	[19.8, 65.0, 0.0, 0.0, 26.0, 0.50],
	[1.5, 60.0, 95.0, 45.0, 30.0, 0.60],
	[6.0, 55.0, 150.0, 60.0, 34.0, 0.75],
	[7.3, 55.0, 145.0, 65.0, 30.0, 0.90],
	[8.5, 50.0, 50.0, 55.0, 30.0, 0.55],
]

# Static frame-coherent sampler caches (pure deterministic; keyed on exact clock, dir & rev)
static var _sc_t_sec: float = NAN
static var _sc_wave_t: float = 0.0
static var _sc_s0: float = 0.0
static var _sc_s1: float = 0.0
static var _sc_s2: float = 0.0
static var _sc_s3: float = 0.0
static var _sc_s4: float = 0.0
static var _sc_s5: float = 0.0

static var _sc_dir_in_x: float = NAN
static var _sc_dir_in_y: float = NAN
static var _sc_ux: float = 0.9207407489660812
static var _sc_uy: float = 0.3901749264027383

static var _mg_rev: int = 0
static var _mg_cache_state_id: int = -1
static var _mg_cache_t_sec: float = NAN
static var _mg_cache_rev: int = -1
static var _mg_cache_raw_n: int = -1
static var _mg_cache_ux: float = NAN
static var _mg_cache_uy: float = NAN
static var _mg_active_n: int = 0
static var _mg_all_same_dir: bool = true
static var _mg_dir_x: PackedFloat64Array = PackedFloat64Array()
static var _mg_dir_y: PackedFloat64Array = PackedFloat64Array()
static var _mg_front: PackedFloat64Array = PackedFloat64Array()
static var _mg_cc: PackedFloat64Array = PackedFloat64Array()
static var _mg_str_env: PackedFloat64Array = PackedFloat64Array()
static var _mg_inv_gl1_sq: PackedFloat64Array = PackedFloat64Array()
static var _mg_inv_gl2_sq: PackedFloat64Array = PackedFloat64Array()
static var _mg_cut_d1: PackedFloat64Array = PackedFloat64Array()
static var _mg_cut_d2: PackedFloat64Array = PackedFloat64Array()
static var _mg_inv_hh1_sq: PackedFloat64Array = PackedFloat64Array()
static var _mg_inv_hh2_sq: PackedFloat64Array = PackedFloat64Array()
static var _mg_cut_dc1: PackedFloat64Array = PackedFloat64Array()
static var _mg_cut_dc2: PackedFloat64Array = PackedFloat64Array()

var _step_angle_cached: float = NAN
var _step_dir_cached: Vector2 = Vector2(0.9207407489660812, 0.3901749264027383)


static func get_default_wind_dir() -> Vector2:
	return DEFAULT_WIND_DIR.normalized()


static func compute_valley_seed(state: CityStateRef) -> int:
	if state == null:
		return INITIAL_RNG_SEED
	var raw: int = (
		INITIAL_RNG_SEED
		+ maxi(0, state.initial_tree_count) * 7919
		+ state.buildings.size() * 104729
		+ maxi(1, state.day_index) * 31337
	) & 0x7fffffff
	return raw if raw > 0 else INITIAL_RNG_SEED


func reset_state(state: CityStateRef, seed_val: int = INITIAL_RNG_SEED) -> void:
	if state == null:
		return
	var unit_default := get_default_wind_dir()
	state.wind_phase = PHASE_CALM
	state.wind_strength = 0.0
	state.wind_gust = 0.0
	state.wind_dir = unit_default
	state.wind_wave_phase = 0.0
	state.wind_clock_sec = 0.0
	state.wind_rain_active = state.is_raining
	state.wind_override_active = false
	state.wind_override_strength = 0.0
	state.wind_override_dir = unit_default
	state._wind_rng_state = seed_val if seed_val > 0 else INITIAL_RNG_SEED
	state._wind_phase_elapsed = 0.0
	state._wind_phase_duration = -1.0
	state._wind_episode_peak = 0.0
	state._wind_onset_start_strength = 0.0
	state._wind_decay_start_strength = 0.0
	state._wind_onset_dur = 3.5
	state._wind_gust_dur = 10.0
	state._wind_decay_dur = 4.0
	state._wind_swell_time = 0.0
	state._wind_dir_angle = BASE_WIND_ANGLE
	state._wind_dir_target_angle = BASE_WIND_ANGLE
	if not state._wind_localized_gusts.is_empty():
		state._wind_localized_gusts.clear()
		_mg_rev += 1


func set_rain_active(state: CityStateRef, active: bool) -> void:
	if state == null:
		return
	var was_rain := state.wind_rain_active
	state.wind_rain_active = active
	if state.wind_override_active:
		return
	if active and not was_rain:
		if state.wind_phase == PHASE_CALM and state._wind_phase_duration > 0.0:
			var remaining := state._wind_phase_duration - state._wind_phase_elapsed
			if remaining > RAIN_CALM_MAX:
				var short_wait := _rand_range(state, RAIN_CALM_MIN, RAIN_CALM_MAX)
				state._wind_phase_duration = state._wind_phase_elapsed + short_wait
		elif state.wind_phase == PHASE_ONSET or state.wind_phase == PHASE_GUSTING:
			var rain_boost := _rand_range(state, RAIN_PEAK_MIN, RAIN_PEAK_MAX)
			state._wind_episode_peak = maxf(state._wind_episode_peak, rain_boost)


func set_override(
	state: CityStateRef,
	active: bool,
	strength: float = 0.85,
	dir: Vector2 = Vector2(0.92, 0.39)
) -> void:
	if state == null:
		return
	if not active:
		clear_override(state)
		return
	var safe_strength := _sanitize_float(strength, 0.0)
	var clamped := clampf(safe_strength, 0.0, 1.0)
	var unit_dir := _sanitize_dir(dir)
	state.wind_override_active = true
	state.wind_override_strength = clamped
	state.wind_override_dir = unit_dir
	state.wind_phase = PHASE_GUSTING if clamped > OVERRIDE_ACTIVE_THRESHOLD else PHASE_CALM
	state.wind_strength = clamped
	state.wind_gust = clamped
	state.wind_dir = unit_dir
	state._wind_dir_angle = atan2(unit_dir.y, unit_dir.x)
	state._wind_dir_target_angle = state._wind_dir_angle
	if clamped <= OVERRIDE_ACTIVE_THRESHOLD and not state._wind_localized_gusts.is_empty():
		state._wind_localized_gusts.clear()
		_mg_rev += 1


func clear_override(state: CityStateRef) -> void:
	if state == null:
		return
	var was_active := state.wind_override_active
	state.wind_override_active = false
	if not was_active:
		return
	if state.wind_strength > OVERRIDE_ACTIVE_THRESHOLD:
		state.wind_phase = PHASE_DECAY
		state._wind_decay_start_strength = state.wind_strength
		state._wind_phase_elapsed = 0.0
		state._wind_decay_dur = _rand_range(state, DECAY_DUR_MIN, DECAY_DUR_MAX)
		state._wind_phase_duration = state._wind_decay_dur
	else:
		state.wind_phase = PHASE_CALM
		state.wind_strength = 0.0
		state.wind_gust = 0.0
		state._wind_phase_elapsed = 0.0
		state._wind_phase_duration = _pick_calm_duration(state)


func trigger_gust(
	state: CityStateRef,
	peak_strength: float = 0.80,
	duration_sec: float = 10.0,
	dir: Vector2 = Vector2.ZERO
) -> void:
	if state == null:
		return
	state.wind_override_active = false
	var dir_lsq := (dir.x * dir.x + dir.y * dir.y) if (is_finite(dir.x) and is_finite(dir.y)) else 0.0
	if is_finite(dir_lsq) and dir_lsq > 1e-6:
		var unit_dir := _sanitize_dir(dir)
		state.wind_dir = unit_dir
		state._wind_dir_angle = atan2(unit_dir.y, unit_dir.x)
		state._wind_dir_target_angle = state._wind_dir_angle
	else:
		var safe_dir := _sanitize_dir(state.wind_dir)
		state.wind_dir = safe_dir
		if not is_finite(state._wind_dir_angle):
			state._wind_dir_angle = atan2(safe_dir.y, safe_dir.x)
		if not is_finite(state._wind_dir_target_angle):
			state._wind_dir_target_angle = state._wind_dir_angle

	var clamped_peak := clampf(_sanitize_float(peak_strength, 0.80), 0.05, 1.0)
	var hold_dur := maxf(1.0, _sanitize_float(duration_sec, 10.0))
	state._wind_episode_peak = clamped_peak
	state._wind_onset_start_strength = clampf(_sanitize_float(state.wind_strength, 0.0), 0.0, 1.0)
	state._wind_onset_dur = _rand_range(state, ONSET_DUR_MIN, 3.5)
	state._wind_gust_dur = hold_dur
	state._wind_decay_dur = _rand_range(state, DECAY_DUR_MIN, DECAY_DUR_MAX)
	state.wind_phase = PHASE_ONSET
	state._wind_phase_elapsed = 0.0
	state._wind_phase_duration = state._wind_onset_dur


func step(state: CityStateRef, dt: float) -> void:
	if state == null or not is_finite(dt) or dt <= 0.0:
		return

	if not is_finite(state.wind_clock_sec):
		state.wind_clock_sec = 0.0
	if not is_finite(state.wind_strength):
		state.wind_strength = 0.0
	if not is_finite(state.wind_gust):
		state.wind_gust = 0.0
	if not is_finite(state.wind_wave_phase):
		state.wind_wave_phase = 0.0
	if not is_finite(state._wind_phase_elapsed):
		state._wind_phase_elapsed = 0.0
	if not is_finite(state._wind_phase_duration):
		state._wind_phase_duration = -1.0
	if not is_finite(state._wind_episode_peak):
		state._wind_episode_peak = 0.0
	if not is_finite(state._wind_onset_start_strength):
		state._wind_onset_start_strength = 0.0
	if not is_finite(state._wind_decay_start_strength):
		state._wind_decay_start_strength = 0.0
	if not is_finite(state._wind_onset_dur) or state._wind_onset_dur <= 0.0:
		state._wind_onset_dur = 3.5
	if not is_finite(state._wind_gust_dur) or state._wind_gust_dur <= 0.0:
		state._wind_gust_dur = 10.0
	if not is_finite(state._wind_decay_dur) or state._wind_decay_dur <= 0.0:
		state._wind_decay_dur = 4.0
	if not is_finite(state._wind_swell_time):
		state._wind_swell_time = 0.0
	if not is_finite(state._wind_dir_angle):
		state._wind_dir_angle = BASE_WIND_ANGLE
	if not is_finite(state._wind_dir_target_angle):
		state._wind_dir_target_angle = state._wind_dir_angle

	state.wind_clock_sec += dt
	_prune_expired_localized_gusts(state)

	if state.wind_override_active:
		var ov_strength := clampf(_sanitize_float(state.wind_override_strength, 0.0), 0.0, 1.0)
		var ov_dir := _sanitize_dir(state.wind_override_dir)
		state.wind_override_strength = ov_strength
		state.wind_override_dir = ov_dir
		state.wind_phase = PHASE_GUSTING if ov_strength > OVERRIDE_ACTIVE_THRESHOLD else PHASE_CALM
		state.wind_strength = ov_strength
		state.wind_gust = ov_strength
		state.wind_dir = ov_dir
		_advance_wave_phase(state, dt)
		return

	# Initialize initial calm timer lazily on first step so rain/season presets apply cleanly
	if state._wind_phase_duration <= 0.0:
		if state.wind_phase == PHASE_CALM:
			state._wind_phase_duration = _pick_calm_duration(state)
		elif state.wind_phase == PHASE_ONSET:
			state._wind_phase_duration = maxf(0.1, state._wind_onset_dur)
		elif state.wind_phase == PHASE_GUSTING:
			state._wind_phase_duration = maxf(0.1, state._wind_gust_dur)
		else:
			state._wind_phase_duration = maxf(0.1, state._wind_decay_dur)

	# Smoothly drift prevailing wind direction toward target angle
	if not is_equal_approx(state._wind_dir_angle, state._wind_dir_target_angle):
		state._wind_dir_angle = move_toward(
			state._wind_dir_angle,
			state._wind_dir_target_angle,
			DIR_SLEW_RAD_PER_SEC * dt
		)
	var ang: float = state._wind_dir_angle
	if ang != _step_angle_cached:
		_step_angle_cached = ang
		_step_dir_cached = _sanitize_dir(Vector2(cos(ang), sin(ang)))
	state.wind_dir = _step_dir_cached

	state._wind_phase_elapsed += dt

	match state.wind_phase:
		PHASE_CALM:
			state.wind_strength = 0.0
			state.wind_gust = 0.0
			if state._wind_phase_elapsed + ACCUM_EPS >= state._wind_phase_duration:
				var excess := maxf(0.0, state._wind_phase_elapsed - state._wind_phase_duration)
				_begin_natural_episode(state, excess)

		PHASE_ONSET:
			state._wind_swell_time += dt * SWELL_RATE_RAD_PER_SEC
			var dur := maxf(0.001, state._wind_phase_duration)
			var t := clampf(state._wind_phase_elapsed / dur, 0.0, 1.0)
			var ease_in := t * t * (3.0 - 2.0 * t)
			state.wind_strength = lerpf(state._wind_onset_start_strength, state._wind_episode_peak, ease_in)
			state.wind_gust = _compute_swelled_gust(state.wind_strength, state._wind_swell_time)
			if state._wind_phase_elapsed + ACCUM_EPS >= state._wind_phase_duration:
				var excess := maxf(0.0, state._wind_phase_elapsed - state._wind_phase_duration)
				state.wind_phase = PHASE_GUSTING
				state._wind_phase_elapsed = excess
				state._wind_phase_duration = maxf(1.0, state._wind_gust_dur)
				state.wind_strength = state._wind_episode_peak
				state.wind_gust = _compute_swelled_gust(state.wind_strength, state._wind_swell_time)

		PHASE_GUSTING:
			state._wind_swell_time += dt * SWELL_RATE_RAD_PER_SEC
			state.wind_strength = move_toward(state.wind_strength, state._wind_episode_peak, 0.35 * dt)
			state.wind_gust = _compute_swelled_gust(state.wind_strength, state._wind_swell_time)
			if state._wind_phase_elapsed + ACCUM_EPS >= state._wind_phase_duration:
				var excess := maxf(0.0, state._wind_phase_elapsed - state._wind_phase_duration)
				state.wind_phase = PHASE_DECAY
				state._wind_decay_start_strength = state.wind_strength
				state._wind_phase_elapsed = excess
				state._wind_phase_duration = maxf(0.5, state._wind_decay_dur)

		PHASE_DECAY:
			state._wind_swell_time += dt * SWELL_RATE_RAD_PER_SEC
			var dur := maxf(0.001, state._wind_phase_duration)
			var t := clampf(state._wind_phase_elapsed / dur, 0.0, 1.0)
			var ease_out := 1.0 - (t * t * (3.0 - 2.0 * t))
			state.wind_strength = state._wind_decay_start_strength * ease_out
			state.wind_gust = _compute_swelled_gust(state.wind_strength, state._wind_swell_time)
			if state._wind_phase_elapsed + ACCUM_EPS >= state._wind_phase_duration:
				var excess := maxf(0.0, state._wind_phase_elapsed - state._wind_phase_duration)
				state.wind_phase = PHASE_CALM
				state.wind_strength = 0.0
				state.wind_gust = 0.0
				state._wind_phase_elapsed = excess
				state._wind_phase_duration = _pick_calm_duration(state)
				_drift_prevailing_direction(state)

		_:
			state.wind_phase = PHASE_CALM
			state.wind_strength = 0.0
			state.wind_gust = 0.0
			state._wind_phase_elapsed = 0.0
			state._wind_phase_duration = _pick_calm_duration(state)

	_advance_wave_phase(state, dt)


static func sample_gust_at(state: CityStateRef, world_pos: Vector2) -> float:
	if state == null or not is_finite(state.wind_gust) or state.wind_gust <= 0.0:
		return 0.0
	if not is_finite(world_pos.x) or not is_finite(world_pos.y):
		return 0.0
	var d_in: Vector2 = _sanitize_dir(state.wind_dir)
	if d_in.x != _sc_dir_in_x or d_in.y != _sc_dir_in_y:
		_sync_dir_cache(d_in)
	var wp: float = _sanitize_float(state.wind_wave_phase, 0.0)
	var spatial: float = 0.72 + 0.28 * sin((world_pos.x * _sc_ux + world_pos.y * _sc_uy) * WAVE_SPATIAL_FREQ - wp)
	return clampf(state.wind_gust * spatial, 0.0, 1.0)


static func project_wind_dir_to_screen(logical_dir: Vector2, rot_index: int = 0) -> Vector2:
	var d: Vector2 = logical_dir
	if not is_finite(d.x) or not is_finite(d.y) or d.length_squared() < 1e-6:
		d = DEFAULT_WIND_DIR
	d = d.normalized()
	var u: float = d.x
	var v: float = d.y
	match posmod(rot_index, 4):
		1:
			u = -d.y
			v = d.x
		2:
			u = -d.x
			v = -d.y
		3:
			u = d.y
			v = -d.x
	var iso := Vector2(u - v, (u + v) * 0.5)
	if not is_finite(iso.x) or not is_finite(iso.y) or iso.length_squared() < 1e-6:
		return DEFAULT_WIND_DIR.normalized()
	return iso.normalized()


static func get_screen_wind_dir(state: CityStateRef, rot_index: int = 0) -> Vector2:
	var raw_dir: Vector2 = state.wind_dir if state != null else DEFAULT_WIND_DIR
	return project_wind_dir_to_screen(raw_dir, rot_index)


static func get_screen_wind_sign(state: CityStateRef, rot_index: int = 0) -> float:
	var sd := get_screen_wind_dir(state, rot_index)
	if absf(sd.x) > 1e-4:
		return -1.0 if sd.x < 0.0 else 1.0
	return -1.0 if sd.y < 0.0 else 1.0


static func _resolve_sample_dir(state: CityStateRef, sample_dir: Vector2) -> Vector2:
	if is_finite(sample_dir.x) and is_finite(sample_dir.y):
		var lsq := sample_dir.x * sample_dir.x + sample_dir.y * sample_dir.y
		if is_finite(lsq) and lsq > 1e-6:
			return sample_dir
	return _sanitize_dir(state.wind_dir) if state != null else DEFAULT_WIND_DIR.normalized()


static func trigger_localized_gust(
	state: CityStateRef,
	world_pos: Vector2,
	strength: float = 1.15,
	radius: float = MANUAL_LOCAL_GUST_DEFAULT_RADIUS,
	dir_override: Vector2 = Vector2.ZERO
) -> void:
	if state == null or not is_finite(world_pos.x) or not is_finite(world_pos.y):
		return
	var raw_dir := _resolve_sample_dir(state, dir_override)
	var unit_dir := _sanitize_dir(raw_dir)
	var perp_dir := Vector2(-unit_dir.y, unit_dir.x)
	var clamped_radius := clampf(_sanitize_float(radius, MANUAL_LOCAL_GUST_DEFAULT_RADIUS), 8.0, 512.0)
	var clamped_strength := clampf(_sanitize_float(strength, 1.15), 0.05, LOCAL_GUST_MAX)
	if not is_finite(state.wind_clock_sec):
		state.wind_clock_sec = 0.0
	var origin_along := world_pos.dot(unit_dir)
	var center_cross := world_pos.dot(perp_dir)
	if not is_finite(origin_along) or not is_finite(center_cross):
		return
	state._wind_localized_gusts.append({
		"dir": unit_dir,
		"origin_along": origin_along,
		"center_cross": center_cross,
		"t_start": state.wind_clock_sec,
		"speed": MANUAL_LOCAL_GUST_SPEED,
		"length": clamped_radius,
		"half_height": clamped_radius * 2.0,
		"strength": clamped_strength,
		"duration": MANUAL_LOCAL_GUST_DURATION,
	})
	_mg_rev += 1


static func invalidate_localized_gust_cache() -> void:
	_mg_rev += 1


static func clear_localized_gusts(state: CityStateRef) -> void:
	if state == null:
		return
	if not state._wind_localized_gusts.is_empty():
		state._wind_localized_gusts.clear()
		_mg_rev += 1


static func has_active_localized_wind(state: CityStateRef) -> bool:
	if state == null:
		return false
	return (state.wind_phase != PHASE_CALM and state.wind_strength > 0.0) or not state._wind_localized_gusts.is_empty()


static func sample_localized_gust(state: CityStateRef, world_pos: Vector2, sample_dir: Vector2 = Vector2.ZERO) -> float:
	if state == null or not is_finite(world_pos.x) or not is_finite(world_pos.y):
		return 0.0
	var ambient_env: float = 0.0
	if state.wind_phase != PHASE_CALM and is_finite(state.wind_strength) and state.wind_strength > 0.0:
		ambient_env = clampf(state.wind_strength, 0.0, 1.0)
	var has_mg: bool = not state._wind_localized_gusts.is_empty()
	if ambient_env <= 0.0 and not has_mg:
		return 0.0
	var t_sec: float = _sanitize_float(state.wind_clock_sec, 0.0)
	var d_in: Vector2 = _resolve_sample_dir(state, sample_dir)
	if d_in.x != _sc_dir_in_x or d_in.y != _sc_dir_in_y:
		_sync_dir_cache(d_in)
	if t_sec != _sc_t_sec:
		_sync_time_cache(t_sec)
	var ux: float = _sc_ux
	var uy: float = _sc_uy
	var wx: float = world_pos.x
	var wy: float = world_pos.y
	var ap: float = wx * ux + wy * uy
	var cp: float = wy * ux - wx * uy
	var total: float = 0.0
	if ambient_env > 0.0:
		var amb: float = 0.0
		var d: float = fposmod(ap - _sc_s0, _P0_PATH) - _P0_HALF
		if absf(d) < _P0_CUT1:
			amb += _P0_STR * exp(-(d * d * _P0_INV_GL1_SQ))
		d = fposmod(ap - _sc_s1, _P1_PATH) - _P1_HALF
		if absf(d) < _P1_CUT1:
			amb += _P1_STR * exp(-(d * d * _P1_INV_GL1_SQ))
		d = fposmod(ap - _sc_s2, _P2_PATH) - _P2_HALF
		if absf(d) < _P2_CUT1:
			var dc: float = fposmod(cp - _P2_CC_OFF, LOCAL_CROSS_SPAN_PX) - _LOCAL_CROSS_HALF_PX
			var arg: float = d * d * _P2_INV_GL1_SQ + dc * dc * _P2_INV_HH1_SQ
			if arg < _EXP_CUTOFF:
				amb += _P2_STR * exp(-arg)
		d = fposmod(ap - _sc_s3, _P3_PATH) - _P3_HALF
		if absf(d) < _P3_CUT1:
			var dc: float = fposmod(cp - _P3_CC_OFF, LOCAL_CROSS_SPAN_PX) - _LOCAL_CROSS_HALF_PX
			var arg: float = d * d * _P3_INV_GL1_SQ + dc * dc * _P3_INV_HH1_SQ
			if arg < _EXP_CUTOFF:
				amb += _P3_STR * exp(-arg)
		d = fposmod(ap - _sc_s4, _P4_PATH) - _P4_HALF
		if absf(d) < _P4_CUT1:
			var dc: float = fposmod(cp - _P4_CC_OFF, LOCAL_CROSS_SPAN_PX) - _LOCAL_CROSS_HALF_PX
			var arg: float = d * d * _P4_INV_GL1_SQ + dc * dc * _P4_INV_HH1_SQ
			if arg < _EXP_CUTOFF:
				amb += _P4_STR * exp(-arg)
		d = fposmod(ap - _sc_s5, _P5_PATH) - _P5_HALF
		if absf(d) < _P5_CUT1:
			var dc: float = fposmod(cp - _P5_CC_OFF, LOCAL_CROSS_SPAN_PX) - _LOCAL_CROSS_HALF_PX
			var arg: float = d * d * _P5_INV_GL1_SQ + dc * dc * _P5_INV_HH1_SQ
			if arg < _EXP_CUTOFF:
				amb += _P5_STR * exp(-arg)
		total = amb * ambient_env
	if has_mg:
		_sync_mg_cache(state, t_sec, ux, uy)
		var mg_n: int = _mg_active_n
		if mg_n > 0:
			var mg_front := _mg_front
			var mg_cc := _mg_cc
			var mg_se := _mg_str_env
			var mg_inv_gl1 := _mg_inv_gl1_sq
			var mg_cut_d1 := _mg_cut_d1
			var mg_inv_hh1 := _mg_inv_hh1_sq
			var mg_cut_dc1 := _mg_cut_dc1
			if _mg_all_same_dir:
				for k in range(mg_n):
					var dm: float = ap - mg_front[k]
					if absf(dm) >= mg_cut_d1[k]:
						continue
					var inv_h: float = mg_inv_hh1[k]
					var arg: float = dm * dm * mg_inv_gl1[k]
					if inv_h > 0.0:
						var dcm: float = cp - mg_cc[k]
						if absf(dcm) >= mg_cut_dc1[k]:
							continue
						arg += dcm * dcm * inv_h
						if arg >= _EXP_CUTOFF:
							continue
					total += mg_se[k] * exp(-arg)
			else:
				var mg_dx := _mg_dir_x
				var mg_dy := _mg_dir_y
				for k in range(mg_n):
					var dux: float = mg_dx[k]
					var duy: float = mg_dy[k]
					var dm: float = wx * dux + wy * duy - mg_front[k]
					if absf(dm) >= mg_cut_d1[k]:
						continue
					var inv_h: float = mg_inv_hh1[k]
					var arg: float = dm * dm * mg_inv_gl1[k]
					if inv_h > 0.0:
						var dcm: float = wy * dux - wx * duy - mg_cc[k]
						if absf(dcm) >= mg_cut_dc1[k]:
							continue
						arg += dcm * dcm * inv_h
						if arg >= _EXP_CUTOFF:
							continue
					total += mg_se[k] * exp(-arg)
	return clampf(total, 0.0, LOCAL_GUST_MAX)


static func sample_localized_breeze(state: CityStateRef, world_pos: Vector2, sample_dir: Vector2 = Vector2.ZERO) -> float:
	if state == null or not is_finite(world_pos.x) or not is_finite(world_pos.y):
		return 0.0
	var ambient_env: float = 0.0
	if state.wind_phase != PHASE_CALM and is_finite(state.wind_strength) and state.wind_strength > 0.0:
		ambient_env = clampf(state.wind_strength, 0.0, 1.0)
	var has_mg: bool = not state._wind_localized_gusts.is_empty()
	if ambient_env <= 0.0 and not has_mg:
		return 0.0
	var t_sec: float = _sanitize_float(state.wind_clock_sec, 0.0)
	var d_in: Vector2 = _resolve_sample_dir(state, sample_dir)
	if d_in.x != _sc_dir_in_x or d_in.y != _sc_dir_in_y:
		_sync_dir_cache(d_in)
	if t_sec != _sc_t_sec:
		_sync_time_cache(t_sec)
	var ux: float = _sc_ux
	var uy: float = _sc_uy
	var wx: float = world_pos.x
	var wy: float = world_pos.y
	var ap: float = wx * ux + wy * uy
	var cp: float = wy * ux - wx * uy
	var total: float = 0.0
	if ambient_env > 0.0:
		var amb: float = 0.0
		var d: float = fposmod(ap - _sc_s0, _P0_PATH) - _P0_HALF
		if absf(d) < _P0_CUT2:
			amb += _P0_STR * exp(-(d * d * (_P0_INV_GL1_SQ * _INV_BREEZE_SPREAD_SQ)))
		d = fposmod(ap - _sc_s1, _P1_PATH) - _P1_HALF
		if absf(d) < _P1_CUT2:
			amb += _P1_STR * exp(-(d * d * (_P1_INV_GL1_SQ * _INV_BREEZE_SPREAD_SQ)))
		d = fposmod(ap - _sc_s2, _P2_PATH) - _P2_HALF
		if absf(d) < _P2_CUT2:
			var dc: float = fposmod(cp - _P2_CC_OFF, LOCAL_CROSS_SPAN_PX) - _LOCAL_CROSS_HALF_PX
			var arg: float = d * d * (_P2_INV_GL1_SQ * _INV_BREEZE_SPREAD_SQ) + dc * dc * (_P2_INV_HH1_SQ * _INV_BREEZE_HH_SQ)
			if arg < _EXP_CUTOFF:
				amb += _P2_STR * exp(-arg)
		d = fposmod(ap - _sc_s3, _P3_PATH) - _P3_HALF
		if absf(d) < _P3_CUT2:
			var dc: float = fposmod(cp - _P3_CC_OFF, LOCAL_CROSS_SPAN_PX) - _LOCAL_CROSS_HALF_PX
			var arg: float = d * d * (_P3_INV_GL1_SQ * _INV_BREEZE_SPREAD_SQ) + dc * dc * (_P3_INV_HH1_SQ * _INV_BREEZE_HH_SQ)
			if arg < _EXP_CUTOFF:
				amb += _P3_STR * exp(-arg)
		d = fposmod(ap - _sc_s4, _P4_PATH) - _P4_HALF
		if absf(d) < _P4_CUT2:
			var dc: float = fposmod(cp - _P4_CC_OFF, LOCAL_CROSS_SPAN_PX) - _LOCAL_CROSS_HALF_PX
			var arg: float = d * d * (_P4_INV_GL1_SQ * _INV_BREEZE_SPREAD_SQ) + dc * dc * (_P4_INV_HH1_SQ * _INV_BREEZE_HH_SQ)
			if arg < _EXP_CUTOFF:
				amb += _P4_STR * exp(-arg)
		d = fposmod(ap - _sc_s5, _P5_PATH) - _P5_HALF
		if absf(d) < _P5_CUT2:
			var dc: float = fposmod(cp - _P5_CC_OFF, LOCAL_CROSS_SPAN_PX) - _LOCAL_CROSS_HALF_PX
			var arg: float = d * d * (_P5_INV_GL1_SQ * _INV_BREEZE_SPREAD_SQ) + dc * dc * (_P5_INV_HH1_SQ * _INV_BREEZE_HH_SQ)
			if arg < _EXP_CUTOFF:
				amb += _P5_STR * exp(-arg)
		total = amb * ambient_env
	if has_mg:
		_sync_mg_cache(state, t_sec, ux, uy)
		var mg_n: int = _mg_active_n
		if mg_n > 0:
			var mg_front := _mg_front
			var mg_cc := _mg_cc
			var mg_se := _mg_str_env
			var mg_inv_gl2 := _mg_inv_gl2_sq
			var mg_cut_d2 := _mg_cut_d2
			var mg_inv_hh2 := _mg_inv_hh2_sq
			var mg_cut_dc2 := _mg_cut_dc2
			if _mg_all_same_dir:
				for k in range(mg_n):
					var dm: float = ap - mg_front[k]
					if absf(dm) >= mg_cut_d2[k]:
						continue
					var inv_h: float = mg_inv_hh2[k]
					var arg: float = dm * dm * mg_inv_gl2[k]
					if inv_h > 0.0:
						var dcm: float = cp - mg_cc[k]
						if absf(dcm) >= mg_cut_dc2[k]:
							continue
						arg += dcm * dcm * inv_h
						if arg >= _EXP_CUTOFF:
							continue
					total += mg_se[k] * exp(-arg)
			else:
				var mg_dx := _mg_dir_x
				var mg_dy := _mg_dir_y
				for k in range(mg_n):
					var dux: float = mg_dx[k]
					var duy: float = mg_dy[k]
					var dm: float = wx * dux + wy * duy - mg_front[k]
					if absf(dm) >= mg_cut_d2[k]:
						continue
					var inv_h: float = mg_inv_hh2[k]
					var arg: float = dm * dm * mg_inv_gl2[k]
					if inv_h > 0.0:
						var dcm: float = wy * dux - wx * duy - mg_cc[k]
						if absf(dcm) >= mg_cut_dc2[k]:
							continue
						arg += dcm * dcm * inv_h
						if arg >= _EXP_CUTOFF:
							continue
					total += mg_se[k] * exp(-arg)
	return clampf(1.6 * total, 0.0, 1.0)


static func sample_clump_wave_phase(state: CityStateRef, world_pos: Vector2, sample_dir: Vector2 = Vector2.ZERO) -> float:
	if state == null or not is_finite(world_pos.x) or not is_finite(world_pos.y):
		return 0.0
	var d_in: Vector2 = _resolve_sample_dir(state, sample_dir)
	if d_in.x != _sc_dir_in_x or d_in.y != _sc_dir_in_y:
		_sync_dir_cache(d_in)
	var t_sec: float = _sanitize_float(state.wind_clock_sec, 0.0)
	if t_sec != _sc_t_sec:
		_sync_time_cache(t_sec)
	return _sc_wave_t - (world_pos.x * _sc_ux + world_pos.y * _sc_uy) * _CLUMP_WAVE_AP_SCALE


## Single-pass combined sampler returning Vector2(gust, breeze) with cached wind_dir/fronts
## and AABB/exp-cutoff early-outs. Ideal for tree foot wake checks.
static func sample_localized_gust_breeze(state: CityStateRef, world_pos: Vector2, sample_dir: Vector2 = Vector2.ZERO) -> Vector2:
	if state == null or not is_finite(world_pos.x) or not is_finite(world_pos.y):
		return Vector2.ZERO
	var ambient_env: float = 0.0
	if state.wind_phase != PHASE_CALM and is_finite(state.wind_strength) and state.wind_strength > 0.0:
		ambient_env = clampf(state.wind_strength, 0.0, 1.0)
	var has_mg: bool = not state._wind_localized_gusts.is_empty()
	if ambient_env <= 0.0 and not has_mg:
		return Vector2.ZERO
	var t_sec: float = _sanitize_float(state.wind_clock_sec, 0.0)
	var d_in: Vector2 = _resolve_sample_dir(state, sample_dir)
	if d_in.x != _sc_dir_in_x or d_in.y != _sc_dir_in_y:
		_sync_dir_cache(d_in)
	if t_sec != _sc_t_sec:
		_sync_time_cache(t_sec)
	var ux: float = _sc_ux
	var uy: float = _sc_uy
	var wx: float = world_pos.x
	var wy: float = world_pos.y
	var ap: float = wx * ux + wy * uy
	var cp: float = wy * ux - wx * uy
	return _sample_localized_pair_fast(state, t_sec, ux, uy, wx, wy, ap, cp, ambient_env, has_mg)


## Single-pass combined sampler returning Vector3(gust, breeze, wave_phase) matching
## Vector3(sample_localized_gust, sample_localized_breeze, sample_clump_wave_phase).
static func sample_localized_wind_vec3(state: CityStateRef, world_pos: Vector2, sample_dir: Vector2 = Vector2.ZERO) -> Vector3:
	if state == null or not is_finite(world_pos.x) or not is_finite(world_pos.y):
		return Vector3.ZERO
	var t_sec: float = _sanitize_float(state.wind_clock_sec, 0.0)
	var d_in: Vector2 = _resolve_sample_dir(state, sample_dir)
	if d_in.x != _sc_dir_in_x or d_in.y != _sc_dir_in_y:
		_sync_dir_cache(d_in)
	if t_sec != _sc_t_sec:
		_sync_time_cache(t_sec)
	var ux: float = _sc_ux
	var uy: float = _sc_uy
	var wx: float = world_pos.x
	var wy: float = world_pos.y
	var ap: float = wx * ux + wy * uy
	var wave_phase: float = _sc_wave_t - ap * _CLUMP_WAVE_AP_SCALE

	var ambient_env: float = 0.0
	if state.wind_phase != PHASE_CALM and is_finite(state.wind_strength) and state.wind_strength > 0.0:
		ambient_env = clampf(state.wind_strength, 0.0, 1.0)
	var has_mg: bool = not state._wind_localized_gusts.is_empty()
	if ambient_env <= 0.0 and not has_mg:
		return Vector3(0.0, 0.0, wave_phase)

	var cp: float = wy * ux - wx * uy
	var gb: Vector2 = _sample_localized_pair_fast(state, t_sec, ux, uy, wx, wy, ap, cp, ambient_env, has_mg)
	return Vector3(gb.x, gb.y, wave_phase)


static func _sample_localized_pair_fast(
	state: CityStateRef,
	t_sec: float,
	ux: float,
	uy: float,
	wx: float,
	wy: float,
	ap: float,
	cp: float,
	ambient_env: float,
	has_mg: bool
) -> Vector2:
	var gust_sum: float = 0.0
	var breeze_sum: float = 0.0

	if ambient_env > 0.0:
		var ag: float = 0.0
		var ab: float = 0.0
		var d: float = fposmod(ap - _sc_s0, _P0_PATH) - _P0_HALF
		if absf(d) < _P0_CUT2:
			var u1: float = d * d * _P0_INV_GL1_SQ
			ab += _P0_STR * exp(-(u1 * _INV_BREEZE_SPREAD_SQ))
			if u1 < _EXP_CUTOFF:
				ag += _P0_STR * exp(-u1)
		d = fposmod(ap - _sc_s1, _P1_PATH) - _P1_HALF
		if absf(d) < _P1_CUT2:
			var u1: float = d * d * _P1_INV_GL1_SQ
			ab += _P1_STR * exp(-(u1 * _INV_BREEZE_SPREAD_SQ))
			if u1 < _EXP_CUTOFF:
				ag += _P1_STR * exp(-u1)
		d = fposmod(ap - _sc_s2, _P2_PATH) - _P2_HALF
		if absf(d) < _P2_CUT2:
			var dc: float = fposmod(cp - _P2_CC_OFF, LOCAL_CROSS_SPAN_PX) - _LOCAL_CROSS_HALF_PX
			var u1: float = d * d * _P2_INV_GL1_SQ
			var v1: float = dc * dc * _P2_INV_HH1_SQ
			var arg2: float = u1 * _INV_BREEZE_SPREAD_SQ + v1 * _INV_BREEZE_HH_SQ
			if arg2 < _EXP_CUTOFF:
				ab += _P2_STR * exp(-arg2)
				var arg1: float = u1 + v1
				if arg1 < _EXP_CUTOFF:
					ag += _P2_STR * exp(-arg1)
		d = fposmod(ap - _sc_s3, _P3_PATH) - _P3_HALF
		if absf(d) < _P3_CUT2:
			var dc: float = fposmod(cp - _P3_CC_OFF, LOCAL_CROSS_SPAN_PX) - _LOCAL_CROSS_HALF_PX
			var u1: float = d * d * _P3_INV_GL1_SQ
			var v1: float = dc * dc * _P3_INV_HH1_SQ
			var arg2: float = u1 * _INV_BREEZE_SPREAD_SQ + v1 * _INV_BREEZE_HH_SQ
			if arg2 < _EXP_CUTOFF:
				ab += _P3_STR * exp(-arg2)
				var arg1: float = u1 + v1
				if arg1 < _EXP_CUTOFF:
					ag += _P3_STR * exp(-arg1)
		d = fposmod(ap - _sc_s4, _P4_PATH) - _P4_HALF
		if absf(d) < _P4_CUT2:
			var dc: float = fposmod(cp - _P4_CC_OFF, LOCAL_CROSS_SPAN_PX) - _LOCAL_CROSS_HALF_PX
			var u1: float = d * d * _P4_INV_GL1_SQ
			var v1: float = dc * dc * _P4_INV_HH1_SQ
			var arg2: float = u1 * _INV_BREEZE_SPREAD_SQ + v1 * _INV_BREEZE_HH_SQ
			if arg2 < _EXP_CUTOFF:
				ab += _P4_STR * exp(-arg2)
				var arg1: float = u1 + v1
				if arg1 < _EXP_CUTOFF:
					ag += _P4_STR * exp(-arg1)
		d = fposmod(ap - _sc_s5, _P5_PATH) - _P5_HALF
		if absf(d) < _P5_CUT2:
			var dc: float = fposmod(cp - _P5_CC_OFF, LOCAL_CROSS_SPAN_PX) - _LOCAL_CROSS_HALF_PX
			var u1: float = d * d * _P5_INV_GL1_SQ
			var v1: float = dc * dc * _P5_INV_HH1_SQ
			var arg2: float = u1 * _INV_BREEZE_SPREAD_SQ + v1 * _INV_BREEZE_HH_SQ
			if arg2 < _EXP_CUTOFF:
				ab += _P5_STR * exp(-arg2)
				var arg1: float = u1 + v1
				if arg1 < _EXP_CUTOFF:
					ag += _P5_STR * exp(-arg1)
		gust_sum = ag * ambient_env
		breeze_sum = ab * ambient_env

	if has_mg:
		_sync_mg_cache(state, t_sec, ux, uy)
		var mg_n: int = _mg_active_n
		if mg_n > 0:
			var mg_front := _mg_front
			var mg_cc := _mg_cc
			var mg_se := _mg_str_env
			var mg_inv_gl1 := _mg_inv_gl1_sq
			var mg_inv_gl2 := _mg_inv_gl2_sq
			var mg_cut_d2 := _mg_cut_d2
			var mg_inv_hh1 := _mg_inv_hh1_sq
			var mg_inv_hh2 := _mg_inv_hh2_sq
			var mg_cut_dc2 := _mg_cut_dc2
			if _mg_all_same_dir:
				for k in range(mg_n):
					var dm: float = ap - mg_front[k]
					if absf(dm) >= mg_cut_d2[k]:
						continue
					var inv_h1: float = mg_inv_hh1[k]
					var v1: float = 0.0
					var v2: float = 0.0
					if inv_h1 > 0.0:
						var dcm: float = cp - mg_cc[k]
						if absf(dcm) >= mg_cut_dc2[k]:
							continue
						var dcm_sq: float = dcm * dcm
						v1 = dcm_sq * inv_h1
						v2 = dcm_sq * mg_inv_hh2[k]
					var dm_sq: float = dm * dm
					var arg2: float = dm_sq * mg_inv_gl2[k] + v2
					if arg2 < _EXP_CUTOFF:
						var se: float = mg_se[k]
						breeze_sum += se * exp(-arg2)
						var arg1: float = dm_sq * mg_inv_gl1[k] + v1
						if arg1 < _EXP_CUTOFF:
							gust_sum += se * exp(-arg1)
			else:
				var mg_dx := _mg_dir_x
				var mg_dy := _mg_dir_y
				for k in range(mg_n):
					var dux: float = mg_dx[k]
					var duy: float = mg_dy[k]
					var dm: float = wx * dux + wy * duy - mg_front[k]
					if absf(dm) >= mg_cut_d2[k]:
						continue
					var inv_h1: float = mg_inv_hh1[k]
					var v1: float = 0.0
					var v2: float = 0.0
					if inv_h1 > 0.0:
						var dcm: float = wy * dux - wx * duy - mg_cc[k]
						if absf(dcm) >= mg_cut_dc2[k]:
							continue
						var dcm_sq: float = dcm * dcm
						v1 = dcm_sq * inv_h1
						v2 = dcm_sq * mg_inv_hh2[k]
					var dm_sq: float = dm * dm
					var arg2: float = dm_sq * mg_inv_gl2[k] + v2
					if arg2 < _EXP_CUTOFF:
						var se: float = mg_se[k]
						breeze_sum += se * exp(-arg2)
						var arg1: float = dm_sq * mg_inv_gl1[k] + v1
						if arg1 < _EXP_CUTOFF:
							gust_sum += se * exp(-arg1)

	return Vector2(clampf(gust_sum, 0.0, LOCAL_GUST_MAX), clampf(1.6 * breeze_sum, 0.0, 1.0))


static func _sync_dir_cache(d_in: Vector2) -> void:
	var unit := _sanitize_dir(d_in)
	_sc_dir_in_x = d_in.x if is_finite(d_in.x) else unit.x
	_sc_dir_in_y = d_in.y if is_finite(d_in.y) else unit.y
	_sc_ux = unit.x
	_sc_uy = unit.y


static func _sync_time_cache(t_sec: float) -> void:
	var safe_t := _sanitize_float(t_sec, 0.0)
	_sc_t_sec = safe_t
	_sc_wave_t = safe_t * _CLUMP_WAVE_T_SCALE
	_sc_s0 = _P0_SPEED * (safe_t - _P0_ENTER) - _P0_HALF
	_sc_s1 = _P1_SPEED * (safe_t - _P1_ENTER) - _P1_HALF
	_sc_s2 = _P2_SPEED * (safe_t - _P2_ENTER) - _P2_HALF
	_sc_s3 = _P3_SPEED * (safe_t - _P3_ENTER) - _P3_HALF
	_sc_s4 = _P4_SPEED * (safe_t - _P4_ENTER) - _P4_HALF
	_sc_s5 = _P5_SPEED * (safe_t - _P5_ENTER) - _P5_HALF


static func _sync_mg_cache(state: CityStateRef, t_sec: float, ux: float, uy: float) -> void:
	var sid: int = state.get_instance_id()
	var raw_n: int = state._wind_localized_gusts.size()
	if (
		sid == _mg_cache_state_id
		and t_sec == _mg_cache_t_sec
		and _mg_rev == _mg_cache_rev
		and raw_n == _mg_cache_raw_n
		and ux == _mg_cache_ux
		and uy == _mg_cache_uy
	):
		return
	_mg_cache_state_id = sid
	_mg_cache_t_sec = t_sec
	_mg_cache_rev = _mg_rev
	_mg_cache_raw_n = raw_n
	_mg_cache_ux = ux
	_mg_cache_uy = uy

	if _mg_front.size() < raw_n:
		_mg_dir_x.resize(raw_n)
		_mg_dir_y.resize(raw_n)
		_mg_front.resize(raw_n)
		_mg_cc.resize(raw_n)
		_mg_str_env.resize(raw_n)
		_mg_inv_gl1_sq.resize(raw_n)
		_mg_inv_gl2_sq.resize(raw_n)
		_mg_cut_d1.resize(raw_n)
		_mg_cut_d2.resize(raw_n)
		_mg_inv_hh1_sq.resize(raw_n)
		_mg_inv_hh2_sq.resize(raw_n)
		_mg_cut_dc1.resize(raw_n)
		_mg_cut_dc2.resize(raw_n)

	var out_n: int = 0
	var same_dir: bool = true
	for mg in state._wind_localized_gusts:
		var t_start: float = float(mg.get("t_start", 0.0))
		var dur: float = float(mg.get("duration", 0.0))
		if not is_finite(t_start) or not is_finite(dur) or dur <= 0.0:
			continue
		var age: float = t_sec - t_start
		if not is_finite(age) or age < 0.0 or age > dur:
			continue
		var env: float = 1.0
		if age > dur - MANUAL_LOCAL_GUST_FADE_SEC:
			env = clampf((dur - age) / MANUAL_LOCAL_GUST_FADE_SEC, 0.0, 1.0)
		var mg_dir: Vector2 = _sanitize_dir(mg.get("dir", Vector2(ux, uy)) as Vector2)
		if absf(mg_dir.x - ux) > 1e-5 or absf(mg_dir.y - uy) > 1e-5:
			same_dir = false
		var base_len: float = _sanitize_float(float(mg.get("length", MANUAL_LOCAL_GUST_DEFAULT_RADIUS)), MANUAL_LOCAL_GUST_DEFAULT_RADIUS)
		var gl1: float = maxf(1.0, base_len)
		var gl2: float = maxf(1.0, base_len * LOCAL_BREEZE_SPREAD)
		var hh: float = _sanitize_float(float(mg.get("half_height", 0.0)), 0.0)
		var orig_a: float = _sanitize_float(float(mg.get("origin_along", 0.0)), 0.0)
		var spd: float = _sanitize_float(float(mg.get("speed", 0.0)), 0.0)
		var cc_val: float = _sanitize_float(float(mg.get("center_cross", 0.0)), 0.0)
		var str_val: float = clampf(_sanitize_float(float(mg.get("strength", 0.0)), 0.0), 0.0, LOCAL_GUST_MAX)
		_mg_dir_x[out_n] = mg_dir.x
		_mg_dir_y[out_n] = mg_dir.y
		_mg_front[out_n] = orig_a + spd * age
		_mg_cc[out_n] = cc_val
		_mg_str_env[out_n] = str_val * env
		_mg_inv_gl1_sq[out_n] = 1.0 / (gl1 * gl1)
		_mg_inv_gl2_sq[out_n] = 1.0 / (gl2 * gl2)
		_mg_cut_d1[out_n] = gl1 * _SQRT_EXP_CUTOFF
		_mg_cut_d2[out_n] = gl2 * _SQRT_EXP_CUTOFF
		if hh > 0.0:
			var hh2: float = hh * 1.6
			_mg_inv_hh1_sq[out_n] = 1.0 / (hh * hh)
			_mg_inv_hh2_sq[out_n] = 1.0 / (hh2 * hh2)
			_mg_cut_dc1[out_n] = hh * _SQRT_EXP_CUTOFF
			_mg_cut_dc2[out_n] = hh2 * _SQRT_EXP_CUTOFF
		else:
			_mg_inv_hh1_sq[out_n] = 0.0
			_mg_inv_hh2_sq[out_n] = 0.0
			_mg_cut_dc1[out_n] = 1e9
			_mg_cut_dc2[out_n] = 1e9
		out_n += 1
	_mg_active_n = out_n
	_mg_all_same_dir = same_dir


static func _prune_expired_localized_gusts(state: CityStateRef) -> void:
	var n: int = state._wind_localized_gusts.size()
	if n == 0:
		return
	var i: int = n - 1
	var removed: bool = false
	while i >= 0:
		var mg: Dictionary = state._wind_localized_gusts[i]
		var age: float = state.wind_clock_sec - float(mg.get("t_start", 0.0))
		if age > float(mg.get("duration", 0.0)):
			state._wind_localized_gusts.remove_at(i)
			removed = true
		i -= 1
	if removed:
		_mg_rev += 1


func _begin_natural_episode(state: CityStateRef, initial_elapsed: float) -> void:
	var is_rain := state.wind_rain_active
	state._wind_onset_dur = _rand_range(
		state,
		RAIN_ONSET_DUR_MIN if is_rain else ONSET_DUR_MIN,
		RAIN_ONSET_DUR_MAX if is_rain else ONSET_DUR_MAX
	)
	state._wind_gust_dur = _rand_range(
		state,
		RAIN_GUST_DUR_MIN if is_rain else GUST_DUR_MIN,
		RAIN_GUST_DUR_MAX if is_rain else GUST_DUR_MAX
	)
	state._wind_decay_dur = _rand_range(state, DECAY_DUR_MIN, DECAY_DUR_MAX)
	state._wind_episode_peak = _pick_episode_peak(state)
	state._wind_onset_start_strength = 0.0
	state.wind_phase = PHASE_ONSET
	state._wind_phase_elapsed = initial_elapsed
	state._wind_phase_duration = state._wind_onset_dur
	if initial_elapsed > 0.0:
		state._wind_swell_time += initial_elapsed * SWELL_RATE_RAD_PER_SEC
		var t := clampf(initial_elapsed / maxf(0.001, state._wind_phase_duration), 0.0, 1.0)
		var ease_in := t * t * (3.0 - 2.0 * t)
		state.wind_strength = state._wind_episode_peak * ease_in
		state.wind_gust = _compute_swelled_gust(state.wind_strength, state._wind_swell_time)
	else:
		state.wind_strength = 0.0
		state.wind_gust = 0.0


func _pick_calm_duration(state: CityStateRef) -> float:
	if state.wind_rain_active:
		return _rand_range(state, RAIN_CALM_MIN, RAIN_CALM_MAX)
	var sidx := posmod(state.season_index, 4)
	match sidx:
		0: # Spring
			return _rand_range(state, CALM_SPRING_MIN, CALM_SPRING_MAX)
		1: # Summer
			return _rand_range(state, CALM_SUMMER_MIN, CALM_SUMMER_MAX)
		2: # Autumn
			return _rand_range(state, CALM_AUTUMN_MIN, CALM_AUTUMN_MAX)
		3: # Winter
			return _rand_range(state, CALM_WINTER_MIN, CALM_WINTER_MAX)
		_:
			return _rand_range(state, 12.0, 24.0)


func _pick_episode_peak(state: CityStateRef) -> float:
	if state.wind_rain_active:
		return _rand_range(state, RAIN_PEAK_MIN, RAIN_PEAK_MAX)
	var sidx := posmod(state.season_index, 4)
	match sidx:
		0: # Spring
			return _rand_range(state, 0.44, 0.72)
		1: # Summer
			return _rand_range(state, CLEAR_PEAK_MIN, 0.68)
		2: # Autumn
			return _rand_range(state, 0.46, CLEAR_PEAK_MAX)
		3: # Winter
			return _rand_range(state, 0.48, CLEAR_PEAK_MAX)
		_:
			return _rand_range(state, CLEAR_PEAK_MIN, CLEAR_PEAK_MAX)


func _drift_prevailing_direction(state: CityStateRef) -> void:
	var delta_rad := _rand_range(state, -DIR_EPISODE_STEP_RAD, DIR_EPISODE_STEP_RAD)
	var next_target := clampf(
		state._wind_dir_target_angle + delta_rad,
		BASE_WIND_ANGLE - DIR_CORRIDOR_HALF_RAD,
		BASE_WIND_ANGLE + DIR_CORRIDOR_HALF_RAD
	)
	state._wind_dir_target_angle = next_target


static func _compute_swelled_gust(strength: float, swell_t: float) -> float:
	if strength <= 0.0:
		return 0.0
	var swell_mul := 0.78 + 0.28 * sin(swell_t) + 0.14 * sin(swell_t * 2.17 + 1.3)
	return clampf(strength * swell_mul, 0.0, 1.0)


static func _advance_wave_phase(state: CityStateRef, dt: float) -> void:
	if state.wind_gust > WAVE_ACTIVE_THRESHOLD:
		state.wind_wave_phase += (WAVE_BASE_SPEED + WAVE_GUST_SPEED * state.wind_gust) * dt
		if state.wind_wave_phase > WAVE_PHASE_WRAP:
			state.wind_wave_phase = fmod(state.wind_wave_phase, TAU)


static func _sanitize_float(val: float, fallback: float) -> float:
	return val if is_finite(val) else fallback


static func _sanitize_dir(dir: Vector2) -> Vector2:
	if not is_finite(dir.x) or not is_finite(dir.y):
		return DEFAULT_WIND_DIR.normalized()
	var lsq: float = dir.x * dir.x + dir.y * dir.y
	if not is_finite(lsq) or lsq <= 1e-6:
		return DEFAULT_WIND_DIR.normalized()
	var unit := dir / sqrt(lsq)
	if not is_finite(unit.x) or not is_finite(unit.y):
		return DEFAULT_WIND_DIR.normalized()
	return unit


static func _next_rand01(state: CityStateRef) -> float:
	var s: int = state._wind_rng_state
	if s <= 0:
		s = INITIAL_RNG_SEED
	s = int((s * 1103515245 + 12345) & 0x7fffffff)
	state._wind_rng_state = s
	return float((s >> 8) & 0x007fffff) / float(0x00800000)


static func _rand_range(state: CityStateRef, lo: float, hi: float) -> float:
	return lo + (hi - lo) * _next_rand01(state)
