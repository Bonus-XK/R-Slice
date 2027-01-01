package funkin.backend.scripting.events;

/**
 * CNE 兼容：歌曲事件回调对象（event.event 为原始 ChartEvent）。
 */
class EventGameEvent extends CancellableEvent
{
	public var event:Dynamic = null;

	public function new(?ev:Dynamic)
	{
		super();
		event = ev;
	}
}
