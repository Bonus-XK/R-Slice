package objects;

import flixel.text.FlxText;

/**
 * Chinese/CJK menu item text (future.ttf).
 * Mirrors Alphabet's menu-item motion API so existing menus can host it
 * alongside or instead of Alphabet items WITHOUT touching Alphabet itself.
 */
class CjkText extends FlxText
{
	public var isMenuItem:Bool = false;
	public var targetY:Float = 0;
	public var changeX:Bool = true;
	public var changeY:Bool = true;
	public var distancePerItem:FlxPoint = new FlxPoint(20, 120);
	public var startPosition:FlxPoint = new FlxPoint(0, 0);

	public function new(x:Float, y:Float, text:String = '', size:Int = 28, ?bold:Bool = false)
	{
		super(x, y, 0, text, size);
		startPosition.set(x, y);
		setFormat(Paths.font('future.ttf'), size, FlxColor.WHITE, LEFT, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
		borderSize = 2.4;
		antialiasing = ClientPrefs.data.antialiasing;
		moves = true;
	}

	override function update(elapsed:Float)
	{
		if (isMenuItem)
		{
			var lerpVal:Float = Math.exp(-elapsed * 9.6);
			if (changeX)
				x = FlxMath.lerp((targetY * distancePerItem.x) + startPosition.x, x, lerpVal);
			if (changeY)
				y = FlxMath.lerp((targetY * 1.3 * distancePerItem.y) + startPosition.y, y, lerpVal);
		}
		super.update(elapsed);
	}

	public function snapToPosition():Void
	{
		if (!isMenuItem) return;
		if (changeX) x = (targetY * distancePerItem.x) + startPosition.x;
		if (changeY) y = (targetY * 1.3 * distancePerItem.y) + startPosition.y;
	}

	public function setScale(newX:Float, ?newY:Null<Float> = null):Void
	{
		if (newY == null) newY = newX;
		scale.set(newX, newY);
	}

	public function setAlignmentFromString(align:String):Void
	{
		alignment = switch (align.toLowerCase().trim())
		{
			case 'right': RIGHT;
			case 'center' | 'centered': CENTER;
			default: LEFT;
		};
	}
}