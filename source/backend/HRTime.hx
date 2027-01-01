package backend;

/**
 * [RSlice] 高精度计时器(秒)。
 * hxcpp 运行时自带 __time_stamp()：Windows 走 QueryPerformanceCounter，
 * macOS/Linux 走 gettimeofday(微秒级)；而 lime 的 Lib.getTimer()/haxe.Timer.stamp()
 * 只有整毫秒粒度，高帧率下帧间隔会被量化成 0/1ms。
 */
#if cpp
@:native("__time_stamp")
private extern function cppTimeStamp():Float;
#end

class HRTime
{
	inline public static function seconds():Float
	{
		#if cpp
		return cppTimeStamp();
		#else
		return haxe.Timer.stamp();
		#end
	}
}
