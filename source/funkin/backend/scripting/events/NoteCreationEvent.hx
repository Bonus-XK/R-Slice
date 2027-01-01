package funkin.backend.scripting.events;

/**
 * CNE 兼容：音符创建事件。
 */
class NoteCreationEvent extends CancellableEvent
{
	public var note:Dynamic = null;
	public var strumID:Int = 0;
	public var noteType:String = null;
	public var noteTypeID:Int = 0;
	public var strumLineID:Int = 0;
	public var mustHit:Bool = false;
	public var player:Int = 0;
	public var noteSprite:String = null;
	public var noteScale:Float = 1;
	public var animSuffix:String = '';

	public function new()
	{
		super();
	}
}
