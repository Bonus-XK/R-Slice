package funkin.backend.scripting;

import backend.cne.script.CNEScriptHost;

/**
 * CNE 兼容：ModState —— 运行 data/states/<name>.hx 的 HScript 状态。
 * 参考：CodenameEngine 1.0.1 funkin.backend.scripting.ModState
 */
class ModState extends backend.MusicBeatState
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

	override function update(elapsed:Float):Void
	{
		CNEScriptHost.callStateScript(this, 'preUpdate', [elapsed]);
		CNEScriptHost.callStateScript(this, 'update', [elapsed]);
		super.update(elapsed);
		CNEScriptHost.callStateScript(this, 'postUpdate', [elapsed]);
	}

	override function destroy():Void
	{
		CNEScriptHost.callStateScript(this, 'destroy', []);
		CNEScriptHost.detachStateScript(this);
		super.destroy();
	}
}
