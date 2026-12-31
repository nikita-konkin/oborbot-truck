class_name ChatFilter
extends RefCounted
## Turns a viewer's line into plain text fit for the radio, or into nothing
## when it carries swearing hidden by look-alike letters, digits or spacing.

const LIMIT := 110
const LOOKALIKES := {"ё": "е", "a": "а", "b": "б", "c": "с", "e": "е", "h": "н", "k": "к", "m": "м", "n": "п", "o": "о", "p": "р", "r": "г", "t": "т", "u": "и", "x": "х", "y": "у", "0": "о", "1": "и", "3": "з", "4": "ч", "6": "б", "@": "а", "$": "с"}
const DISGUISES := {"а": "a", "с": "c", "е": "e", "о": "o", "р": "p", "х": "x", "у": "y", "к": "k", "0": "o", "1": "i", "3": "e", "4": "a", "5": "s", "@": "a", "$": "s", "!": "i"}
const RUSSIAN := [
	"^(?:по|на|за|вы|у|до|про|при|пере|под|от|из|ис|с|съ|въ|вз|объ|раз|рас|не|ни|долбо)*(?:ху(?:й|я|е|и|ю)|еб(?:а|у|л|н|и|ы|ск|ок|еш|ет|ен|ем)|бля(?:$|д|т|х|ть)|манд(?:а$|у$|ой$|е$|ов)|дроч|муд(?:ак|ач|оз|ил|ох)|сук(?:а|и|у|е|ой|ам|ами|ах|ин)$|суч(?:ар|ий|ка|ки$)|шлюх|мраз(?:ь|и|от)|педик(?:$|и$|а$|ов$)|жоп|хер(?:н|ов)|жид(?:$|ы$|ов$)|хач(?:$|и$)|чурк(?:а$|и$)|долбоеб)",
	"^[ао]ху(?:е|и|й)",
	"пизд|пзд|пидор|пидар|пидр|гандон|гондон|залуп|говн|выбляд|^хй|^блд|ебанут|заеб|уеб|наеб|поеб|съеб",
]
const ENGLISH := "fu?ck|^fck|shit|bitch|cunt|nig(?:er|a)|fagot|^fag$|ashole|^as(?:es)?hole|whore|dickhead|pusy|slut|^(?:huy|hui|xyu|xuy|xui|cyka|suka|ebal|eban|ebat|ebla|blya|blyad|blyat|mudak|pidor|pidar|gandon|nahuy|nahui)|pizd|pizdec"
const HIDDEN := [[0, 31], [127, 159], [173, 173], [768, 879], [8203, 8207], [8232, 8238], [8288, 8303], [65024, 65039], [65279, 65279]]

var _links := RegEx.create_from_string("(?i)(?:https?://|www\\.)\\S*|\\S+\\.(?:ru|su|рф|com|net|org|info|me|tv|gg|io|be|ly|xyz|top|club)(?![\\p{L}\\p{N}])\\S*")
var _markup := RegEx.create_from_string("\\[[^\\]]*\\]|[\\[\\]<>]")
var _spaces := RegEx.create_from_string("\\s+")
var _repeats := RegEx.create_from_string("(.)\\1+")
var _cyrillic := RegEx.create_from_string("[а-яё]")
var _latin := RegEx.create_from_string("[a-z]")
var _noise := RegEx.create_from_string("[^а-я]")
var _clutter := RegEx.create_from_string("[^a-z]")
var _russian: Array = RUSSIAN.map(func(pattern: String) -> RegEx: return RegEx.create_from_string(pattern))
var _english := RegEx.create_from_string(ENGLISH)


func clean(text: String) -> String:
	var plain := ""
	for symbol: String in text:
		var code := symbol.unicode_at(0)
		if symbol in "\n\t":
			plain += " "
		elif not HIDDEN.any(func(span: Array) -> bool: return code >= span[0] and code <= span[1]):
			plain += symbol
	plain = _spaces.sub(_markup.sub(_links.sub(plain, "", true), "", true), " ", true).strip_edges()
	if _rude(plain.to_lower()):
		return ""
	return plain if plain.length() <= LIMIT else plain.left(LIMIT - 1).strip_edges() + "…"


# Words typed letter by letter or in pairs are also read glued together.
func _rude(text: String) -> bool:
	var words := text.split(" ", false)
	var run: Array[String] = []
	for word: String in words + PackedStringArray([""]):
		var bare := _russian_form(word) if _cyrillic.search(word) != null else _clutter.sub(word, "", true)
		if not word.is_empty() and bare.length() <= 2:
			if _bad(word):
				return true
			run.append(word)
			continue
		for start in run.size() - 1:
			if _bad("".join(run.slice(start))):
				return true
		run.clear()
		if _bad(word):
			return true
	return false


func _bad(word: String) -> bool:
	if _cyrillic.search(word) != null:
		var russian := _russian_form(word)
		if _russian.any(func(pattern: RegEx) -> bool: return pattern.search(russian) != null):
			return true
	if _latin.search(word) == null:
		return false
	var english := ""
	for symbol: String in word:
		english += DISGUISES.get(symbol, symbol)
	english = _clutter.sub(english, "", true)
	return _english.search(english) != null or _english.search(_repeats.sub(english, "$1", true)) != null


func _russian_form(word: String) -> String:
	var russian := ""
	for symbol: String in word:
		russian += LOOKALIKES.get(symbol, symbol)
	return _repeats.sub(_noise.sub(russian, "", true), "$1", true)
