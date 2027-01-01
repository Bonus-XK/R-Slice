package funkin.backend.scripting.events;

/**
 * CNE 兼容：倒计时事件。
 */
class CountdownEvent extends CancellableEvent
{
	public var swagCounter:Int = 0;
	public var volume:Float = 1;
	public var soundPath:String = '';
	public var spritePath:String = '';
	public var scale:Float = 1;
	public var antialiasing:Bool = true;
	public var sprite:Dynamic = null;
	public var spriteTween:Dynamic = null;
	public var sound:Dynamic = null;

	public function new()
	{
		super();
	}
}
