package funkin.backend.scripting.events;

/**
 * CNE 兼容：玩家命中/对手命中事件。
 */
class NoteHitEvent extends CancellableEvent
{
	public var animCancelled:Bool = false;
	public var strumGlowCancelled:Bool = false;
	public var deleteNote:Bool = true;
	public var unmuteVocals:Bool = true;
	public var enableCamZooming:Bool = true;
	public var autoHitLastSustain:Bool = true;
	public var misses:Bool = true;
	public var countAsCombo:Bool = true;
	public var countScore:Bool = true;
	public var showRating:Null<Bool> = null;
	public var displayRating:Bool = true;
	public var displayCombo:Bool = true;
	public var note:Dynamic = null;
	public var character:Dynamic = null;
	public var characters:Array<Dynamic> = [];
	public var player:Bool = false;
	public var noteType:String = null;
	public var animSuffix:String = '';
	public var direction:Int = 0;
	public var score:Int = 0;
	public var rating:String = '';
	public var tweenDuration:Float = 0.3;
	public var startDelay:Float = 0;

	public function new()
	{
		super();
	}
}
