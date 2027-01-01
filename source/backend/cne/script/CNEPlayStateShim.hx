package backend.cne.script;

import backend.Paths;
import backend.Song;
import backend.StageData;
import backend.cne.script.CNEWorld.CNEPlayStateWorld;

/**
 * CNE 兼容：作为 CNE 脚本全局变量 `PlayState` 的静态/实例门面。
 * 继承 RSlice PlayState 使脚本里的 `new PlayState()` 仍可创建真实的游玩状态。
 */
class CNEPlayStateShim extends states.PlayState
{
	public static var instance:CNEPlayStateWorld = null;
	public static var SONG:Dynamic = null;
	public static var isStoryMode:Bool = false;
	public static var seenCutscene:Bool = false;
	public static var difficulty:String = 'normal';
	public static var storyDifficulty:Int = 0;
	public static var opponentMode:Bool = false;
	public static var coopMode:Bool = false;
	public static var chartingMode:Bool = false;

	public function new()
	{
		super();
	}

	/** 从真实 RSlice PlayState 同步静态字段 */
	static var cachedDiffList:Array<String> = null;
	static var cachedStoryDiff:Int = -999;
	static var cachedDiffName:String = 'normal';

	public static function syncFromReal():Void
	{
		instance = CNEScriptHost.world;
		SONG = states.PlayState.SONG;
		isStoryMode = states.PlayState.isStoryMode;
		seenCutscene = states.PlayState.seenCutscene;
		storyDifficulty = states.PlayState.storyDifficulty;
		if (cachedDiffList != backend.Difficulty.list || cachedStoryDiff != storyDifficulty)
		{
			cachedDiffList = backend.Difficulty.list;
			cachedStoryDiff = storyDifficulty;
			var dn:String = 'normal';
			try
			{
				var s = backend.Difficulty.getString(storyDifficulty, false);
				if (s != null && s.length > 0) dn = s.toLowerCase();
			}
			catch (e:Dynamic) {}
			cachedDiffName = dn;
		}
		difficulty = cachedDiffName;
	}

	/** 把脚本可能修改过的静态字段同步回真实 PlayState */
	public static function syncToReal():Void
	{
		states.PlayState.isStoryMode = isStoryMode;
		states.PlayState.seenCutscene = seenCutscene;
		if (SONG != null && states.PlayState.SONG != SONG) states.PlayState.SONG = SONG;
	}

	/** CNE 的 PlayState.loadSong：按 OP 习惯加载谱面到 SONG，随后脚本通常自行 FlxG.switchState(new PlayState()) */
	public static function loadSong(_name:String, ?_difficulty:String = null, ?_variation:Dynamic = null, _opponentMode:Bool = false,
		_coopMode:Bool = false):Void
	{
		#if sys
		try
		{
			isStoryMode = false;
			chartingMode = false;
			difficulty = (_difficulty != null && _difficulty.length > 0) ? _difficulty : 'normal';
			opponentMode = _opponentMode;
			coopMode = _coopMode;
			var songFmt = Paths.formatToSongPath(_name);
			var diffName = difficulty.toLowerCase();
			var postfix = (diffName == '' || diffName == 'normal') ? '' : '-' + Paths.formatToSongPath(diffName);
			var swag = Song.loadFromJson(songFmt + postfix, songFmt);
			if (swag != null)
			{
				states.PlayState.SONG = swag;
				SONG = swag;
				StageData.loadDirectory(swag);
			}
		}
		catch (e:Dynamic)
		{
			trace('[CNE] PlayState.loadSong 失败: ' + Std.string(e));
		}
		#end
	}
}
