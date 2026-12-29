extends RefCounted
const Map = preload("res://scripts/sim/atlantic_world.gd")
const Wonder = Map.Wonders
# ID, layout, logical grid centre, vertical framing offset, integer zoom.
const LIST := [
	["iguazu",3,Wonder.FALLS,-42,1],
	["andes",3,Wonder.ANDES,-36,1],
	["canyon",3,Wonder.CANYON,-38,1],
	["fjord",3,Map.Fjord.CENTER,-44,2],
	["alps",3,Map.PEAK,-60,2],
	["alder",3,Map.Brook.CENTER,-8,1],
	["willow",3,Map.Vale.CENTER,-12,1],
	["iberia",3,Map.Iberia.CENTER,-12,1],
	["shield",3,Wonder.SHIELD,-26,1],
	["amazon",3,Wonder.AMAZON,-36,1],
	["mississippi",3,Wonder.MISSISSIPPI,-36,1],
	["saltwind",3,Map.Saltwind.CENTER,-12,1],
	["plains",2,Vector2i(25,68),0,1],
	["jungle",2,Vector2i(24,24),0,1],
	["badlands",2,Vector2i(71,23),0,1],
	["delta",2,Vector2i(72,72),0,1],
	["continent",1,Vector2i(48,48),0,1],
	["valley18",18,Vector2i(14,14),0,2],
	["valley24",24,Vector2i(16,14),0,1],
	["valley28",28,Vector2i(14,14),0,1]
]
const NAMES := {
	"en":["Iguazú Falls","Andean headwaters","Grand Canyon","Fjord falls","Alps","Alder Brook","Willow Vale","Iberian hills","Canadian Shield","Amazon","Mississippi","Saltwind Inlet","Plains","Jungle","Canyon ridges","Delta","Original continent","Valley 18","Valley 24","Valley 28"],
	"ja":["イグアスの滝","アンデスの源流","グランドキャニオン","フィヨルドの滝","アルプス","ハンノキの小川","柳の谷","イベリアの丘","カナダ楯状地","アマゾン川","ミシシッピ川","潮風の入り江","平原","密林","峡谷の尾根","三角州","初期の大陸","谷 18","谷 24","谷 28"],
	"ko":["이구아수 폭포","안데스 발원지","그랜드 캐니언","피오르 폭포","알프스","오리나무 개울","버드나무 골짜기","이베리아 구릉","캐나다 순상지","아마존강","미시시피강","바닷바람 만","평원","밀림","협곡 능선","삼각주","초기 대륙","골짜기 18","골짜기 24","골짜기 28"],
	"zh-CN":["伊瓜苏瀑布","安第斯源头","大峡谷","峡湾瀑布","阿尔卑斯山","桤木溪","柳谷","伊比利亚丘陵","加拿大地盾","亚马孙河","密西西比河","海风湾","平原","丛林","峡谷山脊","三角洲","初代大陆","山谷 18","山谷 24","山谷 28"]
}
const HELP := {
	"en":"← → sites   Drag to pan   Right click to turn   Wheel zoom   L light   W winter   Space pause",
	"ja":"← → 場所   ドラッグ 移動   右クリック 回転   ホイール 拡大   L 光   W 冬   スペース 停止",
	"ko":"← → 장소   드래그 이동   우클릭 회전   휠 확대   L 조명   W 겨울   스페이스 정지",
	"zh-CN":"← → 地点   拖动平移   右键旋转   滚轮缩放   L 光照   W 冬季   空格暂停"
}
static func index_of(id: String) -> int:
	for i in LIST.size():
		if LIST[i][0] == id: return i
	return -1
