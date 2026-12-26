#if LUA_ALLOWED
package psychlua;

import llua.State;
import llua.Lua;
import llua.Convert;

/**
 * [RSlice] 热路径 Lua 回调快速分发:
 * 模组脚本每帧会发起上百次 setProperty/getProperty/tween 等回调, 通用路径需要
 * 构造 args 数组 + Reflect.callMethod + Convert.fromLua 逐参数装箱, 开销极大。
 * 这里对最常见的回调按 Lua 栈直接读取类型化参数并调用静态实现;
 * 未覆盖的回调返回 -1, 由 CallbackHandler 走原通用路径(行为完全一致)。
 */
class FastLua
{
	static inline function argDyn(l:State, idx:Int):Dynamic
	{
		return switch (Lua.type(l, idx))
		{
			case Lua.LUA_TNIL: null;
			case Lua.LUA_TBOOLEAN: Lua.toboolean(l, idx);
			case Lua.LUA_TNUMBER: Lua.tonumber(l, idx);
			case Lua.LUA_TSTRING: Lua.tostring(l, idx);
			default: Convert.fromLua(l, idx);
		}
	}

	static inline function pushResult(l:State, ret:Dynamic):Int
	{
		if (ret == null) return 0;
		if ((ret is Int))
		{
			Lua.pushinteger(l, ret);
			return 1;
		}
		if ((ret is Float))
		{
			Lua.pushnumber(l, ret);
			return 1;
		}
		if ((ret is Bool))
		{
			Lua.pushboolean(l, ret);
			return 1;
		}
		if ((ret is String))
		{
			Lua.pushstring(l, ret);
			return 1;
		}
		Convert.toLua(l, ret);
		return 1;
	}

	public static function invoke(l:State, fname:String):Int
	{
		switch (fname)
		{
			case 'setProperty':
			{
				var n:Int = Lua.gettop(l);
				var variable:String = Lua.tostring(l, 1);
				var value:Dynamic = argDyn(l, 2);
				var allowMaps:Bool = n >= 3 ? Lua.toboolean(l, 3) : false;
				var allowInstances:Bool = n >= 4 ? Lua.toboolean(l, 4) : false;
				return pushResult(l, ReflectionFunctions.setPropertyImpl(variable, value, allowMaps, allowInstances));
			}
			case 'setPropertyFromGroup':
			{
				var n:Int = Lua.gettop(l);
				var group:String = Lua.tostring(l, 1);
				var index:Int = Std.int(Lua.tonumber(l, 2));
				var variable:Dynamic = argDyn(l, 3);
				var value:Dynamic = argDyn(l, 4);
				var allowMaps:Bool = n >= 5 ? Lua.toboolean(l, 5) : false;
				var allowInstances:Bool = n >= 6 ? Lua.toboolean(l, 6) : false;
				return pushResult(l, ReflectionFunctions.setPropertyFromGroupImpl(group, index, variable, value, allowMaps, allowInstances));
			}
			case 'noteTweenY', 'noteTweenX', 'noteTweenAngle', 'noteTweenAlpha', 'noteTweenDirection':
			{
				var n:Int = Lua.gettop(l);
				var tag:String = argDyn(l, 1);
				var note:Int = Std.int(Lua.tonumber(l, 2));
				var value:Dynamic = argDyn(l, 3);
				var duration:Float = Lua.tonumber(l, 4);
				var ease:String = n >= 5 ? argDyn(l, 5) : 'linear';
				var key:String = switch (fname)
				{
					case 'noteTweenY': 'y';
					case 'noteTweenX': 'x';
					case 'noteTweenAngle': 'angle';
					case 'noteTweenAlpha': 'alpha';
					default: 'direction';
				}
				return pushResult(l, FunkinLua.noteTweenFunctionStatic(tag, note, value, duration, ease, key));
			}
			case 'doTweenAlpha', 'doTweenY', 'doTweenX', 'doTweenAngle':
			{
				var n:Int = Lua.gettop(l);
				var tag:String = argDyn(l, 1);
				var vars:String = Lua.tostring(l, 2);
				var value:Dynamic = argDyn(l, 3);
				var duration:Float = Lua.tonumber(l, 4);
				var ease:String = n >= 5 ? argDyn(l, 5) : 'linear';
				var key:String = switch (fname)
				{
					case 'doTweenAlpha': 'alpha';
					case 'doTweenY': 'y';
					case 'doTweenX': 'x';
					default: 'angle';
				}
				return pushResult(l, FunkinLua.oldTweenFunctionStatic(tag, vars, value, duration, ease, fname, key));
			}
			case 'getProperty':
			{
				var n:Int = Lua.gettop(l);
				var variable:String = Lua.tostring(l, 1);
				var allowMaps:Bool = n >= 2 ? Lua.toboolean(l, 2) : false;
				return pushResult(l, ReflectionFunctions.getPropertyImpl(variable, allowMaps));
			}
			case 'getSongPosition':
			{
				Lua.pushnumber(l, Conductor.songPosition);
				return 1;
			}
			case 'getPropertyFromGroup':
			{
				var n:Int = Lua.gettop(l);
				var group:String = Lua.tostring(l, 1);
				var index:Int = Std.int(Lua.tonumber(l, 2));
				var variable:Dynamic = argDyn(l, 3);
				var allowMaps:Bool = n >= 4 ? Lua.toboolean(l, 4) : false;
				return pushResult(l, ReflectionFunctions.getPropertyFromGroupImpl(group, index, variable, allowMaps));
			}
			case 'doTweenZoom':
			{
				var n:Int = Lua.gettop(l);
				var tag:String = argDyn(l, 1);
				var camera:String = Lua.tostring(l, 2);
				var value:Dynamic = argDyn(l, 3);
				var duration:Float = Lua.tonumber(l, 4);
				var ease:String = n >= 5 ? argDyn(l, 5) : 'linear';
				switch(camera.toLowerCase()) {
					case 'camgame' | 'game': camera = 'camGame';
					case 'camhud' | 'hud': camera = 'camHUD';
					case 'camother' | 'other': camera = 'camOther';
					default:
						var cam:FlxCamera = MusicBeatState.getVariables().get(camera);
						if (cam == null || !Std.isOfType(cam, FlxCamera)) camera = 'camGame';
				}
				return pushResult(l, FunkinLua.oldTweenFunctionStatic(tag, camera, value, duration, ease, 'doTweenZoom', 'zoom'));
			}
			case 'setShaderFloat':
			{
				var ok:Bool = ShaderFunctions.setShaderFloatImpl(Lua.tostring(l, 1), Lua.tostring(l, 2), Lua.tonumber(l, 3));
				Lua.pushboolean(l, ok);
				return 1;
			}
		}
		return -1;
	}
}
#end
