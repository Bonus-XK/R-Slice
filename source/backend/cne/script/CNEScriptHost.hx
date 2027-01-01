package backend.cne.script;

import backend.Mods;
import backend.Paths;
import backend.Song;
import backend.cne.CNEChart;
import backend.cne.CNECompat;
import backend.cne.script.CNEWorld.CNEPlayStateWorld;
import backend.cne.script.CNEWorld.CNEStrumLine;
import backend.cne.script.CNEWorld.CNEStrumLineGroup;
import flixel.FlxState;
import funkin.backend.scripting.events.CancellableEvent;
import funkin.backend.scripting.events.CountdownEvent;
import funkin.backend.scripting.events.EventGameEvent;
import funkin.backend.scripting.events.NoteCreationEvent;
import funkin.backend.scripting.events.NoteHitEvent;
import funkin.backend.scripting.events.NoteMissEvent;
import funkin.backend.scripting.events.StateEvent;
import funkin.backend.scripting.events.StrumCreationEvent;
import objects.Character;

using StringTools;

/**
 * CNE (Codename Engine 1.0.1) 脚本宿主：
 *   - data/global.hx 全局脚本
 *   - data/states/*.hx / ModState 状态脚本
 *   - data/stages/<stage>.hx 舞台脚本
 *   - songs/<song>/scripts/*.hx 歌曲脚本 + songs/*.hx
 *   - data/events/<event>.hx 事件脚本
 * 参考：funkin.backend.scripting.GlobalScript / MusicBeatState.loadScript / PlayState.create 脚本加载
 */
class CNEScriptHost
{
	public static var initialized:Bool = false;
	public static var globalScripts:Array<CNEScript> = [];
	public static var stateScripts:haxe.ds.ObjectMap<Dynamic, Array<CNEScript>> = new haxe.ds.ObjectMap();
	public static var playScripts:Array<CNEScript> = [];
	// 预构建的回调列表（避免每帧遍历全部脚本做 hasFunction 检查）
	static var preUpdateScripts:Array<CNEScript> = [];
	static var updateScripts:Array<CNEScript> = [];
	static var postUpdateScripts:Array<CNEScript> = [];
	static var stepHitScripts:Array<CNEScript> = [];
	static var beatHitScripts:Array<CNEScript> = [];
	static var onEventScripts:Array<CNEScript> = [];
	public static var world:CNEPlayStateWorld = null;
	static var playReal:states.PlayState = null;
	static var startCountdownFired:Bool = false;
	static var songEndFired:Bool = false;
	static var explicitEndSong:Bool = false;
	static var reachedPlayback:Bool = false;
	static var eventIndex:Int = 0;
	static var eventCursorTime:Float = -1;

	// ------------------------------------------------------------------
	// 全局初始化
	// ------------------------------------------------------------------

	public static function init():Void
	{
		if (initialized) return;
		initialized = true;

		loadGlobalScripts();

		FlxG.signals.preUpdate.add(function()
		{
			var el:Float = FlxG.elapsed;
			callGlobal('preUpdate', [el]);
			callGlobal('update', [el]);
		});
		FlxG.signals.postUpdate.add(function() callGlobal('postUpdate', [FlxG.elapsed]));
		FlxG.signals.preStateSwitch.add(function() callGlobal('preStateSwitch', []));
		FlxG.signals.postStateSwitch.add(function()
		{
			callGlobal('postStateSwitch', []);
			onPostStateSwitch();
		});
		FlxG.signals.preStateCreate.add(function(state:FlxState) callGlobal('preStateCreate', [state]));
		FlxG.signals.focusGained.add(function()
		{
			callGlobal('focusGained', []);
			callPlay('onFocus', []);
		});
		FlxG.signals.focusLost.add(function()
		{
			callGlobal('focusLost', []);
			callPlay('onFocusLost', []);
		});
		FlxG.signals.gameResized.add(function(w:Int, h:Int) callGlobal('gameResized', [w, h]));
	}

	static function loadGlobalScripts():Void
	{
		for (mod in CNECompat.getEnabledCNEMods())
		{
			var code = CNECompat.readModFile(mod, 'data/global.hx');
			if (code == null) continue;
			var s = new CNEScript('mods/$mod/data/global.hx', code, mod);
			CNEDefaultVars.apply(s, null);
			globalScripts.push(s);
			s.load();
			s.call('new', []);
			trace('[CNE] 已加载全局脚本: $mod/data/global.hx');
		}
	}

	static function callGlobal(func:String, ?args:Array<Dynamic>):Void
	{
		for (s in globalScripts)
			if (s != null && s.active) s.call(func, args);
	}

	// ------------------------------------------------------------------
	// 通用状态脚本（data/states/<State>.hx）
	// ------------------------------------------------------------------

	public static function attachStateScript(state:Dynamic, scriptName:String):Array<CNEScript>
	{
		if (state == null || scriptName == null) return [];
		if (stateScripts.exists(state)) return stateScripts.get(state);
		var scripts:Array<CNEScript> = [];
		for (mod in CNECompat.getEnabledCNEMods())
		{
			var rel = 'data/states/' + scriptName + '.hx';
			var full = CNECompat.modRoot(mod) + rel;
			if (!CNECompat.fsExists(full)) continue;
			var code = CNECompat.fsRead(full);
			if (code == null) continue;
			var s = new CNEScript(full, code, mod);
			CNEDefaultVars.apply(s, state);
			scripts.push(s);
			s.load();
			s.call('new', []);
			trace('[CNE] 已加载状态脚本: $mod/$rel (${scriptName})');
		}
		stateScripts.set(state, scripts);
		return scripts;
	}

	public static function callStateScript(state:Dynamic, func:String, ?args:Array<Dynamic>):Dynamic
	{
		if (state == null || !stateScripts.exists(state)) return null;
		var ret:Dynamic = null;
		for (s in stateScripts.get(state))
			if (s != null && s.active) ret = s.call(func, args);
		return ret;
	}

	public static function detachStateScript(state:Dynamic):Void
	{
		if (state == null || !stateScripts.exists(state)) return;
		for (s in stateScripts.get(state)) if (s != null) s.destroy();
		stateScripts.remove(state);
	}

	/** 非 PlayState 的 RSlice 内置状态：切状态完成后按类名挂 CNE 状态脚本 */
	static function onPostStateSwitch():Void
	{
		try
		{
			var st = FlxG.state;
			if (st == null || states.PlayState.instance == st) return;
			if (Std.isOfType(st, funkin.backend.scripting.ModState)) return; // ModState 自管
			var clsName = Type.getClassName(Type.getClass(st));
			if (clsName == null) return;
			var short = clsName.substr(clsName.lastIndexOf('.') + 1);
			var scripts = attachStateScript(st, short);
			if (scripts.length > 0)
			{
				callStateScript(st, 'create', []);
				callStateScript(st, 'postCreate', []);
			}
		}
		catch (e:Dynamic)
		{
			trace('[CNE] onPostStateSwitch 异常: ' + e);
		}
	}

	/** 由 MusicBeatState.update 调用：驱动非 PlayState 的 CNE 状态脚本 */
	public static function onAnyStateUpdate(state:Dynamic, elapsed:Float):Void
	{
		if (state == null || !stateScripts.exists(state)) return;
		if (state == playReal) return; // PlayState 单独驱动
		callStateScript(state, 'preUpdate', [elapsed]);
		callStateScript(state, 'update', [elapsed]);
		callStateScript(state, 'postUpdate', [elapsed]);
	}

	// ------------------------------------------------------------------
	// PlayState 集成
	// ------------------------------------------------------------------

	public static function onPlayStateCreate(ps:states.PlayState):Void
	{
		#if sys
		try
		{
			playReal = ps;
			world = new CNEPlayStateWorld(ps);
			eventIndex = 0;
			eventCursorTime = -1;
			startCountdownFired = false;
			songEndFired = false;
			explicitEndSong = false;
			reachedPlayback = false;

			var raw = Reflect.field(states.PlayState.SONG, 'cneRawEvents');
			if (raw != null && Std.isOfType(raw, Array)) world.events = cast raw;
			buildStrumLines(ps);

			CNEPlayStateShim.syncFromReal();
			CNEPOptionsSync();

			playScripts = [];

			// 1) 状态脚本 data/states/PlayState.hx
			loadPlayScript('data/states/PlayState.hx');

			// 2) 舞台脚本 data/stages/<stage>.hx
			var stageName = states.PlayState.curStage;
			if (stageName != null && stageName.length > 0) loadPlayScript('data/stages/$stageName.hx');

			// 3) 歌曲脚本 songs/<song>/scripts/ + songs/<song>/scripts/<diff>/ + songs/*.hx
			var songFolder:String = null;
			var sf = Reflect.field(states.PlayState.SONG, 'cneSongFolder');
			if (sf != null) songFolder = Std.string(sf);
			if (songFolder == null || songFolder.length == 0)
				songFolder = CNEChart.findSongFolder(Mods.currentModDirectory, Paths.formatToSongPath(states.PlayState.SONG.song));
			if (songFolder != null && songFolder.length > 0)
			{
				loadPlayScriptFolder('songs/$songFolder/scripts');
				var diffName = CNEPlayStateShim.difficulty;
				if (diffName != null && diffName.length > 0) loadPlayScriptFolder('songs/$songFolder/scripts/$diffName');
			}
			loadPlayScriptFolder('songs/', false);

			// 4) 事件脚本 data/events/<name>.hx（只载入本曲实际用到的事件）
			var loadedEventNames:Array<String> = [];
			for (e in world.events)
			{
				if (e == null) continue;
				var nm:Dynamic = Reflect.field(e, 'name');
				if (nm == null) continue;
				var name = Std.string(nm);
				if (loadedEventNames.contains(name)) continue;
				loadedEventNames.push(name);
				loadPlayScript('data/events/' + name + '.hx');
			}

			// 5) 音符类型脚本 data/notes/<type>.hx
			var ntField:Dynamic = Reflect.field(states.PlayState.SONG, 'cneRawChart');
			if (ntField != null)
			{
				var nts:Dynamic = Reflect.field(ntField, 'noteTypes');
				if (nts != null && Std.isOfType(nts, Array))
				{
					for (nt in cast(nts, Array<Dynamic>))
						if (nt != null && Std.string(nt).length > 0) loadPlayScript('data/notes/' + Std.string(nt) + '.hx');
				}
			}

			trace('[CNE] PlayState 脚本已加载: ${playScripts.length} 个');
			rebuildHookLists();

			// 触发 create（postCreate 延后到 PlayState.create 完全结束后，与 CNE 的 createPost 时序一致）
			for (s in playScripts)
				if (s.active) s.call('create', []);
			CNEPlayStateShim.syncToReal();
		}
		catch (e:Dynamic)
		{
			trace('[CNE] onPlayStateCreate 异常: ' + e);
		}
		#end
	}

	static function CNEPOptionsSync():Void
	{
		CNEOptions.downscroll = ClientPrefs.data.downScroll;
		CNEOptions.colorHealthBar = false;
	}

	/** 从 mod 读取 data/... 或 songs/... 的单个 CNE PlayState 脚本（所有已启用 CNE mod 按顺序） */
	static function loadPlayScript(relPath:String):Void
	{
		for (mod in CNECompat.getEnabledCNEMods())
		{
			var full = CNECompat.modRoot(mod) + relPath;
			if (!CNECompat.fsExists(full)) continue;
			var code = CNECompat.fsRead(full);
			if (code == null) continue;
			var s = new CNEScript(full, code, mod);
			CNEDefaultVars.apply(s, world);
			playScripts.push(s);
			s.load();
			s.call('new', []);
			trace('[CNE] 已加载 PlayState 脚本: $mod/$relPath');
		}
	}

	/** 加载某个目录下一层 *.hx 脚本（CNE 的 getFolderContent 只取一层文件） */
	static function loadPlayScriptFolder(relDir:String, includeFiles:Bool = true):Void
	{
		#if sys
		for (mod in CNECompat.getEnabledCNEMods())
		{
			var dir = CNECompat.modRoot(mod) + relDir;
			if (!CNECompat.fsIsDir(dir)) continue;
			try
			{
				var files = sys.FileSystem.readDirectory(dir);
				files.sort(function(a, b) return a < b ? -1 : (a > b ? 1 : 0));
				for (f in files)
				{
					if (!f.toLowerCase().endsWith('.hx')) continue;
					var full = dir + (dir.endsWith('/') ? '' : '/') + f;
					if (!CNECompat.fsExists(full)) continue;
					var code = CNECompat.fsRead(full);
					if (code == null) continue;
					var s = new CNEScript(full, code, mod);
					CNEDefaultVars.apply(s, world);
					playScripts.push(s);
					s.load();
					s.call('new', []);
					trace('[CNE] 已加载 PlayState 脚本: $mod/$relDir/$f');
				}
			}
			catch (e:Dynamic) {}
		}
		#end
	}

	/** 构建 CNE 风格的 strumLines facade（含角色组与 strum 对象） */
	static function buildStrumLines(ps:states.PlayState):Void
	{
		var group = new CNEStrumLineGroup();
		world.strumLines = group;

		var rawChart:Dynamic = Reflect.field(states.PlayState.SONG, 'cneRawChart');
		var rawLines:Array<Dynamic> = null;
		if (rawChart != null)
		{
			var sl:Dynamic = Reflect.field(rawChart, 'strumLines');
			if (sl != null && Std.isOfType(sl, Array)) rawLines = cast sl;
		}

		if (rawLines != null && rawLines.length > 0)
		{
			for (i in 0...rawLines.length)
			{
				var rawLine = rawLines[i];
				var line = new CNEStrumLine();
				line.index = i;
				line.data = rawLine;
				if (rawLine != null)
				{
					var t:Dynamic = Reflect.field(rawLine, 'type');
					if (t != null) line.type = Std.int(t);
					var pos:Dynamic = Reflect.field(rawLine, 'position');
					if (pos != null) line.position = Std.string(pos);
					var vis:Dynamic = Reflect.field(rawLine, 'visible');
					line.visible = (vis == null) ? true : (vis == true || vis == 'true');
					var vs:Dynamic = Reflect.field(rawLine, 'vocalsSuffix');
					line.vocalsSuffix = vs != null ? Std.string(vs) : '';
					var chars:Dynamic = Reflect.field(rawLine, 'characters');
					if (chars != null && Std.isOfType(chars, Array))
					{
						var k = 0;
						for (cName in cast(chars, Array<Dynamic>))
						{
							if (cName == null) continue;
							var cn = Std.string(cName);
							var ch:Character = null;
							if (k == 0)
							{
								if (line.type == 1) ch = ps.boyfriend;
								else if (line.type == 2) ch = ps.gf;
								else ch = ps.dad;
							}
							else
							{
								// CNE strumLine 多角色：额外创建一个角色并放到场上（默认隐藏，由脚本控制）
								try
								{
									var baseCh:Character = (line.type == 1) ? ps.boyfriend : (line.type == 2 ? ps.gf : ps.dad);
									ch = new Character(baseCh != null ? baseCh.x : 0, baseCh != null ? baseCh.y : 0, cn, line.type == 1);
									if (baseCh != null)
									{
										ch.scale.set(baseCh.scale.x, baseCh.scale.y);
										ch.visible = false;
									}
									ps.add(ch);
									world.extraCharacters.push(ch);
								}
								catch (e:Dynamic)
								{
									ch = null;
								}
							}
							if (ch != null) line.characters.push(ch);
							k++;
						}
					}
				}
				// strum members：玩家侧用 playerStrums，对手/附加侧用 opponentStrums
				try
				{
					var src = line.type == 1 ? ps.playerStrums : ps.opponentStrums;
					if (src != null && src.members != null)
						for (m in src.members) if (m != null) line.members.push(m);
				}
				catch (e:Dynamic) {}
				group.members.push(line);
			}
		}
		else
		{
			// 非 CODENAME 谱面兜底：按 0=dad 1=bf 2=gf 生成
			for (i in 0...3)
			{
				var line = new CNEStrumLine();
				line.index = i;
				line.type = i;
				line.position = i == 0 ? 'dad' : (i == 1 ? 'boyfriend' : 'girlfriend');
				var ch = i == 0 ? ps.dad : (i == 1 ? ps.boyfriend : ps.gf);
				if (ch != null) line.characters.push(ch);
				try
				{
					var src = i == 1 ? ps.playerStrums : ps.opponentStrums;
					if (src != null && src.members != null)
						for (m in src.members) if (m != null) line.members.push(m);
				}
				catch (e:Dynamic) {}
				group.members.push(line);
			}
		}
	}

	/** PlayState.create 完全结束（含 super.create）后调用：触发 CNE 脚本 postCreate */
	public static function onPlayStatePostCreate(ps:states.PlayState):Void
	{
		if (playReal != ps || world == null) return;
		try
		{
			world.sync();
			CNEPlayStateShim.syncFromReal();
			for (s in playScripts)
				if (s.active) s.call('postCreate', []);
			CNEPlayStateShim.syncToReal();
		}
		catch (e:Dynamic)
		{
			trace('[CNE] onPlayStatePostCreate 异常: ' + e);
		}
	}

	/** CNE flixel fork 的 camera/sprite addShader 兼容实现 */
	public static function addShader(target:Dynamic, shader:Dynamic):Void
	{
		if (target == null || shader == null) return;
		try
		{
			if (Std.isOfType(target, flixel.FlxCamera))
			{
				var cam:flixel.FlxCamera = cast target;
				var filters:Array<openfl.filters.BitmapFilter> = cam.filters == null ? [] : cam.filters.copy();
				filters.push(new openfl.filters.ShaderFilter(cast shader));
				cam.filters = filters;
			}
			else if (Std.isOfType(target, flixel.FlxSprite))
			{
				Reflect.setProperty(target, 'shader', shader);
			}
		}
		catch (e:Dynamic)
		{
			trace('[CNE] addShader 失败: ' + e);
		}
	}

	public static function removeShader(target:Dynamic, shader:Dynamic):Void
	{
		if (target == null || shader == null) return;
		try
		{
			if (Std.isOfType(target, flixel.FlxCamera))
			{
				var cam:flixel.FlxCamera = cast target;
				if (cam.filters == null) return;
				var filters:Array<openfl.filters.BitmapFilter> = [];
				for (f in cam.filters)
				{
					var skip = false;
					if (Std.isOfType(f, openfl.filters.ShaderFilter))
					{
						var sf:openfl.filters.ShaderFilter = cast f;
						var sfShader:Dynamic = Reflect.getProperty(sf, 'shader');
						if (sfShader == null) sfShader = Reflect.field(sf, '__shader');
						if (sfShader == shader) skip = true;
					}
					if (!skip) filters.push(f);
				}
				cam.filters = filters;
			}
		}
		catch (e:Dynamic) {}
	}

	/** CNE flixel fork 的 FlxTypedGroup.resolveGroup 兼容实现：找到对象所属的 group */
	public static function resolveGroup(obj:Dynamic):Dynamic
	{
		try
		{
			var ps = states.PlayState.instance;
			if (ps != null)
			{
				var groups:Array<Dynamic> = [
					@:privateAccess ps.boyfriendGroup, @:privateAccess ps.dadGroup, @:privateAccess ps.gfGroup,
					ps.playerStrums, ps.opponentStrums, ps.notes, ps.comboGroup, ps.strumLineNotes
				];
				for (g in groups)
				{
					if (g == null) continue;
					var mem:Dynamic = Reflect.field(g, 'members');
					if (mem != null && Std.isOfType(mem, Array) && cast(mem, Array<Dynamic>).indexOf(obj) >= 0) return g;
				}
			}
		}
		catch (e:Dynamic) {}
		return FlxG.state;
	}

	static function rebuildHookLists():Void
	{
		preUpdateScripts = [];
		updateScripts = [];
		postUpdateScripts = [];
		stepHitScripts = [];
		beatHitScripts = [];
		onEventScripts = [];
		for (s in playScripts)
		{
			if (s == null) continue;
			if (s.hasFunction('preUpdate')) preUpdateScripts.push(s);
			if (s.hasFunction('update')) updateScripts.push(s);
			if (s.hasFunction('postUpdate')) postUpdateScripts.push(s);
			if (s.hasFunction('stepHit')) stepHitScripts.push(s);
			if (s.hasFunction('beatHit')) beatHitScripts.push(s);
			if (s.hasFunction('onEvent')) onEventScripts.push(s);
		}
	}

	/**
	 * 探测 CNE mod 的 data/states/FreeplayState.hx：执行其 create()（提供 songList facade），
	 * 收集脚本通过 songList.songs.push(Chart.loadChartMeta(...)) 解锁的曲目，
	 * 供 CNEWeek 在 Freeplay 列表中展示（如打完 KADE 后解锁 I AM JASON）。
	 */
	public static function probeFreeplayUnlocks(mod:String):Array<Dynamic>
	{
		var out:Array<Dynamic> = [];
		#if sys
		var oldMod = Mods.currentModDirectory;
		try
		{
			var full = CNECompat.modRoot(mod) + 'data/states/FreeplayState.hx';
			if (!CNECompat.fsExists(full)) return out;
			var code = CNECompat.fsRead(full);
			if (code == null) return out;
			Mods.currentModDirectory = mod;
			var s = new CNEScript(full, code, mod);
			CNEDefaultVars.apply(s, null);
			var songList:Dynamic = {songs: []};
			s.setVar('songList', songList);
			if (s.load())
			{
				s.call('create', []);
				s.call('postCreate', []);
				var songs:Dynamic = Reflect.field(songList, 'songs');
				if (songs != null && Std.isOfType(songs, Array))
				{
					for (meta in cast(songs, Array<Dynamic>))
					{
						if (meta == null) continue;
						var nm:Dynamic = Reflect.field(meta, 'name');
						if (nm == null || Std.string(nm).length == 0) continue;
						var name = Std.string(nm);
						var icon = 'dad';
						var ico:Dynamic = Reflect.field(meta, 'icon');
						if (ico != null && Std.string(ico).length > 0) icon = Std.string(ico);
						var rgb:Array<Int> = [146, 113, 253];
						var color:Dynamic = Reflect.field(meta, 'color');
						if (color != null) rgb = CNEChart.colorStringToRGB(Std.string(color));
						var diffs:Array<String> = [];
						var dField:Dynamic = Reflect.field(meta, 'difficulties');
						if (dField != null && Std.isOfType(dField, Array))
							for (d in cast(dField, Array<Dynamic>))
								if (d != null && Std.string(d).length > 0) diffs.push(Std.string(d).toLowerCase());
						if (diffs.length == 0) diffs = CNEChart.collectDifficulties(mod, name);
						out.push({name: name, icon: icon, rgb: rgb, difficulties: diffs});
					}
				}
			}
			s.destroy();
		}
		catch (e:Dynamic)
		{
			trace('[CNE] Freeplay 解锁探测失败: ' + e);
		}
		Mods.currentModDirectory = oldMod;
		#end
		return out;
	}

	public static function onPlayStateDestroy(ps:states.PlayState):Void
	{
		if (playReal != ps) return;
		for (s in playScripts) if (s != null) s.destroy();
		playScripts = [];
		preUpdateScripts = [];
		updateScripts = [];
		postUpdateScripts = [];
		stepHitScripts = [];
		beatHitScripts = [];
		onEventScripts = [];
		if (world != null)
		{
			for (c in world.extraCharacters) if (c != null) c.destroy();
			world.extraCharacters = [];
		}
		world = null;
		playReal = null;
	}

	public static function firePlay(func:String, ?args:Array<Dynamic>):Dynamic
	{
		return callPlay(func, args);
	}

	static function callPlay(func:String, ?args:Array<Dynamic>):Dynamic
	{
		var ret:Dynamic = null;
		for (s in playScripts)
			if (s != null && s.active) ret = s.call(func, args);
		return ret;
	}

	public static function onPlayStateUpdate(ps:states.PlayState, elapsed:Float):Void
	{
		if (playReal != ps || world == null) return;
		world.sync();
		CNEPlayStateShim.syncFromReal();
		if (!reachedPlayback && Conductor.songPosition > 0)
		{
			reachedPlayback = true;
			trace('[CNE] CNE 脚本层已进入游玩: songPos=' + Conductor.songPosition + ' scripts=' + playScripts.length);
		}
		dispatchCNEEvents(Conductor.songPosition);
		for (s in preUpdateScripts)
			if (s.active) s.call('preUpdate', [elapsed]);
		for (s in updateScripts)
			if (s.active) s.call('update', [elapsed]);
	}

	public static function onPlayStatePostUpdate(ps:states.PlayState, elapsed:Float):Void
	{
		if (playReal != ps || world == null) return;
		for (s in postUpdateScripts)
			if (s.active) s.call('postUpdate', [elapsed]);
		CNEPlayStateShim.syncToReal();
	}

	public static function onPlayStateStepHit(ps:states.PlayState, step:Int):Void
	{
		if (playReal != ps) return;
		if (world != null) world.sync();
		for (s in stepHitScripts)
			if (s.active) s.call('stepHit', [step]);
	}

	public static function onPlayStateBeatHit(ps:states.PlayState, beat:Int):Void
	{
		if (playReal != ps) return;
		if (world != null) world.sync();
		for (s in beatHitScripts)
			if (s.active) s.call('beatHit', [beat]);
	}

	/** 按 CNE 原始事件时间轴触发脚本 onEvent(event:EventGameEvent) */
	static function dispatchCNEEvents(songPos:Float):Void
	{
		if (world == null || world.events == null || world.events.length == 0) return;
		if (songPos < eventCursorTime) eventIndex = 0; // 回退（重开/跳转）
		eventCursorTime = songPos;
		while (eventIndex < world.events.length)
		{
			var e = world.events[eventIndex];
			if (e == null)
			{
				eventIndex++;
				continue;
			}
			var t:Dynamic = Reflect.field(e, 'time');
			var et:Float = t != null ? Std.parseFloat(Std.string(t)) : 0;
			if (Math.isNaN(et)) et = 0;
			if (et > songPos) break;
			eventIndex++;
			var ev = new EventGameEvent(e);
			for (s in onEventScripts)
			{
				if (!s.active) continue;
				s.call('onEvent', [ev]);
			}
			if (ev.cancelled) continue;
		}
	}

	// ------------------------------------------------------------------
	// 倒计时 / 暂停 / 结算 等可取消事件
	// ------------------------------------------------------------------

	public static function onStartCountdown(ps:states.PlayState):Bool
	{
		if (playReal != ps) return false;
		// CNE 的 onStartCountdown 事件只触发一次（_startCountdownCalled 守卫）
		if (startCountdownFired) return false;
		startCountdownFired = true;
		if (world != null) world.sync();
		var ev = new CancellableEvent();
		for (s in playScripts)
			if (s != null && s.active && s.hasFunction('onStartCountdown')) s.call('onStartCountdown', [ev]);
		CNEPlayStateShim.syncToReal();
		return ev.cancelled;
	}

	public static function onCountdown(ps:states.PlayState, swagCounter:Int):Bool
	{
		if (playReal != ps) return false;
		if (world != null) world.sync();
		var ev = new CountdownEvent();
		ev.swagCounter = swagCounter;
		for (s in playScripts)
			if (s != null && s.active && s.hasFunction('onCountdown')) s.call('onCountdown', [ev]);
		CNEPlayStateShim.syncToReal();
		return ev.cancelled;
	}

	/** 脚本回调（如过场 VideoCutscene 结束后）显式调用 endSong() 时调用：放行本次结算 */
	public static function markExplicitEndSong():Void
	{
		explicitEndSong = true;
	}

	public static function onSongEnd(ps:states.PlayState):Bool
	{
		if (playReal != ps) return false;
		// 脚本回调显式调用 endSong()：放行一次
		if (explicitEndSong)
		{
			explicitEndSong = false;
			if (world != null) world.sync();
			return false;
		}
		// 之前脚本已 cancel 了自动结算：拦下 RSlice 每帧重复触发的自动 endSong，等待脚本显式回调
		if (songEndFired) return true;
		songEndFired = true;
		if (world != null) world.sync();
		var ev = new CancellableEvent();
		for (s in playScripts)
			if (s != null && s.active && s.hasFunction('onSongEnd')) s.call('onSongEnd', [ev]);
		CNEPlayStateShim.syncToReal();
		return ev.cancelled;
	}

	public static function onGamePause(ps:states.PlayState):Bool
	{
		if (playReal != ps) return false;
		if (world != null) world.sync();
		var ev = new CancellableEvent();
		for (s in playScripts)
			if (s != null && s.active && s.hasFunction('onGamePause')) s.call('onGamePause', [ev]);
		CNEPlayStateShim.syncToReal();
		return ev.cancelled;
	}

	public static function onSubstateOpen(ps:states.PlayState, sub:Dynamic):Bool
	{
		if (playReal != ps) return false;
		var ev = new StateEvent(sub);
		for (s in playScripts)
			if (s != null && s.active && s.hasFunction('onSubstateOpen')) s.call('onSubstateOpen', [ev]);
		return ev.cancelled;
	}

	public static function onSubstateClose(ps:states.PlayState, sub:Dynamic):Void
	{
		if (playReal != ps) return;
		var ev = new StateEvent(sub);
		for (s in playScripts)
			if (s != null && s.active && s.hasFunction('onSubstateClose')) s.call('onSubstateClose', [ev]);
	}

	public static function onNoteCreation(ps:states.PlayState, note:Dynamic, mustHit:Bool, strumID:Int):Dynamic
	{
		if (playReal != ps) return null;
		var ev = new NoteCreationEvent();
		ev.note = note;
		ev.mustHit = mustHit;
		ev.player = mustHit ? 1 : 0;
		ev.strumID = strumID;
		for (s in playScripts)
			if (s != null && s.active && s.hasFunction('onNoteCreation')) s.call('onNoteCreation', [ev]);
		return ev;
	}

	public static function onStrumCreation(ps:states.PlayState, strum:Dynamic, player:Int, strumID:Int):Dynamic
	{
		if (playReal != ps) return null;
		var ev = new StrumCreationEvent();
		ev.strum = strum;
		ev.player = player;
		ev.strumID = strumID;
		for (s in playScripts)
			if (s != null && s.active && s.hasFunction('onStrumCreation')) s.call('onStrumCreation', [ev]);
		return ev;
	}

	public static function onPlayerHit(ps:states.PlayState, note:Dynamic, rating:String, mustHit:Bool, direction:Int):Void
	{
		if (playReal != ps) return;
		var ev = new NoteHitEvent();
		ev.note = note;
		ev.rating = rating;
		ev.player = mustHit;
		ev.direction = direction;
		for (s in playScripts)
			if (s != null && s.active && s.hasFunction('onPlayerHit')) s.call('onPlayerHit', [ev]);
	}

	public static function onPlayerMiss(ps:states.PlayState, note:Dynamic, direction:Int):Void
	{
		if (playReal != ps) return;
		var ev = new NoteMissEvent();
		ev.note = note;
		ev.direction = direction;
		for (s in playScripts)
			if (s != null && s.active && s.hasFunction('onPlayerMiss')) s.call('onPlayerMiss', [ev]);
	}

	public static function onPostNoteCreation(ps:states.PlayState, note:Dynamic):Void
	{
		if (playReal != ps) return;
		var ev = new NoteCreationEvent();
		ev.note = note;
		for (s in playScripts)
			if (s != null && s.active && s.hasFunction('onPostNoteCreation')) s.call('onPostNoteCreation', [ev]);
	}
}
