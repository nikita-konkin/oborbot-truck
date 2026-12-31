extends RefCounted
## Packages the exact data files used by the running game, with separate notices for each dataset.

const SOURCES := {
	"OSM/sector1_roads.json": "res://data/sector1_roads.json",
	"OSM/sector1_forests.json": "res://data/sector1_forests.json",
	"OSM/sector1_buildings.json": "res://data/sector1_buildings.json",
	"OSM/sector1_pois.json": "res://data/sector1_pois.json",
	"Terrain/sector1_terrain.json": "res://data/sector1_terrain.json",
	"Sky/hyg.json": "res://assets/sky/hyg.json",
	"Sky/CREDITS.md": "res://assets/sky/CREDITS.md",
}
const MAP := """© OpenStreetMap contributors • ODbL 1.0
https://www.openstreetmap.org/copyright
https://opendatacommons.org/licenses/odbl/1-0/
База данных в каталоге OSM доступна на условиях Open Database License 1.0.
Исходные данные OpenStreetMap получены через Overpass. Для игры отобраны и упрощены дороги и здания, соединены перекрёстки, расставлены деревья в лесных полигонах, добавлены игровые точки и изменены отдельные участки сети.
В координатах игры X направлен на восток, Z на юг, Y вверх. Начало — 60.098° N, 29.962° E. Горизонтальный масштаб 0.30, вертикальный 0.70."""
const TERRAIN := """Рельеф • Mapzen Terrain Tiles, Terrarium
Тайлы z11, x1192–1196, y592–596. Высоты обрезаны по границе игровой территории и приведены к сетке 257 × 257. Отрицательные высоты заменены нулём.
SRTM и GMTED2010 — U.S. Geological Survey. ETOPO1 — NOAA.
ArcticDEM — Polar Geospatial Center. Исходные снимки DigitalGlobe, Inc. Финансирование National Science Foundation, гранты 1043681, 1559691 и 1542736.
https://github.com/tilezen/joerd/blob/master/docs/attribution.md"""


func save(path: String) -> Error:
	var archive := ZIPPacker.new()
	var result := archive.open(path)
	if result != OK:
		return result
	var notice := "2033 • Груз ответственности\n\n" + MAP + "\n\n" + TERRAIN + "\n\nSky — HYG 4.1, David Nash / Astronexus and contributors. CC BY-SA 4.0. Изменения и условия — Sky/CREDITS.md\nhttps://creativecommons.org/licenses/by-sa/4.0/\n"
	result = _entry(archive, "README.txt", notice.to_utf8_buffer())
	for key in SOURCES:
		if result != OK:
			break
		result = _entry(archive, key, FileAccess.get_file_as_bytes(SOURCES[key]))
	var closed := archive.close()
	return closed if result == OK else result


func _entry(archive: ZIPPacker, key: String, data: PackedByteArray) -> Error:
	if data.is_empty():
		return ERR_FILE_CANT_READ
	var result := archive.start_file(key)
	if result != OK:
		return result
	result = archive.write_file(data)
	var closed := archive.close_file()
	return closed if result == OK else result
