extends RefCounted
class_name CityState
## Only the wind and terrain state required by the viewer.
var step_count: int = 0
var day_index: int = 1
var sim_speed: int = 1 # 0 = Paused, 1 = 1x, 2 = 2x, 4 = 4x
var season_index: int = 0 # 0=spring, 1=summer, 2=autumn, 3=winter
var is_raining: bool = false
var buildings: Dictionary = {}
var initial_tree_count: int = 45
var wind_phase: String = "calm"
var wind_strength: float = 0.0 # smooth episode envelope 0..1
var wind_gust: float = 0.0     # live instantaneous gust 0..1 (with secondary swells)
var wind_dir: Vector2 = Vector2(0.92, 0.39).normalized()
var wind_wave_phase: float = 0.0
var wind_clock_sec: float = 0.0
var wind_rain_active: bool = false
var wind_override_active: bool = false
var wind_override_strength: float = 0.0
var wind_override_dir: Vector2 = Vector2(0.92, 0.39).normalized()
var _wind_rng_state: int = 13374209
var _wind_phase_elapsed: float = 0.0
var _wind_phase_duration: float = -1.0
var _wind_episode_peak: float = 0.0
var _wind_onset_start_strength: float = 0.0
var _wind_decay_start_strength: float = 0.0
var _wind_onset_dur: float = 3.5
var _wind_gust_dur: float = 10.0
var _wind_decay_dur: float = 4.0
var _wind_swell_time: float = 0.0
var _wind_dir_angle: float = 0.40094933
var _wind_dir_target_angle: float = 0.40094933
var _wind_localized_gusts: Array[Dictionary] = []
