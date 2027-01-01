package funkin.backend.system.framerate;

/**
 * CNE 兼容：Framerate 调试面板占位。
 */
class Framerate
{
	public static var instance:Dynamic = {visible: true};
	public static var debugMode:Int = 0;
	public static var memoryCounter:Dynamic = {visible: false};
	public static var codenameBuildField:Dynamic = {visible: false};
	public static var fpsCounter:Dynamic = {visible: false};
	public static var offset:Dynamic = {y: 0};
}
