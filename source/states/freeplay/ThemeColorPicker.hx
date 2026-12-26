package states.freeplay;

import flixel.FlxSprite;
import flixel.group.FlxSpriteGroup;
import flixel.FlxG;
import flixel.text.FlxText;
import states.freeplay.PaletteLabels;
import states.freeplay.DesignTokens;

/** Ten touch/click targets for the local palette, without changing global input bindings. */
class ThemeColorPicker extends FlxSpriteGroup {
	public static final PADDING:Int = 16;
	static inline var PITCH:Int = 94;
	static inline var TILE:Int = 68;
	var tileArt:Array<FlxSprite> = [];
	var colors:Array<FlxColor>;
	var labels:Array<FlxText> = [];
	var selected:Int = 0;
	var hover:Int = -1;
	/** Picker is drawn midway down the settings list, not at its constructor's Y. */
	public var offsetIndex:Int = -100;
	public var justPicked:Bool = false;
	public function setOffsetIndex(index:Int):Void { offsetIndex = index; }

	public function new(?onSelect:Int->Void) {
		super(PADDING, 502);
		colors = DesignTokens.primaryPalette();
		scrollFactor.set();
		for (i in 0...DesignTokens.THEME_COUNT) {
			var tile = new FlxSprite(13 + PITCH * i, 6).makeGraphic(TILE, TILE, colors[i]);
			tile.antialiasing = ClientPrefs.data.antialiasing;
			add(tile);
			tileArt.push(tile);
			var caption = new FlxText(tile.x - 3, tile.y + TILE + 5, TILE + 6, PaletteLabels.getNames()[i]);
			caption.setFormat(Paths.font('vcr.ttf'), 14, 0xCAD3E8, CENTER, OUTLINE, 0xFF111421);
			caption.borderSize = 1.5;
			caption.scrollFactor.set();
			add(caption);
			labels.push(caption);
		}
		selected = DesignTokens.themeIndex;
		DesignTokens.addThemeListener(syncSelection);
		syncSelection();
	}


	public function hitTest(pointX:Float, pointY:Float):Int {
		if (pointY < 538 || pointY >= 538 + 79) return -1;
		var column:Int = Math.round((pointX - 13 - 34) / PITCH);
		if (column < 0 || column >= 10) return -1;
		var local:Float = pointX - (x + 13 + PITCH * column);
		return (local >= 0 && local < TILE) ? column : -1;
	}

	public function chooseAt(pointX:Float, pointY:Float):Bool {
		var choice:Int = hitTest(pointX, pointY);
		if (choice < 0) return false;
		justPicked = true;
		if (choice != DesignTokens.themeIndex) DesignTokens.applyTheme(choice, false, true);
		FlxG.sound.play(Paths.sound('scrollMenu'));
		return true;
	}

	public function handleInput(justClicked:Bool):Void {
		if (justClicked) chooseAt(FlxG.mouse.x, FlxG.mouse.y);
		hover = hitTest(FlxG.mouse.x, FlxG.mouse.y);
	}

	public function moveChoice(delta:Int):Void {
		var next:Int = FlxMath.wrap(DesignTokens.themeIndex + delta, 0, DesignTokens.THEME_COUNT - 1);
		DesignTokens.applyTheme(next, false, true);
		FlxG.sound.play(Paths.sound('scrollMenu'));
	}

	function syncSelection():Void {
		selected = DesignTokens.themeIndex;
		for (i => tile in tileArt) {
			var isSelected:Bool = i == selected;
			tile.scale.set(isSelected ? 1.18 : 1);
			tile.updateHitbox();
			tile.x = 13 + i * PITCH + (TILE - tile.width) / 2;
			tile.y = 6 + (TILE - tile.height) / 2;
			tile.color = (isSelected ? 0xFFFFFFFF : 0xFFB5BBCB);
			labels[i].setFormat(Paths.font('vcr.ttf'), isSelected ? 16 : 14, isSelected ? colors[i] : 0xA6B1C7, CENTER, OUTLINE, 0xFF111421);
		}
	}

	override function update(elapsed:Float):Void {
		super.update(elapsed);
		if (hover >= 0) {
			tileArt[hover].color = 0xFFFFFFFF;
			tileArt[hover].scale.set(1.08);
			tileArt[hover].updateHitbox();
			tileArt[hover].x = 13 + hover * PITCH + (TILE - tileArt[hover].width) / 2;
		}
	}

	override function destroy():Void {
		DesignTokens.removeThemeListener(syncSelection);
		super.destroy();
	}
}
