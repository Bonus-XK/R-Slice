package backend;

import flixel.util.FlxSave;
import flixel.input.keyboard.FlxKey;
import flixel.input.gamepad.FlxGamepadInputID;

import states.InitState;

// Add a variable here and it will get automatically saved
@:structInit class SaveVariables {
	// Mobile and Mobile Controls Releated
	public var extraHints:String = "NONE"; // hitbox extra hint option
	public var hitbox2:Bool = true; // hitbox extra button position option
	public var dynamicColors:Bool = true; // yes cause its cool -Karim
	public var controlsAlpha:Float = 0.6;
	public var screensaver:Bool = false;
	public var wideScreen:Bool = false;
	#if android
	public var storageType:String = "EXTERNAL";
	#end
	public var hitboxType:String = "Gradient";
	public var popUpRating:Bool = true;
	public var vsync:Bool = false;
	public var vibrating:Bool = false;

	public var favSongIds:Array<String> = [];
	public var lastFreeplayMod:String = '||bf';


	// ===== Meteoric settings port (2026-12-24) =====

	// ===== Meteoric settings port batch 2 =====
	public var preRenderNotes:Bool = false;
	public var psych063Mode:Bool = false;
	public var luaUse063Compat:Bool = false;
	public var backgroundScale:Float = 1.0;
	public var holdCover:Bool = false;
	public var timeTxtInline:Bool = false;
	public var botplayPill:Bool = false;
	public var updateNotify:Bool = true;
	public var fpsInTitleBar:Bool = false;
	public var fpsColor:String = 'default';
	public var showScrollSpeed:Bool = false;
	public var scriptingEnabled:Bool = false;
	public var scriptingGlobalScripts:Bool = false;
	public var scriptingHotReload:Bool = false;
	public var scriptingSongScripts:Bool = false;
	public var botplayInPauseMenu:Bool = false;
	public var iconShadow:Bool = false;
	public var menuScoreBump:Bool = false;

	public var botMode:String = 'tap';
	public var iconBopStyle:String = 'default';
	public var noteJudgment:String = 'PE';
	public var marvelousJudgement:Bool = false;
	public var msWeightedAccuracy:Bool = false;
	public var phigrosRating:String = 'Default';
	public var themeIndex:Int = 0;
	public var scoreBarStyle:String = 'Default';
	public var scoreTxtFormat:String = 'Score: {score} | Misses: {misses} | Rating: {rank}';
	public var showNPS:Bool = false;
	public var showJudgementCounter:Bool = false;
	// [RSlice] 侧边 Note 数量显示栏（Total/Played/Miss/Raw/Clusters/Parts），可用性能设置开关
	public var showNoteSidebar:Bool = true;
	public var timeBarColorMode:String = 'Default';
	public var newTimeBarStyle:Bool = false;
	public var popupStyle:String = 'classic';
	public var popupDuration:Float = 1.0;
	public var ratingPopups:Bool = true;
	public var comboPopups:Bool = true;
	public var hideWatermark:Bool = false;
	public var watermarkDim:Bool = false;
	public var CustomFade:String = 'banner';
	public var CustomFadeText:Bool = false;
	public var camSmooth:String = 'default';
	public var menuBeatBump:Bool = false;
	public var hudOnly:Bool = false;
	public var enableGC:Bool = true;
	// [RSlice] Parts 组合难度：开启后难度列表追加 Parts（合并全部 <song>-N 分段谱面）
	public var partsMode:Bool = false;
	public var gcBreathing:Bool = false;
	public var optimizeSpawnNote:Bool = false;
	public var fastSort:Bool = false;
	public var limitNotes:Int = 0;
	public var noteUpdateWindow:Int = 0;
	public var lessBotLag:Bool = false;
	public var spawnNoteEvent:Bool = true;
	public var noHitFuncs:Bool = false;
	public var playerLightStrum:Bool = true;
	public var opponentLightStrum:Bool = true;
	public var botLightStrum:Bool = true;

	public var downScroll:Bool = false;
	public var middleScroll:Bool = false;
	public var opponentStrums:Bool = true;
	public var showFPS:Bool = true;
	public var showFPSOpacity:Float = 0.6;
	public var fpsRework:Bool = false;
	public var flashing:Bool = true;
	public var autoPause:Bool = true;
	public var antialiasing:Bool = true;
	public var noteSkin:String = 'Default';
	public var splashSkin:String = 'Psych';
	public var holdSkin:String = 'Vanilla';
	public var splashAlpha:Float = 0.6;
	public var holdSplashAlpha:Float = 0.6;
	public var lowQuality:Bool = false;
	public var shaders:Bool = true;
	public var cacheOnGPU:Bool = #if !switch false #else true #end; //From Stilic (I think he hates us actually)
	public var cacheOnCPU:Bool = #if android false #else true #end;
	public var strictLoadingScreen:Bool = true;
	public var framerate:Int = 60;
	// When enabled, remove the FPS cap by driving the stage at a very high rate.
	// Only meaningful on desktop where vsync is off and the hardware can keep up.
	public var uncapFramerate:Bool = false;
	// [RSlice] 高清渲染：开启 = 原生 Retina/HiDPI 分辨率(2x, 清晰但填充/交换开销约 4 倍)；
	// 关闭 = 1x 高性能模式(画面略糊, 帧率大幅提升, 窗口最大化/录屏时尤其明显)。修改后需重启生效。
	public var highDPIRender:Bool = true;
	public var camZooms:Bool = true;
	public var hideHud:Bool = false;

	public var vsliceMobileControls:Bool = false;
	public var vsliceFreeplayColors:Bool = true;
	public var vsliceResults:Bool = true;
	public var vsliceSpecialCards:Bool = true;
	public var vsliceSmoothBar:Bool = true;
	public var loggingType:String = "None";
	public var vsliceLegacyBar:Bool = false;
	public var vsliceNaughtyness:Bool = #if mobile false #else true #end;
	public var vsliceForceNewTag:Bool = false;

	public var noteOffset:Int = 0;
	public var arrowRGB:Array<Array<FlxColor>> = [
		[0xFFC24B99, 0xFFFFFFFF, 0xFF3C1F56],
		[0xFF00FFFF, 0xFFFFFFFF, 0xFF1542B7],
		[0xFF12FA05, 0xFFFFFFFF, 0xFF0A4447],
		[0xFFF9393F, 0xFFFFFFFF, 0xFF651038]];
	public var arrowRGBPixel:Array<Array<FlxColor>> = [
		[0xFFE276FF, 0xFFFFF9FF, 0xFF60008D],
		[0xFF3DCAFF, 0xFFF4FFFF, 0xFF003060],
		[0xFF71E300, 0xFFF6FFE6, 0xFF003100],
		[0xFFFF884E, 0xFFFFFAF5, 0xFF6C0000]];

	public var ghostTapping:Bool = true;
	public var timeBarType:String = 'Time Left';
	public var scoreZoom:Bool = true;
	public var noReset:Bool = false;
	public var healthBarAlpha:Float = 1;
	public var hitsoundVolume:Float = 0;
	/** Custom hitsound key; audio is loaded on demand from the user's save directory. */
	public var hitsoundName:String = 'hitsound';
	public var pauseMusic:String = 'Tea Time';
	public var checkForUpdates:Bool = true;
	public var comboStacking:Bool = true;
	public var gameplaySettings:Map<String, Dynamic> = [
		'scrollspeed' => 1.0,
		'scrolltype' => 'multiplicative', 
		// anyone reading this, amod is multiplicative speed mod, cmod is constant speed mod, and xmod is bpm based speed mod.
		// an amod example would be chartSpeed * multiplier
		// cmod would just be constantSpeed = chartSpeed
		// and xmod basically works by basing the speed on the bpm.
		// iirc (beatsPerSecond * (conductorToNoteDifference / 1000)) * noteSize (110 or something like that depending on it, prolly just use note.height)
		// bps is calculated by bpm / 60
		// oh yeah and you'd have to actually convert the difference to seconds which I already do, because this is based on beats and stuff. but it should work
		// just fine. but I wont implement it because I don't know how you handle sustains and other stuff like that.
		// oh yeah when you calculate the bps divide it by the songSpeed or rate because it wont scroll correctly when speeds exist.
		// -kade
		'songspeed' => 1.0,
		'healthgain' => 1.0,
		'healthloss' => 1.0,
		'instakill' => false,
		'practice' => false,
		'botplay' => false,
		'opponentplay' => false
	];

	public var comboOffset:Array<Int> = [0, 0, 0, 0];
	public var ratingOffset:Int = 0;
	public var sickWindow:Float = 45.0;
	public var goodWindow:Float = 90.0;
	public var badWindow:Float = 135.0;
	public var safeFrames:Float = 10.0;
	public var guitarHeroSustains:Bool = true;
	public var discordRPC:Bool = true;
	public var loadingScreen:Bool = true;
	public var language:String = 'en-US';
}

class ClientPrefs {
	public static var data:SaveVariables = {};
	public static var defaultData:SaveVariables = {};

	//Every key has two binds, add your key bind down here and then add your control on options/ControlsSubState.hx and Controls.hx
	public static var keyBinds:Map<String, Array<FlxKey>> = [
		//Key Bind, Name for ControlsSubState
		'note_up'		=> [W, UP],
		'note_left'		=> [A, LEFT],
		'note_down'		=> [S, DOWN],
		'note_right'	=> [D, RIGHT],
		
		'ui_up'			=> [W, UP],
		'ui_left'		=> [A, LEFT],
		'ui_down'		=> [S, DOWN],
		'ui_right'		=> [D, RIGHT],
		
		'favorite'		=> [F],
		'bar_left'		=> [Q],
		'bar_right'		=> [E],
		'char_select'	=> [TAB],

		'accept'		=> [SPACE, ENTER],
		'back'			=> [BACKSPACE, ESCAPE],
		'pause'			=> [ENTER, ESCAPE],
		'screenshot'    => [F3],
		'reset'			=> [R],
		
		'volume_mute'	=> [ZERO],
		'volume_up'		=> [NUMPADPLUS, PLUS],
		'volume_down'	=> [NUMPADMINUS, MINUS],
		
		'debug_1'		=> [SEVEN],
		'debug_2'		=> [EIGHT]
	];
	public static var gamepadBinds:Map<String, Array<FlxGamepadInputID>> = [
		'note_up'		=> [DPAD_UP, Y],
		'note_left'		=> [DPAD_LEFT, X],
		'note_down'		=> [DPAD_DOWN, A],
		'note_right'	=> [DPAD_RIGHT, B],
		
		'ui_up'			=> [DPAD_UP, LEFT_STICK_DIGITAL_UP],
		'ui_left'		=> [DPAD_LEFT, LEFT_STICK_DIGITAL_LEFT],
		'ui_down'		=> [DPAD_DOWN, LEFT_STICK_DIGITAL_DOWN],
		'ui_right'		=> [DPAD_RIGHT, LEFT_STICK_DIGITAL_RIGHT],
		
		'favorite'		=> [],
		'bar_left'		=> [],
		'bar_right'		=> [],
		'char_select'		=> [],

		'accept'		=> [A, START],
		'back'			=> [B],
		'pause'			=> [START],
		'screenshot'    => [],
		'reset'			=> [BACK]
	];
	public static var mobileBinds:Map<String, Array<MobileInputID>> = [
		'note_up'		=> [HITBOX_UP],
		'note_left'		=> [HITBOX_LEFT],
		'note_down'		=> [HITBOX_DOWN],
		'note_right'	=> [HITBOX_RIGHT],

		'ui_up'			=> [UP],
		'ui_left'		=> [LEFT],
		'ui_down'		=> [DOWN],
		'ui_right'		=> [RIGHT],

		'favorite'		=> [F],
		'bar_left'		=> [NONE],
		'bar_right'		=> [NONE],

		'accept'		=> [A],
		'back'			=> [B],
		'pause'			=> [P],
		'screenshot'    => [NONE],
		'reset'			=> [NONE]
	];
	public static var defaultMobileBinds:Map<String, Array<MobileInputID>> = null;
	public static var defaultKeys:Map<String, Array<FlxKey>> = null;
	public static var defaultButtons:Map<String, Array<FlxGamepadInputID>> = null;

	public static function resetKeys(controller:Null<Bool> = null) //Null = both, False = Keyboard, True = Controller
	{
		if(controller != true)
			for (key in keyBinds.keys())
				if(defaultKeys.exists(key))
					keyBinds.set(key, defaultKeys.get(key).copy());

		if(controller != false)
			for (button in gamepadBinds.keys())
				if(defaultButtons.exists(button))
					gamepadBinds.set(button, defaultButtons.get(button).copy());
	}

	public static function clearInvalidKeys(key:String)
	{
		var keyBind:Array<FlxKey> = keyBinds.get(key);
		var gamepadBind:Array<FlxGamepadInputID> = gamepadBinds.get(key);
		var mobileBind:Array<MobileInputID> = mobileBinds.get(key);
		while(keyBind != null && keyBind.contains(NONE)) keyBind.remove(NONE);
		while(gamepadBind != null && gamepadBind.contains(NONE)) gamepadBind.remove(NONE);
		while(mobileBind != null && mobileBind.contains(NONE)) mobileBind.remove(NONE);
	}

	public static function loadDefaultKeys()
	{
		defaultKeys = keyBinds.copy();
		defaultButtons = gamepadBinds.copy();
		defaultMobileBinds = mobileBinds.copy();
	}

	public static function validateMeteoricSettings():Void
	{
		if (['tap', 'destroy'].indexOf(data.botMode) < 0) data.botMode = 'tap';
		if (['default', 'none', 'pulse', 'alternate', 'nod', 'hop', 'squash', 'ke'].indexOf(data.iconBopStyle) < 0) data.iconBopStyle = 'default';
		if (['PE', 'KE'].indexOf(data.noteJudgment) < 0) data.noteJudgment = 'PE';
		if (['Default', 'Phigros'].indexOf(data.phigrosRating) < 0) data.phigrosRating = 'Default';
		if (data.themeIndex < 0 || data.themeIndex >= 10) data.themeIndex = 0;
		if (['Default', 'Custom'].indexOf(data.scoreBarStyle) < 0) data.scoreBarStyle = 'Default';
		if (data.scoreTxtFormat == null || data.scoreTxtFormat.replace(" ", "").length == 0) data.scoreTxtFormat = defaultData.scoreTxtFormat;
		if (['Default', 'Opponent'].indexOf(data.timeBarColorMode) < 0) data.timeBarColorMode = 'Default';
		if (backend.PopupAnim.CHOICES.indexOf(data.popupStyle) < 0) data.popupStyle = 'classic';
		if (!(data.popupDuration >= 0.5 && data.popupDuration <= 2.0)) data.popupDuration = 1.0;
		if (['banner', 'fade', 'move', 'meteor', 'star'].indexOf(data.CustomFade) < 0) data.CustomFade = 'banner';
		if (['default', 'fast', 'normal', 'smooth'].indexOf(data.camSmooth) < 0) data.camSmooth = 'default';
		if (data.limitNotes < 0) data.limitNotes = 0;
		if (data.noteUpdateWindow < 0) data.noteUpdateWindow = 0;
		if (!(data.backgroundScale >= 0.25 && data.backgroundScale <= 1.0)) data.backgroundScale = 1.0;
		if (['default', 'green', 'cyan', 'blue', 'red', 'yellow', 'white', 'rainbow'].indexOf(data.fpsColor) < 0) data.fpsColor = 'default';
	}

	public static function cameraSmoothLerp(elapsed:Float):Float
	{
		var strength:Float = -1;
		switch (data.camSmooth)
		{
			case 'fast': strength = 9.2;
			case 'normal': strength = 5.7;
			case 'smooth': strength = 3.63;
			default: return 0.04;
		}
		if (elapsed <= 0) return 0.04;
		return FlxMath.bound(1 - Math.exp(-strength / 60), 0.0001, 1);
	}

	public static function saveSettings() {
		for (key in Reflect.fields(data))
			Reflect.setField(FlxG.save.data, key, Reflect.field(data, key));

		#if ACHIEVEMENTS_ALLOWED Achievements.save(); #end
		FlxG.save.flush();

		//Placing this in a separate save so that it can be manually deleted without removing your Score and stuff
		var save:FlxSave = new FlxSave();
		save.bind('controls_v3', CoolUtil.getSavePath());
		save.data.keyboard = keyBinds;
		save.data.gamepad = gamepadBinds;
		save.data.mobile = mobileBinds;
		save.flush();
		FlxG.log.add("Settings saved!");
	}

	public static function loadPrefs() {
		#if ACHIEVEMENTS_ALLOWED Achievements.load(); #end

		for (key in Reflect.fields(data))
			if (key != 'gameplaySettings' && Reflect.hasField(FlxG.save.data, key))
				Reflect.setField(data, key, Reflect.field(FlxG.save.data, key));
		// Do not trust a hand-edited save path or a clip removed since the last session.
		if (!Std.isOfType(data.hitsoundName, String) || (data.hitsoundName != 'hitsound'
			&& backend.HitsoundDomain.discover().indexOf(data.hitsoundName) < 0))
			data.hitsoundName = 'hitsound';
		
		validateMeteoricSettings();
		#if cpp
		try { cpp.vm.Gc.enable(data.enableGC); } catch (e:Dynamic) {}
		#end
		try { states.freeplay.DesignTokens.applyTheme(data.themeIndex, false, false); } catch (e:Dynamic) {}
		if(Main.debugDisplay != null){
			Main.debugDisplay.isAdvanced = data.fpsRework;
			if (data.fpsInTitleBar) Main.debugDisplay.visible = false;
			Main.debugDisplay.visible = data.showFPSOpacity != 0;
			Main.debugDisplay.backgroundOpacity = data.showFPSOpacity;
			
		}

		#if (!html5 && !switch)
		FlxG.autoPause = ClientPrefs.data.autoPause;

		if(FlxG.save.data.framerate == null) {
			final refreshRate:Int = FlxG.stage.application.window.displayMode.refreshRate;
			data.framerate = Std.int(FlxMath.bound(refreshRate, 60, 100000));
		}
		#end

		#if desktop
		// Clamp the saved framerate so a stale/hand-edited value can't break the stage timer.
		if(data.framerate < 30) data.framerate = 30;
		if(data.framerate > 100000) data.framerate = 100000;
		applyFramerate();
		applyHighDPIRenderMode();
		#else
		if(data.framerate > FlxG.drawFramerate)
		{
			FlxG.updateFramerate = data.framerate;
			FlxG.drawFramerate = data.framerate;
		}
		else
		{
			FlxG.drawFramerate = data.framerate;
			FlxG.updateFramerate = data.framerate;
		}
		#end

		if(FlxG.save.data.gameplaySettings != null)
		{
			var savedMap:Map<String, Dynamic> = FlxG.save.data.gameplaySettings;
			for (name => value in savedMap)
				data.gameplaySettings.set(name, value);
		}
		
		// flixel automatically saves your volume!
		if(FlxG.save.data.volume != null)
			FlxG.sound.volume = FlxG.save.data.volume;
		if (FlxG.save.data.mute != null)
			FlxG.sound.muted = FlxG.save.data.mute;

		#if DISCORD_ALLOWED DiscordClient.check(); #end

		// controls on a separate save file
		var save:FlxSave = new FlxSave();
		save.bind('controls_v3', CoolUtil.getSavePath(),(rawSave,error) ->{
			trace("Couldn't load controls. Discarding..");
			return {};
		});
		if(save != null)
		{
			if(save.data.keyboard != null)
			{
				var loadedControls:Map<String, Array<FlxKey>> = save.data.keyboard;
				for (control => keys in loadedControls)
					if(keyBinds.exists(control)) keyBinds.set(control, keys);
			}
			if(save.data.gamepad != null)
			{
				var loadedControls:Map<String, Array<FlxGamepadInputID>> = save.data.gamepad;
				for (control => keys in loadedControls)
					if(gamepadBinds.exists(control)) gamepadBinds.set(control, keys);
			}
			if(save.data.mobile != null) {
					var loadedControls:Map<String, Array<MobileInputID>> = save.data.mobile;
					for (control => keys in loadedControls)
						if(mobileBinds.exists(control)) mobileBinds.set(control, keys);
			}
			reloadVolumeKeys();
		}
	}

	/**
	 * Applies the framerate cap setting. When the cap is disabled, the stage is
	 * driven at 100000 FPS (a soft ceiling far above any display) so the game
	 * renders as fast as the hardware allows; the value is otherwise restored
	 * from the saved framerate preference.
	 */
	public static function applyFramerate()
	{
		#if desktop
		var target:Int = data.uncapFramerate ? 100000 : data.framerate;
		if(target < 30) target = 30;
		FlxG.updateFramerate = target;
		FlxG.drawFramerate = target;
		#end
	}

	/**
	 * [RSlice] 高清渲染开关 → 可执行文件旁 meteoric_dpi_mode.txt
	 * ('1' = 2x 高清 / '0' = 1x 高性能)，由 lime 原生层在创建窗口时读取(SDL_WINDOW_HIGH_PIXEL_DENSITY)。
	 * 修改后需重启游戏生效。
	 */
	public static function applyHighDPIRenderMode()
	{
		#if (sys && !mobile)
		try
		{
			var modeFile:String = haxe.io.Path.directory(Sys.programPath()) + '/meteoric_dpi_mode.txt';
			sys.io.File.saveContent(modeFile, data.highDPIRender ? '1' : '0');
		}
		catch (e:Dynamic) {}
		#end
	}

	inline public static function getGameplaySetting(name:String, defaultValue:Dynamic = null, ?customDefaultValue:Bool = false):Dynamic
	{
		if(!customDefaultValue) defaultValue = defaultData.gameplaySettings.get(name);
		return /*PlayState.isStoryMode ? defaultValue : */ (data.gameplaySettings.exists(name) ? data.gameplaySettings.get(name) : defaultValue);
	}

	public static function reloadVolumeKeys()
	{
		InitState.muteKeys = keyBinds.get('volume_mute').copy();
		InitState.volumeDownKeys = keyBinds.get('volume_down').copy();
		InitState.volumeUpKeys = keyBinds.get('volume_up').copy();
		toggleVolumeKeys(true);
	}
	public static function toggleVolumeKeys(?turnOn:Bool = true)
	{
		final emptyArray = [];
		FlxG.sound.muteKeys = (!Controls.instance.mobileC && turnOn) ? InitState.muteKeys : emptyArray;
		FlxG.sound.volumeDownKeys = (!Controls.instance.mobileC && turnOn) ? InitState.volumeDownKeys : emptyArray;
		FlxG.sound.volumeUpKeys = (!Controls.instance.mobileC && turnOn) ? InitState.volumeUpKeys : emptyArray;
	}
}
