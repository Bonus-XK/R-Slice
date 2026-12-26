#if LUA_ALLOWED
package psychlua;

class CallbackHandler
{
	// [RSlice] 可选 Lua 回调耗时剖析(RSLICE_PROFILE=1 时由 Main 开启)
	public static var profOn:Bool = false;
	public static var profTime:Float = 0;
	public static var profCalls:Int = 0;
	public static var profByFunc:Map<String, Float> = new Map<String, Float>();
	public static var profCountByFunc:Map<String, Int> = new Map<String, Int>();

	public static inline function call(l:State, fname:String):Int
	{
		#if sys
		var profT0:Float = profOn ? haxe.Timer.stamp() : 0;
		#end
		var result:Int = 0;
		#if LUA_ALLOWED
		// [RSlice] 热点回调快速分发(未命中返回 -1 走下方通用路径)
		var fastResult:Int = FastLua.invoke(l, fname);
		if (fastResult >= 0)
		{
			result = fastResult;
			#if sys
			if (profOn)
			{
				var dt:Float = haxe.Timer.stamp() - profT0;
				profTime += dt;
				profCalls++;
				var old = profByFunc.get(fname);
				profByFunc.set(fname, (old != null ? old : 0) + dt);
				var oldC = profCountByFunc.get(fname);
				profCountByFunc.set(fname, (oldC != null ? oldC : 0) + 1);
			}
			#end
			return result;
		}
		#end
		try
		{
			//trace('calling $fname');
			var cbf:Dynamic = Lua_helper.callbacks.get(fname);

			//Local functions have the lowest priority
			//This is to prevent a "for" loop being called in every single operation,
			//so that it only loops on reserved/special functions
			if(cbf == null)
			{
				//trace('checking last script');
				var last:FunkinLua = FunkinLua.lastCalledScript;
				if(last == null || last.lua != l)
				{
					//trace('looping thru scripts');
					for (script in PlayState.instance.luaArray)
						if(script != FunkinLua.lastCalledScript && script != null && script.lua == l)
						{
							//trace('found script');
							cbf = script.callbacks.get(fname);
							break;
						}
				}
				else cbf = last.callbacks.get(fname);
			}

			if(cbf == null) return 0;

			var nparams:Int = Lua.gettop(l);
			// [RSlice] 按实参个数直接调用回调, 避免每次构造 args 数组 + Reflect.callMethod 反射开销
			var ret:Dynamic = null;
			switch (nparams)
			{
				case 0:
					ret = cbf();
				case 1:
					ret = cbf(Convert.fromLua(l, 1));
				case 2:
					ret = cbf(Convert.fromLua(l, 1), Convert.fromLua(l, 2));
				case 3:
					ret = cbf(Convert.fromLua(l, 1), Convert.fromLua(l, 2), Convert.fromLua(l, 3));
				case 4:
					ret = cbf(Convert.fromLua(l, 1), Convert.fromLua(l, 2), Convert.fromLua(l, 3), Convert.fromLua(l, 4));
				case 5:
					ret = cbf(Convert.fromLua(l, 1), Convert.fromLua(l, 2), Convert.fromLua(l, 3), Convert.fromLua(l, 4), Convert.fromLua(l, 5));
				case 6:
					ret = cbf(Convert.fromLua(l, 1), Convert.fromLua(l, 2), Convert.fromLua(l, 3), Convert.fromLua(l, 4), Convert.fromLua(l, 5), Convert.fromLua(l, 6));
				default:
					var args:Array<Dynamic> = [];
					for (i in 0...nparams) {
						args[i] = Convert.fromLua(l, i + 1);
					}
					ret = Reflect.callMethod(null, cbf, args);
			}

			if(ret != null){
				Convert.toLua(l, ret);
				result = 1;
			}
		}
		catch(e:haxe.Exception)
		{
			if(Lua_helper.sendErrorsToLua)
			{
				LuaL.error(l, 'CALLBACK ERROR! ${e.details()}');
				result = 0;
			}
			else throw e;
		}
		#if sys
		if (profOn)
		{
			var dt:Float = haxe.Timer.stamp() - profT0;
			profTime += dt;
			profCalls++;
			var old = profByFunc.get(fname);
			profByFunc.set(fname, (old != null ? old : 0) + dt);
			var oldC = profCountByFunc.get(fname);
			profCountByFunc.set(fname, (oldC != null ? oldC : 0) + 1);
		}
		#end
		return result;
	}
}
#end
