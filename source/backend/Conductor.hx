package backend;

import backend.Song;
import objects.Note;

typedef BPMChangeEvent =
{
	var stepTime:Int;
	var songTime:Float;
	var bpm:Float;
	@:optional var stepCrochet:Float;
}

class Conductor
{
	public static var bpm(default, set):Float = 100;
	public static var crochet:Float = ((60 / bpm) * 1000); // beats in milliseconds
	public static var stepCrochet:Float = crochet / 4; // steps in milliseconds
	public static var songPosition:Float = 0;
	public static var offset:Float = 0;

	//public static var safeFrames:Int = 10;
	public static var safeZoneOffset:Float = 0; // is calculated in create(), is safeFrames in milliseconds

	public static var bpmChangeMap:Array<BPMChangeEvent> = [];

	public static function judgeNote(arr:Array<Rating>, diff:Float=0):Rating // die
	{
		var data:Array<Rating> = arr;
		for(i in 0...data.length-1) //skips last window (Shit)
			if (diff <= data[i].hitWindow)
				return data[i];

		return data[data.length - 1];
	}

	public static function getCrotchetAtTime(time:Float){
		var lastChange = getBPMFromSeconds(time);
		return lastChange.stepCrochet*4;
	}

	// [RSlice] 音频/节拍查询优化: 原实现每次调用都分配一个 BPMChangeEvent 对象并线性扫描整张表,
	// 在每帧 updateCurStep + 音频同步中会产生大量垃圾; 这里复用默认事件对象并缓存上次命中的下标。
	private static var defaultChange:BPMChangeEvent = {
		stepTime: 0,
		songTime: 0,
		bpm: 100,
		stepCrochet: 25
	};
	private static var lastChangeIndex:Int = 0;

	public static function getBPMFromSeconds(time:Float){
		var map:Array<BPMChangeEvent> = bpmChangeMap;
		var len:Int = map.length;
		if (len == 0)
		{
			defaultChange.stepTime = 0;
			defaultChange.songTime = 0;
			defaultChange.bpm = bpm;
			defaultChange.stepCrochet = stepCrochet;
			return defaultChange;
		}
		var idx:Int = lastChangeIndex;
		if (idx >= len) idx = len - 1;
		if (idx < 0) idx = 0;
		// 时间单调前进时通常只走 0~1 次比较; 回退/大跳转时二分定位
		if (time < map[idx].songTime || (idx + 1 < len && time >= map[idx + 1].songTime))
		{
			var lo:Int = 0;
			var hi:Int = len - 1;
			while (lo < hi)
			{
				var mid:Int = (lo + hi + 1) >> 1;
				if (map[mid].songTime <= time) lo = mid;
				else hi = mid - 1;
			}
			idx = lo;
		}
		lastChangeIndex = idx;
		if (time >= map[idx].songTime) return map[idx];
		defaultChange.stepTime = 0;
		defaultChange.songTime = 0;
		defaultChange.bpm = bpm;
		defaultChange.stepCrochet = stepCrochet;
		return defaultChange;
	}

	public static function getBPMFromStep(step:Float){
		var map:Array<BPMChangeEvent> = bpmChangeMap;
		var len:Int = map.length;
		if (len == 0)
		{
			defaultChange.stepTime = 0;
			defaultChange.songTime = 0;
			defaultChange.bpm = bpm;
			defaultChange.stepCrochet = stepCrochet;
			return defaultChange;
		}
		var lo:Int = 0;
		var hi:Int = len - 1;
		while (lo < hi)
		{
			var mid:Int = (lo + hi + 1) >> 1;
			if (map[mid].stepTime <= step) lo = mid;
			else hi = mid - 1;
		}
		if (map[lo].stepTime <= step) return map[lo];
		defaultChange.stepTime = 0;
		defaultChange.songTime = 0;
		defaultChange.bpm = bpm;
		defaultChange.stepCrochet = stepCrochet;
		return defaultChange;
	}

	public static function beatToSeconds(beat:Float): Float{
		var step = beat * 4;
		var lastChange = getBPMFromStep(step);
		return lastChange.songTime + ((step - lastChange.stepTime) / (lastChange.bpm / 60)/4) * 1000; // TODO: make less shit and take BPM into account PROPERLY
	}

	public static function getStep(time:Float){
		var lastChange = getBPMFromSeconds(time);
		return lastChange.stepTime + (time - lastChange.songTime) / lastChange.stepCrochet;
	}

	public static function getStepRounded(time:Float){
		var lastChange = getBPMFromSeconds(time);
		return lastChange.stepTime + Math.floor(time - lastChange.songTime) / lastChange.stepCrochet;
	}

	public static function getBeat(time:Float){
		return getStep(time)/4;
	}

	public static function getBeatRounded(time:Float):Int{
		return Math.floor(getStepRounded(time)/4);
	}

	public static function mapBPMChanges(song:SwagSong)
	{
		bpmChangeMap = [];
		lastChangeIndex = 0;

		var curBPM:Float = song.bpm;
		var totalSteps:Int = 0;
		var totalPos:Float = 0;
		for (i in 0...song.notes.length)
		{
			if(song.notes[i].changeBPM && song.notes[i].bpm != curBPM)
			{
				curBPM = song.notes[i].bpm;
				var event:BPMChangeEvent = {
					stepTime: totalSteps,
					songTime: totalPos,
					bpm: curBPM,
					stepCrochet: calculateCrochet(curBPM)/4
				};
				bpmChangeMap.push(event);
			}

			var deltaSteps:Int = Math.round(getSectionBeats(song, i) * 4);
			totalSteps += deltaSteps;
			totalPos += ((60 / curBPM) * 1000 / 4) * deltaSteps;
		}
		trace("new BPM map BUDDY " + bpmChangeMap);
	}

	static function getSectionBeats(song:SwagSong, section:Int)
	{
		var val:Null<Float> = null;
		if(song.notes[section] != null) val = song.notes[section].sectionBeats;
		return val != null ? val : 4;
	}

	inline public static function calculateCrochet(bpm:Float){
		return (60/bpm)*1000;
	}

	public static function set_bpm(newBPM:Float):Float {
		bpm = newBPM;
		crochet = calculateCrochet(bpm);
		stepCrochet = crochet / 4;

		return bpm = newBPM;
	}
}