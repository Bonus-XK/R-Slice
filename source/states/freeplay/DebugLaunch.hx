package states.freeplay;

/**
 * 调试启动参数（仅当命令行显式传入时生效；正常启动零行为变化）。
 *
 *   --meteoric-song=<song>   直进指定曲目（Freeplay 歌单名，大小写不敏感）
 *   --meteoric-diff=<0..n>   难度索引（缺省用 Freeplay 当前档）
 *   --meteoric-botplay       开局 botplay（cpuControlled，免输入自动游玩，不记分不录回放）
 *   --meteoric-editor=<id>   直进编辑器（chartui/official=官方 UI 谱面编辑器 / choreo=演出编排；主菜单出现后自动进入）
 *
 * 用途：真机自检 / 回归验证，绕开菜单导航。产物在 Main.new 里解析。
 */
class DebugLaunch
{
	/** 直进曲目名（null = 未启用）。 */
	public static var autoSong:String = null;

	/** 直进编辑器 id（null = 未启用；未知 id 忽略）。 */
	public static var autoEditor:String = null;

	/** 直启时激活的模组目录名（null = 不干预）。 */
	public static var autoMod:String = null;

	/** 难度索引（-1 = 用 Freeplay 默认档）。 */
	public static var autoDiff:Int = -1;

	/** 难度名字（如 easy/normal/hard；null = 用 Freeplay 默认档）。 */
	public static var autoDiffName:String = null;

	/** 开局 botplay。 */
	public static var botplay:Bool = false;

	/** Freeplay 下一帧自动「按下回车」的一次性标志。 */
	public static var pendingAccept:Bool = false;

	/** 自动回车延迟（秒）：让 Freeplay 先稳定几秒，才能量出「热态」下点歌到加载界面的真实耗时。
	 *  仅 `--meteoric-accept-delay=N` 时非 0。 */
	public static var acceptDelay:Float = 0;

	public static function init():Void
	{
		try
		{
			for (raw in Sys.args())
			{
				var arg:String = raw;
				if (arg.startsWith('--meteoric-song='))
				{
					autoSong = arg.substr('--meteoric-song='.length);
					if (autoSong == null || autoSong.length == 0) autoSong = null;
					pendingAccept = autoSong != null;
				}
				else if (arg.startsWith('--meteoric-diff='))
				{
					var rawDiff:String = arg.substr('--meteoric-diff='.length);
					var v:Null<Int> = Std.parseInt(rawDiff);
					if (v != null && v >= 0) autoDiff = v;
					else if (rawDiff != null && rawDiff.length > 0) autoDiffName = rawDiff.trim().toLowerCase();
				}
				else if (arg.startsWith('--meteoric-editor='))
				{
					autoEditor = arg.substr('--meteoric-editor='.length);
					if (autoEditor == null || autoEditor.length == 0) autoEditor = null;
				}
				else if (arg.startsWith('--meteoric-mod='))
				{
					autoMod = arg.substr('--meteoric-mod='.length);
					if (autoMod == null || autoMod.length == 0) autoMod = null;
				}
				else if (arg.startsWith('--meteoric-accept-delay='))
				{
					var d:Null<Float> = Std.parseFloat(arg.substr('--meteoric-accept-delay='.length));
					if (d != null && d > 0) acceptDelay = d;
				}
				else if (arg == '--meteoric-botplay')
				{
					botplay = true;
				}
			}
		}
		catch (e:Dynamic) {}
	}

	/**
	 * 绕过 Freeplay 菜单直接加载并进入指定曲目（真机基准测试用）。
	 * 复用 StoryModeHooks / FreeplayHelpers 的加载顺序：找周 -> 选模组 -> 定难度 -> 读谱 -> LoadingState 切 PlayState。
	 */
	public static function tryDirectLaunch():Bool
	{
		if (autoSong == null) return false;
		#if sys
		try
		{
			var songLower:String = backend.Paths.formatToSongPath(autoSong);
			states.PlayState.isStoryMode = false;
			backend.WeekData.reloadWeekFiles(false);

			var targetWeek:backend.WeekData = null;
			var weekIndex:Int = 0;
			for (i in 0...backend.WeekData.weeksList.length)
			{
				var w:backend.WeekData = backend.WeekData.weeksLoaded.get(backend.WeekData.weeksList[i]);
				if (w == null) continue;
				for (song in w.songs)
				{
					if (backend.Paths.formatToSongPath(song[0]) == songLower)
					{
						targetWeek = w;
						weekIndex = i;
						break;
					}
				}
				if (targetWeek != null) break;
			}
			if (targetWeek == null)
			{
				trace('[DebugLaunch] week not found for song: ' + autoSong);
				return false;
			}

			var modFolder:String = autoMod != null ? autoMod : targetWeek.folder;
			backend.Mods.currentModDirectory = modFolder;
			backend.Difficulty.loadFromWeek(targetWeek);

			var wanted:String = autoDiffName;
			if (wanted == null && autoDiff >= 0 && autoDiff < backend.Difficulty.list.length)
				wanted = backend.Paths.formatToSongPath(backend.Difficulty.list[autoDiff]);
			if (wanted == null) wanted = 'normal';
			var diffId:Int = 0;
			for (i in 0...backend.Difficulty.list.length)
				if (backend.Paths.formatToSongPath(backend.Difficulty.list[i]) == wanted) { diffId = i; break; }

			states.PlayState.storyWeek = weekIndex;
			states.PlayState.storyDifficulty = diffId;
			states.PlayState.altInstrumentals = null;

			var postfix:String = backend.Difficulty.getFilePath(diffId);
			var chartName:String = postfix.length > 0 ? songLower + postfix : songLower;
			trace('[DebugLaunch] direct launch song=' + songLower + ' chart=' + chartName + ' mod=' + modFolder + ' diff=' + backend.Difficulty.list[diffId]);

			states.PlayState.SONG = backend.Song.loadFromJson(chartName, songLower);
			if (states.PlayState.SONG == null) throw 'Song parsing failed';

			var directory = backend.StageData.forceNextDirectory;
			states.LoadingState.loadNextDirectory();
			backend.StageData.forceNextDirectory = directory;
			#if STRICT_LOADING_SCREEN
			if (!backend.ClientPrefs.data.strictLoadingScreen)
				states.LoadingState.prepareToSong();
			#end
			#if !SHOW_LOADING_SCREEN if (FlxG.sound.music != null) FlxG.sound.music.stop(); #end
			states.LoadingState.loadAndSwitchState(new states.PlayState(), true);
			return true;
		}
		catch (e:Dynamic)
		{
			trace('[DebugLaunch] direct launch failed: ' + e);
		}
		#end
		return false;
	}
}
