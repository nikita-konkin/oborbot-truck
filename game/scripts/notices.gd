extends RefCounted
## Attribution and license texts supplied with this build.

func content(index: int) -> String:
	var pages := PackedStringArray()
	match index:
		0:
			pages.append(_section("01   /   2033 • ГРУЗ ОТВЕТСТВЕННОСТИ", "Шрифты — Tektur, IBM Plex Mono и Orbita VR Sino. ЗИЛ-130 — натурные записи двигателя. Источники указаны в разделе «Текстуры и записи».\nДвижок — Godot Engine • https://godotengine.org/license"))
			pages.append(_section("02   /   НЕВСКАЯ ГУБА", preload("res://scripts/geodata.gd").MAP))
			pages.append(_section("РЕЛЬЕФ", preload("res://scripts/geodata.gd").TERRAIN))
			pages.append(_section("03   /   ЗИМНЕЕ НЕБО", "HYG 4.1 — David Nash / Astronexus and contributors\nhttps://github.com/astronexus/HYG-Database/tree/main/hyg/CURRENT\nДля неба 26 декабря 2033 года отобраны 1 152 звезды. Учтены собственное движение и прецессия, координаты округлены. Для HIP 26220 оценён показатель цвета.\nАдаптированный каталог — CC BY-SA 4.0\nhttps://creativecommons.org/licenses/by-sa/4.0/"))
		1:
			pages.append(_section("МАТЕРИАЛЫ И ЗВУК", "«Ночной эфир» — три вариации на основе Tape No. R-S 5 (Lo-fi loop), ремикса Dwy на композицию Felineterror. Источник — https://freesound.org/s/581829/ Звук подвески — AudioPapkin.\n\nТекстуры ambientCG и записи Freesound • CC0 1.0\nhttps://creativecommons.org/publicdomain/zero/1.0/"))
			pages.append(_section("РАДИО • НЕОН 2033", "Newc42 — Four Retro Synthwave Tracks (Spacewave)\nFar Beyond • No Gravity • Out of the Orbit • Stars\nhttps://newc-42.itch.io/spacewave\nCC0 1.0 • https://creativecommons.org/publicdomain/zero/1.0/"))
			for entry in ["textures/pbr", "audio/vehicles"]:
				var sources := FileAccess.get_file_as_string("res://assets/%s/CREDITS.md" % entry)
				for line in sources.split("\n"):
					if line.begins_with("- ") and "youtube.com" in line:
						pages.append("ЗИЛ-130 • " + line.trim_prefix("- "))
					elif line.begins_with("- **"):
						pages.append(line.trim_prefix("- ").replace("**", "").replace("`", "").replace("[", "[lb]"))
					elif line.begins_with("| ") and line.contains("https://"):
						pages.append(line.get_slice("|", 1).strip_edges() + "  •  " + line.get_slice("(", 1).get_slice(")", 0))
		2:
			for font in ["tektur", "ibmplexmono"]:
				pages.append(_section(font.to_upper(), FileAccess.get_file_as_string("res://assets/fonts/%s-OFL.txt" % font)))
		3:
			pages.append(_section("GODOT ENGINE", Engine.get_license_text()))
			for component in Engine.get_copyright_info():
				var parts := PackedStringArray()
				for part in component.parts:
					parts.append("\n".join(part.copyright) + "\n" + part.license)
				pages.append(_section(component.name, "\n".join(parts)))
			var licenses := Engine.get_license_info()
			for key in licenses:
				pages.append(_section(key, licenses[key]))
	return "\n\n".join(pages)


func _section(title: String, body: String) -> String:
	return "[color=#efbb68]%s[/color]\n%s" % [title.replace("[", "[lb]"), body.replace("[", "[lb]")]
