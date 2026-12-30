class_name Lang
## Language of the game.
##
## All texts in the code and in data/ are written in German. The German text
## is also the key of its translation in locale/<locale>.po. A text without an
## entry there simply stays German (tests/check_translations.py finds those).
##
## Rules for new texts:
##   plain text   : write it in German where it is needed. Everything that puts
##                  text on the screen (hud, menus, skill tree, touch buttons,
##                  GameFeel.text_popup) runs it through t() itself.
##   with numbers : translate the template: Lang.t("Stage %d erreicht") % n
##   put together : translate every part: Lang.t(a) + "  ·  " + Lang.t(b)
## Then add the translations to every file in locale/.
##
## Another language needs its own .po file (also listed in project.godot
## under internationalization) and an entry in NAMES.

## Languages to choose from, by locale, with the name shown in the menu.
const NAMES := {
	"de": "Deutsch", "en": "English", "es": "Español",
	"pt_BR": "Português", "zh_CN": "简体中文",
}


## Alles ist auf Deutsch geschrieben, andere Sprachen gibt es hier nicht.
static func t(text: String) -> String:
	return text


static func current() -> String:
	return "de"
