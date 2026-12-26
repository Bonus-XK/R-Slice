package states.freeplay;

/** Platform font fallback for localized palette captions. */
class PaletteLabels {
	public static final KEYS:Array<String> = ['cyan', 'blue', 'purple', 'magenta', 'orange', 'gold', 'green', 'teal', 'red', 'pink'];
	public static final NAMES:Array<String> = ['Cyan', 'Blue', 'Purple', 'Magenta', 'Orange', 'Gold', 'Green', 'Teal', 'Red', 'Pink'];
	public static function getNames():Array<String> {
		var names:Array<String> = [];
		for (i in 0...KEYS.length) names.push(Language.getPhrase('theme_name_' + KEYS[i], NAMES[i]));
		return names;
	}
}
