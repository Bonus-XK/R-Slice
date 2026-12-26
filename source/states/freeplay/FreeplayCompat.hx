package states.freeplay;

import backend.Conductor;
import backend.Paths;
import backend.Song;
import flixel.FlxG;
import flixel.FlxSprite;
import flixel.tweens.FlxTween;
import states.LoadingState;
import states.PlayState;

/**
 * R-Slice adapters for the V-Slice-style Freeplay module. All gameplay and asset
 * state stays in the engine classes; this only supplies the small UI/telemetry
 * helpers that the port expects.
 */
class FreeplayCompat
{
	public static var pendingSongName:String = null;
	public static var pendingChartJson:String = null;
	public static var pendingChartFolder:String = null;

	static var _menuBpm:Float = 100;
	static var _menuBeat:Float = 0;
	static var _lastBeat:Int = -1;

	/** Restore the menu beat reference after a chart with different BPM. */
	public static function resetMenuBeat():Void
	{
		_menuBpm = 100;
		_menuBeat = 0;
		_lastBeat = -1;
		Conductor.bpm = _menuBpm;
		Conductor.bpmChangeMap = [];
		if (FlxG.sound.music != null) _menuBeat = Conductor.getBeat(FlxG.sound.music.time);
	}

	public static function syncConductorToMusic():Void
	{
		if (FlxG.sound.music == null) return;
		var t:Float = FlxG.sound.music.time;
		var beat:Float = Conductor.getBeat(t) + (t - Conductor.songPosition) / Conductor.crochet;
		if (beat < _menuBeat) _menuBeat = beat;
		var diff:Float = beat - _menuBeat;
		if (diff > 2 || diff < -2) _menuBeat = beat;
		Conductor.songPosition = t;
	}

	public static function menuBeatBump(?target:FlxSprite):Void
	{
		if (target == null) return;
		var beat:Int = Std.int(_menuBeat);
		if (beat == _lastBeat) return;
		_lastBeat = beat;
		var oldScale = target.scale.x;
		target.scale.set(oldScale * 1.03, oldScale * 1.03);
		FlxTween.tween(target.scale, {x: oldScale, y: oldScale}, 0.18, {ease: flixel.tweens.FlxEase.quadOut});
	}

	/** Local chart lookup that does not mutate PlayState.SONG just to test existence. */
	public static function resolveChartPath(json:String, folder:String):String
	{
		var formattedFolder:String = Paths.formatToSongPath(folder);
		var formattedSong:String = Paths.formatToSongPath(json);
		var base:String = Paths.json(formattedFolder + '/' + formattedSong);
		if (sys.FileSystem.exists(base)) return base;
		return null;
	}

	/** Check chart existence without mutating the currently loaded song. */
	public static function chartExists(json:String, folder:String):Bool
	{
		return resolveChartPath(json, folder) != null;
	}

	/** R-Slice streams assets through LoadingState; this only records the requested chart. */
	public static function canSkipLoading(song:String, json:String, folder:String):Bool
	{
		pendingSongName = song;
		pendingChartJson = json;
		pendingChartFolder = folder;
		return false;
	}

	public static function loadSongAndSwitchState(song:String, json:String, folder:String, stopMusic:Bool = true):Bool
	{
		if (resolveChartPath(json, folder) == null) return false;
		try
		{
			PlayState.SONG = Song.loadFromJson(json, folder);
			if (PlayState.SONG == null) return false;
		}
		catch (e:Dynamic)
		{
			trace('Freeplay chart load failed: ' + e);
			return false;
		}
		LoadingState.loadAndSwitchState(new PlayState(), stopMusic);
		return true;
	}

	public static function openScriptMenu(song:String):Void
	{
		trace('Freeplay scripts are not available in this build: ' + song);
	}

	public static function openReplayMenu(song:String, difficulty:Int):Void
	{
		trace('Replay browser is not available in this build: ' + song + ' @ ' + difficulty);
	}

	// UI-script callbacks are intentionally inert: no script side effects are defined here.
	public static function loadUIScripts(?kind:String):Void {}
	public static function callUIScripts(event:String, ?args:Array<Dynamic>):Dynamic return null;
}
