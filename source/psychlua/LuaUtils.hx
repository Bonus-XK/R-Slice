package psychlua;

import flixel.FlxState;
import backend.WeekData;
import objects.Character;

import openfl.display.BlendMode;
import Type.ValueType;

import substates.GameOverSubstate;

typedef LuaTweenOptions = {
	type:FlxTweenType,
	startDelay:Float,
	onUpdate:Null<String>,
	onStart:Null<String>,
	onComplete:Null<String>,
	loopDelay:Float,
	ease:EaseFunction
}

class LuaUtils
{
	public static final Function_Stop:String = "##PSYCHLUA_FUNCTIONSTOP";
	public static final Function_Continue:String = "##PSYCHLUA_FUNCTIONCONTINUE";
	public static final Function_StopLua:String = "##PSYCHLUA_FUNCTIONSTOPLUA";
	public static final Function_StopHScript:String = "##PSYCHLUA_FUNCTIONSTOPHSCRIPT";
	public static final Function_StopAll:String = "##PSYCHLUA_FUNCTIONSTOPALL";

	public static function getLuaTween(options:Dynamic)
	{
		return (options != null) ? {
			type: getTweenTypeByString(options.type),
			startDelay: options.startDelay,
			onUpdate: options.onUpdate,
			onStart: options.onStart,
			onComplete: options.onComplete,
			loopDelay: options.loopDelay,
			ease: getTweenEaseByString(options.ease)
		} : null;
	}

	/** [RSlice] 常用对象名快速解析: 先查 Lua 变量表(命中率最高), 再走 PlayState 字段快速表。 */
	public static function getObjectDirectlyFast(objectName:String):Dynamic
	{
		fastObjCalls++;
		var vars:Map<String, Dynamic> = MusicBeatState.getVariables();
		var obj:Dynamic = vars.get(objectName);
		if (obj != null) return obj;
		// [RSlice] 已确认不存在的字段名缓存, 避免重复 Reflect 失败(Lua 对象仍先查 variables, 后创建也能命中)
		if (missingObjNames.exists(objectName)) return null;
		switch (objectName)
		{
			case 'this' | 'instance' | 'game':
				return PlayState.instance;
			case 'strumLineNotes':
				return PlayState.instance != null ? PlayState.instance.strumLineNotes : null;
			case 'playerStrums':
				return PlayState.instance != null ? PlayState.instance.playerStrums : null;
			case 'opponentStrums':
				return PlayState.instance != null ? PlayState.instance.opponentStrums : null;
			case 'notes':
				return PlayState.instance != null ? PlayState.instance.notes : null;
			case 'dad':
				return PlayState.instance != null ? PlayState.instance.dad : null;
			case 'boyfriend':
				return PlayState.instance != null ? PlayState.instance.boyfriend : null;
			case 'gf':
				return PlayState.instance != null ? PlayState.instance.gf : null;
			case 'dadGroup':
				return PlayState.instance != null ? PlayState.instance.dadGroup : null;
			case 'boyfriendGroup':
				return PlayState.instance != null ? PlayState.instance.boyfriendGroup : null;
			case 'gfGroup':
				return PlayState.instance != null ? PlayState.instance.gfGroup : null;
			case 'strumLine':
				return PlayState.instance != null ? PlayState.instance.strumLineNotes : null;
			case 'healthBar':
				return PlayState.instance != null ? PlayState.instance.healthBar : null;
			case 'timeBar':
				return PlayState.instance != null ? PlayState.instance.timeBar : null;
			case 'iconP1':
				return PlayState.instance != null ? PlayState.instance.iconP1 : null;
			case 'iconP2':
				return PlayState.instance != null ? PlayState.instance.iconP2 : null;
			case 'scoreTxt':
				return PlayState.instance != null ? PlayState.instance.scoreTxt : null;
			case 'timeTxt':
				return PlayState.instance != null ? PlayState.instance.timeTxt : null;
			case 'botplayTxt':
				return PlayState.instance != null ? PlayState.instance.botplayTxt : null;
			case 'watermarkTxt':
				return PlayState.instance != null ? PlayState.instance.watermarkTxt : null;
			case 'judgementCounterTxt':
				return PlayState.instance != null ? PlayState.instance.judgementCounterTxt : null;
			case 'camGame':
				return PlayState.instance != null ? PlayState.instance.camGame : null;
			case 'camHUD':
				return PlayState.instance != null ? PlayState.instance.camHUD : null;
			case 'camOther':
				return PlayState.instance != null ? PlayState.instance.camOther : null;
		}
		fastObjMisses++;
		obj = getVarInArray(getTargetInstance(), objectName, false);
		if (obj == null) missingObjNames.set(objectName, true);
		return obj;
	}

	private static var missingObjNames:Map<String, Bool> = new Map<String, Bool>();

	// [RSlice] 快速路径命中统计(剖析用)
	public static var fastSetCalls:Int = 0;
	public static var fastSetHits:Int = 0;
	public static var fastGetCalls:Int = 0;
	public static var fastGetHits:Int = 0;
	public static var fastObjCalls:Int = 0;
	public static var fastObjMisses:Int = 0;
	public static var tweenSigCalls:Int = 0;
	public static var tweenSigHits:Int = 0;

	/** [RSlice] FlxSprite 常用属性直写快速路径; 未命中返回 false 走通用反射。 */
	public static inline function fastSetSpriteProp(spr:Dynamic, prop:String, value:Dynamic):Bool
	{
		fastSetCalls++;
		if ((spr is flixel.FlxSprite))
		{
			var sp:flixel.FlxSprite = cast spr;
			switch (prop)
			{
				case 'x':
					sp.x = value;
					fastSetHits++;
					return true;
				case 'y':
					sp.y = value;
					fastSetHits++;
					return true;
				case 'alpha':
					sp.alpha = value;
					fastSetHits++;
					return true;
				case 'angle':
					sp.angle = value;
					fastSetHits++;
					return true;
				case 'visible':
					sp.visible = value;
					fastSetHits++;
					return true;
				case 'color':
					sp.color = value;
					fastSetHits++;
					return true;
				case 'antialiasing':
					sp.antialiasing = value;
					fastSetHits++;
					return true;
				case 'flipX':
					sp.flipX = value;
					fastSetHits++;
					return true;
				case 'flipY':
					sp.flipY = value;
					fastSetHits++;
					return true;
				case 'scale.x':
					sp.scale.x = value;
					fastSetHits++;
					return true;
				case 'scale.y':
					sp.scale.y = value;
					fastSetHits++;
					return true;
				case 'offset.x':
					sp.offset.x = value;
					fastSetHits++;
					return true;
				case 'offset.y':
					sp.offset.y = value;
					fastSetHits++;
					return true;
				case 'origin.x':
					sp.origin.x = value;
					fastSetHits++;
					return true;
				case 'origin.y':
					sp.origin.y = value;
					fastSetHits++;
					return true;
				case 'scrollFactor.x':
					sp.scrollFactor.x = value;
					fastSetHits++;
					return true;
				case 'scrollFactor.y':
					sp.scrollFactor.y = value;
					fastSetHits++;
					return true;
				default:
					return false;
			}
		}
		return false;
	}

	/** [RSlice] FlxSprite 常用属性直读快速路径; 未命中返回 fastNotFound。 */
	public static var fastNotFound:Dynamic = {};
	public static inline function fastGetSpriteProp(spr:Dynamic, prop:String):Dynamic
	{
		fastGetCalls++;
		if ((spr is flixel.FlxSprite))
		{
			var sp:flixel.FlxSprite = cast spr;
			var r:Dynamic = fastNotFound;
			switch (prop)
			{
				case 'x': r = sp.x;
				case 'y': r = sp.y;
				case 'alpha': r = sp.alpha;
				case 'angle': r = sp.angle;
				case 'visible': r = sp.visible;
				case 'color': r = sp.color;
				case 'antialiasing': r = sp.antialiasing;
				case 'flipX': r = sp.flipX;
				case 'flipY': r = sp.flipY;
				case 'width': r = sp.width;
				case 'height': r = sp.height;
				case 'scale.x': r = sp.scale.x;
				case 'scale.y': r = sp.scale.y;
				case 'offset.x': r = sp.offset.x;
				case 'offset.y': r = sp.offset.y;
				case 'origin.x': r = sp.origin.x;
				case 'origin.y': r = sp.origin.y;
			}
			if (r != fastNotFound) fastGetHits++;
			return r;
		}
		return fastNotFound;
	}

	public static function setVarInArray(instance:Dynamic, variable:String, value:Dynamic, allowMaps:Bool = false):Any
	{
		if (variable.indexOf('[') >= 0)
		{
			var splitProps:Array<String> = variable.split('[');
			var target:Dynamic = null;
			var vars:Map<String, Dynamic> = MusicBeatState.getVariables();
			if(vars.exists(splitProps[0]))
			{
				var retVal:Dynamic = vars.get(splitProps[0]);
				if(retVal != null)
					target = retVal;
			}
			else target = Reflect.getProperty(instance, splitProps[0]);

			for (i in 1...splitProps.length)
			{
				var j:Dynamic = splitProps[i].substr(0, splitProps[i].length - 1);
				if(i >= splitProps.length-1) //Last array
					target[j] = value;
				else //Anything else
					target = target[j];
			}
			return target;
		}

		if(allowMaps && isMap(instance))
		{
			//trace(instance);
			instance.set(variable, value);
			return value;
		}

		var vars:Map<String, Dynamic> = MusicBeatState.getVariables();
		if(vars.exists(variable))
		{
			vars.set(variable, value);
			return value;
		}
		Reflect.setProperty(instance, variable, value);
		return value;
	}
	public static function getVarInArray(instance:Dynamic, variable:String, allowMaps:Bool = false):Any
	{
		if (variable.indexOf('[') >= 0)
		{
			var splitProps:Array<String> = variable.split('[');
			var target:Dynamic = null;
			var vars:Map<String, Dynamic> = MusicBeatState.getVariables();
			if(vars.exists(splitProps[0]))
			{
				var retVal:Dynamic = vars.get(splitProps[0]);
				if(retVal != null)
					target = retVal;
			}
			else
				target = Reflect.getProperty(instance, splitProps[0]);

			for (i in 1...splitProps.length)
			{
				var j:Dynamic = splitProps[i].substr(0, splitProps[i].length - 1);
				target = target[j];
			}
			return target;
		}
		
		if(allowMaps && isMap(instance))
		{
			//trace(instance);
			return instance.get(variable);
		}

		var vars:Map<String, Dynamic> = MusicBeatState.getVariables();
		if(vars.exists(variable))
		{
			var retVal:Dynamic = vars.get(variable);
			if(retVal != null)
				return retVal;
		}
		return Reflect.getProperty(instance, variable);
	}

	public static function getModSetting(saveTag:String, ?modName:String = null)
	{
		#if MODS_ALLOWED
		if(FlxG.save.data.modSettings == null) FlxG.save.data.modSettings = new Map<String, Dynamic>();

		var settings:Map<String, Dynamic> = FlxG.save.data.modSettings.get(modName);
		var path:String = Paths.mods('$modName/data/settings.json');
		if(NativeFileSystem.exists(path))
		{
			if(settings == null || !settings.exists(saveTag))
			{
				if(settings == null) settings = new Map<String, Dynamic>();
				var data:String = NativeFileSystem.getContent(path);
				try
				{
					//FunkinLua.luaTrace('getModSetting: Trying to find default value for "$saveTag" in Mod: "$modName"');
					var parsedJson:Dynamic = tjson.TJSON.parse(data);
					for (i in 0...parsedJson.length)
					{
						var sub:Dynamic = parsedJson[i];
						if(sub != null && sub.save != null && !settings.exists(sub.save))
						{
							if(sub.type != 'keybind' && sub.type != 'key')
							{
								if(sub.value != null)
								{
									//FunkinLua.luaTrace('getModSetting: Found unsaved value "${sub.save}" in Mod: "$modName"');
									settings.set(sub.save, sub.value);
								}
							}
							else
							{
								//FunkinLua.luaTrace('getModSetting: Found unsaved keybind "${sub.save}" in Mod: "$modName"');
								settings.set(sub.save, {keyboard: (sub.keyboard != null ? sub.keyboard : 'NONE'), gamepad: (sub.gamepad != null ? sub.gamepad : 'NONE')});
							}
						}
					}
					FlxG.save.data.modSettings.set(modName, settings);
				}
				catch(e:Dynamic)
				{
					var errorTitle = 'Mod name: ' + Mods.currentModDirectory;
					var errorMsg = 'An error occurred: $e';
					CoolUtil.showPopUp(errorMsg, errorTitle);
					trace('$errorTitle - $errorMsg');
				}
			}
		}
		else
		{
			FlxG.save.data.modSettings.remove(modName);
			#if (LUA_ALLOWED || HSCRIPT_ALLOWED)
			PlayState.instance.addTextToDebug('getModSetting: $path could not be found!', FlxColor.RED);
			#else
			FlxG.log.warn('getModSetting: $path could not be found!');
			#end
			return null;
		}

		if(settings.exists(saveTag)) return settings.get(saveTag);
		#if (LUA_ALLOWED || HSCRIPT_ALLOWED)
		PlayState.instance.addTextToDebug('getModSetting: "$saveTag" could not be found inside $modName\'s settings!', FlxColor.RED);
		#else
		FlxG.log.warn('getModSetting: "$saveTag" could not be found inside $modName\'s settings!');
		#end
		#end
		return null;
	}
	
	public static function isMap(variable:Dynamic)
	{
		/*switch(Type.typeof(variable)){
			case ValueType.TClass(haxe.ds.StringMap) | ValueType.TClass(haxe.ds.ObjectMap) | ValueType.TClass(haxe.ds.IntMap) | ValueType.TClass(haxe.ds.EnumValueMap):
				return true;
			default:
				return false;
		}*/

		//trace(variable);//! FlxState implements iterator for Playstate, but we can't use them like MAPs
		if(variable.exists != null && variable.keyValueIterator != null && !Std.isOfType(variable,FlxState)) return true;
		return false;
	}

	public static function setGroupStuff(leArray:Dynamic, variable:String, value:Dynamic, ?allowMaps:Bool = false) {
		if (variable.indexOf('.') < 0)
		{
			if (fastSetSpriteProp(leArray, variable, value)) return value;
			if(allowMaps && isMap(leArray)) leArray.set(variable, value);
			else Reflect.setProperty(leArray, variable, value);
			return value;
		}
		if (fastSetSpriteProp(leArray, variable, value)) return value;
		var split:Array<String> = variable.split('.');
		if(split.length > 1) {
			var obj:Dynamic = Reflect.getProperty(leArray, split[0]);
			for (i in 1...split.length-1)
				obj = Reflect.getProperty(obj, split[i]);

			leArray = obj;
			variable = split[split.length-1];
		}
		if(allowMaps && isMap(leArray)) leArray.set(variable, value);
		else Reflect.setProperty(leArray, variable, value);
		return value;
	}
	public static function getGroupStuff(leArray:Dynamic, variable:String, ?allowMaps:Bool = false) {
		if (variable.indexOf('.') < 0)
		{
			var fast:Dynamic = fastGetSpriteProp(leArray, variable);
			if (fast != fastNotFound) return fast;
			if(allowMaps && isMap(leArray)) return leArray.get(variable);
			return Reflect.getProperty(leArray, variable);
		}
		var fast:Dynamic = fastGetSpriteProp(leArray, variable);
		if (fast != fastNotFound) return fast;
		var split:Array<String> = variable.split('.');
		if(split.length > 1) {
			var obj:Dynamic = Reflect.getProperty(leArray, split[0]);
			for (i in 1...split.length-1)
				obj = Reflect.getProperty(obj, split[i]);

			leArray = obj;
			variable = split[split.length-1];
		}

		if(allowMaps && isMap(leArray)) return leArray.get(variable);
		return Reflect.getProperty(leArray, variable);
	}

	public static function getPropertyLoop(split:Array<String>, ?getProperty:Bool=true, ?allowMaps:Bool = false):Dynamic
	{
		var obj:Dynamic = getObjectDirectly(split[0]);
		var end = split.length;
		if(getProperty) end = split.length-1;

		for (i in 1...end) obj = getVarInArray(obj, split[i], allowMaps);
		return obj;
	}

	public static function getObjectDirectly(objectName:String, ?allowMaps:Bool = false):Dynamic
	{
		switch(objectName)
		{
			case 'this' | 'instance' | 'game':
				return PlayState.instance;
			
			default:
				var obj:Dynamic = MusicBeatState.getVariables().get(objectName);
				if(obj == null) obj = getVarInArray(MusicBeatState.getState(), objectName, allowMaps);
				return obj;
		}
	}
	
	public static function isOfTypes(value:Any, types:Array<Dynamic>)
	{
		for (type in types)
		{
			if(Std.isOfType(value, type)) return true;
		}
		return false;
	}
	
	public static function getTargetInstance()
	{
		if(PlayState.instance != null) return PlayState.instance.isDead ? GameOverSubstate.instance : PlayState.instance;
		return MusicBeatState.getState();
	}

	public static inline function getLowestCharacterGroup():FlxSpriteGroup
	{
		var group:FlxSpriteGroup = PlayState.instance.gfGroup;
		var pos:Int = PlayState.instance.members.indexOf(group);

		var newPos:Int = PlayState.instance.members.indexOf(PlayState.instance.boyfriendGroup);
		if(newPos < pos)
		{
			group = PlayState.instance.boyfriendGroup;
			pos = newPos;
		}
		
		newPos = PlayState.instance.members.indexOf(PlayState.instance.dadGroup);
		if(newPos < pos)
		{
			group = PlayState.instance.dadGroup;
			pos = newPos;
		}
		return group;
	}
	
	public static function addAnimByIndices(obj:String, name:String, prefix:String, indices:Any = null, framerate:Float = 24, loop:Bool = false)
	{
		var obj:FlxSprite = cast LuaUtils.getObjectDirectly(obj);
		if(obj != null && obj.animation != null)
		{
			if(indices == null)
				indices = [0];
			else if(Std.isOfType(indices, String))
			{
				var strIndices:Array<String> = cast (indices, String).trim().split(',');
				var myIndices:Array<Int> = [];
				for (i in 0...strIndices.length) {
					myIndices.push(Std.parseInt(strIndices[i]));
				}
				indices = myIndices;
			}

			if(prefix != null) obj.animation.addByIndices(name, prefix, indices, '', framerate, loop);
			else obj.animation.addByIndices(name, prefix, indices, '', framerate, loop);

			if(obj.animation.curAnim == null)
			{
				var dyn:Dynamic = cast obj;
				if(dyn.playAnim != null) dyn.playAnim(name, true);
				else dyn.animation.play(name, true);
			}
			return true;
		}
		return false;
	}
	
	public static function loadFrames(spr:FlxSprite, image:String, spriteType:String)
	{
		switch(spriteType.toLowerCase().replace(' ', ''))
		{
			//case "texture" | "textureatlas" | "tex":
				//spr.frames = AtlasFrameMaker.construct(image);

			//case "texture_noaa" | "textureatlas_noaa" | "tex_noaa":
				//spr.frames = AtlasFrameMaker.construct(image, null, true);

			case 'aseprite', 'ase', 'json', 'jsoni8':
				spr.frames = Paths.getAsepriteAtlas(image);

			case "packer", 'packeratlas', 'pac':
				spr.frames = Paths.getPackerAtlas(image);

			case 'sparrow', 'sparrowatlas', 'sparrowv2':
				spr.frames = Paths.getSparrowAtlas(image);

			default:
				spr.frames = Paths.getAtlas(image);
		}
	}

	public static function destroyObject(tag:String) {
		var variables = MusicBeatState.getVariables();
		var obj:FlxSprite = variables.get(tag);
		if(obj == null || obj.destroy == null)
			return;

		LuaUtils.getTargetInstance().remove(obj, true);
		obj.destroy();
		variables.remove(tag);
	}

	public static function cancelTween(tag:String) {
		if(!tag.startsWith('tween_')) tag = 'tween_' + LuaUtils.formatVariable(tag);
		tweenSigClear(tag);
		var variables = MusicBeatState.getVariables();
		var twn:FlxTween = variables.get(tag);
		if(twn != null)
		{
			twn.cancel();
			twn.destroy();
			variables.remove(tag);
		}
	}

	public static function cancelTimer(tag:String) {
		if(!tag.startsWith('timer_')) tag = 'timer_' + LuaUtils.formatVariable(tag);
		var variables = MusicBeatState.getVariables();
		var tmr:FlxTimer = variables.get(tag);
		if(tmr != null)
		{
			tmr.cancel();
			tmr.destroy();
			variables.remove(tag);
		}
	}

	private static var formatVarCache:Map<String, String> = new Map<String, String>();
	private static var formatVarCacheSize:Int = 0;
	public static function formatVariable(tag:String)
	{
		if (tag == null) return null;
		var cached:String = formatVarCache.get(tag);
		if (cached != null) return cached;
		var res:String = tag.trim().replace(' ', '_').replace('.', '');
		if (formatVarCacheSize > 1024) { formatVarCache.clear(); formatVarCacheSize = 0; }
		formatVarCache.set(tag, res);
		formatVarCacheSize++;
		return res;
	}

	/** [RSlice] 缓存 'tween_' + tag 的格式化结果, 避免每帧拼接/替换字符串。 */
	private static var tweenTagCache:Map<String, String> = new Map<String, String>();
	private static var tweenTagCacheSize:Int = 0;
	public static function formatTweenTag(tag:String):String
	{
		var cached:String = tweenTagCache.get(tag);
		if (cached != null) return cached;
		var res:String = formatVariable('tween_' + tag);
		if (tweenTagCacheSize > 1024) { tweenTagCache.clear(); tweenTagCacheSize = 0; }
		tweenTagCache.set(tag, res);
		tweenTagCacheSize++;
		return res;
	}

	/** [RSlice] 路径拆分缓存: 仅按第一个 '.' 拆成 [对象名, 属性名], 避免每次调用 substr/split 分配。 */
	private static var splitOnceCache:Map<String, Array<String>> = new Map<String, Array<String>>();
	private static var splitOnceCacheSize:Int = 0;
	public static function splitOnce(variable:String):Array<String>
	{
		var cached:Array<String> = splitOnceCache.get(variable);
		if (cached != null) return cached;
		var dot:Int = variable.indexOf('.');
		if (dot > 0)
			cached = [variable.substr(0, dot), variable.substr(dot + 1)];
		else
			cached = [variable];
		if (splitOnceCacheSize > 2048) { splitOnceCache.clear(); splitOnceCacheSize = 0; }
		splitOnceCache.set(variable, cached);
		splitOnceCacheSize++;
		return cached;
	}

	// [RSlice] 同 tag/同目标/同参数/同缓动的 tween 复用缓存:
	// 某些模组脚本每帧重复调用 doTween*/noteTween*(相同参数), 原实现会每帧销毁并重建 FlxTween,
	// 造成大量对象分配与 TweenManager 抖动; 参数完全相同时直接复用进行中的 tween。
	private static var tweenSigMap:Map<String, Dynamic> = new Map<String, Dynamic>();

	public static function getTweenTarget(vars:String):Dynamic
	{
		if (vars.indexOf('.') < 0) return getObjectDirectlyFast(vars);
		var variables:Array<String> = vars.split('.');
		var sexyProp:Dynamic = LuaUtils.getObjectDirectly(variables[0]);
		if(variables.length > 1) sexyProp = LuaUtils.getVarInArray(LuaUtils.getPropertyLoop(variables), variables[variables.length-1]);
		return sexyProp;
	}

	// [RSlice] 目标不存在的 tween 警告节流(某些模组脚本每帧对不存在的对象调用 doTween*, 原实现每帧拼字符串+写日志)
	private static var tweenWarnTimes:Map<String, Float> = new Map<String, Float>();
	private static var tweenWarnTimesSize:Int = 0;
	public static function warnTweenMissing(funcName:String, vars:String):Void
	{
		var key:String = funcName + '|' + vars;
		var now:Float = Conductor.songPosition;
		var last:Null<Float> = tweenWarnTimes.get(key);
		if (last != null && now >= last && now - last < 3000.0) return;
		if (tweenWarnTimes.exists(key) == false && tweenWarnTimesSize > 512) { tweenWarnTimes.clear(); tweenWarnTimesSize = 0; }
		if (!tweenWarnTimes.exists(key)) tweenWarnTimesSize++;
		tweenWarnTimes.set(key, now);
		FunkinLua.luaTrace('$funcName: Couldnt find object: $vars', false, false, FlxColor.RED);
	}

	public static function tweenSigMatches(tag:String, target:Dynamic, prop:String, value:Dynamic, duration:Float, ease:String):Bool
	{
		tweenSigCalls++;
		var sig:Dynamic = tweenSigMap.get(tag);
		if (sig == null) return false;
		var twn:Null<FlxTween> = sig.twn;
		if (twn == null || twn.finished || !twn.active)
		{
			tweenSigMap.remove(tag);
			return false;
		}
		var hit:Bool = sig.target == target && sig.prop == prop && sig.value == value && sig.duration == duration && sig.ease == ease;
		if (hit) tweenSigHits++;
		return hit;
	}

	public static function tweenSigStore(tag:String, twn:FlxTween, target:Dynamic, prop:String, value:Dynamic, duration:Float, ease:String):Void
	{
		tweenSigMap.set(tag, {twn: twn, target: target, prop: prop, value: value, duration: duration, ease: ease});
	}

	public static function tweenSigClear(tag:String, ?twn:FlxTween):Void
	{
		if (twn == null)
		{
			tweenSigMap.remove(tag);
			return;
		}
		var sig:Dynamic = tweenSigMap.get(tag);
		if (sig != null && sig.twn == twn) tweenSigMap.remove(tag);
	}

	public static function tweenPrepare(tag:String, vars:String) {
		if(tag != null) cancelTween(tag);
		return getTweenTarget(vars);
	}

	public static function getBuildTarget():String
	{
		#if windows
		#if x86_BUILD
		return 'windows_x86';
		#else
		return 'windows';
		#end
		#elseif linux
		return 'linux';
		#elseif mac
		return 'mac';
		#elseif hl
		return 'hashlink';
		#elseif (html5 || emscripten || nodejs || winjs || electron)
		return 'browser';
		#elseif android
		return 'android';
		#elseif webos
		return 'webos';
		#elseif tvos
		return 'tvos';
		#elseif watchos
		return 'watchos';
		#elseif air
		return 'air';
		#elseif flash
		return 'flash';
		#elseif (ios || iphonesim)
		return 'ios';
		#elseif neko
		return 'neko';
		#elseif switch
		return 'switch';
		#else
		return 'unknown';
		#end
	}

	//buncho string stuffs
	public static function getTweenTypeByString(?type:String = '') {
		switch(type.toLowerCase().trim())
		{
			case 'backward': return FlxTweenType.BACKWARD;
			case 'looping'|'loop': return FlxTweenType.LOOPING;
			case 'persist': return FlxTweenType.PERSIST;
			case 'pingpong': return FlxTweenType.PINGPONG;
		}
		return FlxTweenType.ONESHOT;
	}

	public static function getTweenEaseByString(?ease:String = '') {
		switch(ease.toLowerCase().trim()) {
			case 'backin': return FlxEase.backIn;
			case 'backinout': return FlxEase.backInOut;
			case 'backout': return FlxEase.backOut;
			case 'bouncein': return FlxEase.bounceIn;
			case 'bounceinout': return FlxEase.bounceInOut;
			case 'bounceout': return FlxEase.bounceOut;
			case 'circin': return FlxEase.circIn;
			case 'circinout': return FlxEase.circInOut;
			case 'circout': return FlxEase.circOut;
			case 'cubein': return FlxEase.cubeIn;
			case 'cubeinout': return FlxEase.cubeInOut;
			case 'cubeout': return FlxEase.cubeOut;
			case 'elasticin': return FlxEase.elasticIn;
			case 'elasticinout': return FlxEase.elasticInOut;
			case 'elasticout': return FlxEase.elasticOut;
			case 'expoin': return FlxEase.expoIn;
			case 'expoinout': return FlxEase.expoInOut;
			case 'expoout': return FlxEase.expoOut;
			case 'quadin': return FlxEase.quadIn;
			case 'quadinout': return FlxEase.quadInOut;
			case 'quadout': return FlxEase.quadOut;
			case 'quartin': return FlxEase.quartIn;
			case 'quartinout': return FlxEase.quartInOut;
			case 'quartout': return FlxEase.quartOut;
			case 'quintin': return FlxEase.quintIn;
			case 'quintinout': return FlxEase.quintInOut;
			case 'quintout': return FlxEase.quintOut;
			case 'sinein': return FlxEase.sineIn;
			case 'sineinout': return FlxEase.sineInOut;
			case 'sineout': return FlxEase.sineOut;
			case 'smoothstepin': return FlxEase.smoothStepIn;
			case 'smoothstepinout': return FlxEase.smoothStepInOut;
			case 'smoothstepout': return FlxEase.smoothStepOut;
			case 'smootherstepin': return FlxEase.smootherStepIn;
			case 'smootherstepinout': return FlxEase.smootherStepInOut;
			case 'smootherstepout': return FlxEase.smootherStepOut;
		}
		return FlxEase.linear;
	}

	public static function blendModeFromString(blend:String):BlendMode {
		switch(blend.toLowerCase().trim()) {
			case 'add': return ADD;
			case 'alpha': return ALPHA;
			case 'darken': return DARKEN;
			case 'difference': return DIFFERENCE;
			case 'erase': return ERASE;
			case 'hardlight': return HARDLIGHT;
			case 'invert': return INVERT;
			case 'layer': return LAYER;
			case 'lighten': return LIGHTEN;
			case 'multiply': return MULTIPLY;
			case 'overlay': return OVERLAY;
			case 'screen': return SCREEN;
			case 'shader': return SHADER;
			case 'subtract': return SUBTRACT;
		}
		return NORMAL;
	}
	
	public static function typeToString(type:Int):String {
		#if LUA_ALLOWED
		switch(type) {
			case Lua.LUA_TBOOLEAN: return "boolean";
			case Lua.LUA_TNUMBER: return "number";
			case Lua.LUA_TSTRING: return "string";
			case Lua.LUA_TTABLE: return "table";
			case Lua.LUA_TFUNCTION: return "function";
		}
		if (type <= Lua.LUA_TNIL) return "nil";
		#end
		return "unknown";
	}

	public static function cameraFromString(cam:String):FlxCamera {
		switch(cam.toLowerCase()) {
			case 'camhud' | 'hud': return PlayState.instance.camHUD;
			case 'camother' | 'other': return PlayState.instance.camOther;
		}
		return PlayState.instance.camGame;
	}
}