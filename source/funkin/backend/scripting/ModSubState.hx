package funkin.backend.scripting;

import backend.cne.script.CNEScriptHost;

/**
 * CNE 兼容：ModSubState —— 运行 data/states/<name>.hx 的 HScript 子状态。
 */
class ModSubState extends backend.MusicBeatSubstate
{
	public static var lastName:String = null;
	public static var lastData:Dynamic = null;
	public var data:Dynamic = null;
	public var scriptName:String = null;

	public function new(_stateName:String, ?_data:Dynamic)
	{
		super();
		if (_stateName != null && _stateName != lastName)
		{
			lastName = _stateName;
			lastData = null;
		}
		if (_data != null) lastData = _data;
		data = lastData;
		scriptName = _stateName;
	}

	override function create():Void
	{
		super.create();
		CNEScriptHost.attachStateScript(this, scriptName);
		CNEScriptHost.callStateScript(this, 'create', []);
		CNEScriptHost.callStateScript(this, 'postCreate', []);
	}

	override function destroy():Void
	{
		CNEScriptHost.callStateScript(this, 'destroy', []);
		CNEScriptHost.detachStateScript(this);
		super.destroy();
	}
}
