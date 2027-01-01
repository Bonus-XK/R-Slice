package funkin.backend.system.modules;

/**
 * CNE 兼容：FunkinCache 占位。
 */
class FunkinCache
{
	public static var instance:FunkinCache = new FunkinCache();

	public function new() {}

	public function clearSecondLayer():Void {}

	public function clear():Void {}
}
