package states;

import openfl.Assets;
import backend.crash.UserErrorSubstate;
import backend.PsychCamera;
import backend.VsliceOptions;
import states.stages.EventLoader;
import substates.StickerSubState;
import backend.Highscore;
import backend.StageData;
import backend.WeekData;
import backend.Song;
import backend.Rating;
import flixel.FlxBasic;
import flixel.FlxObject;
import flixel.FlxSubState;
import flixel.util.FlxSort;
import flixel.util.FlxStringUtil;
import flixel.util.FlxSave;
import flixel.input.keyboard.FlxKey;
import openfl.events.KeyboardEvent;
import backend.Scoring;
import states.results.Tallies;
import states.results.ResultState;
import states.editors.ChartingState;
import states.editors.CharacterEditorState;
import substates.PauseSubState;
import substates.GameOverSubstate;
#if !flash
import flixel.addons.display.FlxRuntimeShader;
import shaders.ErrorHandlerShader.ErrorHandledRuntimeShader;
import openfl.filters.ShaderFilter;
#end
import objects.VideoSprite;
import objects.Note.EventNote;
import objects.*;
#if LUA_ALLOWED
import psychlua.*;
#else
import psychlua.LuaUtils;
#end
#if HSCRIPT_ALLOWED
import psychlua.HScript;
import psychlua.HScript.HScriptInfos;
import psychlua.HScript;
import hscript.Expr.Error as IrisError;
import hscript.Printer;
#end

/**
 * This is where all the Gameplay stuff happens and is managed
 *
 * here's some useful tips if you are making a mod in source:
 *
 * If you want to add your stage to the game, copy states/stages/Template.hx,
 * and put your stage code there, then, on PlayState, search for
 * "switch (curStage)", and add your stage to that list.
 *
 * If you want to code Events, you can either code it on a Stage file or on PlayState, if you're doing the latter, search for:
 *
 * "function eventPushed" - Only called *one time* when the game loads, use it for precaching events that use the same assets, no matter the values
 * "function eventPushedUnique" - Called one time per event, use it for precaching events that uses different assets based on its values
 * "function eventEarlyTrigger" - Used for making your event start a few MILLISECONDS earlier
 * "function triggerEvent" - Called when the song hits your event's timestamp, this is probably what you were looking for
**/
class PlayState extends MusicBeatState
{
	public static var STRUM_X = 42;
	public static var STRUM_X_MIDDLESCROLL = -278;

	public static var ratingStuff:Array<Dynamic> = [
		['You Suck!', 0.2], // From 0% to 19%
		['Shit', 0.4], // From 20% to 39%
		['Bad', 0.5], // From 40% to 49%
		['Bruh', 0.6], // From 50% to 59%
		['Meh', 0.69], // From 60% to 68%
		['Nice', 0.7], // 69%
		['Good', 0.8], // From 70% to 79%
		['Great', 0.9], // From 80% to 89%
		['Sick!', 1], // From 90% to 99%
		['Perfect!!', 1] // The value on this one isn't used actually, since Perfect is always "1"
	];

	// event variables
	private var isCameraOnForcedPos:Bool = false;

	public var boyfriendMap:Map<String, Character> = new Map<String, Character>();
	public var dadMap:Map<String, Character> = new Map<String, Character>();
	public var gfMap:Map<String, Character> = new Map<String, Character>();

	#if HSCRIPT_ALLOWED
	public var hscriptArray:Array<HScript> = [];
	#end

	public var BF_X:Float = 770;
	public var BF_Y:Float = 100;
	public var DAD_X:Float = 100;
	public var DAD_Y:Float = 100;
	public var GF_X:Float = 400;
	public var GF_Y:Float = 130;

	public var songSpeedTween:FlxTween;
	public var songSpeed(default, set):Float = 1;
	public var songSpeedType:String = "multiplicative";
	public var noteKillOffset:Float = 350;

	public var playbackRate(default, set):Float = 1;

	public var boyfriendGroup:FlxSpriteGroup;
	public var dadGroup:FlxSpriteGroup;
	public var gfGroup:FlxSpriteGroup;

	public static var curStage:String = '';
	public static var stageUI:String = "normal";
	public static var isPixelStage(get, never):Bool;

	@:noCompletion
	static function get_isPixelStage():Bool
		return stageUI == "pixel" || stageUI.endsWith("-pixel");

	public static var SONG:SwagSong = null;
	public static var isStoryMode:Bool = false;
	public static var storyWeek:Int = 0;
	public static var storyPlaylist:Array<String> = [];
	public static var storyDifficulty:Int = 1;

	// ! new shit RSlice
	public static var storyCampaignTitle = "";
	public static var altInstrumentals:String = null;
	public static var storyDifficultyColor = FlxColor.GRAY;

	public var spawnTime:Float = 2000;

	public var inst:FlxSound;
	public var vocals:FlxSound;
	public var opponentVocals:FlxSound;

	public var dad:Character = null;
	public var gf:Character = null;
	public var boyfriend:Character = null;

	public var notes:FlxTypedGroup<Note>;
	public var unspawnNotes:Array<Note> = [];
	// [RSlice] 未出生音符的读取游标: 用游标代替 unspawnNotes.shift()(O(n) memmove),
	// 密集谱面每秒数千音符时 shift 会反复搬移十几万元素。
	private var unspawnHead:Int = 0;
	public var botDestroyedNotes:Int = 0;
	private var npsWindowHits:Array<Float> = [];
	private var npsValue:Int = 0;
	private var maxNpsValue:Int = 0;
	private var npsAccum:Float = 0;
	public var judgementCounterTxt:FlxText;
	// [RSlice] 侧边 Note 数量显示栏
	public var noteSidebarBg:FlxSprite;
	public var noteSidebarTxt:FlxText;
	private var noteSidebarAccum:Float = 0;
	private var chartTotalNotes:Float = 0;
	/** [RSlice] 侧边栏 Hits：玩家 + 对手全部已命中音符的密度加权数（与 Total 同口径） */
	private var chartNotesHit:Float = 0;
	private var botRatingRecalcAt:Float = 0;
	private var botScoreTextAt:Float = 0;
	/** [RSlice] 上一逻辑帧的 song-time 推进量(ms)，用于 bot 选择离目标最近的一帧命中，不篡改真实判定 */
	private var botFrameEst:Float = 0;
	private var chartRawNotes:Float = 0;
	private var chartClusterCount:Int = 0;
	private var chartPartCount:Int = 0;
	private var iconShadowP1:FlxSprite;
	private var iconShadowP2:FlxSprite;
	public var watermarkTxt:FlxText;
	private var timeBarBgBox:FlxSprite;
	private var gcBreathTimer:Float = 0;
	public var eventNotes:Array<EventNote> = [];

	public var camFollow:FlxObject;

	private static var prevCamFollow:FlxObject;

	public var strumLineNotes:FlxTypedGroup<StrumNote> = new FlxTypedGroup<StrumNote>();
	public var opponentStrums:FlxTypedGroup<StrumNote> = new FlxTypedGroup<StrumNote>();
	public var playerStrums:FlxTypedGroup<StrumNote> = new FlxTypedGroup<StrumNote>();
	public var grpNoteSplashes:FlxTypedGroup<NoteSplash> = new FlxTypedGroup<NoteSplash>();
	public var grpHoldSplashes:FlxTypedGroup<SustainSplash> = new FlxTypedGroup<SustainSplash>();

	public var camZooming:Bool = false;
	public var camZoomingMult:Float = 1;
	public var camZoomingFrequency:Float = 4;
	public var camZoomingDecay:Float = 1;

	private var curSong:String = "";

	public var gfSpeed:Int = 1;
	public var health(default, set):Float = 1;

	private var healthLerp:Float = 1;

	// [RSlice] Float：Parts 谱按密度累加后可达数十亿，且不再封顶 9999
	public var combo:Float = 0;
	public var maxCombo:Float = 0;

	public var healthBar:Bar;
	public var timeBar:Bar;

	var songPercent:Float = 0;
	private var lastTimeDisplayed:Int = -1;

	public var ratingsData:Array<Rating> = Rating.loadDefault();

	private var generatedMusic:Bool = false;

	public var endingSong:Bool = false;
	public var startingSong:Bool = false;

	private var updateTime:Bool = true;

	public static var changedDifficulty:Bool = false;
	public static var chartingMode:Bool = false;

	// Gameplay settings
	public var healthGain:Float = 1;
	public var healthLoss:Float = 1;

	public var guitarHeroSustains:Bool = false;
	public var instakillOnMiss:Bool = false;
	public var cpuControlled:Bool = false;
	public var practiceMode:Bool = false;
	public var pressMissDamage:Float = 0.05;

	public var botplaySine:Float = 0;
	public var botplayTxt:FlxText;

	public var iconP1:HealthIcon;
	public var iconP2:HealthIcon;
	public var camHUD:FlxCamera;
	public var camGame:FlxCamera;
	public var camOther:FlxCamera;
	public var luaTpadCam:FlxCamera;
	public var cameraSpeed:Float = 1;

	public var songScore:Int = 0;
	// [RSlice] Hits / Misses 用 Float：Parts 谱按簇密度加权后可达数十亿，Int32 会溢出
	public var songHits:Float = 0;
	public var songMisses:Float = 0;
	public var scoreTxt:FlxText;

	public var timeTxt:FlxText;
	var scoreTxtTween:FlxTween;

	public static var campaignScore:Int = 0;
	public static var campaignMisses:Float = 0;
	public static var seenCutscene:Bool = false;
	public static var deathCounter:Int = 0;

	public static var campaignSaveData:SaveScoreData = FunkinTools.newTali();

	public var defaultCamZoom:Float = 1.05;
	public var defaultStageZoom:Float = 1.05;

	// how big to stretch the pixel art assets
	public static var daPixelZoom:Float = 6;

	private var singAnimations:Array<String> = ['singLEFT', 'singDOWN', 'singUP', 'singRIGHT'];

	public var inCutscene:Bool = false;
	public var skipCountdown:Bool = false;

	var songLength:Float = 0;

	public var boyfriendCameraOffset:Array<Float> = null;
	public var opponentCameraOffset:Array<Float> = null;
	public var girlfriendCameraOffset:Array<Float> = null;

	#if DISCORD_ALLOWED
	// Discord RPC variables
	var storyDifficultyText:String = "";
	var detailsText:String = "";
	var detailsPausedText:String = "";
	#end

	// Achievement shit
	var keysPressed:Array<Int> = [];
	var boyfriendIdleTime:Float = 0.0;
	var boyfriendIdled:Bool = false;

	// Lua shit
	public static var instance:PlayState;

	#if LUA_ALLOWED public var luaArray:Array<FunkinLua> = []; #end

	#if (LUA_ALLOWED || HSCRIPT_ALLOWED)
	private var luaDebugGroup:FlxTypedGroup<psychlua.DebugLuaText>;
	#end

	public var introSoundsSuffix:String = '';

	// Less laggy controls
	private var keysArray:Array<String>;

	public var songName:String;

	// Callbacks for stages
	public var startCallback:Void->Void = null;
	public var endCallback:Void->Void = null;

	private static var _lastLoadedModDirectory:String = '';
	public static var nextReloadAll:Bool = false;

	#if TOUCH_CONTROLS_ALLOWED
	public var luaTouchPad:TouchPad;
	#end

	override public function create()
	{
		// trace('Playback Rate: ' + playbackRate);
		_lastLoadedModDirectory = Mods.currentModDirectory;
		#if STRICT_LOADING_SCREEN
		if (!backend.ClientPrefs.data.strictLoadingScreen)
		{
			CacheSystem.clearStoredMemory();
			CacheSystem.clearUnusedMemory();
		}
		#end
		if (nextReloadAll)
		{
			CacheSystem.clearUnusedMemory();
			Language.reloadPhrases();
		}
		nextReloadAll = false;

		startCallback = startCountdown;
		endCallback = endSong;

		// for lua
		instance = this;

		PauseSubState.songName = null; // Reset to default
		playbackRate = ClientPrefs.getGameplaySetting('songspeed');

		keysArray = ['note_left', 'note_down', 'note_up', 'note_right'];

		if (FlxG.sound.music != null)
			FlxG.sound.music.stop();

		// Gameplay settings
		healthGain = ClientPrefs.getGameplaySetting('healthgain');
		healthLoss = ClientPrefs.getGameplaySetting('healthloss');
		instakillOnMiss = ClientPrefs.getGameplaySetting('instakill');
		practiceMode = ClientPrefs.getGameplaySetting('practice');
		cpuControlled = ClientPrefs.getGameplaySetting('botplay');
		#if sys
		if (states.freeplay.DebugLaunch.botplay) cpuControlled = true;
		#end
		guitarHeroSustains = ClientPrefs.data.guitarHeroSustains;

		// var gameCam:FlxCamera = FlxG.camera;
		camGame = initPsychCamera();
		camHUD = new PsychCamera();
		camOther = new PsychCamera();
		luaTpadCam = new FlxCamera();
		camHUD.bgColor.alpha = 0;
		camOther.bgColor.alpha = 0;
		luaTpadCam.bgColor.alpha = 0;

		FlxG.cameras.add(camHUD, false);
		FlxG.cameras.add(camOther, false);
		FlxG.cameras.add(luaTpadCam, false);

		persistentUpdate = true;
		persistentDraw = true;

		if(SONG == null) throw "SONG value uninitialised!";

		Conductor.mapBPMChanges(SONG);
		Conductor.bpm = SONG.bpm;

		#if DISCORD_ALLOWED
		// String that contains the mode defined here so it isn't necessary to call changePresence for each mode
		storyDifficultyText = Difficulty.getString();

		if (isStoryMode)
			detailsText = "Story Mode: " + WeekData.getCurrentWeek().weekName;
		else
			detailsText = "Freeplay";

		// String for when the game is paused
		detailsPausedText = "Paused - " + detailsText;
		#end

		GameOverSubstate.resetVariables();
		songName = Paths.formatToSongPath(SONG.song);
		if (SONG.stage == null || SONG.stage.length < 1)
			SONG.stage = StageData.vanillaSongStage(Paths.formatToSongPath(Song.loadedSongName));

		curStage = SONG.stage;

		var stageData:StageFile = StageData.getStageFile(curStage);
		defaultCamZoom = stageData.defaultZoom;
		defaultStageZoom = defaultCamZoom;

		stageUI = "normal";
		if (stageData.stageUI != null && stageData.stageUI.trim().length > 0)
			stageUI = stageData.stageUI;
		else if (stageData.isPixelStage == true) // Backward compatibility
			stageUI = "pixel";

		BF_X = stageData.boyfriend[0];
		BF_Y = stageData.boyfriend[1];
		GF_X = stageData.girlfriend[0];
		GF_Y = stageData.girlfriend[1];
		DAD_X = stageData.opponent[0];
		DAD_Y = stageData.opponent[1];

		if (stageData.camera_speed != null)
			cameraSpeed = stageData.camera_speed;

		boyfriendCameraOffset = stageData.camera_boyfriend;
		if (boyfriendCameraOffset == null) // Fucks sake should have done it since the start :rolling_eyes:
			boyfriendCameraOffset = [0, 0];

		opponentCameraOffset = stageData.camera_opponent;
		if (opponentCameraOffset == null)
			opponentCameraOffset = [0, 0];

		girlfriendCameraOffset = stageData.camera_girlfriend;
		if (girlfriendCameraOffset == null)
			girlfriendCameraOffset = [0, 0];

		boyfriendGroup = new FlxSpriteGroup(BF_X, BF_Y);
		dadGroup = new FlxSpriteGroup(DAD_X, DAD_Y);
		gfGroup = new FlxSpriteGroup(GF_X, GF_Y);

		EventLoader.addstage(curStage);
		if (isPixelStage)
			introSoundsSuffix = '-pixel';

		#if (LUA_ALLOWED || HSCRIPT_ALLOWED)
		luaDebugGroup = new FlxTypedGroup<psychlua.DebugLuaText>();
		luaDebugGroup.cameras = [camOther];
		add(luaDebugGroup);
		#end

		if (!stageData.hide_girlfriend)
		{
			if (SONG.gfVersion == null || SONG.gfVersion.length < 1)
				SONG.gfVersion = 'gf'; // Fix for the Chart Editor
			gf = new Character(0, 0, SONG.gfVersion);
			startCharacterPos(gf);
			gfGroup.scrollFactor.set(1, 1);
			gfGroup.add(gf);
		}

		dad = new Character(0, 0, SONG.player2);
		startCharacterPos(dad, true);
		dadGroup.add(dad);

		boyfriend = new Character(0, 0, SONG.player1, true);
		startCharacterPos(boyfriend);
		boyfriendGroup.add(boyfriend);

		// [RSlice] 初始角色也登记进换人缓存: 否则 Change Character 切回初始角色时会重复 new 一个角色
		// (重新解码/上传 8192x4096 级角色图, 造成秒级卡顿与重复显存占用)
		if (gf != null) gfMap.set(gf.curCharacter, gf);
		dadMap.set(dad.curCharacter, dad);
		boyfriendMap.set(boyfriend.curCharacter, boyfriend);

		if (stageData.objects != null && stageData.objects.length > 0)
		{
			var list:Map<String, FlxSprite> = StageData.addObjectsToState(stageData.objects, !stageData.hide_girlfriend ? gfGroup : null, dadGroup,
				boyfriendGroup, this);
			for (key => spr in list)
				if (!StageData.reservedNames.contains(key))
					variables.set(key, spr);
		}
		else
		{
			add(gfGroup);
			add(dadGroup);
			add(boyfriendGroup);
		}

		#if (LUA_ALLOWED || HSCRIPT_ALLOWED)
		// "SCRIPTS FOLDER" SCRIPTS
		var loadGlobalScripts:Bool = !ClientPrefs.data.scriptingEnabled || ClientPrefs.data.scriptingGlobalScripts;
		if (loadGlobalScripts)
		for (folder in Mods.directoriesWithFile(Paths.getSharedPath(), 'scripts/'))
			#if linux
			for (file in CoolUtil.sortAlphabetically(NativeFileSystem.readDirectory(folder)))
			#else
			for (file in NativeFileSystem.readDirectory(folder))
			#end
		{
			#if LUA_ALLOWED
			if (file.toLowerCase().endsWith('.lua'))
				new FunkinLua(folder + file);
			#end

			#if HSCRIPT_ALLOWED
			if (file.toLowerCase().endsWith('.hx'))
				initHScript(folder + file);
			#end
		}
		#end

		var camPos:FlxPoint = FlxPoint.get(girlfriendCameraOffset[0], girlfriendCameraOffset[1]);
		if (gf != null)
		{
			camPos.x += gf.getGraphicMidpoint().x + gf.cameraPosition[0];
			camPos.y += gf.getGraphicMidpoint().y + gf.cameraPosition[1];
		}

		if (dad.curCharacter.startsWith('gf'))
		{
			dad.setPosition(GF_X, GF_Y);
			if (gf != null)
				gf.visible = false;
		}

		#if (LUA_ALLOWED || HSCRIPT_ALLOWED)
		if (ClientPrefs.data.scriptingEnabled && ClientPrefs.data.scriptingSongScripts)
		{
			var sFolders:Array<String> = [];
			#if MODS_ALLOWED
			sFolders = Mods.directoriesWithFile(Paths.getSharedPath(), 'data/' + Paths.formatToSongPath(SONG.song) + '/scripts/');
			#else
			sFolders.push('assets/shared/data/' + Paths.formatToSongPath(SONG.song) + '/scripts/');
			#end
			for (folder in sFolders)
				if (NativeFileSystem.exists(folder) && NativeFileSystem.isDirectory(folder))
					for (file in NativeFileSystem.readDirectory(folder))
					{
						#if LUA_ALLOWED
						if (file.toLowerCase().endsWith('.lua')) new FunkinLua(folder + file);
						#end
						#if HSCRIPT_ALLOWED
						if (file.toLowerCase().endsWith('.hx')) initHScript(folder + file);
						#end
					}
		}
		// STAGE SCRIPTS
		#if LUA_ALLOWED startLuasNamed('stages/' + curStage + '.lua'); #end
		#if HSCRIPT_ALLOWED startHScriptsNamed('stages/' + curStage + '.hx'); #end

		// CHARACTER SCRIPTS
		if (gf != null)
			startCharacterScripts(gf.curCharacter);
		startCharacterScripts(dad.curCharacter);
		startCharacterScripts(boyfriend.curCharacter);
		#end

		uiGroup = new FlxSpriteGroup();
		comboGroup = new FlxSpriteGroup();
		noteGroup = new FlxTypedGroup<FlxBasic>();
		add(comboGroup);
		add(uiGroup);
		add(noteGroup);

		Conductor.songPosition = -Conductor.crochet * 5 + Conductor.offset;
		var showTime:Bool = (ClientPrefs.data.timeBarType != 'Disabled');
		timeTxt = new FlxText(STRUM_X + (FlxG.width / 2) - 248, 19, 400, "", 32);
		timeTxt.setFormat(Paths.font("vcr.ttf"), 32, FlxColor.WHITE, CENTER, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
		timeTxt.scrollFactor.set();
		timeTxt.alpha = 0;
		timeTxt.borderSize = 2;
		timeTxt.visible = updateTime = showTime;
		if (ClientPrefs.data.downScroll)
			timeTxt.y = FlxG.height - 44;
		if (ClientPrefs.data.timeBarType == 'Song Name')
			timeTxt.text = SONG.song;

		timeBar = new Bar(0, timeTxt.y + (timeTxt.height / 4), 'timeBar', function() return songPercent, 0, 1);
		timeBar.scrollFactor.set();
		timeBar.screenCenter(X);
		timeBar.alpha = 0;
		timeBar.visible = showTime;
		uiGroup.add(timeBar);
		uiGroup.add(timeTxt);

		noteGroup.add(strumLineNotes);

		if (ClientPrefs.data.timeBarType == 'Song Name')
		{
			timeTxt.size = 24;
			timeTxt.y += 3;
		}

		generateSong();
		if (ClientPrefs.data.preRenderNotes) preRenderNoteAssets();

		noteGroup.add(grpNoteSplashes);
		noteGroup.add(grpHoldSplashes);

		camFollow = new FlxObject();
		camFollow.setPosition(camPos.x, camPos.y);
		camPos.put();

		if (prevCamFollow != null)
		{
			camFollow = prevCamFollow;
			prevCamFollow = null;
		}
		add(camFollow);

		FlxG.camera.follow(camFollow, LOCKON, 0);
		FlxG.camera.zoom = defaultCamZoom;
		FlxG.camera.snapToTarget();

		FlxG.worldBounds.set(0, 0, FlxG.width, FlxG.height);
		moveCameraSection();

		healthBar = new Bar(0, FlxG.height * (!ClientPrefs.data.downScroll ? 0.89 : 0.11), 'healthBar', function()
		{
			if (ClientPrefs.data.vsliceSmoothBar)
			{
				healthLerp = FlxMath.lerp(healthLerp, health, 0.15);
				return healthLerp;
			}
			return health;
		}, 0, 2);
		healthBar.screenCenter(X);
		healthBar.leftToRight = false;
		healthBar.scrollFactor.set();
		healthBar.visible = !ClientPrefs.data.hideHud;
		healthBar.alpha = ClientPrefs.data.healthBarAlpha;
		reloadHealthBarColors();
		uiGroup.add(healthBar);

		iconP1 = new HealthIcon(boyfriend.healthIcon, true);
		iconP1.y = healthBar.y - 75;
		iconP1.visible = !ClientPrefs.data.hideHud;
		iconP1.alpha = ClientPrefs.data.healthBarAlpha;
		uiGroup.add(iconP1);

		iconP2 = new HealthIcon(dad.healthIcon, false);
		iconP2.y = healthBar.y - 75;
		iconP2.visible = !ClientPrefs.data.hideHud;
		iconP2.alpha = ClientPrefs.data.healthBarAlpha;
		uiGroup.add(iconP2);
		if (ClientPrefs.data.iconShadow)
		{
			iconShadowP1 = makeIconShadow(iconP1);
			uiGroup.add(iconShadowP1);
			uiGroup.insert(uiGroup.members.indexOf(iconP1), iconShadowP1);
			iconShadowP2 = makeIconShadow(iconP2);
			uiGroup.insert(uiGroup.members.indexOf(iconP2), iconShadowP2);
		}

		scoreTxt = new FlxText(0, healthBar.y + 40, FlxG.width, "", 20);
		scoreTxt.setFormat(Paths.font("vcr.ttf"), 20, FlxColor.WHITE, CENTER, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
		scoreTxt.scrollFactor.set();
		scoreTxt.borderSize = 1.25;
		scoreTxt.visible = !ClientPrefs.data.hideHud;
		updateScore(false);
		uiGroup.add(scoreTxt);

		botplayTxt = new FlxText(400, healthBar.y - 90, FlxG.width - 800, Language.getPhrase("Botplay").toUpperCase(), 32);
		botplayTxt.setFormat(Paths.font("vcr.ttf"), 32, FlxColor.WHITE, CENTER, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
		botplayTxt.scrollFactor.set();
		botplayTxt.borderSize = 1.25;
		if (ClientPrefs.data.botplayPill)
		{
			botplayTxt.text = 'AUTOPILOT';
			botplayTxt.size = 16;
			botplayTxt.y = botplayTxt.y + 30;
		}
		botplayTxt.visible = cpuControlled;
		uiGroup.add(botplayTxt);
		if (ClientPrefs.data.downScroll)
			botplayTxt.y = healthBar.y + 70;

		watermarkTxt = new FlxText(12, FlxG.height - 30, 520, 'RSlice 3.4.2 - ' + SONG.song, 16);
		watermarkTxt.setFormat(Paths.font('vcr.ttf'), 16, FlxColor.WHITE, LEFT, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
		watermarkTxt.scrollFactor.set();
		watermarkTxt.alpha = ClientPrefs.data.watermarkDim ? 0.55 : 1;
		watermarkTxt.visible = !ClientPrefs.data.hideWatermark;
		uiGroup.add(watermarkTxt);

		judgementCounterTxt = new FlxText(FlxG.width - 330, 20, 310, '', 16);
		judgementCounterTxt.setFormat(Paths.font('vcr.ttf'), 16, FlxColor.WHITE, RIGHT, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
		judgementCounterTxt.scrollFactor.set();
		judgementCounterTxt.visible = ClientPrefs.data.showJudgementCounter;
		uiGroup.add(judgementCounterTxt);

		// [RSlice] 侧边判定/Note 数量栏(可开关): 参考 Meteoric 判定计数侧边栏挂在左侧居中,
		// 显示 Hits 口径的 已打/总数 及谱面原始 note 记录数 / 簇数 / Part 数。
		noteSidebarBg = new FlxSprite(6, Std.int(FlxG.height / 2 - 82)).makeGraphic(268, 176, FlxColor.BLACK);
		noteSidebarBg.alpha = 0.42;
		noteSidebarBg.scrollFactor.set();
		noteSidebarBg.visible = ClientPrefs.data.showNoteSidebar;
		uiGroup.add(noteSidebarBg);

		noteSidebarTxt = new FlxText(14, Std.int(FlxG.height / 2 - 74), 254, '', 16);
		noteSidebarTxt.setFormat(Paths.font('vcr.ttf'), 16, FlxColor.WHITE, LEFT, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
		noteSidebarTxt.borderSize = 1;
		noteSidebarTxt.scrollFactor.set();
		noteSidebarTxt.visible = ClientPrefs.data.showNoteSidebar;
		noteSidebarTxt.text = buildNoteSidebarText();
		uiGroup.add(noteSidebarTxt);

		if (ClientPrefs.data.newTimeBarStyle && timeBar != null)
		{
			timeBarBgBox = new FlxSprite(timeBar.x - 8, timeBar.y - 5).makeGraphic(Std.int(timeBar.bg.width + 16), Std.int(timeBar.bg.height + 10), FlxColor.BLACK);
			timeBarBgBox.alpha = 0.8;
			timeBarBgBox.scrollFactor.set();
			uiGroup.insert(0, timeBarBgBox);
		}
		if (ClientPrefs.data.timeBarColorMode == 'Opponent' && timeBar != null)
		{
			var oppColor:FlxColor = 0xFF66AAFF;
			if (iconP2 != null) { try { oppColor = iconP2.color; } catch (e:Dynamic) {} }
			if (oppColor == FlxColor.BLACK) oppColor = 0xFF66AAFF;
			timeBar.setColors(oppColor, FlxColor.BLACK);
		}
		if (ClientPrefs.data.timeTxtInline && timeBar != null && ClientPrefs.data.timeBarType != 'Song Name') {
			timeTxt.size = 14;
			timeTxt.fieldWidth = timeBar.width - 12;
			timeTxt.alignment = RIGHT;
			timeTxt.y = timeBar.y + 1;
			timeTxt.x = timeBar.x + 6;
		}
		if (ClientPrefs.data.iconBopStyle != 'default') backend.IconBop.reset();

		uiGroup.cameras = [camHUD];
		noteGroup.cameras = [camHUD];
		comboGroup.cameras = [camHUD];

		startingSong = true;

		#if LUA_ALLOWED
		for (notetype in noteTypes)
			startLuasNamed('custom_notetypes/' + notetype + '.lua');
		for (event in eventsPushed)
			startLuasNamed('custom_events/' + event + '.lua');
		#end

		#if HSCRIPT_ALLOWED
		for (notetype in noteTypes)
			startHScriptsNamed('custom_notetypes/' + notetype + '.hx');
		for (event in eventsPushed)
			startHScriptsNamed('custom_events/' + event + '.hx');
		#end
		noteTypes = null;
		eventsPushed = null;

		if (eventNotes.length > 1)
		{
			for (event in eventNotes)
				event.strumTime -= eventEarlyTrigger(event);
			eventNotes.sort(sortByTime);
		}

		// SONG SPECIFIC SCRIPTS
		#if (LUA_ALLOWED || HSCRIPT_ALLOWED)
		for (folder in Mods.directoriesWithFile(Paths.getSharedPath(), 'data/$songName/'))
			#if linux
			for (file in CoolUtil.sortAlphabetically(NativeFileSystem.readDirectory(folder)))
			#else
			for (file in NativeFileSystem.readDirectory(folder))
			#end
		{
			#if LUA_ALLOWED
			if (file.toLowerCase().endsWith('.lua'))
				new FunkinLua(folder + file);
			#end

			#if HSCRIPT_ALLOWED
			if (file.toLowerCase().endsWith('.hx'))
				initHScript(folder + file);
			#end
		}
		#end

		#if TOUCH_CONTROLS_ALLOWED
		addHitbox();
		hitbox.visible = true;
		hitbox.onButtonDown.add(onHintPress);
		hitbox.onButtonUp.add(onHintRelease);
		#end

		#if sys
		// [RSlice] CNE 脚本层：在开始倒计时前加载 state/stage/song/event 脚本并触发 create/postCreate
		backend.cne.script.CNEScriptHost.onPlayStateCreate(this);
		#end

		startCallback();
		RecalculateRating(false, false);

		FlxG.stage.addEventListener(KeyboardEvent.KEY_DOWN, onKeyPress);
		FlxG.stage.addEventListener(KeyboardEvent.KEY_UP, onKeyRelease);

		// PRECACHING THINGS THAT GET USED FREQUENTLY TO AVOID LAGSPIKES
		if (ClientPrefs.data.hitsoundVolume > 0)
			backend.HitsoundDomain.soundForDefault(ClientPrefs.data.hitsoundName);
		if (!ClientPrefs.data.ghostTapping)
			for (i in 1...4)
				Paths.sound('missnote$i');
		Paths.image('alphabet');

		if (PauseSubState.songName != null)
			Paths.music(PauseSubState.songName);
		else if (Paths.formatToSongPath(ClientPrefs.data.pauseMusic) != 'none')
			Paths.music(Paths.formatToSongPath(ClientPrefs.data.pauseMusic));

		resetRPC();

		stagesFunc(function(stage:BaseStage) stage.createPost());

		callOnScripts('onCreatePost');

		var splash:NoteSplash = new NoteSplash();
		grpNoteSplashes.add(splash);
		splash.alpha = 0.000001; // cant make it invisible or it won't allow precaching

		SustainSplash.startCrochet = Conductor.stepCrochet;
		SustainSplash.frameRate = Math.floor(24 / 100 * SONG.bpm);
		var holdSplash:SustainSplash = new SustainSplash();
		holdSplash.alpha = 0.0001;

		#if (TOUCH_CONTROLS_ALLOWED)
		addTouchPad('NONE', 'P');
		addTouchPadCamera();
		#end

		super.create();

		cacheCountdown();
		cachePopUpScore();

		if (eventNotes.length < 1)
			checkEventNote();

		#if sys
		// [RSlice] CNE 脚本层：PlayState.create 整体结束后触发 postCreate（对应 CNE createPost）
		backend.cne.script.CNEScriptHost.onPlayStatePostCreate(this);
		#end
	}

	function set_songSpeed(value:Float):Float
	{
		if (generatedMusic)
		{
			var ratio:Float = value / songSpeed; // funny word huh
			if (ratio != 1)
			{
				for (note in notes.members)
					note.resizeByRatio(ratio);
				for (i in unspawnHead...unspawnNotes.length)
					unspawnNotes[i].resizeByRatio(ratio);
			}
		}
		songSpeed = value;
		noteKillOffset = Math.max(Conductor.stepCrochet, 350 / songSpeed * playbackRate);
		return value;
	}

	function set_playbackRate(value:Float):Float
	{
		#if FLX_PITCH
		if (generatedMusic)
		{
			vocals.pitch = value;
			opponentVocals.pitch = value;
			FlxG.sound.music.pitch = value;

			var ratio:Float = playbackRate / value; // funny word huh
			if (ratio != 1)
			{
				for (note in notes.members)
					note.resizeByRatio(ratio);
				for (i in unspawnHead...unspawnNotes.length)
					unspawnNotes[i].resizeByRatio(ratio);
			}
		}
		playbackRate = value;
		FlxG.animationTimeScale = value;
		Conductor.offset = Reflect.hasField(PlayState.SONG, 'offset') ? (PlayState.SONG.offset / value) : 0;
		Conductor.safeZoneOffset = (ClientPrefs.data.safeFrames / 60) * 1000 * value;
		#if VIDEOS_ALLOWED
		videoCutscene?.setSpeed(value);
		#end
		setOnScripts('playbackRate', playbackRate);
		#else
		playbackRate = 1.0; // ensuring -Crow
		#end
		return playbackRate;
	}

	#if (LUA_ALLOWED || HSCRIPT_ALLOWED)
	public function addTextToDebug(text:String, color:FlxColor)
	{
		var newText:psychlua.DebugLuaText = luaDebugGroup.recycle(psychlua.DebugLuaText);
		newText.text = text;
		newText.color = color;
		newText.disableTime = 6;
		newText.alpha = 1;
		newText.setPosition(10, 8 - newText.height);

		luaDebugGroup.forEachAlive(function(spr:psychlua.DebugLuaText)
		{
			spr.y += newText.height + 2;
		});
		luaDebugGroup.add(newText);

		trace(text);
	}
	#end

	public function reloadHealthBarColors()
	{
		if (ClientPrefs.data.vsliceLegacyBar)
			healthBar.setColors(FlxColor.RED, FlxColor.LIME);
		else
			healthBar.setColors(FlxColor.fromRGB(dad.healthColorArray[0], dad.healthColorArray[1], dad.healthColorArray[2]),
				FlxColor.fromRGB(boyfriend.healthColorArray[0], boyfriend.healthColorArray[1], boyfriend.healthColorArray[2]));
	}

	public function addCharacterToList(newCharacter:String, type:Int)
	{
		switch (type)
		{
			case 0:
				if (!boyfriendMap.exists(newCharacter))
				{
					var newBoyfriend:Character = new Character(0, 0, newCharacter, true);
					boyfriendMap.set(newCharacter, newBoyfriend);
					boyfriendGroup.add(newBoyfriend);
					startCharacterPos(newBoyfriend);
					newBoyfriend.alpha = 0.00001;
					startCharacterScripts(newBoyfriend.curCharacter);
				}

			case 1:
				if (!dadMap.exists(newCharacter))
				{
					var newDad:Character = new Character(0, 0, newCharacter);
					dadMap.set(newCharacter, newDad);
					dadGroup.add(newDad);
					startCharacterPos(newDad, true);
					newDad.alpha = 0.00001;
					startCharacterScripts(newDad.curCharacter);
				}

			case 2:
				if (gf != null && !gfMap.exists(newCharacter))
				{
					var newGf:Character = new Character(0, 0, newCharacter);
					newGf.scrollFactor.set(1, 1);
					gfMap.set(newCharacter, newGf);
					gfGroup.add(newGf);
					startCharacterPos(newGf);
					newGf.alpha = 0.00001;
					startCharacterScripts(newGf.curCharacter);
				}
		}
	}

	function startCharacterScripts(name:String)
	{
		// Lua
		#if LUA_ALLOWED
		var doPush:Bool = false;
		var luaFile:String = 'characters/$name.lua';
		#if MODS_ALLOWED
		var replacePath:String = Paths.modFolders(luaFile);
		if (NativeFileSystem.exists(replacePath))
		{
			luaFile = replacePath;
			doPush = true;
		}
		else
		{
			luaFile = Paths.getSharedPath(luaFile);
			if (NativeFileSystem.exists(luaFile))
				doPush = true;
		}
		#else
		luaFile = Paths.getSharedPath(luaFile);
		if (Assets.exists(luaFile))
			doPush = true;
		#end

		if (doPush)
		{
			for (script in luaArray)
			{
				if (script.scriptName == luaFile)
				{
					doPush = false;
					break;
				}
			}
			if (doPush)
				new FunkinLua(luaFile);
		}
		#end

		// HScript
		#if HSCRIPT_ALLOWED
		var doPush:Bool = false;
		var scriptFile:String = 'characters/' + name + '.hx';
		#if MODS_ALLOWED
		var replacePath:String = Paths.modFolders(scriptFile);
		if (NativeFileSystem.exists(replacePath))
		{
			scriptFile = replacePath;
			doPush = true;
		}
		else
		#end
		{
			scriptFile = Paths.getSharedPath(scriptFile);
			if (NativeFileSystem.exists(scriptFile))
				doPush = true;
		}

		if (doPush)
		{
			if (HScript.instances.exists(scriptFile))
				doPush = false;

			if (doPush)
				initHScript(scriptFile);
		}
		#end
	}

	// RSlice 0.7.3 compatibility stuff
	public function getLuaObject(tag:String, text:Bool = true):FlxSprite
		return variables.get(tag);

	public var modchartTweens(get,never):Map<String,Dynamic>;
	function get_modchartTweens() {
		return variables;
	}
	public var modchartSprites(get,never):Map<String,Dynamic>;
	function get_modchartSprites() {
		return variables;
	}
	public var modchartTimers(get,never):Map<String,Dynamic>;
	function get_modchartTimers() {
		return variables;
	}
	public var modchartSounds(get,never):Map<String,Dynamic>;
	function get_modchartSounds() {
		return variables;
	}
	public var modchartTexts(get,never):Map<String,Dynamic>;
	function get_modchartTexts() {
		return variables;
	}
	public var bfGroup(get,never):FlxSpriteGroup;
	function get_bfGroup() {
		return boyfriendGroup;
	}
	//*

	function startCharacterPos(char:Character, ?gfCheck:Bool = false)
	{
		if (gfCheck && char.curCharacter.startsWith('gf'))
		{ // IF DAD IS GIRLFRIEND, HE GOES TO HER POSITION
			char.setPosition(GF_X, GF_Y);
			char.scrollFactor.set(1, 1);
			char.danceEveryNumBeats = 2;
		}
		char.x += char.positionArray[0];
		char.y += char.positionArray[1];
	}

	public var videoCutscene:VideoSprite = null;

	public function startVideo(name:String, forMidSong:Bool = false, canSkip:Bool = true, loop:Bool = false, playOnLoad:Bool = true)
	{
		#if VIDEOS_ALLOWED
		inCutscene = !forMidSong;
		canPause = forMidSong;

		var foundFile:Bool = false;
		var fileName:String = Paths.video(name);

		#if sys
		if (NativeFileSystem.exists(fileName))
		#else
		if (openfl.Assets.exists(fileName))
		#end
		foundFile = true;

		if (foundFile)
		{
			videoCutscene = new VideoSprite(fileName, forMidSong, canSkip, loop);
			if (forMidSong)
				videoCutscene.setSpeed(playbackRate);

			// Finish callback
			if (!forMidSong)
			{
				function onVideoEnd()
				{
					if (!isDead
						&& generatedMusic
						&& PlayState.SONG.notes[Std.int(curStep / 16)] != null
						&& !endingSong
						&& !isCameraOnForcedPos)
					{
						moveCameraSection();
						FlxG.camera.snapToTarget();
					}
					videoCutscene = null;
					canPause = true;
					inCutscene = false;
					startAndEnd();
				}
				videoCutscene.finishCallback = onVideoEnd;
				videoCutscene.onSkip = onVideoEnd;
			}
			if (GameOverSubstate.instance != null && isDead)
				GameOverSubstate.instance.add(videoCutscene);
			else
				add(videoCutscene);

			if (playOnLoad)
				videoCutscene.play();
			return videoCutscene;
		}
		#if (LUA_ALLOWED || HSCRIPT_ALLOWED)
		else
			addTextToDebug("Video not found: " + fileName, FlxColor.RED);
		#else
		else
			FlxG.log.error("Video not found: " + fileName);
		#end
		#else
		FlxG.log.warn('Platform not supported!');
		startAndEnd();
		#end
		return null;
	}

	function startAndEnd()
	{
		if (endingSong)
			endSong();
		else
			startCountdown();
	}

	var dialogueCount:Int = 0;

	public var psychDialogue:DialogueBoxPsych;

	// You don't have to add a song, just saying. You can just do "startDialogue(DialogueBoxPsych.parseDialogue(Paths.json(songName + '/dialogue')))" and it should load dialogue.json
	public function startDialogue(dialogueFile:DialogueFile, ?song:String = null):Void
	{
		// TO DO: Make this more flexible, maybe?
		if (psychDialogue != null)
			return;

		if (dialogueFile.dialogue.length > 0)
		{
			inCutscene = true;
			psychDialogue = new DialogueBoxPsych(dialogueFile, song); // TODO
			psychDialogue.scrollFactor.set();
			if (endingSong)
			{
				psychDialogue.finishThing = function()
				{
					psychDialogue = null;
					endSong();
				}
			}
			else
			{
				psychDialogue.finishThing = function()
				{
					psychDialogue = null;
					startCountdown();
				}
			}
			psychDialogue.nextDialogueThing = startNextDialogue;
			psychDialogue.skipDialogueThing = skipDialogue;
			psychDialogue.cameras = [camHUD];
			add(psychDialogue);
		}
		else
		{
			FlxG.log.warn('Your dialogue file is badly formatted!');
			startAndEnd();
		}
	}

	var startTimer:FlxTimer;
	var finishTimer:FlxTimer = null;

	// For being able to mess with the sprites on Lua
	public var countdownReady:FlxSprite;
	public var countdownSet:FlxSprite;
	public var countdownGo:FlxSprite;

	public static var startOnTime:Float = 0;

	function cacheCountdown()
	{
		var introAssets:Map<String, Array<String>> = new Map<String, Array<String>>();
		var introImagesArray:Array<String> = switch (stageUI)
		{
			case "pixel": ['${stageUI}UI/ready-pixel', '${stageUI}UI/set-pixel', '${stageUI}UI/date-pixel'];
			case "normal": ["ready", "set", "go"];
			default: ['${stageUI}UI/ready', '${stageUI}UI/set', '${stageUI}UI/go'];
		}
		introAssets.set(stageUI, introImagesArray);
		var introAlts:Array<String> = introAssets.get(stageUI);
		for (asset in introAlts)
			Paths.image(asset);

		Paths.sound('intro3' + introSoundsSuffix);
		Paths.sound('intro2' + introSoundsSuffix);
		Paths.sound('intro1' + introSoundsSuffix);
		Paths.sound('introGo' + introSoundsSuffix);
	}

	public function startCountdown()
	{
		if (startedCountdown)
		{
			callOnScripts('onStartCountdown');
			return false;
		}

		#if sys
		// [RSlice] CNE 脚本层：onStartCountdown(event) 可取消倒计时（如先播过场）
		if (backend.cne.script.CNEScriptHost.onStartCountdown(this))
			return false;
		#end

		seenCutscene = true;
		inCutscene = false;
		var ret:Dynamic = callOnScripts('onStartCountdown', null, true);
		if (ret != LuaUtils.Function_Stop)
		{
			if (skipCountdown || startOnTime > 0)
				skipArrowStartTween = true;

			canPause = true;
			generateStaticArrows(0);
			generateStaticArrows(1);
			for (i in 0...playerStrums.length)
			{
				setOnScripts('defaultPlayerStrumX' + i, playerStrums.members[i].x);
				setOnScripts('defaultPlayerStrumY' + i, playerStrums.members[i].y);
			}
			for (i in 0...opponentStrums.length)
			{
				setOnScripts('defaultOpponentStrumX' + i, opponentStrums.members[i].x);
				setOnScripts('defaultOpponentStrumY' + i, opponentStrums.members[i].y);
				// if(ClientPrefs.data.middleScroll) opponentStrums.members[i].visible = false;
			}

			startedCountdown = true;
			Conductor.songPosition = -Conductor.crochet * 5 + Conductor.offset;
			setOnScripts('startedCountdown', true);
			callOnScripts('onCountdownStarted');

			var swagCounter:Int = 0;
			if (startOnTime > 0)
			{
				clearNotesBefore(startOnTime);
				setSongTime(startOnTime - 350);
				return true;
			}
			else if (skipCountdown)
			{
				setSongTime(0);
				return true;
			}
			moveCameraSection();

			startTimer = new FlxTimer().start(Conductor.crochet / 1000 / playbackRate, function(tmr:FlxTimer)
			{
				characterBopper(tmr.loopsLeft);

				var introAssets:Map<String, Array<String>> = new Map<String, Array<String>>();
				var introImagesArray:Array<String> = switch (stageUI)
				{
					case "pixel": ['${stageUI}UI/ready-pixel', '${stageUI}UI/set-pixel', '${stageUI}UI/date-pixel'];
					case "normal": ["ready", "set", "go"];
					default: ['${stageUI}UI/ready', '${stageUI}UI/set', '${stageUI}UI/go'];
				}
				introAssets.set(stageUI, introImagesArray);

				var introAlts:Array<String> = introAssets.get(stageUI);
				var antialias:Bool = (ClientPrefs.data.antialiasing && !isPixelStage);
				var tick:Countdown = THREE;

				#if sys
				// [RSlice] CNE 脚本层：onCountdown(event) 可取消该次倒计时表现
				if (backend.cne.script.CNEScriptHost.onCountdown(this, swagCounter))
				{
					swagCounter += 1;
					return;
				}
				#end

				switch (swagCounter)
				{
					case 0:
						FlxG.sound.play(Paths.sound('intro3' + introSoundsSuffix), 0.6);
						tick = THREE;
					case 1:
						countdownReady = createCountdownSprite(introAlts[0], antialias);
						FlxG.sound.play(Paths.sound('intro2' + introSoundsSuffix), 0.6);
						tick = TWO;
					case 2:
						countdownSet = createCountdownSprite(introAlts[1], antialias);
						FlxG.sound.play(Paths.sound('intro1' + introSoundsSuffix), 0.6);
						tick = ONE;
					case 3:
						countdownGo = createCountdownSprite(introAlts[2], antialias);
						FlxG.sound.play(Paths.sound('introGo' + introSoundsSuffix), 0.6);
						tick = GO;
					case 4:
						tick = START;
				}

				if (!skipArrowStartTween)
				{
					notes.forEachAlive(function(note:Note)
					{
						if (ClientPrefs.data.opponentStrums || note.mustPress)
						{
							note.copyAlpha = false;
							note.alpha = note.multAlpha;
							if (ClientPrefs.data.middleScroll && !note.mustPress)
								note.alpha *= 0.35;
						}
					});
				}

				stagesFunc(function(stage:BaseStage) stage.countdownTick(tick, swagCounter));
				callOnLuas('onCountdownTick', [swagCounter]);
				callOnHScript('onCountdownTick', [tick, swagCounter]);

				swagCounter += 1;
			}, 5);
		}
		return true;
	}

	inline private function createCountdownSprite(image:String, antialias:Bool):FlxSprite
	{
		var spr:FlxSprite = new FlxSprite().loadGraphic(Paths.image(image));
		spr.cameras = [camHUD];
		spr.scrollFactor.set();
		spr.updateHitbox();

		if (PlayState.isPixelStage)
			spr.setGraphicSize(Std.int(spr.width * daPixelZoom));

		spr.screenCenter();
		spr.antialiasing = antialias;
		insert(members.indexOf(noteGroup), spr);
		FlxTween.tween(spr, {/*y: spr.y + 100,*/ alpha: 0}, Conductor.crochet / 1000, {
			ease: FlxEase.cubeInOut,
			onComplete: function(twn:FlxTween)
			{
				remove(spr);
				spr.destroy();
			}
		});
		return spr;
	}

	public function addBehindGF(obj:FlxBasic)
	{
		insert(members.indexOf(gfGroup), obj);
	}

	public function addBehindBF(obj:FlxBasic)
	{
		insert(members.indexOf(boyfriendGroup), obj);
	}

	public function addBehindDad(obj:FlxBasic)
	{
		insert(members.indexOf(dadGroup), obj);
	}

	public function clearNotesBefore(time:Float)
	{
		// [RSlice] 原实现在循环里 unspawnNotes.remove() 导致 O(N²), 大谱面时间跳转/练习模式会卡死;
		// 改为一次遍历压缩数组 + 延迟移除活跃音符。
		if (unspawnHead > 0)
		{
			unspawnNotes = unspawnNotes.slice(unspawnHead);
			unspawnHead = 0;
		}
		if (unspawnNotes.length > 0)
		{
			var kept:Array<Note> = [];
			for (daNote in unspawnNotes)
			{
				if (daNote.strumTime - 350 < time)
				{
					daNote.active = false;
					daNote.visible = false;
					daNote.ignoreNote = true;
					daNote.destroy();
				}
				else kept.push(daNote);
			}
			unspawnNotes = kept;
		}

		if (notes.length > 0)
		{
			var toRemove:Array<Note> = null;
			for (i in 0...notes.length)
			{
				var daNote:Note = notes.members[i];
				if (daNote != null && daNote.strumTime - 350 < time)
				{
					daNote.active = false;
					daNote.visible = false;
					daNote.ignoreNote = true;
					if (toRemove == null) toRemove = [];
					toRemove.push(daNote);
				}
			}
			if (toRemove != null)
				for (daNote in toRemove)
					invalidateNote(daNote);
		}
	}

	// fun fact: Dynamic Functions can be overriden by just doing this
	// `updateScore = function(miss:Bool = false) { ... }
	// its like if it was a variable but its just a function!
	// cool right? -Crow
	public dynamic function updateScore(miss:Bool = false, scoreBop:Bool = true)
	{
		if (ClientPrefs.data.vsliceLegacyBar)
			scoreBop = false;
		var ret:Dynamic = callOnScripts('preUpdateScore', [miss], true);
		if (ret == LuaUtils.Function_Stop)
			return;

		updateScoreText();
		if (!miss && !cpuControlled && scoreBop)
			doScoreBop();

		callOnScripts('onUpdateScore', [miss]);
	}

	public dynamic function updateScoreText()
	{
		// [RSlice] botplay 下 FlxText 重建会在 draw 阶段上传文本纹理，高密度谱每秒多次更新易引发 20~100ms 卡顿;
		// Less Bot Lag 开启时节流到 0.5s 刷新一次(内部评级/统计仍按 0.25s 实时计算)
		if (cpuControlled && ClientPrefs.data.lessBotLag)
		{
			var nowStamp:Float = haxe.Timer.stamp();
			if (nowStamp - botScoreTextAt < 0.5)
				return;
			botScoreTextAt = nowStamp;
		}
		if (ClientPrefs.data.scoreBarStyle == 'Custom')
		{
			var fmt:String = ClientPrefs.data.scoreTxtFormat;
			var accStr:String = Std.string(CoolUtil.floorDecimal(ratingPercent * 100, 2));
			scoreTxt.text = fmt
				.replace('{score}', Std.string(songScore))
				.replace('{misses}', Std.string(songMisses))
				.replace('{rank}', ratingName)
				.replace('{accuracy}', accStr)
				.replace('{nps}', Std.string(npsValue))
				.replace('{maxnps}', Std.string(maxNpsValue))
				.replace('{fc}', ratingFC)
				.replace('{combo}', Std.string(combo))
				.replace('{health}', Std.string(Math.round(health / 2 * 100)) + '%');
			return;
		}
		var str:String = (ratingName == 'PHI' || ratingName == 'V') ? ratingName : Language.getPhrase('rating_$ratingName', ratingName);
		if (totalPlayed != 0)
		{
			var percent:Float = CoolUtil.floorDecimal(ratingPercent * 100, 2);
			str += ' (${percent}%) - ' + Language.getPhrase(ratingFC);
		}

		var tempScore:String;
		if (!instakillOnMiss)
			tempScore = Language.getPhrase('score_text', 'Score: {1} | Misses: {2} | Rating: {3}', [songScore, songMisses, str]);
		else
			tempScore = Language.getPhrase('score_text_instakill', 'Score: {1} | Rating: {2}', [songScore, str]);
		scoreTxt.text = tempScore;
	}

	public dynamic function fullComboFunction()
	{
		var sicks:Float = ratingsData[0].hits;
		var goods:Float = ratingsData[1].hits;
		var bads:Float = ratingsData[2].hits;
		var shits:Float = ratingsData[3].hits;

		ratingFC = "";
		if (songMisses == 0)
		{
			if (bads > 0 || shits > 0)
				ratingFC = 'FC';
			else if (goods > 0)
				ratingFC = 'GFC';
			else if (sicks > 0)
				ratingFC = 'SFC';
		}
		else
		{
			if (songMisses < 10)
				ratingFC = 'SDCB';
			else
				ratingFC = 'Clear';
		}
	}

	public function doScoreBop():Void
	{
		if (!ClientPrefs.data.scoreZoom)
			return;

		if (scoreTxtTween != null)
			scoreTxtTween.cancel();

		scoreTxt.scale.x = 1.075;
		scoreTxt.scale.y = 1.075;
		scoreTxtTween = FlxTween.tween(scoreTxt.scale, {x: 1, y: 1}, 0.2, {
			onComplete: function(twn:FlxTween)
			{
				scoreTxtTween = null;
			}
		});
	}

	public function setSongTime(time:Float)
	{
		if (FlxG.sound.music != null)
		{
			FlxG.sound.music.pause();
			vocals.pause();
			opponentVocals.pause();

			FlxG.sound.music.time = time - Conductor.offset;
			#if FLX_PITCH FlxG.sound.music.pitch = playbackRate; #end
			FlxG.sound.music.play();

			if (Conductor.songPosition < vocals.length)
			{
				vocals.time = time - Conductor.offset;
				#if FLX_PITCH vocals.pitch = playbackRate; #end
				vocals.play();
			}
			else
				vocals.pause();

			if (Conductor.songPosition < opponentVocals.length)
			{
				opponentVocals.time = time - Conductor.offset;
				#if FLX_PITCH opponentVocals.pitch = playbackRate; #end
				opponentVocals.play();
			}
			else
				opponentVocals.pause();
		}
		Conductor.songPosition = time;
	}

	public function startNextDialogue()
	{
		@:privateAccess
		dialogueCount = psychDialogue.currentText;
		callOnScripts('onNextDialogue', [dialogueCount]);
		stagesFunc(function(stage:BaseStage) stage.startNextDialogue(dialogueCount));
	}

	public function skipDialogue()
	{
		callOnScripts('onSkipDialogue', [dialogueCount]);
		stagesFunc(function(stage:BaseStage) stage.onSkipDialogue(dialogueCount));
	}

	#if sys
	// [RSlice] CNE 脚本层辅助入口：确保 strum 已生成（CNE 脚本可能跳过倒计时直接 startSong）
	public function cneEnsureStrums():Void
	{
		if (playerStrums == null || playerStrums.length == 0)
		{
			generateStaticArrows(0);
			generateStaticArrows(1);
		}
	}

	// [RSlice] CNE 脚本层辅助入口：立即开始歌曲（跳过倒计时）
	public function cneStartSong():Void
	{
		cneEnsureStrums();
		if (!startedCountdown)
		{
			startedCountdown = true;
			Conductor.songPosition = -Conductor.crochet * 5 + Conductor.offset;
			moveCameraSection();
		}
		startingSong = true;
		startSong();
	}
	#end

	function startSong():Void
	{
		startingSong = false;

		@:privateAccess
		FlxG.sound.playMusic(inst._sound, 1, false);
		#if FLX_PITCH FlxG.sound.music.pitch = playbackRate; #end
		FlxG.sound.music.onComplete = finishSong.bind();
		vocals.play();
		opponentVocals.play();

		setSongTime(Math.max(0, startOnTime - 500) + Conductor.offset);
		startOnTime = 0;

		if (paused)
		{
			// trace('Oopsie doopsie! Paused sound');
			FlxG.sound.music.pause();
			vocals.pause();
			opponentVocals.pause();
		}

		stagesFunc(function(stage:BaseStage) stage.startSong());

		// Song duration in a float, useful for the time left feature
		songLength = FlxG.sound.music.length;
		FlxTween.tween(timeBar, {alpha: 1}, 0.5, {ease: FlxEase.circOut});
		FlxTween.tween(timeTxt, {alpha: 1}, 0.5, {ease: FlxEase.circOut});

		#if DISCORD_ALLOWED
		// Updating Discord Rich Presence (with Time Left)
		if (autoUpdateRPC)
			DiscordClient.changePresence(detailsText, SONG.song + " (" + storyDifficultyText + ")", iconP2.getCharacter(), true, songLength);
		#end
		setOnScripts('songLength', songLength);
		callOnScripts('onSongStart');
	}

	private var noteTypes:Array<String> = [];
	private var eventsPushed:Array<String> = [];
	private var totalColumns:Int = 4;

	private function generateSong():Void
	{
		// FlxG.log.add(ChartParser.parse());
		songSpeed = PlayState.SONG.speed;
		songSpeedType = ClientPrefs.getGameplaySetting('scrolltype');
		switch (songSpeedType)
		{
			case "multiplicative":
				songSpeed = SONG.speed * ClientPrefs.getGameplaySetting('scrollspeed');
			case "constant":
				songSpeed = ClientPrefs.getGameplaySetting('scrollspeed');
		}

		var songData = SONG;
		Conductor.bpm = songData.bpm;

		curSong = songData.song;

		vocals = new FlxSound();
		opponentVocals = new FlxSound();
		try
		{
			if (songData.needsVoices)
			{
				var sng_name = Paths.formatToSongPath(songData.song); // !
				var legacy_path = Paths.getPath('songs/${sng_name}/Voices.ogg');
				var opponent_path = Paths.getPath('songs/${sng_name}/Voices-Opponent.ogg');
				var is_base_legacy_path = legacy_path.startsWith("assets/shared/");
				var is_base_opponent_path = opponent_path.startsWith("assets/shared/");

				var legacyVoices = Paths.voices(songData.song);
				if (legacyVoices == null)
				{
					var playerVocals = Paths.voices(songData.song,
						(boyfriend.vocalsFile == null || boyfriend.vocalsFile.length < 1) ? 'Player' : boyfriend.vocalsFile);
					vocals.loadEmbedded(playerVocals);
				}
				else
					vocals.loadEmbedded(legacyVoices);

				if (legacyVoices == null || (is_base_legacy_path == is_base_opponent_path))
				{
					var oppVocals = Paths.voices(songData.song, (dad.vocalsFile == null || dad.vocalsFile.length < 1) ? 'Opponent' : dad.vocalsFile);
					if (oppVocals != null && oppVocals.length > 0)
						opponentVocals.loadEmbedded(oppVocals);
				}
			}
		}
		catch (e:Dynamic)
		{
		}

		#if FLX_PITCH
		vocals.pitch = playbackRate;
		opponentVocals.pitch = playbackRate;
		#end
		FlxG.sound.list.add(vocals);
		FlxG.sound.list.add(opponentVocals);

		inst = new FlxSound();
		try
		{
			inst.loadEmbedded(Paths.inst(altInstrumentals ?? songData.song));
		}
		catch (e:Dynamic)
		{
		}
		FlxG.sound.list.add(inst);

		notes = new FlxTypedGroup<Note>();
		noteGroup.add(notes);

		try
		{
			var eventsChart:SwagSong = Song.getChart('events', songName);
			if (eventsChart != null)
				for (event in eventsChart.events) // Event Notes
					for (i in 0...event[1].length)
						makeEvent(event, i);
		}
		catch (e:Dynamic)
		{
		}

		var oldNote:Note = null;
		var sectionsData:Array<SwagSection> = PlayState.SONG.notes;
		// [RSlice] Parts 组合谱：簇已由 PartsFastScan/PackedScanner 合并，条目第 5 项为堆叠密度。
		// 这里不能再走幽灵音符去重（否则多 Part 叠加的同刻堆叠簇会被静默丢弃），Total/Hits 按密度加权。
		var isPartsChart:Bool = Reflect.field(songData, 'noteStatsClusters') != null;
		var ghostNotesCaught:Int = 0;
		var daBpm:Float = Conductor.bpm;
		var totalPlayableArrows:Float = 0;
		var sectionRawEntries:Float = 0;
		// [RSlice] 幽灵音符去重改为按时间分桶: 原实现每个音符扫描整个 unspawnNotes(O(N²)),
		// 超大谱面(88 万条记录)加载阶段会卡死数分钟; 同时间/轨道/侧/类型只保留首个。
		var ghostBuckets:Map<Int, Array<Note>> = new Map<Int, Array<Note>>();

		for (section in sectionsData)
		{
			if (section.changeBPM != null && section.changeBPM && section.bpm != null && daBpm != section.bpm)
				daBpm = section.bpm;
			sectionRawEntries += section.sectionNotes.length;

			for (i in 0...section.sectionNotes.length)
			{
				final songNotes:Array<Dynamic> = section.sectionNotes[i];
				var spawnTime:Float = songNotes[0];
				var noteColumn:Int = Std.int(songNotes[1] % totalColumns);
				var holdLength:Float = songNotes[2];
				var noteType:String = songNotes[3];
				var density:Int = 1;
				if (songNotes.length > 4 && songNotes[4] != null)
				{
					var densityVal:Float = songNotes[4];
					if (densityVal > 1) density = Std.int(Math.min(densityVal, 2000000000.0));
				}
				if (Math.isNaN(holdLength))
					holdLength = 0.0;

				var gottaHitNote:Bool = (songNotes[1] < totalColumns);

				if (!isPartsChart && i != 0)
				{
					// CLEAR ANY POSSIBLE GHOST NOTES
					var bucket:Array<Note> = ghostBuckets.get(Math.round(spawnTime * 1000.0));
					if (bucket != null)
					{
						var isGhost:Bool = false;
						for (evilNote in bucket)
						{
							if (noteColumn == evilNote.noteData && gottaHitNote == evilNote.mustPress && evilNote.noteType == noteType)
							{
								isGhost = true;
								break;
							}
						}
						if (isGhost)
						{
							ghostNotesCaught++;
							continue;
						}
					}
				}

				var swagNote:Note = new Note(spawnTime, noteColumn, oldNote);
				#if sys
				// [RSlice] CNE 脚本层：onNoteCreation
				backend.cne.script.CNEScriptHost.onNoteCreation(this, swagNote, gottaHitNote, swagNote.noteData);
				#end
				if (isPartsChart)
				{
					// Parts 谱 Total 口径 = 全部 Part 的堆叠密度之和（含对手侧），与 Raw 一致
					totalPlayableArrows += density;
				}
				else totalPlayableArrows++;
				var isAlt:Bool = section.altAnim && !gottaHitNote;
				swagNote.gfNote = (section.gfSection && gottaHitNote == section.mustHitSection);
				swagNote.animSuffix = isAlt ? "-alt" : "";
				swagNote.mustPress = gottaHitNote;
				swagNote.sustainLength = holdLength;
				swagNote.noteType = noteType;
				swagNote.density = density;

				swagNote.scrollFactor.set();
				unspawnNotes.push(swagNote);
				#if sys
				backend.cne.script.CNEScriptHost.onPostNoteCreation(this, swagNote);
				#end
				if (!isPartsChart)
				{
					var parentKey:Int = Math.round(spawnTime * 1000.0);
					var parentBucket:Array<Note> = ghostBuckets.get(parentKey);
					if (parentBucket == null)
					{
						parentBucket = [];
						ghostBuckets.set(parentKey, parentBucket);
					}
					parentBucket.push(swagNote);
				}

				var curStepCrochet:Float = 60 / daBpm * 1000 / 4.0;
				final roundSus:Int = Math.round(swagNote.sustainLength / curStepCrochet);
				if (roundSus > 0)
				{
					for (susNote in 0...roundSus)
					{
						oldNote = unspawnNotes[Std.int(unspawnNotes.length - 1)];

						var sustainNote:Note = new Note(spawnTime + (curStepCrochet * susNote), noteColumn, oldNote, true);
						#if sys
						backend.cne.script.CNEScriptHost.onNoteCreation(this, sustainNote, gottaHitNote, sustainNote.noteData);
						#end
						sustainNote.animSuffix = swagNote.animSuffix;
						sustainNote.mustPress = swagNote.mustPress;
						sustainNote.gfNote = swagNote.gfNote;
						sustainNote.noteType = swagNote.noteType;
						sustainNote.scrollFactor.set();
						sustainNote.parent = swagNote;
						unspawnNotes.push(sustainNote);
						swagNote.tail.push(sustainNote);
						if (!isPartsChart)
						{
							var susKey:Int = Math.round((spawnTime + (curStepCrochet * susNote)) * 1000.0);
							var susBucket:Array<Note> = ghostBuckets.get(susKey);
							if (susBucket == null)
							{
								susBucket = [];
								ghostBuckets.set(susKey, susBucket);
							}
							susBucket.push(sustainNote);
						}

						sustainNote.correctionOffset = swagNote.height / 2;
						if (!PlayState.isPixelStage)
						{
							if (oldNote.isSustainNote)
							{
								oldNote.scale.y *= Note.SUSTAIN_SIZE / oldNote.frameHeight;
								oldNote.scale.y /= playbackRate;
								oldNote.resizeByRatio(curStepCrochet / Conductor.stepCrochet);
							}

							if (ClientPrefs.data.downScroll)
								sustainNote.correctionOffset = 0;
						}
						else if (oldNote.isSustainNote)
						{
							oldNote.scale.y /= playbackRate;
							oldNote.resizeByRatio(curStepCrochet / Conductor.stepCrochet);
						}

						if (sustainNote.mustPress)
							sustainNote.x += FlxG.width / 2; // general offset
						else if (ClientPrefs.data.middleScroll)
						{
							sustainNote.x += 310;
							if (noteColumn > 1) // Up and Right
								sustainNote.x += FlxG.width / 2 + 25;
						}
					}
				}

				if (swagNote.mustPress)
				{
					swagNote.x += FlxG.width / 2; // general offset
				}
				else if (ClientPrefs.data.middleScroll)
				{
					swagNote.x += 310;
					if (noteColumn > 1) // Up and Right
					{
						swagNote.x += FlxG.width / 2 + 25;
					}
				}
				if (!noteTypes.contains(swagNote.noteType))
					noteTypes.push(swagNote.noteType);

				oldNote = swagNote;
			}
		}
		ghostBuckets = null;
		{
			var rawField:Dynamic = Reflect.field(songData, 'noteStatsRaw');
			chartRawNotes = rawField != null ? cast(rawField, Float) : sectionRawEntries;
			var clField:Dynamic = Reflect.field(songData, 'noteStatsClusters');
			chartClusterCount = clField != null ? Std.int(clField) : 0;
			var ptField:Dynamic = Reflect.field(songData, 'noteStatsParts');
			chartPartCount = ptField != null ? Std.int(ptField) : 0;
			chartTotalNotes = totalPlayableArrows;
		}
		trace('["${SONG.song.toUpperCase()}" CHART INFO]: Ghost Notes Cleared: $ghostNotesCaught');
		for (event in songData.events) // Event Notes
			for (i in 0...event[1].length)
				makeEvent(event, i);

		unspawnNotes.sort(sortByTime);
		generatedMusic = true;
	}

	// called only once per different event (Used for precaching)
	function eventPushed(event:EventNote)
	{
		eventPushedUnique(event);
		if (eventsPushed.contains(event.event))
		{
			return;
		}

		stagesFunc(function(stage:BaseStage) stage.eventPushed(event));
		eventsPushed.push(event.event);
	}

	// called by every event with the same name
	function eventPushedUnique(event:EventNote)
	{
		switch (event.event)
		{
			case "Change Character":
				var charType:Int = 0;
				switch (event.value1.toLowerCase())
				{
					case 'gf' | 'girlfriend' | '1':
						charType = 2;
					case 'dad' | 'opponent' | '0':
						charType = 1;
					default:
						var val1:Int = Std.parseInt(event.value1);
						if (Math.isNaN(val1))
							val1 = 0;
						charType = val1;
				}

				var newCharacter:String = event.value2;
				addCharacterToList(newCharacter, charType);

			case 'Play Sound':
				Paths.sound(event.value1); // Precache sound
		}
		stagesFunc(function(stage:BaseStage) stage.eventPushedUnique(event));
	}

	function eventEarlyTrigger(event:EventNote):Float
	{
		var returnedValue:Null<Float> = callOnScripts('eventEarlyTrigger', [event.event, event.value1, event.value2, event.strumTime], true);
		if(returnedValue != null && Std.isOfType(returnedValue,Float) && returnedValue != 0) //! I hate js
		{
			return returnedValue;
		}

		switch (event.event)
		{
			case 'Kill Henchmen': // Better timing so that the kill sound matches the beat intended
				return 280; // Plays 280ms before the actual position
		}
		return 0;
	}

	public static function sortByTime(Obj1:Dynamic, Obj2:Dynamic):Int
		return FlxSort.byValues(FlxSort.ASCENDING, Obj1.strumTime, Obj2.strumTime);

	function makeEvent(event:Array<Dynamic>, i:Int)
	{
		var subEvent:EventNote = {
			strumTime: event[0] + ClientPrefs.data.noteOffset,
			event: event[1][i][0],
			value1: event[1][i][1],
			value2: event[1][i][2]
		};
		eventNotes.push(subEvent);
		eventPushed(subEvent);
		callOnScripts('onEventPushed', [
			subEvent.event,
			subEvent.value1 != null ? subEvent.value1 : '',
			subEvent.value2 != null ? subEvent.value2 : '',
			subEvent.strumTime
		]);
	}

	public var skipArrowStartTween:Bool = false; // for lua

	private function generateStaticArrows(player:Int):Void
	{
		var strumLineX:Float = ClientPrefs.data.middleScroll ? STRUM_X_MIDDLESCROLL : STRUM_X;
		var strumLineY:Float = ClientPrefs.data.downScroll ? (FlxG.height - 150) : 50;
		var playerStrumLineY = strumLineY;

		#if TOUCH_CONTROLS_ALLOWED
		final isHitboxArrowMode = ClientPrefs.data.extraHints == "ARROWS" && ClientPrefs.data.middleScroll;
		if(isHitboxArrowMode && ClientPrefs.data.downScroll) playerStrumLineY -= 50;
		Note.swagWidth = 160 * (isHitboxArrowMode ? 0.8 : 0.7);
		#else
		final isHitboxArrowMode = false;
		#end

		for (i in 0...4)
		{
		// FlxG.log.add(i);
		var targetAlpha:Float = 1;
		if (player < 1)
		{
			if (!ClientPrefs.data.opponentStrums)
				targetAlpha = 0;
			else if (ClientPrefs.data.middleScroll)
				targetAlpha = 0.35;
		}

		var babyArrow:StrumNote = new StrumNote(strumLineX, player==1 ? playerStrumLineY : strumLineY, i, player);
		#if sys
		// [RSlice] CNE 脚本层：onStrumCreation
		backend.cne.script.CNEScriptHost.onStrumCreation(this, babyArrow, player, i);
		#end
		babyArrow.downScroll = ClientPrefs.data.downScroll;
		if (!isStoryMode && !skipArrowStartTween)
		{
			// babyArrow.y -= 10;
			babyArrow.alpha = 0;
			FlxTween.tween(babyArrow, {/*y: babyArrow.y + 10,*/ alpha: targetAlpha}, 1, {ease: FlxEase.circOut, startDelay: 0.5 + (0.2 * i)});
		}
		else
			babyArrow.alpha = targetAlpha;

		if (player == 1)
		{
			if (isHitboxArrowMode)
			{
				var playerArrowScale = isPixelStage? 1.2*daPixelZoom : 0.8;
				final ARROW_SPREAD = 30;
				babyArrow.scale.set(playerArrowScale,playerArrowScale);
				babyArrow.updateHitbox();
				babyArrow.x -= 25;
				if (i > 1)
					babyArrow.x += ARROW_SPREAD;
				else 
					babyArrow.x -= ARROW_SPREAD;
			}
			else if(!ClientPrefs.data.middleScroll){
				babyArrow.x += (FlxG.width-FlxG.initialWidth)/2;
			}
			playerStrums.add(babyArrow);
		}
		else
		{
			if (ClientPrefs.data.middleScroll)
			{
				babyArrow.x += 310;
				if (i > 1)
				{ // Up and Right
					babyArrow.x = FlxG.width - 310 - 168 - 100;
					if(isHitboxArrowMode)
						babyArrow.x += 40;
					// babyArrow.x += FlxG.width / 2 + 25;
				}
				else if(isHitboxArrowMode)
					babyArrow.x -= 90;
			}
			opponentStrums.add(babyArrow);
		}

		strumLineNotes.add(babyArrow);
		babyArrow.playerPosition();
	}
}

override function openSubState(SubState:FlxSubState)
{
	#if sys
	backend.cne.script.CNEScriptHost.onSubstateOpen(this, SubState);
	#end
	stagesFunc(function(stage:BaseStage) stage.openSubState(SubState));
	if (paused)
	{
		if (FlxG.sound.music != null)
		{
			FlxG.sound.music.pause();
			vocals.pause();
			opponentVocals.pause();
		}
		FlxTimer.globalManager.forEach(function(tmr:FlxTimer) if (!tmr.finished)
			tmr.active = false);
		FlxTween.globalManager.forEach(function(twn:FlxTween) if (!twn.finished)
			twn.active = false);
	}

	super.openSubState(SubState);
}

public var canResync:Bool = true;

override function closeSubState()
{
	super.closeSubState();
	#if sys
	backend.cne.script.CNEScriptHost.onSubstateClose(this, subState);
	#end

	stagesFunc(function(stage:BaseStage) stage.closeSubState());
	if (paused)
	{
		if (FlxG.sound.music != null && !startingSong && canResync)
		{
			resyncVocals();
		}
		FlxTimer.globalManager.forEach(function(tmr:FlxTimer) if (!tmr.finished)
			tmr.active = true);
		FlxTween.globalManager.forEach(function(twn:FlxTween) if (!twn.finished)
			twn.active = true);

		paused = false;
		callOnScripts('onResume');
		resetRPC(startTimer != null && startTimer.finished);
	}
}

#if DISCORD_ALLOWED
override public function onFocus():Void
{
	super.onFocus();
	if (!paused && health > 0)
	{
		resetRPC(Conductor.songPosition > 0.0);
	}
}

override public function onFocusLost():Void
{
	super.onFocusLost();
	if (!paused && health > 0 && autoUpdateRPC)
	{
		DiscordClient.changePresence(detailsPausedText, SONG.song + " (" + storyDifficultyText + ")", iconP2.getCharacter());
	}
}
#end

// Updating Discord Rich Presence.
public var autoUpdateRPC:Bool = true; // performance setting for custom RPC things

function resetRPC(?showTime:Bool = false)
{
	#if DISCORD_ALLOWED
	if (!autoUpdateRPC)
		return;

	if (showTime)
		DiscordClient.changePresence(detailsText, SONG.song
			+ " ("
			+ storyDifficultyText
			+ ")", iconP2.getCharacter(), true,
			songLength
			- Conductor.songPosition
			- ClientPrefs.data.noteOffset);
	else
		DiscordClient.changePresence(detailsText, SONG.song + " (" + storyDifficultyText + ")", iconP2.getCharacter());
	#end
}

function resyncVocals():Void
{
	if (finishTimer != null)
		return;

	trace('resynced vocals at ' + Math.floor(Conductor.songPosition));

	FlxG.sound.music.play();
	#if FLX_PITCH FlxG.sound.music.pitch = playbackRate; #end
	Conductor.songPosition = FlxG.sound.music.time + Conductor.offset;

	var checkVocals = [vocals, opponentVocals];
	for (voc in checkVocals)
	{
		if (FlxG.sound.music.time < vocals.length)
		{
			voc.time = FlxG.sound.music.time;
			#if FLX_PITCH voc.pitch = playbackRate; #end
			voc.play();
		}
		else
			voc.pause();
	}
}

public var paused:Bool = false;
public var canReset:Bool = true;

// [RSlice] 可选分段时间剖析(仅 RSLICE_PROFILE=1 时启用)
private static var profSep:Array<Float> = [0, 0, 0, 0, 0, 0];
private static var profFrames:Int = 0;
private static var profT0:Float = 0;
private static var profWinStart:Float = 0;
private static var profInited:Bool = false;
private inline function profBegin():Void
{
	profT0 = haxe.Timer.stamp();
	if (!profInited)
	{
		profInited = true;
		profWinStart = profT0;
	}
}
private inline function profMark(idx:Int):Void
{
	if (!Main.profileEnabled) return;
	var now:Float = haxe.Timer.stamp();
	profSep[idx] += now - profT0;
	profT0 = now;
}
private function profEnd():Void
{
	#if sys
	profFrames++;
	var now:Float = haxe.Timer.stamp();
	var elapsed:Float = now - profWinStart;
	if (elapsed >= 2.0)
	{
		var n:Float = profFrames;
		Sys.println("PSPROF: fps=" + Math.round(n / elapsed)
			+ " onUpdate=" + (profSep[0] * 1000 / n) + " super=" + (profSep[1] * 1000 / n)
			+ " pre=" + (profSep[2] * 1000 / n) + " spawn=" + (profSep[3] * 1000 / n)
			+ " notes=" + (profSep[4] * 1000 / n) + " post=" + (profSep[5] * 1000 / n)
			+ " notesN=" + notes.length + " unspawn=" + unspawnNotes.length + " pos=" + Conductor.songPosition);
		for (i in 0...6) profSep[i] = 0;
		profFrames = 0;
		profWinStart = now;
	}
	#end
}

var startedCountdown:Bool = false;
var canPause:Bool = true;
var freezeCamera:Bool = false;
var allowDebugKeys:Bool = true;

override public function update(elapsed:Float)
{
	#if sys
	// [RSlice] CNE 脚本层：PlayState 脚本 preUpdate/update + 原始事件 onEvent 时间轴
	backend.cne.script.CNEScriptHost.onPlayStateUpdate(this, elapsed);
	#end
	if (Main.profileEnabled) profBegin();
	if (!inCutscene && !paused && !freezeCamera)
	{
		if (ClientPrefs.data.camSmooth != null && ClientPrefs.data.camSmooth != 'default')
			FlxG.camera.followLerp = ClientPrefs.cameraSmoothLerp(elapsed) * cameraSpeed * playbackRate;
		else
			FlxG.camera.followLerp = 0.04 * cameraSpeed * playbackRate;
		var idleAnim:Bool = (boyfriend.getAnimationName().startsWith('idle')
			|| boyfriend.getAnimationName().startsWith('danceLeft')
			|| boyfriend.getAnimationName().startsWith('danceRight'));
		if (!startingSong && !endingSong && idleAnim)
		{
			boyfriendIdleTime += elapsed;
			if (boyfriendIdleTime >= 0.15)
			{ // Kind of a mercy thing for making the achievement easier to get as it's apparently frustrating to some playerss
				boyfriendIdled = true;
			}
		}
		else
		{
			boyfriendIdleTime = 0;
		}
	}
	else
		FlxG.camera.followLerp = 0;
	callOnScripts('onUpdate', [elapsed]);
	if (Main.profileEnabled) profMark(0);

	super.update(elapsed);
	if (Main.profileEnabled) profMark(1);

	setOnScripts('curDecStep', curDecStep);
	setOnScripts('curDecBeat', curDecBeat);

	if (botplayTxt != null && botplayTxt.visible)
	{
		botplaySine += 180 * elapsed;
		botplayTxt.alpha = ClientPrefs.data.botplayPill ? 1 : (1 - Math.sin((Math.PI * botplaySine) / 180));
	}

	if ((controls.PAUSE #if TOUCH_CONTROLS_ALLOWED || touchPad?.buttonP.justPressed #end#if android || FlxG.android.justReleased.BACK #end)
		&& startedCountdown
		&& canPause)
	{
		var ret:Dynamic = callOnScripts('onPause', null, true);
		if (ret != LuaUtils.Function_Stop)
		{
			openPauseMenu();
		}
	}

	if (!endingSong && !inCutscene && allowDebugKeys)
	{
		if (controls.justPressed('debug_1'))
			openChartEditor();
		else if (controls.justPressed('debug_2'))
			openCharacterEditor();
		#if HSCRIPT_ALLOWED
		if (ClientPrefs.data.scriptingEnabled && ClientPrefs.data.scriptingHotReload && FlxG.keys.justPressed.F5)
			reloadGlobalHScripts();
		#end
	}

	if (healthBar.bounds.max != null && health > healthBar.bounds.max)
		health = healthBar.bounds.max;

	updateIconsScale(elapsed);
	updateIconsPosition();
	if (ClientPrefs.data.iconBopStyle != null && ClientPrefs.data.iconBopStyle != 'default')
	{
		backend.IconBop.update(iconP1, iconP2, elapsed, playbackRate, healthBar.y - 75);
		iconP1.x = healthBar.barCenter + (150 * iconP1.scale.x - 150) / 2 - 26;
		iconP2.x = healthBar.barCenter - (150 * iconP2.scale.x) / 2 - 52;
	}

	if (ClientPrefs.data.gcBreathing && startedCountdown && !paused && !endingSong)
	{
		gcBreathTimer += elapsed;
		if (gcBreathTimer >= 20)
		{
			gcBreathTimer = 0;
			#if cpp
			try { cpp.vm.Gc.run(true); } catch (e:Dynamic) {}
			#end
		}
	}
	updateMeteoricHudExtras(elapsed);

	if (startedCountdown && !paused)
	{
		Conductor.songPosition += elapsed * 1000 * playbackRate;
		if (FlxG.sound.music != null && Conductor.songPosition >= Conductor.offset)
		{
			// [RSlice] 音频同步: 每帧只取一次原生音频时间, 减少跨 native 调用
			final musicTime:Float = FlxG.sound.music.time + Conductor.offset;
			Conductor.songPosition = FlxMath.lerp(musicTime, Conductor.songPosition, Math.exp(-elapsed * 5));
			var timeDiff:Float = Math.abs(musicTime - Conductor.songPosition);
			if (timeDiff > 1000 * playbackRate)
				Conductor.songPosition = Conductor.songPosition + 1000 * FlxMath.signOf(timeDiff);
		}
	}

	if (startingSong)
	{
		if (startedCountdown && Conductor.songPosition >= Conductor.offset)
			startSong();
		else if (!startedCountdown)
			Conductor.songPosition = -Conductor.crochet * 5 + Conductor.offset;
	}
	else if (!paused && updateTime)
	{
		var curTime:Float = Math.max(0, Conductor.songPosition - ClientPrefs.data.noteOffset);
		songPercent = (curTime / songLength);

		var songCalc:Float = (songLength - curTime);
		if (ClientPrefs.data.timeBarType == 'Time Elapsed')
			songCalc = curTime;

		var secondsTotal:Int = Math.floor(songCalc / 1000);
		if (secondsTotal < 0)
			secondsTotal = 0;

		// [RSlice] 时间文本只在秒数变化时重排文本(FlxText.text 赋值会触发 OpenFL 文本纹理重建)
		if (secondsTotal != lastTimeDisplayed)
		{
			lastTimeDisplayed = secondsTotal;
			if (ClientPrefs.data.timeBarType != 'Song Name')
				timeTxt.text = FlxStringUtil.formatTime(secondsTotal, false);
		}
	}

	if (camZooming)
	{
		FlxG.camera.zoom = FlxMath.lerp(defaultCamZoom, FlxG.camera.zoom, Math.exp(-elapsed * 3.125 * camZoomingDecay * playbackRate));
		camHUD.zoom = FlxMath.lerp(1, camHUD.zoom, Math.exp(-elapsed * 3.125 * camZoomingDecay * playbackRate));
	}

	FlxG.watch.addQuick("secShit", curSection);
	FlxG.watch.addQuick("beatShit", curBeat);
	FlxG.watch.addQuick("stepShit", curStep);

	// RESET = Quick Game Over Screen
	if (!ClientPrefs.data.noReset && controls.RESET && canReset && !inCutscene && startedCountdown && !endingSong)
	{
		health = 0;
		trace("RESET = True");
	}
	doDeathCheck();
	if (Main.profileEnabled) profMark(2);

	if (unspawnHead < unspawnNotes.length)
	{
		// [RSlice] 出生窗口收紧到屏幕可见范围: 原逻辑固定提前 spawnTime(2000ms) 实例化音符,
		// 密集谱面会在场上堆积上万颗常驻音符; 现在只提前"进入屏幕所需时间"进场(spawnTime 作为上限)。
		var leadTime:Float = spawnTime;
		if (songSpeed > 0.01)
		{
			var visibleLead:Float = (FlxG.height + 350) / (0.45 * songSpeed);
			if (visibleLead < leadTime) leadTime = visibleLead;
		}
		var time:Float = leadTime * playbackRate;
		if (songSpeed < 1)
			time /= songSpeed;
		if (unspawnNotes[unspawnHead].multSpeed < 1)
			time /= unspawnNotes[unspawnHead].multSpeed;

		while (unspawnHead < unspawnNotes.length && unspawnNotes[unspawnHead].strumTime - Conductor.songPosition < time)
		{
			var dunceNote:Note = unspawnNotes[unspawnHead];
			unspawnHead++;
			if (ClientPrefs.data.limitNotes > 0 && notes.length >= ClientPrefs.data.limitNotes && !dunceNote.isSustainNote)
			{
				dunceNote.destroy();
				continue;
			}
			notes.insert(0, dunceNote);
			dunceNote.spawned = true;

			if (ClientPrefs.data.spawnNoteEvent)
			{
				callOnLuas('onSpawnNote', [
					0,
					dunceNote.noteData,
					dunceNote.noteType,
					dunceNote.isSustainNote,
					dunceNote.strumTime
				]);
				callOnHScript('onSpawnNote', [dunceNote]);
			}
		}
		// 游标前进一段后压缩数组, 避免前缀无限增长。
		if (unspawnHead >= 256 || (unspawnHead >= 32 && unspawnHead * 2 >= unspawnNotes.length))
		{
			unspawnNotes = unspawnNotes.slice(unspawnHead);
			unspawnHead = 0;
		}
	}

	if (Main.profileEnabled) profMark(3);
	if (generatedMusic)
	{
		if (!inCutscene)
		{
			if (!cpuControlled)
				keysCheck();
			else
				playerDance();

			if (notes.length > 0)
			{
				if (startedCountdown)
				{
					var fakeCrochet:Float = (60 / SONG.bpm) * 1000;
					// [RSlice] bot 命中提前量: 在真实判定窗口内小幅提前命中，吸收偶发系统卡顿(20~60ms)造成的延迟偏差;
					// 判定公式/noteDiff 仍是真实值，不伪造任何偏差。
					var botHalfFrame:Float = 0;
					var botOffset:Float = 0;
					if (cpuControlled)
					{
						var frameSongMs:Float = elapsed * 1000 * playbackRate;
						if (frameSongMs > 0.001 && frameSongMs < 50)
							botFrameEst = frameSongMs;
						var keJudge:Bool = ClientPrefs.data.noteJudgment == 'KE';
						var judgeWindow:Float = keJudge ? 45 * (Conductor.safeZoneOffset / 166) : ratingsData[0].hitWindow;
						if (judgeWindow <= 0)
							judgeWindow = 45;
						var marvelOn:Bool = ClientPrefs.data.marvelousJudgement;
						var baseLeadMs:Float = marvelOn ? Math.max(0, judgeWindow * 0.5 - 7) : judgeWindow * 0.55;
						var maxEarlyMs:Float = marvelOn ? Math.max(0, judgeWindow * 0.5 - 2.5) : judgeWindow - 6;
						var halfFrameCap:Float = Math.max(0, maxEarlyMs - baseLeadMs);
						botHalfFrame = Math.min(botFrameEst * 0.5, halfFrameCap) + baseLeadMs;
						botHalfFrame *= keJudge ? 1 : playbackRate;
						botOffset = keJudge ? 0 : ClientPrefs.data.ratingOffset;
					}
					notes.forEachAlive(function(daNote:Note)
					{
						var strumGroup:FlxTypedGroup<StrumNote> = playerStrums;
						if (!daNote.mustPress)
							strumGroup = opponentStrums;

						var strum:StrumNote = strumGroup.members[daNote.noteData];
						daNote.followStrumNote(strum, fakeCrochet, songSpeed / playbackRate);

						if (daNote.mustPress)
						{
							// [RSlice] bot 在离目标时间最近的一帧命中（不再依赖 canBeHit 窗口以免漏音符）
							if (cpuControlled
								&& !daNote.blockHit
								&& !daNote.wasGoodHit
								&& (daNote.isSustainNote || daNote.strumTime + botOffset <= Conductor.songPosition + botHalfFrame))
							{
								if (ClientPrefs.data.botMode == 'destroy')
								{
									if (!daNote.isSustainNote) botDestroyedNotes++;
									if (ClientPrefs.data.botLightStrum)
										strumPlayAnim(false, Std.int(Math.abs(daNote.noteData)), Conductor.stepCrochet * 1.25 / 1000 / playbackRate);
									daNote.wasGoodHit = true;
									invalidateNote(daNote);
								}
								else
									goodNoteHit(daNote);
							}
						}
						else if (daNote.wasGoodHit && !daNote.hitByOpponent && !daNote.ignoreNote)
							opponentNoteHit(daNote);

						if (daNote.isSustainNote && strum.sustainReduce)
							daNote.clipToStrumNote(strum);

						// Kill extremely late notes and cause misses
						if (Conductor.songPosition - daNote.strumTime > noteKillOffset)
						{
							// [RSlice] botplay 下同样统计真实 Miss（未被命中而被销毁的玩家侧音符）
							if (daNote.mustPress && !daNote.ignoreNote && !endingSong && (daNote.tooLate || !daNote.wasGoodHit))
								noteMiss(daNote);

							daNote.active = daNote.visible = false;
							invalidateNote(daNote);
						}
					});
				}
				else
				{
					notes.forEachAlive(function(daNote:Note)
					{
						daNote.canBeHit = false;
						daNote.wasGoodHit = false;
					});
				}
			}
		}
		checkEventNote();
	}
	if (Main.profileEnabled) profMark(4);

	#if debug
	if (!endingSong && !startingSong)
	{
		if (FlxG.keys.justPressed.ONE)
		{
			KillNotes();
			FlxG.sound.music.onComplete();
		}
		if (FlxG.keys.justPressed.TWO)
		{ // Go 10 seconds into the future :O
			setSongTime(Conductor.songPosition + 10000);
			clearNotesBefore(Conductor.songPosition);
		}
	}
	#end

	setOnScripts('botPlay', cpuControlled);
	callOnScripts('onUpdatePost', [elapsed]);
	#if sys
	backend.cne.script.CNEScriptHost.onPlayStatePostUpdate(this, elapsed);
	#end
	if (Main.profileEnabled)
	{
		profMark(5);
		profEnd();
	}

	#if debug
	if (FlxG.keys.justPressed.F1)
	{
		KillNotes();
		endSong();
	}
	#end
}

// Health icon updaters
public dynamic function updateIconsScale(elapsed:Float)
{
	var mult:Float = FlxMath.lerp(1, iconP1.scale.x, Math.exp(-elapsed * 9 * playbackRate));
	iconP1.scale.set(mult, mult);
	iconP1.updateHitbox();

	var mult:Float = FlxMath.lerp(1, iconP2.scale.x, Math.exp(-elapsed * 9 * playbackRate));
	iconP2.scale.set(mult, mult);
	iconP2.updateHitbox();
}

public dynamic function updateIconsPosition()
{
	var iconOffset:Int = 26;
	iconP1.x = healthBar.barCenter + (150 * iconP1.scale.x - 150) / 2 - iconOffset;
	iconP2.x = healthBar.barCenter - (150 * iconP2.scale.x) / 2 - iconOffset * 2;
}

var iconsAnimations:Bool = true;

function set_health(value:Float):Float // You can alter how icon animations work here
{
	value = FlxMath.roundDecimal(value, 5); // Fix Float imprecision
	if (!iconsAnimations || healthBar == null || !healthBar.enabled || healthBar.valueFunction == null)
	{
		health = value;
		return health;
	}

	// update health bar
	health = value;
	var newPercent:Null<Float> = FlxMath.remapToRange(FlxMath.bound(healthBar.valueFunction(), healthBar.bounds.min, healthBar.bounds.max),
		healthBar.bounds.min, healthBar.bounds.max, 0, 100);
	healthBar.percent = (newPercent != null ? newPercent : 0);

	if(iconP1?.animation?.curAnim?.curFrame != null)
		iconP1.animation.curAnim.curFrame = (healthBar.percent < 20) ? 1 : 0; // If health is under 20%, change player icon to frame 1 (losing icon), otherwise, frame 0 (normal)
	if(iconP2?.animation?.curAnim?.curFrame != null)
		iconP2.animation.curAnim.curFrame = (healthBar.percent > 80) ? 1 : 0; // If health is over 80%, change opponent icon to frame 1 (losing icon), otherwise, frame 0 (normal)
	return health;
}

function openPauseMenu()
{
	#if sys
	if (backend.cne.script.CNEScriptHost.onGamePause(this)) return;
	#end
	FlxG.camera.followLerp = 0;
	persistentUpdate = false;
	persistentDraw = true;
	paused = true;

	if (FlxG.sound.music != null)
	{
		FlxG.sound.music.pause();
		vocals.pause();
		opponentVocals.pause();
	}
	if (!cpuControlled)
	{
		for (note in playerStrums)
			if (note.animation.curAnim != null && note.animation.curAnim.name != 'static')
			{
				note.playAnim('static');
				note.resetAnim = 0;
			}
	}
	openSubState(new PauseSubState());

	#if DISCORD_ALLOWED
	if (autoUpdateRPC)
		DiscordClient.changePresence(detailsPausedText, SONG.song + " (" + storyDifficultyText + ")", iconP2.getCharacter());
	#end
}

public function openChartEditor()
{
	canResync = false;
	FlxG.camera.followLerp = 0;
	persistentUpdate = false;
	paused = true;

	if (FlxG.sound.music != null)
		FlxG.sound.music.stop();
	if (vocals != null)
		vocals.pause();
	if (opponentVocals != null)
		opponentVocals.pause();

	#if DISCORD_ALLOWED
	DiscordClient.changePresence("Chart Editor", null, null, true);
	DiscordClient.resetClientID();
	#end

	MusicBeatState.switchState(new ChartingState(!chartingMode));
	chartingMode = true;
}

function openCharacterEditor()
{
	canResync = false;
	FlxG.camera.followLerp = 0;
	persistentUpdate = false;
	paused = true;

	if (FlxG.sound.music != null)
		FlxG.sound.music.stop();
	if (vocals != null)
		vocals.pause();
	if (opponentVocals != null)
		opponentVocals.pause();

	#if DISCORD_ALLOWED DiscordClient.resetClientID(); #end
	MusicBeatState.switchState(new CharacterEditorState(SONG.player2));
}

public var isDead:Bool = false; // Don't mess with this on Lua!!!
public var gameOverTimer:FlxTimer;

function doDeathCheck(?skipHealthCheck:Bool = false)
{
	if (((skipHealthCheck && instakillOnMiss) || health <= 0) && !practiceMode && !isDead && gameOverTimer == null)
	{
		var ret:Dynamic = callOnScripts('onGameOver', null, true);
		if (ret != LuaUtils.Function_Stop)
		{
			FlxG.animationTimeScale = 1;
			boyfriend.stunned = true;
			deathCounter++;

			paused = true;
			canResync = false;
			canPause = false;
			#if VIDEOS_ALLOWED
			if (videoCutscene != null)
			{
				videoCutscene.destroy();
				videoCutscene = null;
			}
			#end

			persistentUpdate = false;
			persistentDraw = false;
			FlxTimer.globalManager.clear();
			FlxTween.globalManager.clear();
			FlxG.camera.filters = [];

			if (GameOverSubstate.deathDelay > 0)
			{
				gameOverTimer = new FlxTimer().start(GameOverSubstate.deathDelay, function(_)
				{
					vocals.stop();
					opponentVocals.stop();
					FlxG.sound.music.stop();
					openSubState(new GameOverSubstate(boyfriend));
					gameOverTimer = null;
				});
			}
			else
			{
				vocals.stop();
				opponentVocals.stop();
				FlxG.sound.music.stop();
				openSubState(new GameOverSubstate(boyfriend));
			}

			// MusicBeatState.switchState(new GameOverState(boyfriend.getScreenPosition().x, boyfriend.getScreenPosition().y));

			#if DISCORD_ALLOWED
			// Game Over doesn't get his its variable because it's only used here
			if (autoUpdateRPC)
				DiscordClient.changePresence("Game Over - " + detailsText, SONG.song + " (" + storyDifficultyText + ")", iconP2.getCharacter());
			#end
			isDead = true;
			return true;
		}
	}
	return false;
}

public function checkEventNote()
{
	while (eventNotes.length > 0)
	{
		var leStrumTime:Float = eventNotes[0].strumTime;
		if (Conductor.songPosition < leStrumTime)
		{
			return;
		}

		var value1:String = '';
		if (eventNotes[0].value1 != null)
			value1 = eventNotes[0].value1;

		var value2:String = '';
		if (eventNotes[0].value2 != null)
			value2 = eventNotes[0].value2;

		triggerEvent(eventNotes[0].event, value1, value2, leStrumTime);
		eventNotes.shift();
	}
}

public function triggerEvent(eventName:String, value1:String, value2:String, strumTime:Float)
{
	var flValue1:Null<Float> = Std.parseFloat(value1);
	var flValue2:Null<Float> = Std.parseFloat(value2);
	if (Math.isNaN(flValue1))
		flValue1 = null;
	if (Math.isNaN(flValue2))
		flValue2 = null;

	switch (eventName)
	{
		case 'Hey!':
			var value:Int = 2;
			switch (value1.toLowerCase().trim())
			{
				case 'bf' | 'boyfriend' | '0':
					value = 0;
				case 'gf' | 'girlfriend' | '1':
					value = 1;
			}

			if (flValue2 == null || flValue2 <= 0)
				flValue2 = 0.6;

			if (value != 0)
			{
				if (dad.curCharacter.startsWith('gf'))
				{ // Tutorial GF is actually Dad! The GF is an imposter!! ding ding ding ding ding ding ding, dindinding, end my suffering
					dad.playAnim('cheer', true);
					dad.specialAnim = true;
					dad.heyTimer = flValue2;
				}
				else if (gf != null)
				{
					gf.playAnim('cheer', true);
					gf.specialAnim = true;
					gf.heyTimer = flValue2;
				}
			}
			if (value != 1)
			{
				boyfriend.playAnim('hey', true);
				boyfriend.specialAnim = true;
				boyfriend.heyTimer = flValue2;
			}

		case 'Set GF Speed':
			if (flValue1 == null || flValue1 < 1)
				flValue1 = 1;
			gfSpeed = Math.round(flValue1);

		case 'Add Camera Zoom':
			if (ClientPrefs.data.camZooms && FlxG.camera.zoom < 1.35)
			{
				if (flValue1 == null)
					flValue1 = 0.015;
				if (flValue2 == null)
					flValue2 = 0.03;

				FlxG.camera.zoom += flValue1;
				camHUD.zoom += flValue2;
			}

		case 'Play Animation':
			// trace('Anim to play: ' + value1);
			var char:Character = dad;
			switch (value2.toLowerCase().trim())
			{
				case 'bf' | 'boyfriend':
					char = boyfriend;
				case 'gf' | 'girlfriend':
					char = gf;
				default:
					if (flValue2 == null)
						flValue2 = 0;
					switch (Math.round(flValue2))
					{
						case 1: char = boyfriend;
						case 2: char = gf;
					}
			}

			if (char != null)
			{
				char.playAnim(value1, true);
				char.specialAnim = true;
			}

		case 'Camera Follow Pos':
			if (camFollow != null)
			{
				isCameraOnForcedPos = false;
				if (flValue1 != null || flValue2 != null)
				{
					isCameraOnForcedPos = true;
					if (flValue1 == null)
						flValue1 = 0;
					if (flValue2 == null)
						flValue2 = 0;
					camFollow.x = flValue1;
					camFollow.y = flValue2;
				}
			}

		case 'Alt Idle Animation':
			var char:Character = dad;
			switch (value1.toLowerCase().trim())
			{
				case 'gf' | 'girlfriend':
					char = gf;
				case 'boyfriend' | 'bf':
					char = boyfriend;
				default:
					var val:Int = Std.parseInt(value1);
					if (Math.isNaN(val))
						val = 0;

					switch (val)
					{
						case 1: char = boyfriend;
						case 2: char = gf;
					}
			}

			if (char != null)
			{
				char.idleSuffix = value2;
				char.recalculateDanceIdle();
			}

		case 'Screen Shake':
			var valuesArray:Array<String> = [value1, value2];
			var targetsArray:Array<FlxCamera> = [camGame, camHUD];
			for (i in 0...targetsArray.length)
			{
				var split:Array<String> = valuesArray[i].split(',');
				var duration:Float = 0;
				var intensity:Float = 0;
				if (split[0] != null)
					duration = Std.parseFloat(split[0].trim());
				if (split[1] != null)
					intensity = Std.parseFloat(split[1].trim());
				if (Math.isNaN(duration))
					duration = 0;
				if (Math.isNaN(intensity))
					intensity = 0;

				if (duration > 0 && intensity != 0)
				{
					targetsArray[i].shake(intensity, duration);
				}
			}

		case 'Change Character':
			var charType:Int = 0;
			switch (value1.toLowerCase().trim())
			{
				case 'gf' | 'girlfriend':
					charType = 2;
				case 'dad' | 'opponent':
					charType = 1;
				default:
					charType = Std.parseInt(value1);
					if (Math.isNaN(charType)) charType = 0;
			}

			switch (charType)
			{
				case 0:
					if (boyfriend.curCharacter != value2)
					{
						if (!boyfriendMap.exists(value2))
						{
							addCharacterToList(value2, charType);
						}

						var lastAlpha:Float = boyfriend.alpha;
						boyfriend.shader = null; // ? remove the shader
						boyfriend.alpha = 0.00001;
						boyfriend = boyfriendMap.get(value2);
						boyfriend.alpha = lastAlpha;
						iconP1.changeIcon(boyfriend.healthIcon);
					}
					setOnScripts('boyfriendName', boyfriend.curCharacter);

				case 1:
					if (dad.curCharacter != value2)
					{
						if (!dadMap.exists(value2))
						{
							addCharacterToList(value2, charType);
						}

						var wasGf:Bool = dad.curCharacter.startsWith('gf-') || dad.curCharacter == 'gf';
						var lastAlpha:Float = dad.alpha;
						dad.shader = null; // ? remove the shader
						dad.alpha = 0.00001;
						dad = dadMap.get(value2);
						if (!dad.curCharacter.startsWith('gf-') && dad.curCharacter != 'gf')
						{
							if (wasGf && gf != null)
							{
								gf.visible = true;
							}
						}
						else if (gf != null)
						{
							gf.visible = false;
						}
						dad.alpha = lastAlpha;
						iconP2.changeIcon(dad.healthIcon);
					}
					setOnScripts('dadName', dad.curCharacter);

				case 2:
					if (gf != null)
					{
						if (gf.curCharacter != value2)
						{
							if (!gfMap.exists(value2))
							{
								addCharacterToList(value2, charType);
							}

							var lastAlpha:Float = gf.alpha;
							gf.shader = null; // ? remove the shader
							gf.alpha = 0.00001;
							gf = gfMap.get(value2);
							gf.alpha = lastAlpha;
						}
						setOnScripts('gfName', gf.curCharacter);
					}
			}
			reloadHealthBarColors();

		case 'Change Scroll Speed':
			if (songSpeedType != "constant")
			{
				if (flValue1 == null)
					flValue1 = 1;
				if (flValue2 == null)
					flValue2 = 0;

				var newValue:Float = SONG.speed * ClientPrefs.getGameplaySetting('scrollspeed') * flValue1;
				if (flValue2 <= 0)
					songSpeed = newValue;
				else
					songSpeedTween = FlxTween.tween(this, {songSpeed: newValue}, flValue2 / playbackRate, {
						ease: FlxEase.linear,
						onComplete: function(twn:FlxTween)
						{
							songSpeedTween = null;
						}
					});
			}

		case 'Set Property':
			try
			{
				var trueValue:Dynamic = value2.trim();
				if (trueValue == 'true' || trueValue == 'false')
					trueValue = trueValue == 'true';
				else if (flValue2 != null)
					trueValue = flValue2;
				else
					trueValue = value2;

				var split:Array<String> = value1.split('.');
				if (split.length > 1)
				{
					LuaUtils.setVarInArray(LuaUtils.getPropertyLoop(split), split[split.length - 1], trueValue);
				}
				else
				{
					LuaUtils.setVarInArray(this, value1, trueValue);
				}
			}
			catch (e:Dynamic)
			{
				var errorMsg = "";
				if (e.message != null)
				{
					var len:Int = e.message.indexOf('\n') + 1;
					if (len <= 0)
						len = e.message.length;
					errorMsg = e.message.substr(0, len);
				}
				#if (LUA_ALLOWED || HSCRIPT_ALLOWED)
				addTextToDebug('ERROR ("Set Property" Event) - ' + errorMsg, FlxColor.RED);
				#else
				FlxG.log.warn('ERROR ("Set Property" Event) - ' + errorMsg);
				#end
			}

		case 'Play Sound':
			if (flValue2 == null)
				flValue2 = 1;
			FlxG.sound.play(Paths.sound(value1), flValue2);
	}

	stagesFunc(function(stage:BaseStage) stage.eventCalled(eventName, value1, value2, flValue1, flValue2, strumTime));
	callOnScripts('onEvent', [eventName, value1, value2, strumTime]);
}

public function moveCameraSection(?sec:Null<Int>):Void
{
	if (sec == null)
		sec = curSection;
	if (sec < 0)
		sec = 0;

	if (SONG.notes[sec] == null)
		return;

	if (gf != null && SONG.notes[sec].gfSection)
	{
		moveCameraToGirlfriend();
		callOnScripts('onMoveCamera', ['gf']);
		return;
	}

	var isDad:Bool = (SONG.notes[sec].mustHitSection != true);
	moveCamera(isDad);
	if (isDad)
		callOnScripts('onMoveCamera', ['dad']);
	else
		callOnScripts('onMoveCamera', ['boyfriend']);
}

public function moveCameraToGirlfriend()
{
	camFollow.setPosition(gf.getMidpoint().x, gf.getMidpoint().y);
	camFollow.x += gf.cameraPosition[0] + girlfriendCameraOffset[0];
	camFollow.y += gf.cameraPosition[1] + girlfriendCameraOffset[1];
	tweenCamIn();
}

var cameraTwn:FlxTween;

public function moveCamera(isDad:Bool)
{
	if (isDad)
	{
		if (dad == null)
			return;
		camFollow.setPosition(dad.getMidpoint().x + 150, dad.getMidpoint().y - 100);
		camFollow.x += dad.cameraPosition[0] + opponentCameraOffset[0];
		camFollow.y += dad.cameraPosition[1] + opponentCameraOffset[1];
		tweenCamIn();
	}
	else
	{
		if (boyfriend == null)
			return;
		camFollow.setPosition(boyfriend.getMidpoint().x - 100, boyfriend.getMidpoint().y - 100);
		camFollow.x -= boyfriend.cameraPosition[0] - boyfriendCameraOffset[0];
		camFollow.y += boyfriend.cameraPosition[1] + boyfriendCameraOffset[1];

		if (songName == 'tutorial' && cameraTwn == null && FlxG.camera.zoom != 1)
		{
			cameraTwn = FlxTween.tween(FlxG.camera, {zoom: 1}, (Conductor.stepCrochet * 4 / 1000), {
				ease: FlxEase.elasticInOut,
				onComplete: function(twn:FlxTween)
				{
					cameraTwn = null;
				}
			});
		}
	}
}

public function tweenCamIn()
{
	if (songName == 'tutorial' && cameraTwn == null && FlxG.camera.zoom != 1.3)
	{
		cameraTwn = FlxTween.tween(FlxG.camera, {zoom: 1.3}, (Conductor.stepCrochet * 4 / 1000), {
			ease: FlxEase.elasticInOut,
			onComplete: function(twn:FlxTween)
			{
				cameraTwn = null;
			}
		});
	}
}

public function finishSong(?ignoreNoteOffset:Bool = false):Void
{
	updateTime = false;
	FlxG.sound.music.volume = 0;

	vocals.volume = 0;
	vocals.pause();
	opponentVocals.volume = 0;
	opponentVocals.pause();

	if (ClientPrefs.data.noteOffset <= 0 || ignoreNoteOffset)
	{
		endCallback();
	}
	else
	{
		finishTimer = new FlxTimer().start(ClientPrefs.data.noteOffset / 1000, function(tmr:FlxTimer)
		{
			endCallback();
		});
	}
}

public var transitioning = false;

public function endSong()
{
	#if sys
	// [RSlice] CNE 脚本层：onSongEnd(event) 可取消结算（如播放结尾过场）
	if (backend.cne.script.CNEScriptHost.onSongEnd(this)) return false;
	#end
	#if TOUCH_CONTROLS_ALLOWED
	hitbox.visible = #if !android touchPad.visible = #end false;
	#end
	// Should kill you if you tried to cheat
	if (!startingSong)
	{
		notes.forEachAlive(function(daNote:Note)
		{
			if (daNote.strumTime < songLength - Conductor.safeZoneOffset)
				health -= 0.05 * healthLoss;
		});
		for (i in unspawnHead...unspawnNotes.length)
		{
			var daNote:Note = unspawnNotes[i];
			if (daNote != null && daNote.strumTime < songLength - Conductor.safeZoneOffset)
				health -= 0.05 * healthLoss;
		}

		if (doDeathCheck())
		{
			return false;
		}
	}

	timeBar.visible = false;
	timeTxt.visible = false;
	canPause = false;
	endingSong = true;
	camZooming = false;
	inCutscene = false;
	updateTime = false;

	deathCounter = 0;
	seenCutscene = false;

	#if ACHIEVEMENTS_ALLOWED
	var weekNoMiss:String = WeekData.getWeekFileName() + '_nomiss';
	checkForAchievement([weekNoMiss, 'ur_bad', 'ur_good', 'hype', 'two_keys', 'toastie', 'debugger']);
	#end

	var ret:Dynamic = callOnScripts('onEndSong', null, true);
	var accPts = ratingPercent * totalPlayed;
	if (ret != LuaUtils.Function_Stop && !transitioning)
	{
		var tempActiveTallises = {
			score: songScore,
			accPoints: accPts,

			sick: ratingsData[0].hits,
			good: ratingsData[1].hits,
			bad: ratingsData[2].hits,
			shit: ratingsData[3].hits,
			missed: songMisses,
			combo: combo,
			maxCombo: maxCombo,
			totalNotesHit: totalPlayed,
			totalNotes: 69,
		};

		playbackRate = 1;

		if (chartingMode)
		{
			openChartEditor();
			return false;
		}

		if (isStoryMode)
		{
			campaignScore += songScore;
			campaignMisses += songMisses;
			campaignSaveData = FunkinTools.combineTallies(campaignSaveData, tempActiveTallises);

			storyPlaylist.remove(storyPlaylist[0]);

			#if !switch
			// !! We have to save the score for current song BEFORE loading the next one
			if (!ClientPrefs.getGameplaySetting('practice') && !ClientPrefs.getGameplaySetting('botplay'))
			{
				var percent:Float = ratingPercent;
				if (Math.isNaN(percent))
					percent = 0;
				Highscore.saveScore(SONG.song, songScore, storyDifficulty, percent, songMisses == 0);
			}
			#end

			if (storyPlaylist.length <= 0)
			{
				var prevScore = Highscore.getWeekScore(WeekData.weeksList[storyWeek], storyDifficulty);
				var wasFC = Highscore.getWeekFC(WeekData.weeksList[storyWeek], storyDifficulty);
				var prevAcc = Highscore.getWeekAccuracy(WeekData.weeksList[storyWeek], storyDifficulty);

				var prevRank = Scoring.calculateRankFromData(prevScore, prevAcc, wasFC);
				// FlxG.sound.playMusic(Paths.music('freakyMenu'));
				#if DISCORD_ALLOWED DiscordClient.resetClientID(); #end

				canResync = false;

				// if ()
				if (!ClientPrefs.getGameplaySetting('practice') && !ClientPrefs.getGameplaySetting('botplay'))
				{
					StoryMenuState.weekCompleted.set(WeekData.weeksList[storyWeek], true);

					var weekAccuracy = FlxMath.bound(campaignSaveData.accPoints / campaignSaveData.totalNotesHit, 0, 1);
					var comboBreakCount = campaignSaveData.missed+campaignSaveData.bad+campaignSaveData.shit;
					Highscore.saveWeekScore(WeekData.getWeekFileName(), campaignScore, storyDifficulty, weekAccuracy, comboBreakCount == 0);

					FlxG.save.data.weekCompleted = StoryMenuState.weekCompleted;
					FlxG.save.flush();
				}
				zoomIntoResultsScreen(prevScore < campaignSaveData.score, campaignSaveData, prevRank);
				campaignSaveData = FunkinTools.newTali();

				changedDifficulty = false;
			}
			else
			{
				var difficulty:String = Difficulty.getFilePath();

				trace('LOADING NEXT SONG');
				trace(Paths.formatToSongPath(PlayState.storyPlaylist[0]) + difficulty);

				FlxTransitionableState.skipNextTransIn = true;
				FlxTransitionableState.skipNextTransOut = true;
				prevCamFollow = camFollow;

				Song.loadFromJson(PlayState.storyPlaylist[0] + difficulty, PlayState.storyPlaylist[0]);
				FlxG.sound.music.stop();

				canResync = false;
				LoadingState.prepareToSong();
				LoadingState.loadAndSwitchState(new PlayState(), false);
			}
		}
		else
		{
			trace('WENT BACK TO FREEPLAY??');
			var wasFC = Highscore.getFCState(curSong, PlayState.storyDifficulty);
			var prevScore = Highscore.getScore(curSong, PlayState.storyDifficulty);
			var prevAcc = Highscore.getRating(curSong, PlayState.storyDifficulty);

			var prevRank = Scoring.calculateRankFromData(prevScore, prevAcc, wasFC);

			#if DISCORD_ALLOWED DiscordClient.resetClientID(); #end

			canResync = false;
			zoomIntoResultsScreen(prevScore < tempActiveTallises.score, tempActiveTallises, prevRank);
			changedDifficulty = false;

			#if !switch
			if (!ClientPrefs.getGameplaySetting('practice') && !ClientPrefs.getGameplaySetting('botplay'))
			{
				var percent:Float = ratingPercent;
				if (Math.isNaN(percent))
					percent = 0;
				var comboBreakCount = tempActiveTallises.missed+tempActiveTallises.bad+tempActiveTallises.shit;
				Highscore.saveScore(SONG.song, songScore, storyDifficulty, percent, comboBreakCount == 0);
			}
			#end
		}

		transitioning = true;
	}
	return true;
}

/**
	 * Play the camera zoom animation and then move to the results screen once it's done.
	 */
function zoomIntoResultsScreen(isNewHighscore:Bool, scoreData:SaveScoreData, prevScoreRank:ScoringRank):Void
{
	var botplay = ClientPrefs.getGameplaySetting('botplay');
	if (!ClientPrefs.data.vsliceResults || botplay)
	{
		var resultingAccuracy = Math.min(1, scoreData.accPoints / scoreData.totalNotesHit);
		var comboBreakCount = scoreData.missed+scoreData.bad+scoreData.shit;
		var fpRank = Scoring.calculateRankFromData(scoreData.score, resultingAccuracy, comboBreakCount== 0) ?? SHIT;
		if (isNewHighscore && !isStoryMode)
		{
			camOther.fade(FlxColor.BLACK, 0.6, false, () ->
			{
				FlxTransitionableState.skipNextTransOut = true;
				FlxG.switchState(() -> FreeplayState.build({
					{
						fromResults: {
							oldRank: prevScoreRank,
							newRank: fpRank,
							songId: curSong,
							difficultyId: Difficulty.getString(),
							playRankAnim: !botplay
						}
					}
				}));
			});
		}
		else if (!isStoryMode)
		{
			openSubState(new StickerSubState(null, (sticker) -> FreeplayState.build({
				{
					fromResults: {
						oldRank: null,
						playRankAnim: false,
						newRank: fpRank,
						songId: curSong,
						difficultyId: Difficulty.getString()
					}
				}
			}, sticker)));
		}
		else
		{
			openSubState(new StickerSubState(null, (sticker) -> new StoryMenuState(sticker)));
		}
		return;
	}
	trace('WENT TO RESULTS SCREEN!');

	// If the opponent is GF, zoom in on the opponent.
	// Else, if there is no GF, zoom in on BF.
	// Else, zoom in on GF.
	var targetDad:Bool = dad != null && dad.curCharacter == 'gf';
	var targetBF:Bool = gf == null && !targetDad;

	if (targetBF)
	{
		FlxG.camera.follow(boyfriend, null, 0.05);
	}
	else if (targetDad)
	{
		FlxG.camera.follow(dad, null, 0.05);
	}
	else
	{
		FlxG.camera.follow(gf, null, 0.05);
	}

	// TODO: Make target offset configurable.
	// In the meantime, we have to replace the zoom animation with a fade out.
	FlxG.camera.targetOffset.y -= 350;
	FlxG.camera.targetOffset.x += 20;

	// Replace zoom animation with a fade out for now.
	FlxG.camera.fade(FlxColor.BLACK, 0.6);

	FlxTween.tween(camHUD, {alpha: 0}, 0.6, {
		onComplete: function(_)
		{
			moveToResultsScreen(isNewHighscore, scoreData, prevScoreRank);
		}
	});

	// Zoom in on Girlfriend (or BF if no GF)
	new FlxTimer().start(0.8, function(_)
	{
		if (targetBF)
		{
			boyfriend.animation.play('hey');
		}
		else if (targetDad)
		{
			dad.animation.play('cheer');
		}
		else
		{
			gf.animation.play('cheer');
		}

		// Zoom over to the Results screen.
		// TODO: Re-enable this.
		/*
						  FlxTween.tween(FlxG.camera, {zoom: 1200}, 1.1,
				{
				  ease: FlxEase.expoIn,
				});
			 */
	});
}

/**
	 * Move to the results screen right goddamn now.
	 */
function moveToResultsScreen(isNewHighscore:Bool, scoreData:SaveScoreData, prevScoreRank:ScoringRank):Void
{
	persistentUpdate = false;

	var modManifest = Mods.getPack();
	var fpText = modManifest != null ? '${curSong} from ${modManifest.name}' : curSong;
	// Mods.loadTopMod();

	vocals.stop();
	camHUD.alpha = 1;

	var res:ResultState = new ResultState({
		storyMode: isStoryMode,
		songId: curSong,
		difficultyId: Difficulty.getString(),
		title: isStoryMode ? ('${storyCampaignTitle}') : fpText,
		scoreData: scoreData,
		prevScoreRank: prevScoreRank,
		isNewHighscore: isNewHighscore,
		characterId: SONG.player1
	});
	this.persistentDraw = false;
	openSubState(res);
}

////////////////////////////////////////
public function KillNotes()
{
	while (notes.length > 0)
	{
		var daNote:Note = notes.members[0];
		daNote.active = false;
		daNote.visible = false;
		invalidateNote(daNote);
	}
	unspawnNotes = [];
	unspawnHead = 0;
	eventNotes = [];
}

public var totalPlayed:Float = 0;
public var totalNotesHit:Float = 0.0;

public var showCombo:Bool = false;
public var showComboNum:Bool = true;
public var showRating:Bool = true;

// Stores Ratings and Combo Sprites in a group
public var comboGroup:FlxSpriteGroup;
// Stores HUD Objects in a Group
public var uiGroup:FlxSpriteGroup;
// Stores Note Objects in a Group
public var noteGroup:FlxTypedGroup<FlxBasic>;

private function cachePopUpScore()
{
	var uiPrefix:String = '';
	var uiPostfix:String = '';
	if (stageUI != "normal")
	{
		uiPrefix = '${stageUI}UI/';
		if (PlayState.isPixelStage)
			uiPostfix = '-pixel';
	}

	if (ClientPrefs.data.popUpRating)
	{
		for (rating in ratingsData)
			Paths.image(uiPrefix + rating.image + uiPostfix);
		for (i in 0...10)
			Paths.image(uiPrefix + 'num' + i + uiPostfix);
	}
}

private function popUpScore(note:Note = null):Void
{
	// 真实判定偏差：botplay 不篡改，命中时间由 bot 调度到最接近目标的一帧
	var noteDiff:Float = Math.abs(note.strumTime - Conductor.songPosition + ClientPrefs.data.ratingOffset);
	vocals.volume = 1;

	var lessBotSkip:Bool = cpuControlled && ClientPrefs.data.lessBotLag;
	var doRatingPopup:Bool = ClientPrefs.data.popUpRating && ClientPrefs.data.ratingPopups && !lessBotSkip && !note.ratingDisabled;
	var doComboPopup:Bool = ClientPrefs.data.comboPopups && !lessBotSkip && !note.ratingDisabled;
	if ((!ClientPrefs.data.comboStacking && comboGroup.members.length > 0) || (doRatingPopup && comboGroup.members.length > 40))
	{
		for (spr in comboGroup)
		{
			if (spr == null)
				continue;

			comboGroup.remove(spr);
			spr.destroy();
		}
	}

	var placement:Float = FlxG.width * 0.35;
	var rating:FlxSprite = null;
	var score:Int = 350;

	var signedDiff:Float = note.strumTime - Conductor.songPosition;
	var keMode:Bool = ClientPrefs.data.noteJudgment == 'KE';
	var ts:Float = Conductor.safeZoneOffset / 166;
	var daRating:Rating;
	if (keMode)
	{
		var ad:Float = Math.abs(signedDiff);
		if (ad <= 45 * ts) daRating = ratingsData[0];
		else if (ad <= 90 * ts) daRating = ratingsData[1];
		else if (ad <= 135 * ts) daRating = ratingsData[2];
		else daRating = ratingsData[3];
	}
	else
		daRating = Conductor.judgeNote(ratingsData, noteDiff / playbackRate);

	if(daRating.name == "bad" || daRating.name == "shit") combo = 0; //V-Slice combo thingy

	var isMarvelous:Bool = ClientPrefs.data.marvelousJudgement && daRating.name == 'sick' && (keMode ? Math.abs(signedDiff) <= ratingsData[0].hitWindow * 0.5 : noteDiff / playbackRate <= ratingsData[0].hitWindow * 0.5);
	var accWeight:Float = backend.AccuracyDomain.hitWeight(playbackRate, keMode ? Math.abs(signedDiff) : noteDiff / playbackRate, daRating, keMode);
	// [RSlice] Parts 谱一簇代表 density 颗堆叠原始音符：Hits/判定计数/准确率按密度加权（普通谱 density=1 行为不变）
	var hitMult:Int = note.density > 0 ? note.density : 1;
	totalNotesHit += accWeight * hitMult;
	note.ratingMod = accWeight;
	if (!note.ratingDisabled)
		daRating.hits += hitMult;
	note.rating = isMarvelous ? 'marvelous' : daRating.name;
	score = isMarvelous ? daRating.score : daRating.score;

	if (daRating.noteSplash && !note.noteSplashData.disabled && !lessBotSkip)
		spawnNoteSplashOnNote(note);

	if (!note.isSustainNote && !note.ratingDisabled) npsWindowHits.push(Conductor.songPosition);

	// [RSlice] Hits 统计不区分 botplay/practice：开 botplay 测试时侧边栏 Hits 也要计数
	if (!practiceMode)
	{
		if (!cpuControlled)
			songScore += score;
		if (!note.ratingDisabled)
		{
			songHits += hitMult;
			totalPlayed += hitMult;
			chartNotesHit += hitMult;
			if (!cpuControlled)
				RecalculateRating(false);
			else if (haxe.Timer.stamp() - botRatingRecalcAt >= 0.25)
			{
				// botplay 高频命中时节流评级/文本重建，避免影响大谱面帧率
				botRatingRecalcAt = haxe.Timer.stamp();
				RecalculateRating(false);
			}
		}
	}

	var uiPrefix:String = "";
	var uiPostfix:String = '';
	var antialias:Bool = ClientPrefs.data.antialiasing;

	if (stageUI != "normal")
	{
		uiPrefix = '${stageUI}UI/';
		if (PlayState.isPixelStage)
			uiPostfix = '-pixel';
		antialias = !isPixelStage;
	}

	if (doRatingPopup)
	{
		rating = new FlxSprite();
		var ratingImg:String = (note.rating == 'marvelous') ? 'sick' : daRating.image;
		rating.loadGraphic(Paths.image(uiPrefix + ratingImg + uiPostfix));
		if (note.rating == 'marvelous') rating.color = 0xFF88EEFF;
		rating.screenCenter();
		rating.x = placement - 40;
		rating.y -= 60;
		rating.acceleration.y = 550 * playbackRate * playbackRate;
		rating.velocity.y -= FlxG.random.int(140, 175) * playbackRate;
		rating.velocity.x -= FlxG.random.int(0, 10) * playbackRate;
		rating.visible = (!ClientPrefs.data.hideHud && showRating);
		rating.x += ClientPrefs.data.comboOffset[0];
		rating.y -= ClientPrefs.data.comboOffset[1];
		rating.antialiasing = antialias;

		var comboSpr:FlxSprite = doComboPopup ? new FlxSprite().loadGraphic(Paths.image(uiPrefix + 'combo' + uiPostfix)) : new FlxSprite();
		if (doComboPopup) { comboSpr.screenCenter(); comboSpr.x = placement; }
		comboSpr.acceleration.y = FlxG.random.int(200, 300) * playbackRate * playbackRate;
		comboSpr.velocity.y -= FlxG.random.int(140, 160) * playbackRate;
		comboSpr.visible = (!ClientPrefs.data.hideHud && showCombo);
		comboSpr.x += ClientPrefs.data.comboOffset[0];
		comboSpr.y -= ClientPrefs.data.comboOffset[1];
		comboSpr.antialiasing = antialias;
		comboSpr.y += 60;
		comboSpr.velocity.x += FlxG.random.int(1, 10) * playbackRate;
		comboGroup.add(rating);

		if (!PlayState.isPixelStage)
		{
			rating.setGraphicSize(Std.int(rating.width * 0.7));
			if (doComboPopup) comboSpr.setGraphicSize(Std.int(comboSpr.width * 0.7));
		}
		else
		{
			rating.setGraphicSize(Std.int(rating.width * daPixelZoom * 0.85));
			if (doComboPopup) comboSpr.setGraphicSize(Std.int(comboSpr.width * daPixelZoom * 0.85));
		}
		if (!doRatingPopup) rating.visible = false;

		comboSpr.updateHitbox();
		rating.updateHitbox();

		var daLoop:Int = 0;
		var xThing:Float = 0;
		if (showCombo && doComboPopup)
			comboGroup.add(comboSpr);

		var separatedScore:String = Std.string(combo).lpad('0', 3);
		for (i in 0...(doComboPopup ? separatedScore.length : 0))
		{
			var numScore:FlxSprite = new FlxSprite().loadGraphic(Paths.image(uiPrefix + 'num' + Std.parseInt(separatedScore.charAt(i)) + uiPostfix));
			numScore.screenCenter();
			numScore.x = placement + (43 * daLoop) - 90 + ClientPrefs.data.comboOffset[2];
			numScore.y += 80 - ClientPrefs.data.comboOffset[3];

			if (!PlayState.isPixelStage)
				numScore.setGraphicSize(Std.int(numScore.width * 0.5));
			else
				numScore.setGraphicSize(Std.int(numScore.width * daPixelZoom));
			numScore.updateHitbox();

			numScore.acceleration.y = FlxG.random.int(200, 300) * playbackRate * playbackRate;
			numScore.velocity.y -= FlxG.random.int(140, 160) * playbackRate;
			numScore.velocity.x = FlxG.random.float(-5, 5) * playbackRate;
			numScore.visible = !ClientPrefs.data.hideHud;
			numScore.antialiasing = antialias;

			// if (combo >= 10 || combo == 0)
			if (showComboNum && doComboPopup)
				comboGroup.add(numScore);
			else
				numScore.destroy();

			FlxTween.tween(numScore, {alpha: 0}, 0.2 / playbackRate, {
				onComplete: function(tween:FlxTween)
				{
					numScore.destroy();
				},
				startDelay: Conductor.crochet * 0.002 / playbackRate
			});

			daLoop++;
			if (numScore.x > xThing)
				xThing = numScore.x;
		}
		comboSpr.x = xThing + 50;
		var pStyle:String = ClientPrefs.data.popupStyle != null ? ClientPrefs.data.popupStyle : 'classic';
		if (pStyle == 'classic')
		{
			FlxTween.tween(rating, {alpha: 0}, 0.2 / playbackRate, {
				startDelay: Conductor.crochet * 0.001 / playbackRate,
				onComplete: function(_) rating.destroy()
			});
			if (doComboPopup)
				FlxTween.tween(comboSpr, {alpha: 0}, 0.2 / playbackRate, {
					onComplete: function(_) comboSpr.destroy(),
					startDelay: Conductor.crochet * 0.002 / playbackRate
				});
		}
		else
		{
			backend.PopupAnim.play(rating, pStyle, playbackRate, ClientPrefs.data.popupDuration);
			if (doComboPopup)
			{
				comboSpr.x += 95;
				comboSpr.y -= 12;
				backend.PopupAnim.play(comboSpr, pStyle, playbackRate, ClientPrefs.data.popupDuration);
			}
			for (spr in comboGroup.members)
			{
				if (spr != null && spr != rating && spr != comboSpr)
					backend.PopupAnim.play(spr, pStyle, playbackRate, ClientPrefs.data.popupDuration);
			}
		}
	}
}

public var strumsBlocked:Array<Bool> = [];

private function onKeyPress(event:KeyboardEvent):Void
{
	var eventKey:FlxKey = event.keyCode;
	var key:Int = getKeyFromEvent(keysArray, eventKey);

	if (!controls.controllerMode)
	{
		#if debug
		// Prevents crash specifically on debug without needing to try catch shit
		@:privateAccess if (!FlxG.keys._keyListMap.exists(eventKey))
			return;
		#end

		if (FlxG.keys.checkStatus(eventKey, JUST_PRESSED))
			keyPressed(key);
	}
}

private function keyPressed(key:Int)
{
	if (cpuControlled || paused || inCutscene || key < 0 || key >= playerStrums.length || !generatedMusic || endingSong || boyfriend.stunned)
		return;

	#if MOBILE_CONTROLS_ALLOWED
	if (touchPad?.buttonP.justPressed)
		return;
	#end
	var ret:Dynamic = callOnScripts('onKeyPressPre', [key]);
	if (ret == LuaUtils.Function_Stop)
		return;

	// more accurate hit time for the ratings?
	var lastTime:Float = Conductor.songPosition;
	if (Conductor.songPosition >= 0)
		Conductor.songPosition = FlxG.sound.music.time + Conductor.offset;

	if (ClientPrefs.data.noteJudgment == 'KE')
	{
		var hittableCount:Int = 0;
		var sameLaneHittable:Bool = false;
		for (n in notes.members)
		{
			if (n != null && n.alive && !strumsBlocked[n.noteData] && n.canBeHit && n.mustPress && !n.tooLate && !n.wasGoodHit && !n.blockHit && !n.isSustainNote)
			{
				hittableCount++;
				if (n.noteData == key) sameLaneHittable = true;
			}
		}
		if (sameLaneHittable && hittableCount > 0)
		{
			var pressedCount:Int = 0;
			for (i in 0...keysArray.length)
				if (strumsBlocked[i] != true && controls.pressed(keysArray[i])) pressedCount++;
			var allowed:Int = (hittableCount == 1) ? 2 : hittableCount;
			if (pressedCount > allowed)
			{
				songScore -= 25;
				FlxG.sound.play(Paths.soundRandom('missnote', 1, 3), FlxG.random.float(0.1, 0.2));
				updateScore(true, false);
				return;
			}
		}
	}

	// obtain notes that the player can hit
	var plrInputNotes:Array<Note> = notes.members.filter(function(n:Note):Bool
	{
		var canHit:Bool = n != null && !strumsBlocked[n.noteData] && n.canBeHit && n.mustPress && !n.tooLate && !n.wasGoodHit && !n.blockHit;
		return canHit && !n.isSustainNote && n.noteData == key;
	});
	plrInputNotes.sort(sortHitNotes);

	if (plrInputNotes.length != 0)
	{ // slightly faster than doing `> 0` lol
		var funnyNote:Note = plrInputNotes[0]; // front note

		if (plrInputNotes.length > 1)
		{
			var doubleNote:Note = plrInputNotes[1];

			if (doubleNote.noteData == funnyNote.noteData)
			{
				// if the note has a 0ms distance (is on top of the current note), kill it
				if (Math.abs(doubleNote.strumTime - funnyNote.strumTime) < 1.0)
					invalidateNote(doubleNote);
				else if (doubleNote.strumTime < funnyNote.strumTime)
				{
					// replace the note if its ahead of time (or at least ensure "doubleNote" is ahead)
					funnyNote = doubleNote;
				}
			}
		}
		goodNoteHit(funnyNote);
	}
	else
	{
		if (ClientPrefs.data.ghostTapping)
			callOnScripts('onGhostTap', [key]);
		else
			noteMissPress(key);
	}

	// Needed for the  "Just the Two of Us" achievement.
	//									- Shadow Mario
	if (!keysPressed.contains(key))
		keysPressed.push(key);

	// more accurate hit time for the ratings? part 2 (Now that the calculations are done, go back to the time it was before for not causing a note stutter)
	Conductor.songPosition = lastTime;

	var spr:StrumNote = playerStrums.members[key];
	if (ClientPrefs.data.playerLightStrum && strumsBlocked[key] != true && spr != null && spr.animation.curAnim.name != 'confirm')
	{
		spr.playAnim('pressed');
		spr.resetAnim = 0;
	}
	callOnScripts('onKeyPress', [key]);
}

public static function sortHitNotes(a:Note, b:Note):Int
{
	if (a.lowPriority && !b.lowPriority)
		return 1;
	else if (!a.lowPriority && b.lowPriority)
		return -1;

	return FlxSort.byValues(FlxSort.ASCENDING, a.strumTime, b.strumTime);
}

private function onKeyRelease(event:KeyboardEvent):Void
{
	var eventKey:FlxKey = event.keyCode;
	var key:Int = getKeyFromEvent(keysArray, eventKey);
	if (!controls.controllerMode && key > -1)
		keyReleased(key);
}

private function keyReleased(key:Int)
{
	if (cpuControlled || !startedCountdown || paused || key < 0 || key >= playerStrums.length)
		return;

	var ret:Dynamic = callOnScripts('onKeyReleasePre', [key]);
	if (ret == LuaUtils.Function_Stop)
		return;

	var spr:StrumNote = playerStrums.members[key];
	if (spr != null)
	{
		spr.playAnim('static');
		spr.resetAnim = 0;
	}
	callOnScripts('onKeyRelease', [key]);
}

public static function getKeyFromEvent(arr:Array<String>, key:FlxKey):Int
{
	if (key != NONE)
	{
		for (i in 0...arr.length)
		{
			var note:Array<FlxKey> = Controls.instance.keyboardBinds[arr[i]];
			for (noteKey in note)
				if (key == noteKey)
					return i;
		}
	}
	return -1;
}

#if TOUCH_CONTROLS_ALLOWED
private function onHintPress(button:TouchButton):Void
{
	var buttonCode:Int = (button.IDs[0].toString().startsWith('HITBOX')) ? button.IDs[1] : button.IDs[0];
	callOnScripts('onHintPressPre', [buttonCode]);
	if (button.justPressed)
		keyPressed(buttonCode);
	callOnScripts('onHintPress', [buttonCode]);
}

private function onHintRelease(button:TouchButton):Void
{
	var buttonCode:Int = (button.IDs[0].toString().startsWith('HITBOX')) ? button.IDs[1] : button.IDs[0];
	callOnScripts('onHintReleasePre', [buttonCode]);
	if (buttonCode > -1)
		keyReleased(buttonCode);
	callOnScripts('onHintRelease', [buttonCode]);
}
#end

// Hold notes
private function keysCheck():Void
{
	// HOLDING
	var holdArray:Array<Bool> = [];
	var pressArray:Array<Bool> = [];
	var releaseArray:Array<Bool> = [];
	for (key in keysArray)
	{
		holdArray.push(controls.pressed(key));
		pressArray.push(controls.justPressed(key));
		releaseArray.push(controls.justReleased(key));
	}

	// TO DO: Find a better way to handle controller inputs, this should work for now
	if (controls.controllerMode && pressArray.contains(true))
		for (i in 0...pressArray.length)
			if (pressArray[i] && strumsBlocked[i] != true)
				keyPressed(i);

	if (startedCountdown && !inCutscene && !boyfriend.stunned && generatedMusic)
	{
		if (notes.length > 0)
		{
			for (n in notes)
			{ // I can't do a filter here, that's kinda awesome
				var canHit:Bool = (n != null && !strumsBlocked[n.noteData] && n.canBeHit && n.mustPress && !n.tooLate && !n.wasGoodHit && !n.blockHit);

				if (guitarHeroSustains)
					canHit = canHit && n.parent != null && n.parent.wasGoodHit;

				if (canHit && n.isSustainNote)
				{
					var released:Bool = !holdArray[n.noteData];
					if (!released)
					{
						if (ClientPrefs.data.noteJudgment == 'KE')
						{
							n.wasGoodHit = true;
							n.active = false;
							n.visible = false;
							notes.remove(n, true);
							n.destroy();
							continue;
						}
						goodNoteHit(n);
					}
				}
			}
		}

		if (!holdArray.contains(true) || endingSong)
			playerDance();

		#if ACHIEVEMENTS_ALLOWED
		else
			checkForAchievement(['oversinging']);
		#end
	}

	// TO DO: Find a better way to handle controller inputs, this should work for now
	if ((controls.controllerMode || strumsBlocked.contains(true)) && releaseArray.contains(true))
		for (i in 0...releaseArray.length)
			if (releaseArray[i] || strumsBlocked[i] == true)
				keyReleased(i);
}

function noteMiss(daNote:Note):Void
{ // You didn't hit the key and let it go offscreen, also used by Hurt Notes
	#if sys
	// [RSlice] CNE 脚本层：onPlayerMiss
	if (daNote.mustPress) backend.cne.script.CNEScriptHost.onPlayerMiss(this, daNote, daNote.noteData);
	#end
	// Dupe note remove
	notes.forEachAlive(function(note:Note)
	{
		if (daNote != note
			&& daNote.mustPress
			&& daNote.noteData == note.noteData
			&& daNote.isSustainNote == note.isSustainNote
			&& Math.abs(daNote.strumTime - note.strumTime) < 1)
			invalidateNote(note);
	});

	final end:Note = daNote.isSustainNote ? daNote.parent.tail[daNote.parent.tail.length - 1] : daNote.tail[daNote.tail.length - 1];
	if (end != null && end.extraData['holdSplash'] != null)
	{
		end.extraData['holdSplash'].visible = false;
	}

	noteMissCommon(daNote.noteData, daNote);
	stagesFunc(function(stage:BaseStage) stage.noteMiss(daNote));
	var result:Dynamic = callOnLuas('noteMiss', [
		notes.members.indexOf(daNote),
		daNote.noteData,
		daNote.noteType,
		daNote.isSustainNote
	]);
	if (result != LuaUtils.Function_Stop && result != LuaUtils.Function_StopHScript && result != LuaUtils.Function_StopAll)
		callOnHScript('noteMiss', [daNote]);
}

function noteMissPress(direction:Int = 1):Void // You pressed a key when there was no notes to press for this key
{
	if (ClientPrefs.data.ghostTapping)
		return; // fuck it

	noteMissCommon(direction);
	FlxG.sound.play(Paths.soundRandom('missnote', 1, 3), FlxG.random.float(0.1, 0.2));
	stagesFunc(function(stage:BaseStage) stage.noteMissPress(direction));
	callOnScripts('noteMissPress', [direction]);
}

function noteMissCommon(direction:Int, note:Note = null)
{
	// score and data
	var subtract:Float = pressMissDamage;
	if (note != null)
		subtract = note.missHealth;

	// GUITAR HERO SUSTAIN CHECK LOL!!!!
	if (note != null && guitarHeroSustains && note.parent == null)
	{
		if (note.tail.length > 0)
		{
			note.alpha = 0.35;
			for (childNote in note.tail)
			{
				childNote.alpha = note.alpha;
				childNote.missed = true;
				childNote.canBeHit = false;
				childNote.ignoreNote = true;
				childNote.tooLate = true;
			}
			note.missed = true;
			note.canBeHit = false;

			// subtract += 0.385; // you take more damage if playing with this gameplay changer enabled.
			// i mean its fair :p -Crow
			subtract *= note.tail.length + 1;
			// i think it would be fair if damage multiplied based on how long the sustain is -Tahir
		}

		if (note.missed)
			return;
	}
	if (note != null && guitarHeroSustains && note.parent != null && note.isSustainNote)
	{
		if (note.missed)
			return;

		var parentNote:Note = note.parent;
		if (parentNote.wasGoodHit && parentNote.tail.length > 0)
		{
			for (child in parentNote.tail)
				if (child != note)
				{
					child.missed = true;
					child.canBeHit = false;
					child.ignoreNote = true;
					child.tooLate = true;
				}
		}
	}

	if (instakillOnMiss)
	{
		vocals.volume = 0;
		opponentVocals.volume = 0;
		doDeathCheck(true);
	}

	var lastCombo:Float = combo;
	combo = 0;

	// [RSlice] Parts 谱按簇密度计 Miss（空按/长条子段 density=1）
	var missMult:Int = (note != null && note.density > 0) ? note.density : 1;
	health -= subtract * healthLoss;
	if (!practiceMode)
		songScore -= 10;
	if (!endingSong)
		songMisses += missMult;
	totalPlayed += missMult;
	RecalculateRating(true);

	// play character anims
	var char:Character = boyfriend;
	if ((note != null && note.gfNote) || (SONG.notes[curSection] != null && SONG.notes[curSection].gfSection))
		char = gf;

	if (char != null && (note == null || !note.noMissAnimation) && char.hasMissAnimations)
	{
		var postfix:String = '';
		if (note != null)
			postfix = note.animSuffix;

		var animToPlay:String = singAnimations[Std.int(Math.abs(Math.min(singAnimations.length - 1, direction)))] + 'miss' + postfix;
		char.playAnim(animToPlay, true);

		if (char != gf && lastCombo > 5 && gf != null && gf.hasAnimation('sad'))
		{
			gf.playAnim('sad');
			gf.specialAnim = true;
		}
	}
	vocals.volume = 0;
}

function opponentNoteHit(note:Note):Void
{
	var result:Dynamic = callOnLuas('opponentNoteHitPre', [
		notes.members.indexOf(note),
		Math.abs(note.noteData),
		note.noteType,
		note.isSustainNote
	]);
	if (result != LuaUtils.Function_Stop && result != LuaUtils.Function_StopHScript && result != LuaUtils.Function_StopAll)
		result = callOnHScript('opponentNoteHitPre', [note]);

	if (result == LuaUtils.Function_Stop)
		return;

	// [RSlice] 对手侧自动命中同样计入侧边栏 Hits（与 Total 全谱口径一致）
	if (!note.isSustainNote)
		chartNotesHit += (note.density > 0 ? note.density : 1);

	if (songName != 'tutorial')
		camZooming = true;

	if (note.noteType == 'Hey!' && dad.hasAnimation('hey'))
	{
		dad.playAnim('hey', true);
		dad.specialAnim = true;
		dad.heyTimer = 0.6;
	}
	else if (!note.noAnimation)
	{
		var char:Character = dad;
		var animToPlay:String = singAnimations[Std.int(Math.abs(Math.min(singAnimations.length - 1, note.noteData)))] + note.animSuffix;
		if (note.gfNote)
			char = gf;

		if (char != null)
		{
			var canPlay:Bool = true;
			if (note.isSustainNote)
			{
				var holdAnim:String = animToPlay + '-hold';
				if (char.animation.exists(holdAnim))
					animToPlay = holdAnim;
				if (char.getAnimationName() == holdAnim || char.getAnimationName() == holdAnim + '-loop')
					canPlay = false;
			}

			if (canPlay)
				char.playAnim(animToPlay, true);
			char.holdTimer = 0;
		}
	}

	if (opponentVocals.length <= 0)
		vocals.volume = 1;
	strumPlayAnim(true, Std.int(Math.abs(note.noteData)), Conductor.stepCrochet * 1.25 / 1000 / playbackRate);
	note.hitByOpponent = true;

	if (!ClientPrefs.data.noHitFuncs)
	{
		stagesFunc(function(stage:BaseStage) stage.opponentNoteHit(note));
		var result:Dynamic = callOnLuas('opponentNoteHit', [
			notes.members.indexOf(note),
			Math.abs(note.noteData),
			note.noteType,
			note.isSustainNote
		]);
		if (result != LuaUtils.Function_Stop && result != LuaUtils.Function_StopHScript && result != LuaUtils.Function_StopAll)
			callOnHScript('opponentNoteHit', [note]);
	}

	spawnHoldSplashOnNote(note);

	if (!note.isSustainNote)
		invalidateNote(note);
}

public function goodNoteHit(note:Note):Void
{
	if (note.wasGoodHit)
		return;
	if (cpuControlled && note.ignoreNote)
		return;

	var isSus:Bool = note.isSustainNote; // GET OUT OF MY HEAD, GET OUT OF MY HEAD, GET OUT OF MY HEAD
	var leData:Int = Math.round(Math.abs(note.noteData));
	var leType:String = note.noteType;

	#if sys
	// [RSlice] CNE 脚本层：onPlayerHit
	backend.cne.script.CNEScriptHost.onPlayerHit(this, note, '', note.mustPress, leData);
	#end

	var result:Dynamic = callOnLuas('goodNoteHitPre', [notes.members.indexOf(note), leData, leType, isSus]);
	if (result != LuaUtils.Function_Stop && result != LuaUtils.Function_StopHScript && result != LuaUtils.Function_StopAll)
		result = callOnHScript('goodNoteHitPre', [note]);

	if (result == LuaUtils.Function_Stop)
		return;

	note.wasGoodHit = true;

	if (note.hitsoundVolume > 0 && !note.hitsoundDisabled)
		FlxG.sound.play(backend.HitsoundDomain.soundForNote(note.hitsound), note.hitsoundVolume);

	if (!note.hitCausesMiss) // Common notes
	{
		if (!note.noAnimation)
		{
			var animToPlay:String = singAnimations[Std.int(Math.abs(Math.min(singAnimations.length - 1, note.noteData)))] + note.animSuffix;

			var char:Character = boyfriend;
			var animCheck:String = 'hey';
			if (note.gfNote)
			{
				char = gf;
				animCheck = 'cheer';
			}

			if (char != null)
			{
				var canPlay:Bool = true;
				if (note.isSustainNote)
				{
					var holdAnim:String = animToPlay + '-hold';
					if (char.animation.exists(holdAnim))
						animToPlay = holdAnim;
					if (char.getAnimationName() == holdAnim || char.getAnimationName() == holdAnim + '-loop')
						canPlay = false;
				}

				if (canPlay)
					char.playAnim(animToPlay, true);
				char.holdTimer = 0;

				if (note.noteType == 'Hey!')
				{
					if (char.hasAnimation(animCheck))
					{
						char.playAnim(animCheck, true);
						char.specialAnim = true;
						char.heyTimer = 0.6;
					}
				}
			}
		}

		if (!cpuControlled && ClientPrefs.data.playerLightStrum)
		{
			var spr = playerStrums.members[note.noteData];
			if (spr != null)
				spr.playAnim('confirm', true);
		}
		else if (cpuControlled && ClientPrefs.data.botLightStrum)
			strumPlayAnim(false, Std.int(Math.abs(note.noteData)), Conductor.stepCrochet * 1.25 / 1000 / playbackRate);
		vocals.volume = 1;

		if (!note.isSustainNote)
		{
			var hitMult:Int = note.density > 0 ? note.density : 1;
			combo += hitMult;
			if (combo > maxCombo) maxCombo = combo;
			popUpScore(note);
		}
		else if (!guitarHeroSustains)
		{ // ? Legacy scoring for sustains
			songScore += 125;
			// [RSlice] botplay 高密度长条每秒数十段，逐段重建 scoreTxt(FlxText 位图) 会产生大量垃圾与 GPU 上传；交给 0.25s 节流刷新
			if (!cpuControlled) updateScoreText();
		}
		var gainHealth:Bool = true; // prevent health gain, *if* sustains are treated as a singular note
		if (guitarHeroSustains && note.isSustainNote)
			gainHealth = false;
		if (gainHealth)
			health += note.hitHealth * healthGain;
	}
	else // Notes that count as a miss if you hit them (Hurt notes for example)
	{
		if (!note.noMissAnimation)
		{
			switch (note.noteType)
			{
				case 'Hurt Note':
					if (boyfriend.hasAnimation('hurt'))
					{
						boyfriend.playAnim('hurt', true);
						boyfriend.specialAnim = true;
					}
			}
		}

		noteMiss(note);
		if (!note.noteSplashData.disabled && !note.isSustainNote)
			spawnNoteSplashOnNote(note);
	}

	if (!ClientPrefs.data.noHitFuncs)
	{
		stagesFunc(function(stage:BaseStage) stage.goodNoteHit(note));
		var result:Dynamic = callOnLuas('goodNoteHit', [notes.members.indexOf(note), leData, leType, isSus]);
		if (result != LuaUtils.Function_Stop && result != LuaUtils.Function_StopHScript && result != LuaUtils.Function_StopAll)
			callOnHScript('goodNoteHit', [note]);
	}
	spawnHoldSplashOnNote(note);
	if (!note.isSustainNote)
		invalidateNote(note);
}

public function invalidateNote(note:Note):Void
{
	// if(!ClientPrefs.data.lowQuality || !ClientPrefs.data.popUpRating || !cpuControlled) note.kill();
	notes.remove(note, true);
	note.destroy();
}

public function spawnHoldSplashOnNote(note:Note)
{
	if (ClientPrefs.data.holdSplashAlpha <= 0)
		return;
	// [RSlice] Less Bot Lag 同时跳过长条溅射精灵/计时器创建(原实现只在描述中写了 splashes 但未生效)
	if (cpuControlled && ClientPrefs.data.lessBotLag)
		return;

	if (note != null)
	{
		var strum:StrumNote = (note.mustPress ? playerStrums : opponentStrums).members[note.noteData];
		if (strum != null && note.tail.length > 1)
			spawnHoldSplash(note);
	}
}

public function spawnHoldSplash(note:Note)
{
	var end:Note = note.isSustainNote ? note.parent.tail[note.parent.tail.length - 1] : note.tail[note.tail.length - 1];
	var splash:SustainSplash = grpHoldSplashes.recycle(SustainSplash);
	splash.setupSusSplash((note.mustPress ? playerStrums : opponentStrums).members[note.noteData], note, playbackRate);
	grpHoldSplashes.add(end.noteHoldSplash = splash);
}

public function spawnNoteSplashOnNote(note:Note)
{
	if (note != null)
	{
		var strum:StrumNote = playerStrums.members[note.noteData];
		if (strum != null)
			spawnNoteSplash(note, strum);
	}
}

public function spawnNoteSplash(note:Note, strum:StrumNote)
{
	var splash:NoteSplash = new NoteSplash();
	splash.babyArrow = strum;
	splash.spawnSplashNote(note);
	grpNoteSplashes.add(splash);
}

override function destroy()
{
	#if sys
	backend.cne.script.CNEScriptHost.onPlayStateDestroy(this);
	#end
	if (psychlua.CustomSubstate.instance != null)
	{
		closeSubState();
		resetSubState();
	}

	#if LUA_ALLOWED
	for (lua in luaArray)
	{
		lua.call('onDestroy', []);
		lua.stop();
	}
	luaArray = null;
	FunkinLua.customFunctions.clear();
	#end

	#if HSCRIPT_ALLOWED
	for (script in hscriptArray)
		if (script != null)
		{
			script.call('onDestroy');
			script.destroy();
		}

	hscriptArray = null;
	#end
	stagesFunc(function(stage:BaseStage) stage.destroy());

	FlxG.stage.removeEventListener(KeyboardEvent.KEY_DOWN, onKeyPress);
	FlxG.stage.removeEventListener(KeyboardEvent.KEY_UP, onKeyRelease);

	FlxG.camera.filters = [];

	#if FLX_PITCH FlxG.sound.music.pitch = 1; #end
	FlxG.animationTimeScale = 1;

	Note.globalRgbShaders = [];
	backend.NoteTypesConfig.clearNoteTypesData();

	NoteSplash.configs.clear();
	instance = null;
	super.destroy();
}

var lastStepHit:Int = -1;

override function stepHit()
{
	super.stepHit();

	if (curStep == lastStepHit)
	{
		return;
	}

	lastStepHit = curStep;
	setOnScripts('curStep', curStep);
	callOnScripts('onStepHit');
	#if sys
	backend.cne.script.CNEScriptHost.onPlayStateStepHit(this, curStep);
	#end
}

var lastBeatHit:Int = -1;

override function beatHit()
{
	if (lastBeatHit >= curBeat)
	{
		// trace('BEAT HIT: ' + curBeat + ', LAST HIT: ' + lastBeatHit);
		return;
	}
	#if sys
	backend.cne.script.CNEScriptHost.onPlayStateBeatHit(this, curBeat);
	#end
	// ? Camera zoom - V-Slice condition (based on zoom freq)
	if (camZooming && FlxG.camera.zoom < 1.35 && ClientPrefs.data.camZooms && (curBeat % camZoomingFrequency) == 0)
	{
		FlxG.camera.zoom += 0.015 * camZoomingMult;
		camHUD.zoom += 0.03 * camZoomingMult;
	}

	if (generatedMusic && !(ClientPrefs.data.fastSort && notes.length < 48))
		notes.sort(FlxSort.byY, ClientPrefs.data.downScroll ? FlxSort.ASCENDING : FlxSort.DESCENDING);

	var ibStyle:String = ClientPrefs.data.iconBopStyle != null ? ClientPrefs.data.iconBopStyle : 'default';
	if (ibStyle == 'default')
	{
		iconP1.scale.set(1.2, 1.2);
		iconP2.scale.set(1.2, 1.2);
		iconP1.updateHitbox();
		iconP2.updateHitbox();
	}
	else
		backend.IconBop.beatHit(iconP1, iconP2, playbackRate);

	characterBopper(curBeat);

	super.beatHit();
	lastBeatHit = curBeat;

	setOnScripts('curBeat', curBeat);
	callOnScripts('onBeatHit');
}

public function characterBopper(beat:Int):Void
{
	if (gf != null
		&& beat % Math.round(gfSpeed * gf.danceEveryNumBeats) == 0
		&& !gf.getAnimationName().startsWith('sing')
		&& !gf.stunned)
		gf.dance();
	if (boyfriend != null
		&& beat % boyfriend.danceEveryNumBeats == 0
		&& !boyfriend.getAnimationName().startsWith('sing')
		&& !boyfriend.stunned)
		boyfriend.dance();
	if (dad != null && beat % dad.danceEveryNumBeats == 0 && !dad.getAnimationName().startsWith('sing') && !dad.stunned)
		dad.dance();
}

public function playerDance():Void
{
	var anim:String = boyfriend.getAnimationName();
	#if FLX_PITCH
	var pitch:Float = (FlxG.sound.music != null) ? FlxG.sound.music.pitch : 1;
	if (boyfriend.holdTimer > Conductor.stepCrochet * (0.0011 / pitch) * boyfriend.singDuration
		&& anim.startsWith('sing') && !anim.endsWith('miss'))
		boyfriend.dance();
	#else
	if (boyfriend.holdTimer > Conductor.stepCrochet * 0.0011 * boyfriend.singDuration
		&& anim.startsWith('sing') && !anim.endsWith('miss'))
		boyfriend.dance();
	#end
}

override function sectionHit()
{
	if (SONG.notes[curSection] != null)
	{
		if (generatedMusic && !endingSong && !isCameraOnForcedPos)
			moveCameraSection();

		// ? Camera zoom - Psych condition (based on section length)
		var vsliceCondition = (curBeat % camZoomingFrequency) == 0;
		if (camZooming && FlxG.camera.zoom < 1.35 && ClientPrefs.data.camZooms && !vsliceCondition)
		{
			FlxG.camera.zoom += 0.015 * camZoomingMult;
			camHUD.zoom += 0.03 * camZoomingMult;
		}

		if (SONG.notes[curSection].changeBPM)
		{
			Conductor.bpm = SONG.notes[curSection].bpm;
			setOnScripts('curBpm', Conductor.bpm);
			setOnScripts('crochet', Conductor.crochet);
			setOnScripts('stepCrochet', Conductor.stepCrochet);
		}
		setOnScripts('mustHitSection', SONG.notes[curSection].mustHitSection);
		setOnScripts('altAnim', SONG.notes[curSection].altAnim);
		setOnScripts('gfSection', SONG.notes[curSection].gfSection);
	}
	super.sectionHit();

	setOnScripts('curSection', curSection);
	callOnScripts('onSectionHit');
}

#if LUA_ALLOWED
public function startLuasNamed(luaFile:String)
{
	#if MODS_ALLOWED
	var luaToLoad:String = Paths.modFolders(luaFile);
	if (!NativeFileSystem.exists(luaToLoad))
		luaToLoad = Paths.getSharedPath(luaFile);

	if (NativeFileSystem.exists(luaToLoad))
	#elseif sys
	var luaToLoad:String = Paths.getSharedPath(luaFile);
	if (NativeFileSystem.exists(luaToLoad))
	#end
	{
		for (script in luaArray)
			if (script.scriptName == luaToLoad)
				return false;

		new FunkinLua(luaToLoad);
		return true;
	}
	return false;
}
#end

#if HSCRIPT_ALLOWED
public function startHScriptsNamed(scriptFile:String)
{
	#if MODS_ALLOWED
	var scriptToLoad:String = Paths.modFolders(scriptFile);
	if (!NativeFileSystem.exists(scriptToLoad))
		scriptToLoad = Paths.getSharedPath(scriptFile);
	#else
	var scriptToLoad:String = Paths.getSharedPath(scriptFile);
	#end

	if (NativeFileSystem.exists(scriptToLoad))
	{
		if (HScript.instances.exists(scriptToLoad))
			return false;

		initHScript(scriptToLoad);
		return true;
	}
	return false;
}

public function initHScript(file:String)
{
	var newScript:HScript = null;
	try
	{
		newScript = new HScript(null, file);
		if(newScript.exists("onCreate"))
			newScript.call('onCreate');
		trace('initialized hscript interp successfully: $file');
		hscriptArray.push(newScript);
	}
	catch (e:Dynamic)
	{
		addTextToDebug('ERROR ON LOADING ($file) - $e', FlxColor.RED);
		var newScript:HScript = cast(HScript.instances.get(file), HScript);
		if (newScript != null)
			newScript.destroy();
	}
}
#end

// [RSlice] 脚本回调热路径复用只读默认数组: 原实现每次调用都 new [] / [Function_Continue],
// 每帧 onUpdate/onUpdatePost/setOnScripts 会制造大量短命数组垃圾(GC 关闭时直接吃掉堆内存)。
static final EMPTY_EXCLUSIONS:Array<String> = [];
static final DEFAULT_EXCLUDE_VALUES:Array<Dynamic> = [LuaUtils.Function_Continue];

public function callOnScripts(funcToCall:String, args:Array<Dynamic> = null, ignoreStops = false, exclusions:Array<String> = null,
		excludeValues:Array<Dynamic> = null):Dynamic
{
	var returnVal:String = LuaUtils.Function_Continue;
	var hasLua:Bool = false;
	var hasHScript:Bool = false;
	#if LUA_ALLOWED
	hasLua = luaArray.length > 0;
	#end
	#if HSCRIPT_ALLOWED
	hasHScript = hscriptArray.length > 0;
	#end
	if (!hasLua && !hasHScript) return returnVal;

	if (args == null)
		args = [];
	if (exclusions == null)
		exclusions = EMPTY_EXCLUSIONS;
	if (excludeValues == null)
		excludeValues = DEFAULT_EXCLUDE_VALUES;

	var result:Dynamic = hasLua ? callOnLuas(funcToCall, args, ignoreStops, exclusions, excludeValues) : null;
	if (result == null || excludeValues.contains(result))
		if (hasHScript) result = callOnHScript(funcToCall, args, ignoreStops, exclusions, excludeValues);
	return result;
}

public function callOnLuas(funcToCall:String, args:Array<Dynamic> = null, ignoreStops = false, exclusions:Array<String> = null,
		excludeValues:Array<Dynamic> = null):Dynamic
{
	var returnVal:String = LuaUtils.Function_Continue;
	#if LUA_ALLOWED
	if (luaArray.length == 0) return returnVal;
	if (args == null)
		args = [];
	if (exclusions == null)
		exclusions = EMPTY_EXCLUSIONS;
	if (excludeValues == null)
		excludeValues = DEFAULT_EXCLUDE_VALUES;

	var arr:Array<FunkinLua> = null;
	for (script in luaArray)
	{
		if (script.closed)
		{
			if (arr == null) arr = [];
			arr.push(script);
			continue;
		}

		if (exclusions.length > 0 && exclusions.contains(script.scriptName))
			continue;

		var myValue:Dynamic = script.call(funcToCall, args);
		if ((myValue == LuaUtils.Function_StopLua || myValue == LuaUtils.Function_StopAll)
			&& !excludeValues.contains(myValue)
			&& !ignoreStops)
		{
			returnVal = myValue;
			break;
		}

		if (myValue != null && !excludeValues.contains(myValue))
			returnVal = myValue;

		if (script.closed)
		{
			if (arr == null) arr = [];
			arr.push(script);
		}
	}

	if (arr != null)
		for (script in arr)
			luaArray.remove(script);
	#end
	return returnVal;
}

public function callOnHScript(funcToCall:String, args:Array<Dynamic> = null, ?ignoreStops:Bool = false, exclusions:Array<String> = null,
		excludeValues:Array<Dynamic> = null):Dynamic
{
	var returnVal:String = LuaUtils.Function_Continue;

	#if HSCRIPT_ALLOWED
	var len:Int = hscriptArray.length;
	if (len < 1)
		return returnVal;

	if (exclusions == null)
		exclusions = EMPTY_EXCLUSIONS;
	if (excludeValues == null)
		excludeValues = DEFAULT_EXCLUDE_VALUES;

	for (script in hscriptArray)
	{
		@:privateAccess
		if (script == null || !script.exists(funcToCall) || (exclusions.length > 0 && exclusions.contains(script.origin)))
			continue;

		try
		{
			var callValue = script.call(funcToCall, args);
			var myValue:Dynamic = callValue.returnValue;

			if ((myValue == LuaUtils.Function_StopHScript || myValue == LuaUtils.Function_StopAll)
				&& myValue != LuaUtils.Function_Continue
				&& !excludeValues.contains(myValue)
				&& !ignoreStops)
			{
				returnVal = myValue;
				break;
			}

			if (myValue != null && myValue != LuaUtils.Function_Continue && !excludeValues.contains(myValue))
				returnVal = myValue;
		}
		catch (e:Dynamic)
		{
			addTextToDebug('ERROR (${script.origin}: $funcToCall) - $e', FlxColor.RED);
		}
	}
	#end

	return returnVal;
}

public function setOnScripts(variable:String, arg:Dynamic, exclusions:Array<String> = null)
{
	if (exclusions == null)
		exclusions = EMPTY_EXCLUSIONS;
	setOnLuas(variable, arg, exclusions);
	setOnHScript(variable, arg, exclusions);
}

public function setOnLuas(variable:String, arg:Dynamic, exclusions:Array<String> = null)
{
	#if LUA_ALLOWED
	if (luaArray.length == 0) return;
	if (exclusions == null)
		exclusions = EMPTY_EXCLUSIONS;
	for (script in luaArray)
	{
		if (exclusions.length > 0 && exclusions.contains(script.scriptName))
			continue;

		script.set(variable, arg);
	}
	#end
}

public function setOnHScript(variable:String, arg:Dynamic, exclusions:Array<String> = null)
{
	#if HSCRIPT_ALLOWED
	if (hscriptArray.length == 0) return;
	if (exclusions == null)
		exclusions = EMPTY_EXCLUSIONS;
	for (script in hscriptArray)
	{
		if (exclusions.length > 0 && exclusions.contains(script.origin))
			continue;

		script.set(variable, arg);
	}
	#end
}

function strumPlayAnim(isDad:Bool, id:Int, time:Float)
{
	if (isDad && !ClientPrefs.data.opponentLightStrum) return;
	if (!isDad && cpuControlled && !ClientPrefs.data.botLightStrum) return;
	var spr:StrumNote = null;
	if (isDad)
	{
		spr = opponentStrums.members[id];
	}
	else
	{
		spr = playerStrums.members[id];
	}

	if (spr != null)
	{
		spr.playAnim('confirm', true);
		spr.resetAnim = time;
	}
}

public var ratingName:String = '?';
public var ratingPercent:Float;
public var ratingFC:String;

	private function makeIconShadow(icon:HealthIcon):FlxSprite
	{
		var sh:FlxSprite = new FlxSprite(icon.x + 3, icon.y + 4).makeGraphic(Std.int(icon.width), Std.int(icon.height), FlxColor.BLACK);
		sh.alpha = 0.32;
		sh.scrollFactor.set();
		return sh;
	}

	private function updateMeteoricHudExtras(elapsed:Float):Void
	{
		if (iconShadowP1 != null) { iconShadowP1.setPosition(iconP1.x + 3, iconP1.y + 4); iconShadowP1.scale.set(iconP1.scale.x, iconP1.scale.y); iconShadowP1.alpha = iconP1.alpha * 0.3; }
		if (iconShadowP2 != null) { iconShadowP2.setPosition(iconP2.x + 3, iconP2.y + 4); iconShadowP2.scale.set(iconP2.scale.x, iconP2.scale.y); iconShadowP2.alpha = iconP2.alpha * 0.3; }
		npsAccum += elapsed;
		if (npsAccum >= 1.0)
		{
			npsAccum = 0;
			npsValue = npsWindowHits.length;
			if (npsValue > maxNpsValue) maxNpsValue = npsValue;
			npsWindowHits = [];
			if (ClientPrefs.data.showNPS || ClientPrefs.data.scoreBarStyle == 'Custom') updateScoreText();
		}
		if (ClientPrefs.data.showNPS && ClientPrefs.data.scoreBarStyle == 'Default' && scoreTxt != null)
		{
			var extra:String = ' | NPS: ' + npsValue + ' (Max ' + maxNpsValue + ')';
			if (scoreTxt.text.indexOf('NPS:') < 0) scoreTxt.text += extra;
		}
		if (watermarkTxt != null)
		{
			watermarkTxt.visible = !ClientPrefs.data.hideWatermark;
			watermarkTxt.alpha = ClientPrefs.data.watermarkDim ? 0.55 : 1;
		}
		if (judgementCounterTxt != null)
		{
			judgementCounterTxt.visible = ClientPrefs.data.showJudgementCounter;
			if (judgementCounterTxt.visible && ratingsData != null)
			{
				var txt:String = 'Sick: ' + ratingsData[0].hits + '
Good: ' + ratingsData[1].hits + '
Bad: ' + ratingsData[2].hits + '
Shit: ' + ratingsData[3].hits + '
Miss: ' + songMisses;
				if (botDestroyedNotes > 0 || ClientPrefs.data.botMode == 'destroy') txt += '
Destroyed: ' + botDestroyedNotes;
				judgementCounterTxt.text = txt;
			}
		}
		if (noteSidebarBg != null && noteSidebarTxt != null)
		{
			var showSidebar:Bool = ClientPrefs.data.showNoteSidebar;
			noteSidebarBg.visible = showSidebar;
			noteSidebarTxt.visible = showSidebar;
			if (showSidebar)
			{
				noteSidebarAccum += elapsed;
				// [RSlice] 侧边栏 FlxText 每 0.1s 重建会频繁上传文本纹理(大数字/多行时易卡顿)，降为 0.5s 且变化时才重绘
				if (noteSidebarAccum >= 0.5)
				{
					noteSidebarAccum = 0;
					var sidebarStr:String = buildNoteSidebarText();
					if (noteSidebarTxt.text != sidebarStr)
						noteSidebarTxt.text = sidebarStr;
				}
			}
		}
		var hudOnlyOn:Bool = ClientPrefs.data.hudOnly;
		if (gfGroup != null) gfGroup.visible = !hudOnlyOn;
		if (dadGroup != null) dadGroup.visible = !hudOnlyOn;
		if (boyfriendGroup != null) boyfriendGroup.visible = !hudOnlyOn;
		if (hudOnlyOn != lastHudOnlyApplied)
		{
			lastHudOnlyApplied = hudOnlyOn;
			for (m in members)
			{
				if (m is FlxSpriteGroup && m != gfGroup && m != dadGroup && m != boyfriendGroup && m != noteGroup && m != uiGroup && m != comboGroup)
				{
					var sg:FlxSpriteGroup = cast m;
					if (!hudOnlyOn && origSpriteVis.exists(sg)) sg.visible = origSpriteVis.get(sg);
					else if (hudOnlyOn) { origSpriteVis.set(sg, sg.visible); sg.visible = false; }
				}
			}
		}
	}

	private function buildNoteSidebarText():String
	{
		var totalStr:String = formatCount(chartTotalNotes);
		var sb:StringBuf = new StringBuf();
		sb.add('NOTE COUNT');
		sb.add('\nHits:  ' + formatCount(chartNotesHit) + ' / ' + totalStr);
		sb.add('\nCombo: ' + formatCount(combo));
		sb.add('\nMiss:  ' + formatCount(songMisses));
		sb.add('\nTotal: ' + totalStr);
		sb.add('\nRaw:   ' + formatCount(chartRawNotes));
		sb.add('\nClusters: ' + (chartClusterCount > 0 ? formatCount(chartClusterCount) : '-'));
		sb.add('\nParts:    ' + (chartPartCount > 0 ? formatCount(chartPartCount) : '-'));
		return sb.toString();
	}

	private static function formatCount(n:Float):String
	{
		if (n <= 0 || n != n) return '0';
		var ip:Float = Math.ffloor(n + 0.5);
		var digits:Array<String> = [];
		while (ip >= 1)
		{
			var d:Int = Std.int(ip % 10);
			digits.unshift(Std.string(d));
			ip = Math.ffloor(ip / 10);
		}
		var sb:StringBuf = new StringBuf();
		var len:Int = digits.length;
		for (i in 0...len)
		{
			sb.add(digits[i]);
			var rem:Int = len - 1 - i;
			if (rem > 0 && rem % 3 == 0) sb.add(',');
		}
		return sb.toString();
	}

	private var lastHudOnlyApplied:Bool = false;
	private var origSpriteVis:Map<FlxSpriteGroup, Bool> = new Map<FlxSpriteGroup, Bool>();

	private function preRenderNoteAssets():Void
	{
		try
		{
			var skin:String = SONG != null && SONG.arrowSkin != null && SONG.arrowSkin.length > 0 ? SONG.arrowSkin : Note.defaultNoteSkin;
			if (ClientPrefs.data.psych063Mode) skin = Note.defaultNoteSkin;
			Paths.getSparrowAtlas(skin);
			Paths.getSparrowAtlas(Note.defaultNoteSkin + Note.getNoteSkinPostfix());
		}
		catch (e:Dynamic) {}
	}

	#if HSCRIPT_ALLOWED
	private function reloadGlobalHScripts():Void
	{
		for (old in hscriptArray.copy())
		{
			if (old != null && @:privateAccess old.name != null && (old.origin != null ? old.origin : '').indexOf('/scripts/') >= 0)
			{
				old.destroy();
				hscriptArray.remove(old);
			}
		}
		#if MODS_ALLOWED
		for (folder in Mods.directoriesWithFile(Paths.getSharedPath(), 'scripts/'))
		{
			if (NativeFileSystem.exists(folder))
				for (file in NativeFileSystem.readDirectory(folder))
					if (file.toLowerCase().endsWith('.hx'))
						initHScript(folder + file);
		}
		#end
		trace('Hot-reloaded global HScript scripts');
	}
	#end

public function RecalculateRating(badHit:Bool = false, scoreBop:Bool = true)
{
	setOnScripts('score', songScore);
	setOnScripts('misses', songMisses);
	setOnScripts('hits', songHits);
	setOnScripts('combo', combo);

	var ret:Dynamic = callOnScripts('onRecalculateRating', null, true);
	if (ret != LuaUtils.Function_Stop)
	{
		ratingName = '?';
		if (totalPlayed != 0) // Prevent divide by 0
		{
			// Rating Percent
			ratingPercent = Math.min(1, Math.max(0, totalNotesHit / totalPlayed));
			// trace((totalNotesHit / totalPlayed) + ', Total: ' + totalPlayed + ', notes hit: ' + totalNotesHit);

			if (ClientPrefs.data.phigrosRating == 'Phigros')
			{
						ratingName = (ratingsData[2].hits == 0 && ratingsData[3].hits == 0) ? (ratingsData[1].hits == 0 ? 'PHI' : 'V') : (ratingPercent >= 0.9 ? 'S' : (ratingPercent >= 0.8 ? 'A' : (ratingPercent >= 0.7 ? 'B' : (ratingPercent >= 0.6 ? 'C' : 'F'))));
			}
			else
			{
			// Rating Name
			ratingName = ratingStuff[ratingStuff.length - 1][0]; // Uses last string
			if (ratingPercent < 1)
				for (i in 0...ratingStuff.length - 1)
					if (ratingPercent < ratingStuff[i][1])
					{
						ratingName = ratingStuff[i][0];
						break;
					}
			}
		}
		fullComboFunction();
	}
	setOnScripts('rating', ratingPercent);
	setOnScripts('ratingName', ratingName);
	setOnScripts('ratingFC', ratingFC);
	setOnScripts('totalPlayed', totalPlayed);
	setOnScripts('totalNotesHit', totalNotesHit);
	updateScore(badHit, scoreBop); // score will only update after rating is calculated, if it's a badHit, it shouldn't bounce
}

#if ACHIEVEMENTS_ALLOWED
private function checkForAchievement(achievesToCheck:Array<String> = null)
{
	if (chartingMode)
		return;

	var usedPractice:Bool = (ClientPrefs.getGameplaySetting('practice') || ClientPrefs.getGameplaySetting('botplay'));
	if (cpuControlled)
		return;

	for (name in achievesToCheck)
	{
		if (!Achievements.exists(name))
			continue;

		var unlock:Bool = false;
		if (name != WeekData.getWeekFileName() + '_nomiss') // common achievements
		{
			switch (name)
			{
				case 'ur_bad':
					unlock = (ratingPercent < 0.2 && !practiceMode);

				case 'ur_good':
					unlock = (ratingPercent >= 1 && !usedPractice);

				case 'oversinging':
					unlock = (boyfriend.holdTimer >= 10 && !usedPractice);

				case 'hype':
					unlock = (!boyfriendIdled && !usedPractice);

				case 'two_keys':
					unlock = (!usedPractice && keysPressed.length <= 2);

				case 'toastie':
					unlock = (!ClientPrefs.data.cacheOnGPU && !ClientPrefs.data.shaders && ClientPrefs.data.lowQuality && !ClientPrefs.data.antialiasing);

				case 'debugger':
					unlock = (songName == 'test' && !usedPractice);
			}
		}
		else // any FC achievements, name should be "weekFileName_nomiss", e.g: "week3_nomiss";
		{
			if (isStoryMode
				&& campaignMisses + songMisses < 1
				&& Difficulty.getString().toUpperCase() == 'HARD'
				&& storyPlaylist.length <= 1
				&& !changedDifficulty
				&& !usedPractice)
				unlock = true;
		}

		if (unlock)
			Achievements.unlock(name);
	}
}
#end

#if (!flash && sys)
public var runtimeShaders:Map<String, Array<String>> = new Map<String, Array<String>>();

public function createRuntimeShader(shaderName:String):ErrorHandledRuntimeShader
{
	if (!ClientPrefs.data.shaders)
		return new ErrorHandledRuntimeShader(shaderName);

	#if (!flash && MODS_ALLOWED && sys)
	if (!runtimeShaders.exists(shaderName) && !initLuaShader(shaderName))
	{
		FlxG.log.warn('Shader $shaderName is missing!');
		return new ErrorHandledRuntimeShader(shaderName);
	}

	var arr:Array<String> = runtimeShaders.get(shaderName);
	return new ErrorHandledRuntimeShader(shaderName, arr[0], arr[1]);
	#else
	FlxG.log.warn("Platform unsupported for Runtime Shaders!");
	return null;
	#end
}

public function initLuaShader(name:String, ?glslVersion:Int = 120)
{
	if (!ClientPrefs.data.shaders)
		return false;

	#if (MODS_ALLOWED && !flash && sys)
	if (runtimeShaders.exists(name))
	{
		FlxG.log.warn('Shader $name was already initialized!');
		return true;
	}

	for (folder in Mods.directoriesWithFile(Paths.getSharedPath(), 'shaders/'))
	{
		var frag:String = folder + name + '.frag';
		var vert:String = folder + name + '.vert';
		var found:Bool = false;
		if (NativeFileSystem.exists(frag))
		{
			frag = NativeFileSystem.getContent(frag);
			found = true;
		}
		else
			frag = null;

		if (NativeFileSystem.exists(vert))
		{
			vert = NativeFileSystem.getContent(vert);
			found = true;
		}
		else
			vert = null;

		if (found)
		{
			runtimeShaders.set(name, [frag, vert]);
			// trace('Found shader $name!');
			return true;
		}
	}
	#if (LUA_ALLOWED || HSCRIPT_ALLOWED)
	addTextToDebug('Missing shader $name .frag AND .vert files!', FlxColor.RED);
	#else
	FlxG.log.warn('Missing shader $name .frag AND .vert files!');
	#end
	#else
	FlxG.log.warn('This platform doesn\'t support Runtime Shaders!');
	#end
	return false;
}
#end

#if TOUCH_CONTROLS_ALLOWED
public function makeLuaTouchPad(DPadMode:String, ActionMode:String)
{
	if (members.contains(luaTouchPad))
		return;

	if (!variables.exists("luaTouchPad"))
		variables.set("luaTouchPad", luaTouchPad);

	luaTouchPad = new TouchPad(DPadMode, ActionMode);
	luaTouchPad.alpha = ClientPrefs.data.controlsAlpha;
}

public function addLuaTouchPad()
{
	if (luaTouchPad == null || members.contains(luaTouchPad))
		return;

	var target = LuaUtils.getTargetInstance();
	target.insert(target.members.length + 1, luaTouchPad);
}

public function addLuaTouchPadCamera()
{
	if (luaTouchPad != null)
		luaTouchPad.cameras = [luaTpadCam];
}

public function removeLuaTouchPad()
{
	if (luaTouchPad != null)
	{
		luaTouchPad.kill();
		luaTouchPad.destroy();
		remove(luaTouchPad);
		luaTouchPad = null;
	}
}

public function luaTouchPadPressed(button:Dynamic):Bool
{
	if (luaTouchPad != null)
	{
		if (Std.isOfType(button, String))
			return luaTouchPad.buttonPressed(MobileInputID.fromString(button));
		else if (Std.isOfType(button, Array))
		{
			var FUCK:Array<String> = button; // haxe said "You Can't Iterate On A Dyanmic Value Please Specificy Iterator or Iterable *insert nerd emoji*" so that's the only i foud to fix
			var idArray:Array<MobileInputID> = [];
			for (strId in FUCK)
				idArray.push(MobileInputID.fromString(strId));
			return luaTouchPad.anyPressed(idArray);
		}
		else
			return false;
	}
	return false;
}

public function luaTouchPadJustPressed(button:Dynamic):Bool
{
	if (luaTouchPad != null)
	{
		if (Std.isOfType(button, String))
			return luaTouchPad.buttonJustPressed(MobileInputID.fromString(button));
		else if (Std.isOfType(button, Array))
		{
			var FUCK:Array<String> = button;
			var idArray:Array<MobileInputID> = [];
			for (strId in FUCK)
				idArray.push(MobileInputID.fromString(strId));
			return luaTouchPad.anyJustPressed(idArray);
		}
		else
			return false;
	}
	return false;
}

public function luaTouchPadJustReleased(button:Dynamic):Bool
{
	if (luaTouchPad != null)
	{
		if (Std.isOfType(button, String))
			return luaTouchPad.buttonJustReleased(MobileInputID.fromString(button));
		else if (Std.isOfType(button, Array))
		{
			var FUCK:Array<String> = button;
			var idArray:Array<MobileInputID> = [];
			for (strId in FUCK)
				idArray.push(MobileInputID.fromString(strId));
			return luaTouchPad.anyJustReleased(idArray);
		}
		else
			return false;
	}
	return false;
}

public function luaTouchPadReleased(button:Dynamic):Bool
{
	if (luaTouchPad != null)
	{
		if (Std.isOfType(button, String))
			return luaTouchPad.buttonJustReleased(MobileInputID.fromString(button));
		else if (Std.isOfType(button, Array))
		{
			var FUCK:Array<String> = button;
			var idArray:Array<MobileInputID> = [];
			for (strId in FUCK)
				idArray.push(MobileInputID.fromString(strId));
			return luaTouchPad.anyReleased(idArray);
		}
		else
			return false;
	}
	return false;
}
#end
}
