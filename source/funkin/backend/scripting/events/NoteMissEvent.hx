package funkin.backend.scripting.events;

/**
 * CNE 兼容：玩家漏音事件。
 */
class NoteMissEvent extends CancellableEvent
{
	public var animCancelled:Bool = false;
	public var deleteNote:Bool = true;
	public var stunned:Bool = true;
	public var resetCombo:Bool = true;
	public var playMissSound:Bool = true;
	public var note:Dynamic = null;
	public var score:Int = 0;
	public var misses:Int = 0;
	public var muteVocals:Bool = false;
	public var healthGain:Float = 0;
	public var missSound:String = '';
	public var missVolume:Float = 1;
	public var ghostMiss:Bool = false;
	public var gfSad:Bool = false;
	public var gfSadAnim:String = '';
	public var forceGfAnim:Bool = false;
	public var forceAnim:Null<Bool> = null;
	public var animSuffix:String = '';
	public var character:Dynamic = null;
	public var characters:Array<Dynamic> = [];
	public var playerID:Int = 0;
	public var noteType:String = null;
	public var direction:Int = 0;
	public var accuracy:Null<Float> = null;

	public function new()
	{
		super();
	}
}
