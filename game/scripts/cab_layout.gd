extends RefCounted
## Driver's fittings for the player instance. Geometry is relative to the
## original wheel pivot and shelf, so chassis fit corrections carry through.
const Parts := preload("res://scripts/cab_mesh.gd")
const BLACK := Color("17191b")
const CHARCOAL := Color("323639")
const STEEL := Color("b6c1bf")
const BONE := Color("ead9ad")
const RED := Color("af3022")
const FIELD := Color("606543")
const BRASS := Color("bf9962")
const SLATE := Color("47545c")
const SPEED := 0
const REVS := 1
const FUEL := 2
const LOAD := 3
const CHARGE := 4

# x, y, radius in mm and the live signal, left to right.
const CLUSTERS := {
	"gaz_53": [[-135,26,36,REVS], [0,24,75,SPEED], [135,26,36,FUEL]],
	"zil_4331": [[-175,0,62,SPEED], [-35,0,59,REVS], [89,35,36,FUEL], [180,35,36,LOAD]],
	"smith_newton_ev": [[-105,8,65,LOAD], [60,8,74,SPEED], [195,8,39,CHARGE]],
	"maz_4371": [[-142,-16,61,REVS], [-47,52,33,LOAD], [47,52,33,FUEL], [142,-16,61,SPEED]],
	"streetscooter_ev": [[-114,46,36,LOAD], [0,51,63,SPEED], [114,46,36,CHARGE]],
	"gaz_66": [[-148,30,38,FUEL], [-22,18,70,SPEED], [108,32,41,REVS], [209,7,34,LOAD]],
	"zil_131": [[-182,10,67,SPEED], [-48,30,38,FUEL], [49,30,38,LOAD], [181,10,66,REVS]],
	"kamaz_43118": [[-180,-2,44,FUEL], [-54,-9,65,SPEED], [94,-9,65,REVS], [217,-3,39,LOAD]],
	"kraz_255": [[-177,12,58,REVS], [-27,18,71,SPEED], [106,22,40,FUEL], [209,22,40,LOAD]],
	"tesla_semi_ev": [],
	"kamaz_65115": [[-194,-13,41,LOAD], [-64,1,70,REVS], [97,1,70,SPEED], [224,-13,38,FUEL]],
	"maz_5440": [[-154,3,66,REVS], [0,0,41,FUEL], [151,3,69,SPEED]],
	"volvo_fh_electric": [],
	"gaz_3309": [[-159,16,67,SPEED], [-6,14,66,REVS], [121,36,39,FUEL], [221,35,37,LOAD]],
	"chevrolet_coe": [[-137,18,43,FUEL], [0,21,73,SPEED], [137,18,43,REVS]],
}
const WHEELS := {
	# Hub, rim section radius in millimetres, spoke angles from the right.
	"drandulet_with_crew": ["round", 12, [18,162,270]],
	"ural_4320": ["bar", 16, [12,168]],
	"gaz_53": ["round", 13, [28,152,270]],
	"zil_4331": ["pad", 16, [8,172,270]],
	"smith_newton_ev": ["pad", 18, [17,163,235,305]],
	"maz_4371": ["pad", 17, [0,180,254,286]],
	"streetscooter_ev": ["circle", 17, [5,175,232,308]],
	"gaz_66": ["round", 14, [0,180,270]],
	"zil_131": ["round", 13, [21,159,270]],
	"kamaz_43118": ["bar", 17, [0,180]],
	"kraz_255": ["round", 15, [10,170,270]],
	"tesla_semi_ev": ["split", 19, [10,170,251,289]],
	"kamaz_65115": ["bar", 18, [14,166]],
	"maz_5440": ["multi", 18, [5,175,270]],
	"volvo_fh_electric": ["multi", 20, [8,172,239,301]],
	"gaz_3309": ["bar", 16, [7,173]],
	"chevrolet_coe": ["banjo", 12, [15,165,270]],
}
var parts := Parts.new()
var panel: MeshInstance3D
var origin: Vector3
var screens: Array[Dictionary] = []


func build(visual: Node3D, model: String) -> void:
	panel = visual.get_node("Instruments")
	var wheel := visual.get_node_or_null("SteeringWheel") as MeshInstance3D
	if WHEELS.has(model):
		_wheel(wheel, model)
	elif model == "kamaz_54901":
		var original := wheel.mesh
		var trimmed := ArrayMesh.new()
		for surface in original.get_surface_count():
			var material := original.surface_get_material(surface)
			if material.resource_name != "Chrome":
				trimmed.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, original.surface_get_arrays(surface))
				trimmed.surface_set_material(trimmed.get_surface_count()-1, material)
		wheel.mesh = trimmed
	if not CLUSTERS.has(model):
		_original_cab(model)
		return
	var pad: Node3D = visual.get_node("OborbotPad")
	origin = Vector3(wheel.position.x, pad.position.y - 0.097, pad.position.z + 0.123)
	parts.frame.origin = origin
	# Retain the steering shaft when replacing the fleet's combined panel.
	parts.frame = wheel.transform * Transform3D(Basis(Vector3.RIGHT, -PI/2), Vector3.ZERO)
	parts.disc(0, 0, -6, 39, 388, BLACK)
	parts.frame = Transform3D(Basis.IDENTITY, origin)
	match model:
		"gaz_53", "gaz_66", "zil_131", "kraz_255", "chevrolet_coe":
			_steel_cab(model)
		"tesla_semi_ev", "volvo_fh_electric", "smith_newton_ev", "streetscooter_ev":
			_electric_cab(model)
		_:
			_moulded_cab(model)
	for dial in CLUSTERS[model]:
		parts.dial(dial[0], dial[1], dial[2], BRASS if model == "chevrolet_coe" else STEEL)
	panel.mesh = parts.finish()
	Parts.finish_panel(panel, model in ["gaz_53", "gaz_66", "zil_131", "kraz_255", "chevrolet_coe"])


func _label(parent: Node3D, at: Transform3D, value: String, height: float, color: Color) -> void:
	var label := Label3D.new()
	label.text = value
	label.font_size = 48
	label.pixel_size = height / 36.0
	label.outline_size = 0
	label.modulate = color
	label.transform = at
	label.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(label)


func _wheel(wheel: MeshInstance3D, model: String) -> void:
	var spec: Array = WHEELS[model]
	var kind: String = spec[0]
	var slim := kind in ["round", "banjo"]
	var modern := kind in ["multi", "split"]
	var tube: float = spec[1]
	var radius := wheel.get_aabb().size.x * 500.0 - tube
	var rim := Parts.new()
	rim.frame.basis = Basis(Vector3.RIGHT, -PI/2)
	var body := Color("722c27") if kind == "banjo" else BLACK
	rim.hoop(radius, tube, body)
	wheel.set_meta("rim_radius", radius * 0.001)
	for degrees in spec[2]:
		var angle := deg_to_rad(degrees)
		var x := cos(angle)
		var y := sin(angle)
		if kind == "banjo":
			for d in [-7,0,7]:
				rim.block(x*radius*0.55-y*d,y*radius*0.55+x*d,3,radius*0.9,4,6,STEEL,1,Parts.METAL,angle)
		else:
			var width := 16 if slim else (63 if kind == "bar" else 42)
			if modern and y < -0.5:
				width = 20
			rim.block(x*radius*0.5,y*radius*0.5,9,radius,width,25,body,5,Parts.PAINT,angle)
			if model in ["zil_131", "gaz_66", "kraz_255"]:
				rim.block(x*radius*0.59,y*radius*0.59,10,radius*0.55,5,3,FIELD if model == "gaz_66" else CHARCOAL,2,Parts.PAINT,angle)
			if kind == "bar":
				for groove in range(3):
					var at := radius - 25.0 - groove * 7.0
					rim.block(x*at,y*at,11,3,width-16,4,CHARCOAL,1,Parts.PAINT,angle)
			if modern:
				rim.block(x*120,y*120,12,134,width-8,5,STEEL,4,Parts.METAL,angle)
				if absf(x) > 0.8:
					rim.block(x*133,y*133,18,58,56,12,CHARCOAL,9)
					if kind == "split":
						rim.disc(x*133,y*133,20,19,6,BLACK)
						rim.block(x*133,y*133,23,20,25,6,SLATE,4)
						for k in range(-2,3):
							rim.block(x*133,y*133+k*4,24,18,1.5,2,STEEL,0.5)
					else:
						for k in [-1,0,1]:
							rim.block(x*133,y*133+k*15,21,37,10,4,BLACK)
							rim.block(x*133,y*133+k*15,22,9,2,2,STEEL,0.5)
	if slim or kind == "circle":
		rim.disc(0,0,26,72 if kind == "circle" else 52,64,body)
		rim.disc(0,0,31,43,7,STEEL,Parts.METAL)
		rim.disc(0,0,38,38,8,body if model != "gaz_66" else FIELD)
		if kind == "banjo":
			rim.frame.origin.y = 0.014
			rim.hoop(110, 4, STEEL, Parts.METAL)
			rim.frame.origin.y = 0
	else:
		var width := 213 if kind == "bar" else 176
		var h := 76 if kind == "bar" else (144 if modern else 114)
		rim.block(0,0,27,width,h,64,BLACK,28)
		rim.block(0,0,35,width-14,h-12,12,CHARCOAL if kind != "split" else SLATE,24)
		if kind == "multi":
			rim.disc(0,4,38,32,5,STEEL,Parts.METAL)
			rim.disc(0,4,40,28,4,Color("162734"))
			if model == "volvo_fh_electric":
				rim.block(0,3,41,65,16,3,Color("243b55"),2)
				rim.block(22,26,40,18,5,4,STEEL,1,Parts.METAL,PI/4)
				rim.block(28,32,40,13,4,4,STEEL,1,Parts.METAL)
				rim.block(34,26,40,4,13,4,STEEL,1,Parts.METAL)
		elif kind == "bar":
			rim.block(0,0,38,104,32,5,BLACK,7)
	match model:
		"drandulet_with_crew", "gaz_53", "chevrolet_coe", "streetscooter_ev":
			var trim := BRASS if kind == "banjo" else STEEL
			rim.disc(0,0,39,32,3,trim,Parts.METAL,48)
			rim.disc(0,0,41,29,4,body if model != "gaz_53" else CHARCOAL)
			rim.disc(0,0,42,24,2,Color("43211d") if kind == "banjo" else BLACK)
			if model == "drandulet_with_crew":
				rim.frame.origin.y = 0.017
				rim.hoop(radius*0.66,3,STEEL,Parts.METAL)
		"zil_131", "gaz_66", "kraz_255":
			for i in 6:
				var a := i*TAU/6
				rim.disc(33*cos(a),33*sin(a),40,3.8,4,STEEL,Parts.METAL,6)
			rim.disc(0,0,41,24,6,FIELD if model != "zil_131" else BLACK)
		"ural_4320", "kamaz_43118", "kamaz_65115", "gaz_3309":
			var count := 5 if model == "ural_4320" else 3
			for i in count:
				rim.block(0,(i-(count-1)*0.5)*5,39,75-absf(i-(count-1)*0.5)*9,2,2,CHARCOAL,1)
			for side in [-1,1]:
				rim.disc(84*side,0,37,4,3,STEEL,Parts.METAL,6)
		"smith_newton_ev", "maz_4371", "zil_4331":
			var width := 112 if model == "zil_4331" else 88
			rim.block(0,0,37,width,54,4,BLACK,13)
			rim.block(0,0,40,width-6,48,5,SLATE if model == "smith_newton_ev" else CHARCOAL,12)
		"tesla_semi_ev":
			rim.block(0,-36,37,114,3,3,STEEL,1,Parts.METAL)
		"maz_5440":
			rim.disc(0,4,42,21,4,CHARCOAL,Parts.PAINT,6)
	wheel.mesh = rim.finish()


func _switches(x: float, y: float, cols: int, rows: int, z := 0.0) -> void:
	parts.block(x,y,z-7,cols*35+12,rows*44+12,68,CHARCOAL,7)
	for i in cols:
		for j in rows:
			var px := x + (i - (cols-1)*0.5)*35
			var py := y + (j - (rows-1)*0.5)*44
			parts.block(px,py,z,30,39,9,BLACK,4)
			parts.block(px,py+4,z+4,24,24,6,RED if i == cols-1 and j == 0 else Color("414444"),3)
			parts.block(px,py+9,z+5,10,3,2,BONE,0.5)


func _vent(x: float, y: float, w: float, h: float, z := 0.0) -> void:
	parts.block(x,y,z,w,h,55,SLATE,8)
	parts.block(x,y,z+1,w-8,h-8,5,BLACK,5)
	for i in 5:
		parts.block(x,y+(i-2)*h*0.15,z+5,w-14,4,6,CHARCOAL)
	parts.block(x+6,y,z+9,20,8,7,STEEL)


func _knobs(x: float, y: float, count: int, spacing: float, z := 0.0) -> void:
	for i in count:
		var px := x + spacing*i
		parts.disc(px,y,z-8,17,46,STEEL,Parts.METAL,16)
		parts.disc(px,y,z+9,14,19,BLACK,Parts.PAINT,16)
		parts.block(px,y+6,z+10,2,9,1,BONE,0.5)


func _lamps(x: float, y: float, count: int) -> void:
	var colors := [RED, Color("c77c14"), Color("296c50"), Color("426682")]
	parts.block(x,y,-9,count*25+9,24,20,BLACK)
	for i in count:
		parts.block(x+(i-(count-1)*0.5)*25,y,-6,21,16,4,colors[i%4])


func _plaque(x: float, y: float, title: String, z := -8.0) -> void:
	parts.block(x,y,z,160,71,38,STEEL,3,Parts.METAL)
	parts.block(x,y,z+1,155,66,3,BLACK)
	_label(panel, Transform3D(Basis.IDENTITY, origin + Vector3(x,y,z+2)*0.001), title, 0.013, BONE)
	for dx in [-71,71]:
		for dy in [-26,26]:
			parts.disc(x+dx,y+dy,z+2,2.5,2,STEEL,Parts.METAL,8)


func _steel_cab(model: String) -> void:
	var paint: Color = {"gaz_53":Color("588c90"), "gaz_66":FIELD, "zil_131":Color("46553f"),
		"kraz_255":Color("807649"), "chevrolet_coe":Color("812d29")}[model]
	parts.block(179,-90,-31,1110,311,83,paint,24)
	parts.block(179,55,-32,1110,24,200,paint,10)
	# Defroster slots and the folded lower lip of the pressed fascia.
	for bank in [-243, 34, 364]:
		for i in 12:
			parts.block(bank+i*13,67,-104,6,2,74,BLACK,1)
	parts.block(176,-210,-24,1100,13,28,paint,6)
	for dx in [-333,288,696]:
		for dy in [-167,28]:
			parts.disc(dx,dy,-28,5,5,STEEL,Parts.METAL,8)
			parts.block(dx,dy,-27,7,1,1,BLACK,0.3)
	match model:
		"gaz_53":
			parts.block(0,7,-17,432,206,42,STEEL,38,Parts.METAL)
			parts.block(0,7,-14,422,194,12,Color("314349"),35)
			for x in [-177,177]:
				for y in [-58,74]:
					parts.disc(x,y,-10,4,6,STEEL,Parts.METAL,8)
			_knobs(-257,-19,1,50)
			_knobs(243,-19,3,59)
			_lamps(0,-68,4)
			parts.block(514,-53,-26,232,166,13,BLACK,10)
			parts.block(514,-53,-22,224,158,8,paint,9)
			parts.block(514,-12,-12,100,12,13,STEEL,3,Parts.METAL)
		"gaz_66":
			parts.block(26,5,-15,485,195,39,CHARCOAL,17)
			_plaque(369,10,"РАЗДАТКА\nI   •   Н   •   II")
			_plaque(550,10,"МОСТЫ\nПЕРЕДНИЙ")
			_knobs(-132,-58,6,52)
			# Raised, ribbed engine cover between the two seats.
			parts.block(553,-367,375,390,318,455,FIELD,42)
			for x in [426,483,540,597,654]:
				parts.block(x,-207,332,13,12,357,FIELD,5)
		"zil_131":
			parts.block(0,8,-16,562,185,44,BLACK,20)
			_lamps(0,-44,6)
			_switches(380,-21,4,2)
			_plaque(570,-23,"ШИНЫ\n+     0     −")
			_knobs(497,-98,3,62)
		"kraz_255":
			parts.block(8,18,-18,562,165,30,paint,12)
			_plaque(405,12,"КрАЗ  •  255Б\n6 × 6")
			_knobs(-174,-85,9,62)
			for x in [310,651]:
				parts.disc(x,-89,20,14,66,BLACK)
			parts.block(481,-89,28,352,17,20,BLACK,7)
		"chevrolet_coe":
			parts.block(0,16,-16,447,187,32,BRASS,76,Parts.METAL)
			parts.block(0,16,-12,433,175,9,Color("512722"),70)
			parts.block(408,-49,-21,220,184,18,BLACK,35)
			for i in 12:
				parts.block(408,-116+i*13,-15,181-absf(i-5.5)*6,6,8,STEEL,2,Parts.METAL)
			parts.block(408,-47,-10,13,178,7,BRASS,4,Parts.METAL)
			_knobs(-112,-104,4,75)


func _hood(width: float, height: float, paint: Color, brow: float) -> void:
	parts.block(0,0,-18,width,height,96,paint,29)
	for side in [-1,1]:
		parts.disc(side*(width/2-28),-height/2+26,-10,4,10,STEEL,Parts.METAL,8)
	parts.block(0,0,-13,width-25,height-22,10,BLACK,22)
	parts.block(0,height*0.5-7,brow,width+8,24,118,paint,10)


func _moulded_cab(model: String) -> void:
	match model:
		"zil_4331":
			_hood(542,246,Color("766157"),24)
			_lamps(-101,86,9)
			_switches(130,-51,5,1)
			_vent(405,20,201,75)
			_knobs(343,-80,3,63)
		"gaz_3309":
			_hood(579,219,SLATE,9)
			_switches(166,-51,5,1)
			for x in [363,477]:
				_vent(x,12,106,96)
			_knobs(360,-91,3,62)
		"maz_4371":
			_hood(492,226,Color("494641"),15)
			_lamps(0,-39,5)
			parts.block(421,-74,-16,334,296,81,CHARCOAL,16)
			_switches(355,19,4,2)
			_switches(473,-107,6,2)
			_vent(514,18,124,90)
		"kamaz_43118":
			_hood(582,230,CHARCOAL,14)
			_lamps(4,77,13)
			_switches(-359,-2,3,4)
			_vent(427,9,216,68)
			_switches(421,-78,6,1)
			_plaque(613,-52,"БЛОКИРОВКА\nМОСТОВ")
		"kamaz_65115":
			_hood(596,269,Color("575958"),28)
			_lamps(10,96,8)
			_lamps(5,-98,6)
			parts.block(475,-65,-12,326,287,79,SLATE,18)
			_switches(474,11,8,2,9)
			_switches(474,-93,8,2,9)
			_knobs(389,-173,4,59)
		"maz_5440":
			_hood(516,217,Color("26272a"),25)
			for x in [-312,312]:
				parts.disc(x,6,-7,51,62,STEEL,Parts.METAL)
				parts.disc(x,6,-4,47,8,BLACK)
				for i in range(-2,3):
					parts.block(x+13*i,6,-1,4,78-abs(i)*9,7,SLATE)
			_lamps(0,-66,5)
			parts.block(521,-66,-6,293,276,81,BLACK,12)
			_vent(521,21,234,66,12)
			_switches(521,-79,7,2,18)


# The bezel and glass share a frame, including the angle towards the driver.
func _monitor(x: float, y: float, w: float, h: float, z: float, navigation := false, yaw := 0.0) -> void:
	var base := parts.frame
	parts.frame = base * Transform3D(Basis(Vector3.UP, yaw), Vector3(x,y,z)*0.001)
	parts.block(0,0,-4,w+24,h+24,49,CHARCOAL,13)
	parts.block(0,0,-1,w+19,h+19,6,BLACK,10)
	screens.append({"frame": parts.frame, "size": Vector2(w,h)*0.001, "navigation":navigation})
	parts.frame = base


func _round_vent(x: float, y: float, z: float, angle: float) -> void:
	parts.disc(x,y,z,44,64,CHARCOAL)
	parts.disc(x,y,z+4,40,6,STEEL,Parts.METAL)
	parts.disc(x,y,z+6,36,5,BLACK)
	for i in range(-2,3):
		var offset := Vector2(i*12,0).rotated(angle)
		parts.block(x+offset.x,y+offset.y,z+10,4,64-i*i*5,6,SLATE,1,Parts.PAINT,angle)
	parts.block(x,y,z+13,10,22,5,STEEL,2,Parts.METAL,angle)


func _electric_cab(model: String) -> void:
	var side := -70.0 - origin.x * 1000.0
	match model:
		"tesla_semi_ev":
			# A continuous pale fascia and recessed air slot behind floating glass.
			parts.block(0,-48,-37,1940,225,86,CHARCOAL,30)
			parts.block(0,26,-27,1910,82,40,Color("d0d1c9"),22)
			parts.block(0,20,-22,1880,18,12,BLACK,8)
			parts.block(0,20,-18,1860,3,6,SLATE,1)
			parts.block(0,-20,-29,1870,6,12,STEEL,2,Parts.METAL)
			for sign_x in [-1,1]:
				parts.block(sign_x*453,-44,10,138,110,61,BLACK,14)
			_monitor(-446,12,370,209,22,false,0.13)
			_monitor(449,-14,385,193,52,true,-0.20)
		"volvo_fh_electric":
			# Raised instrument binnacle and a console wrapped towards the seat.
			parts.block(417,-66,-38,1660,285,111,SLATE,32)
			parts.block(420,-66,-31,1650,17,16,STEEL,6,Parts.METAL)
			parts.block(0,-8,-10,495,218,115,CHARCOAL,36)
			parts.block(0,91,24,487,24,144,BLACK,12)
			_monitor(0,2,418,158,2)
			_vent(-309,-2,86,159,-9)
			_vent(292,-2,83,166,7)
			parts.frame = Transform3D(Basis(Vector3.UP,-0.29),origin + Vector3(side+11,0,54)*0.001)
			parts.block(0,-69,-10,374,367,160,CHARCOAL,23)
			parts.block(0,-64,-6,356,352,12,BLACK,20)
			_monitor(0,9,318,181,3,true)
			parts.block(0,-103,0,309,22,9,SLATE,6)
			for i in range(-3,4):
				parts.block(i*41,-103,4,36,18,6,RED if i == 0 else BLACK,3)
				parts.block(i*41,-103,5,10,2,2,STEEL,0.5)
			_knobs(-121,-158,2,242,17)
			_vent(0,-157,154,59,4)
			_switches(0,-215,8,1,4)
			parts.frame = Transform3D(Basis.IDENTITY,origin)
			_vent(860,3,206,77,-10)
			_switches(861,-112,6,2,-6)
			parts.block(1220,-71,-23,396,252,67,CHARCOAL,26)
			parts.block(1220,-47,-16,341,46,13,BLACK,13)
			parts.block(1220,-51,6,306,19,30,STEEL,8,Parts.METAL)
		"smith_newton_ev":
			# Conversion switchgear on a bolt-on plate alongside the Avia dials.
			parts.block(393,-60,-34,1550,282,101,Color("45505a"),16)
			_hood(525,209,Color("40515a"),15)
			_lamps(-24,-77,5)
			_vent(-330,9,89,122,-12)
			parts.block(side,-39,-13,338,281,101,BLACK,12)
			_monitor(side,10,268,145,3)
			_knobs(side-87,-122,3,87,6)
			parts.block(side+300,-33,-12,213,250,74,STEEL,18,Parts.METAL)
			parts.block(side+300,-33,-8,199,236,7,CHARCOAL,13)
			for dx in [217,383]:
				for y in [66,-131]:
					parts.disc(side+dx,y,-5,5,4,STEEL,Parts.METAL,8)
			parts.block(side+257,16,4,46,65,14,BLACK,6)
			parts.block(side+257,25,21,39,53,21,RED,5)
			parts.disc(side+344,22,4,27,15,BLACK)
			parts.block(side+344,22,15,12,42,14,STEEL,3,Parts.METAL,-0.62)
			for i in 3:
				parts.disc(side+254,-48-i*28,1,9,12,BLACK)
				parts.disc(side+254,-48-i*28,3,6,4,[RED,BRASS,FIELD][i])
			parts.disc(side+343,-80,1,37,16,STEEL,Parts.METAL)
			parts.disc(side+343,-80,5,31,7,BLACK)
			parts.disc(side+343,-80,52,9,55,STEEL,Parts.METAL)
			parts.disc(side+343,-80,71,20,24,BLACK)
			_vent(side+566,-13,225,99,-19)
		"streetscooter_ev":
			var pale := Color("c4c8c5")
			parts.block(344,-70,-35,1452,282,94,pale,35)
			parts.frame.origin.y += 0.034
			_hood(344,199,SLATE,14)
			parts.frame.origin = origin
			parts.block(side,-56,-15,317,467,114,pale,39)
			parts.block(side,-234,0,280,176,127,pale,36)
			_monitor(side,2,244,137,4)
			_round_vent(side-75,123,3,-0.6)
			_round_vent(side+75,123,3,0.12)
			_round_vent(-277,21,-14,0.28)
			_round_vent(side+584,8,-14,0.41)
			_switches(side+42,-121,4,1,0)
			_knobs(side-85,-118,1,0,10)
			parts.block(side,-192,6,231,62,23,CHARCOAL,8)
			parts.block(side-24,-192,9,143,27,5,Color("9bbb8d"),3)
			_knobs(side+81,-192,1,0,20)
			parts.block(side,-264,7,216,60,14,BLACK,11)
			parts.block(side,-288,24,217,13,19,SLATE,5)
			parts.block(side+345,-70,-21,358,128,26,SLATE,16)
			parts.block(side+345,-74,-18,352,118,6,pale,13)
			parts.block(side+345,-28,-11,119,15,11,CHARCOAL,6)


# The first seven models already have individually built consoles. Keep
# their controls, adding fittings at their own builder's local coordinates.
func _original_cab(model: String) -> void:
	match model:
		"drandulet_with_crew":
			var blue := Color("397ea4")
			parts.block(484,1569,-1266,558,165,15,blue,14)
			parts.block(484,1610,-1248,116,22,23,STEEL,7,Parts.METAL)
			parts.block(-441,1772,-1331,767,17,190,blue,7)
			for i in 10:
				parts.block(-233+14*i,1781,-1380,7,3,76,BLACK,1)
		"ural_4320":
			origin = Vector3(0.038,1.716,-1.291)
			parts.frame.origin = origin
			parts.block(0,0,-4,285,184,83,FIELD,12)
			_plaque(286,12,"УРАЛ • 4320\n6 × 6",-100.0)
			_switches(0,25,6,2,11)
			_knobs(-91,-54,4,60,12)
		"uaz_452":
			parts.block(-395,1301,-1591,698,16,245,Color("737b54"),6)
			for i in 8:
				parts.block(-287+16*i,1310,-1640,8,3,54,BLACK,1)
		"rutrike_reys":
			parts.frame = Transform3D(Basis(Vector3.RIGHT, -0.54), Vector3(-0.0167,1.0294,-1.0616))
			var blue := Color("6595bd")
			parts.block(0,-4,-8,348,187,76,blue,36)
			parts.block(0,0,-3,313,153,12,CHARCOAL,23)
			parts.block(0,84,17,303,17,67,blue,8)
			for x in [-144,144]:
				parts.disc(x,0,1,7,7,STEEL,Parts.METAL,10)
				parts.block(x,0,2,9,2,2,BLACK,0.5,Parts.PAINT,0.65)
			# Moulded tray lips, a key barrel and a hanging orange key fob.
			for sign_x in [-1,1]:
				parts.block(sign_x*245,-89,-27,162,88,71,blue,14)
				parts.block(sign_x*245,-81,-24,130,45,7,BLACK,8)
				parts.block(sign_x*245,-103,6,154,15,40,blue,6)
			parts.frame = Transform3D(Basis.IDENTITY, Vector3(0.297,0.803,-0.924))
			parts.block(-45,0,-7,225,83,105,blue,18)
			for i in 6:
				parts.block(-123+i*13,1,-5,6,40,4,BLACK,2)
			parts.disc(0,0,0,23,15,BLACK)
			parts.disc(0,0,3,18,6,STEEL,Parts.METAL)
			parts.disc(0,0,6,12,5,CHARCOAL)
			parts.block(0,-3,24,7,18,20,STEEL,2,Parts.METAL)
			parts.block(0,-8,32,24,18,11,BLACK,4)
			parts.block(0,-27,33,4,25,4,STEEL,1,Parts.METAL)
			parts.block(0,-51,35,22,41,7,Color("e57223"),5)
		"gazon_next":
			parts.block(-475,1678,-1441,526,22,165,SLATE,10)
			parts.block(-475,1669,-1439,485,3,6,STEEL,1,Parts.METAL)
		"kamaz_54901":
			parts.block(-627,2241,-2103,922,26,190,Color("604234"),10)
			parts.block(-627,2229,-2101,890,5,7,STEEL,2,Parts.METAL)
		"ford_etransit_ev":
			parts.block(-482,1389,-1638,438,18,159,CHARCOAL,8)
			parts.block(-482,1381,-1636,410,3,8,Color("4285aa"),1,Parts.METAL)
			# Knurled drive selector beside the climate controls.
			parts.frame = Transform3D(Basis(Vector3.RIGHT,-0.36), Vector3(0.206,1.047,-1.53))
			parts.block(0,0,-13,146,139,172,CHARCOAL,24)
			parts.disc(0,0,-3,57,16,BLACK)
			parts.disc(0,0,6,50,10,STEEL,Parts.METAL,32)
			parts.disc(0,0,29,44,24,BLACK,Parts.PAINT,32)
			for i in 28:
				var a := TAU*i/28
				parts.block(43*cos(a),43*sin(a),28,4,4,19,SLATE,1,Parts.PAINT,a)
			parts.disc(0,0,30,36,3,CHARCOAL)
			_label(panel, parts.frame.translated_local(Vector3(0,0.009,0.031)), "P R N D", 0.011, STEEL)
			parts.disc(0,-13,33,10,4,BLACK)
			_label(panel, parts.frame.translated_local(Vector3(0,-0.013,0.034)), "L", 0.01, STEEL)
			parts.frame = Transform3D.IDENTITY
			parts.block(404,1217,-1625,275,36,23,BLACK,8)
			_label(panel, Transform3D(Basis.IDENTITY,Vector3(0.404,1.217,-1.624)), "E – T R A N S I T", 0.018, Color("80d2f5"))
		_:
			return
	var detail := MeshInstance3D.new()
	detail.name = "CabTrim"
	detail.mesh = parts.finish()
	panel.add_child(detail)
