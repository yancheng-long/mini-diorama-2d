extends RefCounted

# Planning distances are in world pixels. Keep art and gameplay dimensions in
# their respective generators. These defaults preserve the authored west strip.
# Reserve one metre beyond the visible body. Do not derive road width
# from the smaller rounded probes used by the vehicle controller.
const UNITS_PER_METRE := 12
const RV_WIDTH := int(RvSystem.HALF_WID*2)
const MIN_CLEAR := RV_WIDTH + UNITS_PER_METRE
const MAIN_HALF := MIN_CLEAR + 3
const LANE := MIN_CLEAR + 7
const AVENUE_HALF := LANE*2
const COLLECTOR_HALF := LANE
const ONE_WAY_HALF := (LANE+4)/2
const DRIVE_WIDTH := ONE_WAY_HALF*2
const BRIDGE_Y := 388
const BRIDGE_HALF := MAIN_HALF+5
const BRIDGE_SCALE := BRIDGE_HALF/59.0
const RING_OFFSET := Vector2i(720,480)+Vector2i.ONE*COLLECTOR_HALF
# Expand the pitch by the largest increase of two adjacent road halves
# (72 to 128 and 32 to 64). Keep the first ring snug against the old map.
const BLOCK_STEP := int(WorldChunkStore.CHUNK_SIZE)+AVENUE_HALF-72+COLLECTOR_HALF-32
const GRID_OFFSET := RING_OFFSET-Vector2i.ONE*BLOCK_STEP
const WEST_BLOCK := Rect2i(-700,-230,168,152)
const WEST_RETAIL := Rect2i(-528,-226,112,110)
const SOUTH_SITE := Rect2i(-704,MAIN_HALF,278,BRIDGE_Y-BRIDGE_HALF-MAIN_HALF)
const LOCAL_HALF := Vector2i(ONE_WAY_HALF,ONE_WAY_HALF+2)
const SIDE_CLEAR := 12
const LOT_GAP := 8
const HOUSE_MIN := Vector2i(168,152)
const STREET_JITTER := 24
const ARTERIAL_EVERY := 3
const SECONDARY_HALF := Vector2i(COLLECTOR_HALF,COLLECTOR_HALF+4)
# Street count and lot count can be tuned separately. A second road must
# leave enough room for at least one housing row and one shop row.
const CROSS_STREET_CHANCE := .68
const LOT_SPLIT_CHANCE := .68
const RETAIL_CHANCE := .32
const MIXED_CHANCE := .26

const TOWN_STEP := 15
const FURNITURE_BAND := 16
const WALK_DEPTH := FURNITURE_BAND + 2*UNITS_PER_METRE
const SHOP_WALK_DEPTH := FURNITURE_BAND + 3*UNITS_PER_METRE
