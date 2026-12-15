extends RefCounted

# Planning distances are in world pixels. Keep art and gameplay dimensions in
# their respective generators. These defaults preserve the authored west strip.
const MAIN_HALF := 56
const WEST_BLOCK := Rect2i(-700,-230,168,152)
const WEST_RETAIL := Rect2i(-528,-226,112,110)
const SOUTH_SITE := Rect2i(-704,56,278,240)
const LOCAL_HALF := Vector2i(17,21)
const SIDE_CLEAR := 12
const LOT_GAP := 8
const HOUSE_MIN := Vector2i(168,152)
const STREET_JITTER := 24
const ARTERIAL_EVERY := 3
const SECONDARY_HALF := Vector2i(24,36)
# Street count and lot count can be tuned separately. A second road must
# leave enough room for at least one housing row and one shop row.
const CROSS_STREET_CHANCE := .68
const LOT_SPLIT_CHANCE := .68
const RETAIL_CHANCE := .32
const MIXED_CHANCE := .26

# A 54-unit sedan spans roughly 4.5 metres. Standard lanes use 36-40 units.
const UNITS_PER_METRE := 12
const AVENUE_HALF := 72
const COLLECTOR_HALF := 36
const ONE_WAY_HALF := 20
const TOWN_STEP := 15
const FURNITURE_BAND := 16
const WALK_DEPTH := FURNITURE_BAND + 2*UNITS_PER_METRE
const SHOP_WALK_DEPTH := FURNITURE_BAND + 3*UNITS_PER_METRE
