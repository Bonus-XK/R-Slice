package options;

import flixel.FlxBasic;
import objects.CjkText;

import mobile.backend.MobileScaleMode;
import backend.crash.UserErrorSubstate;
import backend.StageData;
import flixel.FlxObject;

class OptionsState extends MusicBeatState
{
	var options:Array<String> = [
		'Note Colors',
		'Controls',
		'Adjust Delay and Combo',
		'Graphics',
		'Visuals',
		'Gameplay',
		'Judgment',
		'Interface',
		'Effects',
		'Performance',
		'Programming',
		'RSlice Options',
		'V-Slice Options',
		#if TRANSLATIONS_ALLOWED  'Language', #end
		#if (TOUCH_CONTROLS_ALLOWED || mobile)'Mobile Options' #end
	];
	private var grpOptions:FlxTypedGroup<FlxBasic>;
	private static var curSelected:Int = 0;
	private static var curSelectedPartial:Float = 0;
	public static var menuBG:FlxSprite;
	public static var onPlayState:Bool = false;
	var exiting:Bool = false;

	// per-category accent colors, cycled over `options` (redesign: background eases towards them)
	static var accentColors:Array<FlxColor> = [
		0xFFc558a8, // Note Colors
		0xFF5b8cc5, // Controls
		0xFFc5a15b, // Adjust Delay and Combo
		0xFF5bc58a, // Graphics
		0xFF8a5bc5, // Visuals
		0xFFc55b5b, // Gameplay
		0xFFb05bc5, // RSlice Options
		0xFF5bc5c5, // V-Slice Options
		0xFFc5c55b, // Language
		0xFF7bc55b  // Mobile Options
	];
	var bg:FlxSprite;
	var titleText:FlxBasic;
	var cnTitle:CjkText = null;
	var descText:FlxText;
	var lastShownDesc:String = null;
	// centered X of every entry (Alphabet.startPosition is not updated by screenCenter)
	var baseXs:Array<Float> = [];

	private var mainCam:FlxCamera;
	public static var funnyCam:FlxCamera;
	private var camFollow:FlxObject;
	private var camFollowPos:FlxObject;

	function openSelectedSubstate(label:String) {
		exiting = true; // reset in closeSubState
		// quick cosmetic fade-out; substate opens SYNCHRONOUSLY (deferred opening races with transition closes)
		for (num => item in grpOptions.members)
			FlxTween.tween(item, {alpha: 0, x: baseXs[num]}, 0.15, {ease: FlxEase.quadIn});
		FlxTween.tween(titleText, {alpha: 0}, 0.12, {ease: FlxEase.quadIn});
		FlxTween.tween(descText, {alpha: 0}, 0.1, {ease: FlxEase.quadIn});

		if (label != "Adjust Delay and Combo")
			funnyCam.visible = persistentUpdate = false;

		switch(label)
		{
			case 'Note Colors':
				openSubState(new options.NotesColorSubState());
			case 'Controls':
				if (controls.mobileC)
				{
					funnyCam.visible = persistentUpdate = true;
					UserErrorSubstate.makeMessage("Unsupported controls", 
					"You don't need to go there on mobile!\n\nIf you wish to go there anyway\nSet 'Mobile Controls Opacity' to 0%");
				}
				else
					openSubState(new options.ControlsSubState());
			case 'Graphics':
				openSubState(new options.GraphicsSettingsSubState());
			case 'Visuals':
				openSubState(new options.VisualsSettingsSubState());
			case 'Gameplay':
				openSubState(new options.GameplaySettingsSubState());
			case 'Judgment':
				openSubState(new options.JudgmentSettingsSubState());
			case 'Interface':
				openSubState(new options.InterfaceSettingsSubState());
			case 'Effects':
				openSubState(new options.EffectsSettingsSubState());
			case 'Performance':
				openSubState(new options.PerformanceSettingsSubState());
			case 'Programming':
				openSubState(new options.ProgrammingSettingsSubState());
			case 'Adjust Delay and Combo':
				MusicBeatState.switchState(new options.NoteOffsetState());
			case 'RSlice Options':
				openSubState(new RSliceSubState());
			case 'V-Slice Options':
				openSubState(new VSliceSubState());
			#if (TOUCH_CONTROLS_ALLOWED || mobile)
			case 'Mobile Options':
				openSubState(new mobile.options.MobileOptionsSubState());
			#end
			#if TRANSLATIONS_ALLOWED
			case 'Language':
				openSubState(new options.LanguageSubState());
			#end
		}
	}

	override function create()
	{
		mainCam = initPsychCamera();
		funnyCam = new FlxCamera();
		funnyCam.bgColor.alpha = 0;
		FlxG.cameras.add(funnyCam, false);

		camFollow = new FlxObject(0, 0, 1, 1);
		camFollowPos = new FlxObject(0, 0, 1, 1);
		add(camFollow);
		add(camFollowPos);
		FlxG.cameras.list[FlxG.cameras.list.indexOf(funnyCam)].follow(camFollowPos);

		#if DISCORD_ALLOWED
		DiscordClient.changePresence("Options Menu", null);
		#end

		bg = new FlxSprite().loadGraphic(Paths.image('menuDesat'));
		bg.antialiasing = ClientPrefs.data.antialiasing;
		bg.color = accentColors[curSelected % accentColors.length];
		bg.setGraphicSize(Std.int(bg.width * 1.175));
		bg.updateHitbox();

		bg.screenCenter();
		add(bg);

		if (Language.isChinese()) {
			cnTitle = new CjkText(60, 30, Language.getPhrase('options_title', 'Options'), 36, true);
			cnTitle.scrollFactor.set();
			titleText = cnTitle;
		} else titleText = new Alphabet(0, 30, Language.getPhrase('options_title', 'Options'), true);
		var titleSprite:FlxSprite = cast titleText;
		if (cnTitle == null)
		{
			// Alphabet.setScale keeps scaleX/scaleY in sync with scale.x/y;
			// writing scale directly leaves letter spacing unscaled.
			cast(titleText, Alphabet).setScale(0.6);
			titleSprite.screenCenter(X);
		}
		else
		{
			// FlxText.get_width regenerates the bitmap first, so centering
			// AFTER scaling yields the true scaled width.
			titleSprite.scale.set(0.6, 0.6);
			titleSprite.screenCenter(X);
		}
		titleSprite.alpha = 0;
		titleSprite.y -= 60;
		titleSprite.cameras = [funnyCam];
		titleSprite.scrollFactor.set(0, 0); // funnyCam scrolls; pin title to screen
		add(titleText);
		if (cnTitle != null) cnTitle.cameras = [funnyCam];
		FlxTween.tween(titleSprite, {alpha: 0.6, y: 30}, 0.5, {ease: FlxEase.quartOut, startDelay: 0.05});

		grpOptions = new FlxTypedGroup<FlxBasic>();
		add(grpOptions);

		var isCn:Bool = Language.isChinese();
		var itemGap:Float = 92;
		var firstY:Float = 168;
		for (num => option in options)
		{
			var optionText:Dynamic = isCn
				? new CjkText(120, 0, Language.getPhrase('options_$option', option), 34, true)
				: new Alphabet(0, 0, Language.getPhrase('options_$option', option), true);
			optionText.isMenuItem = true;
			optionText.changeX = false;
			optionText.changeY = false;
			var optionSprite:FlxSprite = cast optionText;
			if (!isCn)
			{
				optionText.screenCenter();
				optionSprite.x -= MobileScaleMode.gameCutoutSize.x / 2;
				optionSprite.y = firstY + num * itemGap;
			}
			else
			{
				// center CJK items like the English ones instead of a fixed left column
				optionText.setScale(0.9);
				optionSprite.y = firstY + num * itemGap;
				optionSprite.updateHitbox();
				optionSprite.screenCenter(X);
			}
			optionText.startPosition.set(optionSprite.x, optionSprite.y);
			optionSprite.cameras = [funnyCam];
			optionSprite.alpha = 0;
			optionText.setScale(0.9);
			optionSprite.y += 140;
			baseXs.push(optionSprite.x);
			grpOptions.add(optionText);

			FlxTween.tween(optionSprite, {y: optionSprite.y - 140}, 0.55, {ease: FlxEase.quartOut, startDelay: 0.12 + num * 0.045});
		}

		// bottom description text
		var txtWidthOffset:Float = Math.max(MobileScaleMode.gameCutoutSize.x / 2, 50);
		descText = new FlxText(txtWidthOffset, 0, FlxG.width - (txtWidthOffset * 2), "", 28);
		descText.setFormat(Paths.font(Language.isChinese() ? "future.ttf" : "vcr.ttf"), 28, FlxColor.WHITE, CENTER, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
		descText.borderSize = 2.4;
		descText.scrollFactor.set();
		descText.cameras = [funnyCam];
		descText.alpha = 0;
		descText.y = FlxG.height - 58;
		add(descText);

		changeSelection(0,true);
		ClientPrefs.saveSettings();

		#if TOUCH_CONTROLS_ALLOWED
		addTouchPad('UP_DOWN', 'A_B');

		var button = new TouchZone(90,270,FlxG.width,100,FlxColor.PURPLE);
		
		var scroll = new ScrollableObject(-0.01,100,0,FlxG.width-200,FlxG.height,button);
		scroll.onPartialScroll.add(delta -> changeSelection(delta,false));
		// scroll.onFullScroll.add(delta -> {
		// 	FlxG.sound.play(Paths.sound('scrollMenu'), 0.4);
		// });
        scroll.onFullScrollSnap.add(() ->changeSelection(0,true));
		scroll.onTap.add(() ->{
			openSelectedSubstate(options[curSelected]);
		});
		add(scroll);
		add(button);
		#end
		
		super.create();
	}

	override function closeSubState()
	{
		super.closeSubState();
		ClientPrefs.saveSettings();
		#if DISCORD_ALLOWED
		DiscordClient.changePresence("Options Menu", null);
		#end
		controls.isInSubstate = false;
		persistentUpdate = funnyCam.visible = true;
		exiting = false;

		// fade the main menu back in
		FlxTween.tween(cast(titleText, FlxSprite), {alpha: 0.6}, 0.3, {ease: FlxEase.quartOut, startDelay: 0.05});
		FlxTween.tween(descText, {alpha: 1}, 0.3, {ease: FlxEase.quartOut, startDelay: 0.05});
		for (num => item in grpOptions.members)
			FlxTween.tween(cast(item, FlxSprite), {alpha: num == curSelected ? 1 : 0.55}, 0.25, {ease: FlxEase.quartOut});
		
		#if TOUCH_CONTROLS_ALLOWED
		removeTouchPad();
		addTouchPad('UP_DOWN', 'A_B');
		#end
	}

	override function update(elapsed:Float) {
		super.update(elapsed);
		if(exiting) return;

		if (controls.UI_UP_P){
			FlxG.sound.play(Paths.sound('scrollMenu'));
			changeSelection(-1,true);
		}
		if (controls.UI_DOWN_P){
			FlxG.sound.play(Paths.sound('scrollMenu'));
			changeSelection(1,true);
		}

		var lerpVal:Float = Math.max(0, Math.min(1, elapsed * 7.5));
		camFollowPos.setPosition(635, FlxMath.lerp(camFollowPos.y, camFollow.y, lerpVal));

		// smooth item visuals + background accent ease (redesign)
		smoothItemVisuals(elapsed);
		if (bg != null)
			bg.color = FlxColor.interpolate(bg.color, accentColors[curSelected % accentColors.length], Math.max(0, Math.min(1, elapsed * 3)));

		#if !mobile
		if (FlxG.mouse.wheel != 0) changeSelection(-FlxG.mouse.wheel, true);
		#end

		if (controls.BACK)
		{
			FlxG.sound.play(Paths.sound('cancelMenu'));
			exiting = false;
			if(onPlayState)
			{
				StageData.loadDirectory(PlayState.SONG);
				LoadingState.loadAndSwitchState(new PlayState());
				FlxG.sound.music.volume = 0;
			}
			else MusicBeatState.switchState(new MainMenuState());
		}
		else if (controls.ACCEPT) openSelectedSubstate(options[curSelected]);
	}
	
	function changeSelection(delta:Float,usePrecision:Bool = false) {
		if(usePrecision) {
			if(delta != 0) FlxG.sound.play(Paths.sound('scrollMenu'), 0.4);
			curSelected =  FlxMath.wrap(curSelected + Std.int(delta), 0, options.length - 1);
			curSelectedPartial = curSelected;
		}
		else {
			curSelectedPartial = FlxMath.bound(curSelectedPartial + delta, 0, options.length - 1);
			if(curSelected != Math.round(curSelectedPartial)) FlxG.sound.play(Paths.sound('scrollMenu'), 0.4);
			curSelected = Math.round(curSelectedPartial);
		}
		for (num => item in grpOptions.members)
		{
			if (item is Alphabet) cast(item, Alphabet).targetY = num - curSelectedPartial;
			else if (item is CjkText) cast(item, CjkText).targetY = num - curSelectedPartial;
			if (num == curSelected)
			{
				var thing:Float = grpOptions.members.length > 6 ? grpOptions.members.length * 2 : 0;
				var partialDiff = (curSelectedPartial-curSelected);
				if(partialDiff > 0 && grpOptions.length > curSelected+1){
					var nextItem:FlxSprite = cast grpOptions.members[curSelected+1];
					var camY = FlxMath.lerp(cast(item, FlxSprite).y, nextItem.y, partialDiff);
					camFollow.setPosition(635, camY + 100 - thing);
				}
				else if(partialDiff < 0 && 0 <= curSelected-1) {
					 var prevItem:FlxSprite = cast grpOptions.members[curSelected-1];
					 var camY = FlxMath.lerp(prevItem.y, cast(item, FlxSprite).y, 1+partialDiff);
					 camFollow.setPosition(635, camY + 100 - thing);
				}
				else camFollow.setPosition(635, cast(item, FlxSprite).y + 100 - thing);
			}
		}

		// smooth scale + x-shift tweens (Alphabet.scaleX/scaleY setters re-layout letters)
		for (num => item in grpOptions.members)
		{
			var isSel:Bool = (num == curSelected);
			if (item is CjkText)
			{
				var ct:CjkText = cast item;
				FlxTween.cancelTweensOf(ct, ['scale']);
				FlxTween.tween(ct.scale, {x: isSel ? 1.08 : 0.9, y: isSel ? 1.08 : 0.9}, 0.22, {ease: FlxEase.quartOut});
			}
			else
			{
				var alpha:Alphabet = cast item;
				FlxTween.cancelTweensOf(alpha, ['scaleX', 'scaleY']);
				FlxTween.tween(alpha, {scaleX: isSel ? 1.08 : 0.9, scaleY: isSel ? 1.08 : 0.9}, 0.22, {ease: FlxEase.quartOut});
			}
		}

		refreshDescription();
	}

	function refreshDescription()
	{
		if (descText == null) return;
		var option:String = options[curSelected];
		var fallbackDesc:String = switch (option) {
			case 'Judgment': 'Judgment modes, hit sounds, timing windows and accuracy';
			case 'Interface': 'Theme, score bar format, popups and watermarks';
			case 'Effects': 'Transition styles, camera smoothing and menu beat bumps';
			case 'Performance': 'GC control and large-chart runtime optimizations';
			case 'Programming': 'Lua 0.6.3 compatibility, 0.6.3 mode and scripting switches';
			default: '';
		};
		var desc:String = Language.getPhrase('optionsDesc_$option', fallbackDesc);

		if (lastShownDesc != desc)
		{
			lastShownDesc = desc;
			FlxTween.cancelTweensOf(descText);
			FlxTween.tween(descText, {alpha: 0, y: FlxG.height - 58 + 14}, 0.12, {
				ease: FlxEase.quadOut,
				onComplete: _ -> {
					descText.text = desc;
					descText.y = FlxG.height - 58 + 14;
					if (desc != '')
						FlxTween.tween(descText, {alpha: 1, y: FlxG.height - 58}, 0.25, {ease: FlxEase.quartOut});
				}
			});
		}
	}

	// smooth x/alpha per frame; driven by partial selection
	function smoothItemVisuals(elapsed:Float)
	{
		if (baseXs == null) return;
		var lerpVal:Float = Math.max(0, Math.min(1, elapsed * 6));
		for (num => item in grpOptions.members)
		{
			var distance:Float = num - curSelectedPartial;
			var isSel:Bool = (num == curSelected);

			var spr:FlxSprite = cast item;
			var targetX:Float = baseXs[num] + (isSel ? 40 : 0);
			spr.x = FlxMath.lerp(spr.x, targetX, lerpVal);

			var targetAlpha:Float = isSel ? 1 : 0.55;
			if (Math.abs(distance) > 3.5) targetAlpha = 0.25;
			spr.alpha = FlxMath.lerp(spr.alpha, targetAlpha, lerpVal);
		}
	}

	override function destroy()
	{
		ClientPrefs.loadPrefs();
		super.destroy();
	}
}
