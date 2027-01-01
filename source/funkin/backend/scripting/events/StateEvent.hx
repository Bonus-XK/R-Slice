package funkin.backend.scripting.events;

/**
 * CNE 兼容：状态事件（暂停/子状态开关）。
 */
class StateEvent extends CancellableEvent
{
	public var substate:Dynamic = null;

	public function new(?sub:Dynamic)
	{
		super();
		substate = sub;
	}
}
