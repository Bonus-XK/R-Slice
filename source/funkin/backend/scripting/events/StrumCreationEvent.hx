package funkin.backend.scripting.events;

/**
 * CNE 兼容：strumline 音符接收器创建事件。
 */
class StrumCreationEvent extends CancellableEvent
{
	public var strum:Dynamic = null;
	public var player:Int = 0;
	public var strumID:Int = 0;
	public var animPrefix:String = '';
	public var sprite:String = 'game/notes/default';
	public var __doAnimation:Bool = true;

	public function new()
	{
		super();
	}

	public function cancelAnimation():Void
	{
		__doAnimation = false;
	}
}
