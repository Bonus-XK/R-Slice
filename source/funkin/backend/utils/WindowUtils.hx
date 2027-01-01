package funkin.backend.utils;

/**
 * CNE 兼容：WindowUtils.winTitle 窗口标题代理。
 */
class WindowUtils
{
	public static var winTitle(get, set):String;

	static function get_winTitle():String
	{
		try return FlxG.stage.window.title
		catch (e:Dynamic) return '';
	}

	static function set_winTitle(v:String):String
	{
		try FlxG.stage.window.title = v
		catch (e:Dynamic) {}
		return v;
	}
}
