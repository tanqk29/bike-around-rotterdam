class_name Finds
extends Node3D
## Special places in Rotterdam. Ride or walk up to one to learn something about it.
## Add your own: copy a line, and change the name, the place (x, z) and the text.

@export var city: City
@export var bike: Bike
@export var walker: Walker
@export var hud: Hud
@export var sounds: Sounds
@export_range(3.0, 40.0, 1.0) var find_distance := 13.0

const PLACES := [
	["Erasmusbrug", 120, 372, "Opened in 1996. The white pylon is 139 metres high.\nPeople call it De Zwaan: the Swan."],
	["Markthal", 163, -831, "A market inside an arch of apartments, open since 2014.\nThe ceiling is one giant picture of food."],
	["Cube Houses", 390, -850, "Architect Piet Blom tilted ordinary cube-shaped houses\nonto one corner. People really live in them."],
	["Witte Huis", 496, -684, "Finished in 1898, with 43 metres one of the first\nhigh-rise buildings in Europe. It survived the war."],
	["Oude Haven", 529, -712, "One of the oldest harbours of the city.\nOld cargo barges still get repaired here."],
	["Laurenskerk", 63, -996, "The only building left of medieval Rotterdam.\nIt was rebuilt after the bombing of May 1940."],
	["Statue of Erasmus", -10, -989, "Made in 1622: the oldest bronze statue in the Netherlands.\nErasmus was born in Rotterdam."],
	["De Koopgoot", -120, -961, "A shopping street below street level, that runs under\nthe Coolsingel. The nickname means Shopping Gutter."],
	["Schielandshuis", -185, -706, "Built around 1665. One of the few old buildings\nin the centre that survived 1940."],
	["De Verwoeste Stad", -102, -559, "The Destroyed City, by Ossip Zadkine, 1953.\nThe hole is the heart that was bombed out of the city."],
	["Maritiem Museum", -183, -559, "The harbour outside is part of the museum,\nwith old ships and cranes."],
	["Witte de Withstraat", -556, -320, "Named after a sea officer from the 17th century.\nNow it is the street for art, bars and late kapsalons."],
	["Sylvette", -702, -252, "A big concrete head designed by Pablo Picasso.\nIt has stood in Rotterdam since around 1970."],
	["Kunsthal", -781, 205, "An art hall without its own collection, from 1992.\nDesigned by Rem Koolhaas, who was born in Rotterdam."],
	["De Zalmhaven", -270, 250, "The tallest tower of the Netherlands: about 215 metres.\nThe top disappears in low clouds."],
	["Veerhaven", -397, 572, "A small harbour full of old sailing ships."],
	["Wereldmuseum", -292, 524, "This used to be the clubhouse of the Royal Yacht Club.\nIt has been a museum since the 1880s."],
	["Willemswerf", 392, -495, "The white office with the big slope, from 1988.\nIt was designed by architect Wim Quist."],
	["Willemsbrug", 769, -492, "The red bridge from 1981. It is named after King Willem III."],
	["Noordereiland", 480, 20, "This only became an island in the 1870s,\nwhen the Koningshaven was dug behind it."],
	["Maastoren", 598, 432, "About 165 metres high, and for years the tallest\nbuilding in the country, until De Zalmhaven."],
	["Luxor Theater", 431, 648, "The big red theatre from 2001. Trucks with the stage sets\ndrive all the way up inside the building."],
	["De Rotterdam", 231, 666, "Three towers that seem to slide past each other, from 2013.\nRem Koolhaas calls it a vertical city."],
	["The Pencil", 343, -873, "Officially the Blaaktoren. The architect is the same\nPiet Blom who made the Cube Houses next to it."],
	["Central Library", 321, -930, "Open since 1983, and easy to recognise by the big\nyellow pipes on the outside."],
	["The Red Apple", 303, -516, "A 124 metre high tower with bright red stripes\nof metal, on the Wijnhaven island."],
	["Regentessebrug", 54, -474, "A bridge from around 1900 with stone and bronze details.\nLook for the lions on the corners."],
	["De Boeg", -7, 39, "The Bow: a 46 metre high monument for about 3,500\nmerchant sailors who died in the Second World War."],
	["Cruise Terminal", 122, 768, "Once the departure hall of the Holland-America Line.\nHuge cruise ships still stop here."],
	["Hotel New York", -22, 949, "The old head office of the Holland-America Line.\nFrom this pier, many thousands of people left for America."],
]

var found: Array = []
var _spots: Array[Vector3] = []
var _wait := 0.0

@onready var _ring: Node3D = $Ring


func _ready() -> void:
	found = SaveGame.read("finds", [])
	for place: Array in PLACES: # Always on the road, so you can reach it.
		_spots.append(city.nearest_spot(Vector3(place[1], 0, place[2])).position)


func _physics_process(delta: float) -> void:
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = 0.25
	var here := bike.global_position if bike.is_ridden else walker.global_position
	var nearest := -1
	for i in PLACES.size():
		if not PLACES[i][0] in found and (nearest < 0 or here.distance_to(_spots[i]) < here.distance_to(_spots[nearest])):
			nearest = i
	_ring.visible = nearest >= 0
	if nearest < 0:
		return
	_ring.global_position = _spots[nearest]
	if here.distance_to(_spots[nearest]) < find_distance and not hud.is_asking:
		found.append(PLACES[nearest][0])
		SaveGame.write("finds", found)
		sounds.play("find")
		hud.show_find(PLACES[nearest][0], PLACES[nearest][3], found.size(), PLACES.size())


## Places you have not seen yet, for the map.
func open_spots() -> Array[Vector3]:
	var open: Array[Vector3] = []
	for i in PLACES.size():
		if not PLACES[i][0] in found:
			open.append(_spots[i])
	return open
