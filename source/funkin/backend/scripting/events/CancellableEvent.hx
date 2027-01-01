package funkin.backend.scripting.events;

/**
 * CNE 兼容：可取消事件基类（脚本通过 cancel()/preventDefault() 取消默认行为）。
 */
class CancellableEvent
{
	public var cancelled:Bool = false;
	public var data:Dynamic = {};
	@:noCompletion public var __continueCalls:Bool = true;

	public function new() {}

	public function preventDefault(c:Bool = false):Void
	{
		cancelled = true;
		__continueCalls = c;
	}

	public function cancel(c:Bool = true):Void
	{
		preventDefault(c);
	}
}
