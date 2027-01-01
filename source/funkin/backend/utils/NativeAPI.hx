package funkin.backend.utils;

/**
 * CNE 兼容：NativeAPI 空实现。
 */
class NativeAPI
{
	public static function setWindowBorderColor(title:String, color:Int, horizontal:Bool = false, vertical:Bool = false):Void {}

	public static function allocConsole():Void {}
}
