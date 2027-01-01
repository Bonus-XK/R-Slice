package backend.cne;

import backend.Mods;
import backend.Paths;
import haxe.io.Path;

/**
 * CNE (Codename Engine 1.0.1) 模组兼容层公共工具。
 * 参考来源：CodenameEngine v1.0.1 (commit 9757b002)
 *   funkin.backend.assets.ModsFolder / ModsFolderLibrary / Paths
 *
 * CNE 模组目录结构（mods/<mod>/ 为根）：
 *   data/weeks/weeks/<id>.xml (+ data/weeks/weeks.txt)
 *   data/characters/<name>.xml
 *   data/stages/<name>.xml (+ .hx)
 *   data/config/freeplaySonglist.txt
 *   songs/<song>/meta.json + charts/<diff>.json + events.json + song/Inst.ogg / Voices.ogg
 */
class CNECompat
{
	static var modCache:Map<String, Bool> = new Map();
	static var songFolderCache:Map<String, String> = new Map();

	public inline static function modRoot(mod:String):String
		return 'mods/$mod/';

	public static function clearCache():Void
	{
		modCache.clear();
		songFolderCache.clear();
	}

	#if sys
	public static inline function fsExists(path:String):Bool
		return sys.FileSystem.exists(path);

	public static inline function fsIsDir(path:String):Bool
	{
		if (path == null || path.length == 0) return false;
		return sys.FileSystem.exists(path) && sys.FileSystem.isDirectory(path);
	}

	public static inline function fsRead(path:String):String
	{
		if (path == null || !sys.FileSystem.exists(path)) return null;
		try return sys.io.File.getContent(path)
		catch (e:Dynamic) return null;
	}
	#else
	public static inline function fsExists(path:String):Bool return false;
	public static inline function fsIsDir(path:String):Bool return false;
	public static inline function fsRead(path:String):String return null;
	#end

	/** 判断 mod 是否 CNE 格式（依据其标志性文件） */
	public static function isCNEMod(mod:String):Bool
	{
		if (mod == null || mod.length == 0) return false;
		if (modCache.exists(mod)) return modCache.get(mod);
		var result:Bool = detectCNEMod(mod);
		modCache.set(mod, result);
		return result;
	}

	static function detectCNEMod(mod:String):Bool
	{
		#if sys
		var base = modRoot(mod);
		if (!fsIsDir(base)) return false;
		if (fsExists(base + 'data/config/freeplaySonglist.txt')) return true;
		if (fsExists(base + 'data/config/menuItems.txt')) return true;
		if (fsExists(base + 'data/weeks/weeks.txt')) return true;
		if (fsExists(base + 'data/global.hx')) return true;
		var weeksDir = base + 'data/weeks/weeks';
		if (fsIsDir(weeksDir))
		{
			for (f in sys.FileSystem.readDirectory(weeksDir))
				if (f.toLowerCase().endsWith('.xml')) return true;
		}
		var songsDir = base + 'songs';
		if (fsIsDir(songsDir))
		{
			for (d in sys.FileSystem.readDirectory(songsDir))
			{
				var songDir = songsDir + '/' + d;
				if (!fsIsDir(songDir)) continue;
				if (fsExists(songDir + '/meta.json') || fsIsDir(songDir + '/charts') || fsIsDir(songDir + '/song'))
					return true;
			}
		}
		#end
		return false;
	}

	/** 当前激活的 mod 是否 CNE 模组 */
	public static inline function isCurrentModCNE():Bool
	{
		return isCNEMod(Mods.currentModDirectory);
	}

	/** 所有已启用的 CNE 模组（按 modsList 加载顺序） */
	public static function getEnabledCNEMods():Array<String>
	{
		var result:Array<String> = [];
		#if MODS_ALLOWED
		for (mod in Mods.parseList().enabled)
			if (isCNEMod(mod)) result.push(mod);
		#end
		return result;
	}

	/**
	 * 把 RSlice formatToSongPath 后的歌名映射为 CNE 模组 songs/ 下的真实目录名。
	 * CNE 目录名保留空格与大小写（如 "philly nice"、"I AM JASON"）。
	 */
	public static function resolveSongFolder(mod:String, formattedSong:String):String
	{
		if (mod == null || mod.length == 0 || formattedSong == null || formattedSong.length == 0)
			return formattedSong;
		#if sys
		var cacheKey = mod + '|' + formattedSong;
		if (songFolderCache.exists(cacheKey)) return songFolderCache.get(cacheKey);

		var songsDir = modRoot(mod) + 'songs/';
		var result = formattedSong;
		if (fsIsDir(songsDir))
		{
			var dirs:Array<String> = [];
			try dirs = sys.FileSystem.readDirectory(songsDir)
			catch (e:Dynamic) {}
			var exactLower = formattedSong.toLowerCase();
			var stillMissing = true;
			// 1) 忽略大小写的精确匹配
			for (d in dirs)
			{
				if (d.toLowerCase() == exactLower)
				{
					result = d;
					stillMissing = false;
					break;
				}
			}
			// 2) 按 RSlice 格式化规则匹配（处理空格等）
			if (stillMissing)
			{
				for (d in dirs)
				{
					if (Paths.formatToSongPath(d) == formattedSong)
					{
						result = d;
						stillMissing = false;
						break;
					}
				}
			}
			// 3) 去掉分隔符后的弱匹配
			if (stillMissing)
			{
				var compact = formattedSong.replace('-', '');
				for (d in dirs)
				{
					if (Paths.formatToSongPath(d).replace('-', '') == compact)
					{
						result = d;
						break;
					}
				}
			}
		}
		songFolderCache.set(cacheKey, result);
		return result;
		#else
		return formattedSong;
		#end
	}

	/** 读取 CNE mod 内相对路径文本，找不到返回 null */
	public static inline function readModFile(mod:String, relPath:String):String
	{
		return fsRead(modRoot(mod) + relPath);
	}

	/** 当前难度名（小写），用于 CNE 音频文件后缀 Inst-<diff>.ogg / Voices-<diff>.ogg */
	static function currentDifficultyName():String
	{
		var d = 'normal';
		try
		{
			var s = backend.Difficulty.getString(PlayState.storyDifficulty, false);
			if (s != null && s.length > 0) d = s.toLowerCase();
		}
		catch (e:Dynamic) {}
		return d;
	}

	/**
	 * CNE 音频布局回退：
	 *   mods/<mod>/songs/<song>/song/Inst[-<diff>].ogg
	 *   mods/<mod>/songs/<song>/song/Voices[<suffix>][-<diff>].ogg
	 * key 为 RSlice returnSound 的 key： `<song>/Inst`、`<song>/Voices`、`<song>/Voices-Player`、`<song>/Voices-Opponent`
	 */
	public static function findCNEAudio(mod:String, key:String):Null<String>
	{
		#if sys
		if (mod == null || mod.length == 0 || key == null) return null;
		var slash = key.lastIndexOf('/');
		if (slash <= 0) return null;
		var songPart = key.substr(0, slash);
		var leaf = key.substr(slash + 1);
		if (leaf != 'Inst' && !leaf.startsWith('Voices')) return null;

		var folder = resolveSongFolder(mod, songPart);
		var audioDir = modRoot(mod) + 'songs/' + folder + '/song/';
		if (!fsIsDir(audioDir)) return null;

		var ext = Paths.SOUND_EXT;
		var diff = currentDifficultyName();
		var instSuffix = CNEChart.lastInstSuffix;
		var vocalsSuffix = CNEChart.lastVocalsSuffix;

		var candidates:Array<String> = [];
		if (leaf == 'Inst')
		{
			candidates.push('Inst' + instSuffix + '-' + diff + '.' + ext);
			candidates.push('Inst' + instSuffix + '.' + ext);
		}
		else if (leaf == 'Voices')
		{
			candidates.push('Voices' + vocalsSuffix + '-' + diff + '.' + ext);
			candidates.push('Voices' + vocalsSuffix + '.' + ext);
		}
		else if (leaf == 'Voices-Player')
		{
			var sfx = CNEChart.lastPlayerVocalsSuffix;
			if (sfx != null && sfx.length > 0)
			{
				if (sfx.charAt(0) != '-') sfx = '-' + sfx;
				candidates.push('Voices' + sfx + '-' + diff + '.' + ext);
				candidates.push('Voices' + sfx + '.' + ext);
			}
		}
		else if (leaf == 'Voices-Opponent')
		{
			var sfx = CNEChart.lastOppVocalsSuffix;
			if (sfx != null && sfx.length > 0)
			{
				if (sfx.charAt(0) != '-') sfx = '-' + sfx;
				candidates.push('Voices' + sfx + '-' + diff + '.' + ext);
				candidates.push('Voices' + sfx + '.' + ext);
			}
		}

		for (c in candidates)
		{
			var p = audioDir + c;
			if (fsExists(p)) return p;
		}
		// 大小写不敏感匹配
		try
		{
			var files = sys.FileSystem.readDirectory(audioDir);
			for (c in candidates)
			{
				var lc = c.toLowerCase();
				for (f in files)
					if (f.toLowerCase() == lc) return audioDir + f;
			}
		}
		catch (e:Dynamic) {}
		#end
		return null;
	}

	/** 从 RSlice 已格式化的谱面名（song 或 song-diff）中提取 CNE 难度名 */
	public static function diffFromChartInput(formattedSong:String, formattedChartInput:String):String
	{
		if (formattedChartInput == null || formattedChartInput.length == 0 || formattedChartInput == formattedSong)
			return 'normal';
		if (formattedChartInput.startsWith(formattedSong + '-'))
			return formattedChartInput.substr(formattedSong.length + 1);
		return 'normal';
	}
}
