package options;

import flixel.FlxBasic;
import objects.CjkText;

import mobile.backend.MobileScaleMode;
import mobile.objects.TouchZone;
import flixel.input.keyboard.FlxKey;
import flixel.input.gamepad.FlxGamepad;
import flixel.input.gamepad.FlxGamepadInputID;
import flixel.input.gamepad.FlxGamepadManager;
import objects.CheckboxThingie;
import objects.AttachedText;
import options.Option;
import backend.InputFormatter;
import mobile.options.MobileOptionsSubState;

class BaseOptionsMenu extends MusicBeatSubstate
{
	private var curOption:Option = null;
	private var curSelected:Int = 0;
	private var curSelectedPartial:Float = 0;
	private var optionsArray:Array<Option>;

	private var grpOptions:FlxTypedGroup<FlxBasic>;
	private var checkboxGroup:FlxTypedGroup<CheckboxThingie>;
	private var grpTexts:FlxTypedGroup<AttachedText>;

	private var descBox:FlxSprite;
	private var descText:FlxText;
	// top navigation bar: translucent strip + accent underline + category description
	var navBar:FlxSprite;
	var navAccent:FlxSprite;
	var navDescText:FlxText;

	public var title:String;
	public var rpcTitle:String;
	// one-line category description shown in the top navigation bar
	public var navDesc:String;

	public var bg:FlxSprite;
	var titleText:Alphabet;
	var cnTitle:CjkText = null;
	// centered X of every option entry, cached before adding (Alphabet.startPosition is not updated by screenCenter)
	var baseXs:Array<Float> = [];
	// cycling accent palette, mirrors OptionsState
	static var palette:Array<FlxColor> = [
		0xFFc558a8, 0xFF5b8cc5, 0xFFc5a15b, 0xFF5bc58a, 0xFF8a5bc5,
		0xFFc55b5b, 0xFFb05bc5, 0xFF5bc5c5, 0xFFc5c55b, 0xFF7bc55b
	];

	public function new()
	{
		controls.isInSubstate = true;

		super();

		if (title == null)
			title = 'Options';
		if (rpcTitle == null)
			rpcTitle = 'Options Menu';
		if (navDesc == null)
			navDesc = Language.getPhrase('options_nav_default', 'Adjust how the game behaves');

		#if DISCORD_ALLOWED
		DiscordClient.changePresence(rpcTitle, null);
		#end

		bg = new FlxSprite().loadGraphic(Paths.image('menuDesat'));
		bg.color = 0xFFea71fd;
		bg.setGraphicSize(Std.int(bg.width * 1.175));
		bg.screenCenter();
		bg.antialiasing = ClientPrefs.data.antialiasing;
		add(bg);
		// entrance: fade the whole page in over the parent's last frame
		bg.alpha = 0;
		FlxTween.tween(bg, {alpha: 1}, 0.4, {ease: FlxEase.quadOut});

		// avoids lagspikes while scrolling through menus!
		grpOptions = new FlxTypedGroup<FlxBasic>();
		add(grpOptions);

		grpTexts = new FlxTypedGroup<AttachedText>();
		add(grpTexts);

		checkboxGroup = new FlxTypedGroup<CheckboxThingie>();
		add(checkboxGroup);

		descBox = new FlxSprite().makeGraphic(1, 1, FlxColor.BLACK);
		descBox.alpha = 0;
		add(descBox);

		// --- top navigation bar: category name on top, description below it, both left-aligned ---
		navBar = new FlxSprite().makeGraphic(1, 1, FlxColor.BLACK);
		navBar.scale.set(FlxG.width, 130);
		navBar.updateHitbox();
		navBar.x = 0;
		navBar.y = 0;
		navBar.alpha = 0;
		add(navBar);
		FlxTween.tween(navBar, {alpha: 0.45}, 0.4, {ease: FlxEase.quadOut});

		navAccent = new FlxSprite().makeGraphic(1, 1, FlxColor.WHITE);
		navAccent.scale.set(FlxG.width, 4);
		navAccent.updateHitbox();
		navAccent.x = 0;
		navAccent.y = 130;
		navAccent.color = bg.color;
		add(navAccent);

		if (Language.isChinese())
		{
			cnTitle = new CjkText(30, 16, title, 34, true);
			cnTitle.alpha = 0;
			cnTitle.scrollFactor.set();
			add(cnTitle);
			FlxTween.tween(cnTitle, {alpha: 0.95}, 0.45, {ease: FlxEase.quartOut});
		}
		else
		{
			titleText = new Alphabet(30, 12, title, true);
			titleText.setScale(0.55);
			titleText.alpha = 0;
			titleText.scrollFactor.set();
			titleText.x -= 60;
			add(titleText);
			FlxTween.tween(titleText, {alpha: 0.9, x: titleText.x + 60}, 0.45, {ease: FlxEase.quartOut, startDelay: 0.05});
		}

		var txtWidthOffset:Float = Math.max(MobileScaleMode.gameCutoutSize.x / 2,50);

		navDescText = new FlxText(30, 86, FlxG.width - 60, Language.getPhrase('options_nav_' + rpcTitle, navDesc), 20);
		navDescText.setFormat(Paths.font(Language.isChinese() ? "future.ttf" : "vcr.ttf"), 20, FlxColor.WHITE, LEFT, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
		navDescText.scrollFactor.set();
		navDescText.borderSize = 1.6;
		navDescText.alpha = 0;
		add(navDescText);
		FlxTween.tween(navDescText, {alpha: 0.85}, 0.4, {ease: FlxEase.quadOut, startDelay: 0.12});

		descText = new FlxText(txtWidthOffset, FlxG.height - 60, FlxG.width-(txtWidthOffset*2), "", 28);
		descText.setFormat(Paths.font(Language.isChinese() ? "future.ttf" : "vcr.ttf"), Language.isChinese() ? 22 : 28, FlxColor.WHITE, CENTER, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
		descText.scrollFactor.set();
		descText.borderSize = 2.4;
		descText.alpha = 0;
		add(descText);
		FlxTween.tween(descText, {alpha: 1}, 0.4, {ease: FlxEase.quadOut, startDelay: 0.15});

		var cutoutSize = MobileScaleMode.gameCutoutSize.x / 2;
		var isCn:Bool = Language.isChinese();
		for (i in 0...optionsArray.length)
		{
			if (optionsArray[i].type == STRING && optionsArray[i].options != null)
			{
				var idx:Int = optionsArray[i].options.indexOf(Std.string(optionsArray[i].getValue()));
				optionsArray[i].curOption = idx >= 0 ? idx : 0;
			}
			var optionText:Dynamic = isCn
				? new CjkText(cutoutSize + 120, 220, optionsArray[i].name, 28)
				: new Alphabet(cutoutSize + 220, 260, optionsArray[i].name, false);
			optionText.isMenuItem = true;
			optionText.changeX = false; // our per-frame x lerp owns horizontal motion
			optionText.targetY = i;
			if (isCn)
			{
				// Keep changeY = true so targetY drives vertical scrolling like Alphabet.
				// 96 * 1.3 = 124.8px per row (vs 156px for Alphabet, 78px previously cramped).
				optionText.changeY = true;
				optionText.distancePerItem.y = 96;
			}
			if (optionsArray[i].type != BOOL)
			{
				optionText.x -= 80;
				optionText.startPosition.x -= 80;
			}
			baseXs.push(optionText.x);
			final slideOffset:Float = 80;
			optionText.x -= slideOffset; // slide-in start offset
			optionText.alpha = 0;
			grpOptions.add(optionText);

			FlxTween.tween(optionText, {alpha: 1, x: optionText.x + slideOffset}, 0.45, {
				ease: FlxEase.quartOut,
				startDelay: 0.08 + i * 0.04
			});

			if (optionsArray[i].type == BOOL)
			{
				var checkbox:CheckboxThingie = new CheckboxThingie(optionText.x - 105, optionText.y, Std.string(optionsArray[i].getValue()) == 'true');
				checkbox.sprTracker = optionText;
				checkbox.ID = i;
				checkboxGroup.add(checkbox);
			}
			else
			{
				// x shift moved above; keep value text attached at the shifted position
				var initialVal:Dynamic = optionsArray[i].type == STRING
					? optionsArray[i].options[optionsArray[i].curOption]
					: optionsArray[i].getValue();
				var valueText:AttachedText = new AttachedText('' + initialVal, isCn ? 520 : (optionText.width + 60));
				valueText.sprTracker = optionText;
				valueText.copyAlpha = true;
				valueText.ID = i;
				grpTexts.add(valueText);
				optionsArray[i].child = valueText;
			}
			// optionText.snapToPosition(); //Don't ignore me when i ask for not making a fucking pull request to uncomment this line ok
			updateTextFrom(optionsArray[i]);
		}

		changeSelection(0, true);
		reloadCheckboxes();

		#if TOUCH_CONTROLS_ALLOWED
		addTouchPad('LEFT_FULL', 'A_B_C');

		var button = new TouchZone(85, 300, 1070, 100, FlxColor.PURPLE);

		var scroll = new ScrollableObject(-0.008, 100, 0, FlxG.width - 200, FlxG.height, button);
		scroll.onPartialScroll.add(delta -> changeSelection(delta, false));
		// scroll.onFullScroll.add(delta ->
		// {
		// });
		scroll.onFullScrollSnap.add(() -> changeSelection(0, true));
		scroll.onTap.add(() ->
		{
			onAcceptPress();
		});
		add(scroll);
		add(button);
		#end
	}

	public function addOption(option:Option)
	{
		if (optionsArray == null || optionsArray.length < 1)
			optionsArray = [];
		optionsArray.push(option);
		return option;
	}

	var nextAccept:Int = 5;
	var holdTime:Float = 0;
	var holdValue:Float = 0;

	var bindingKey:Bool = false;
	var holdingEsc:Float = 0;
	var bindingBlack:FlxSprite;
	var bindingText:Alphabet;
	var bindingText2:Alphabet;

	var closing:Bool = false;

	// fade-out then close, so returning to the main menu feels animated like entering
	function startClosing()
	{
		closing = true;
		for (num => item in grpOptions.members)
		{
			var spr:FlxSprite = cast item;
			FlxTween.tween(spr, {alpha: 0, x: (num < baseXs.length ? baseXs[num] : spr.x) - 80}, 0.16, {ease: FlxEase.quadIn});
		}
		if (titleText != null) FlxTween.tween(titleText, {alpha: 0, x: titleText.x - 60}, 0.14, {ease: FlxEase.quadIn});
		FlxTween.tween(navDescText, {alpha: 0}, 0.14, {ease: FlxEase.quadIn});
		FlxTween.tween(navBar, {alpha: 0}, 0.16, {ease: FlxEase.quadIn});
		FlxTween.tween(navAccent, {alpha: 0}, 0.16, {ease: FlxEase.quadIn});
		FlxTween.tween(descText, {alpha: 0}, 0.12, {ease: FlxEase.quadIn});
		FlxTween.tween(bg, {alpha: 0}, 0.2, {ease: FlxEase.quadIn});
		new FlxTimer().start(0.22, _ -> close());
	}

	override function update(elapsed:Float)
	{
		super.update(elapsed);

		// ease background color towards the cycling palette, mirrors OptionsState
		var accent:FlxColor = palette[curSelected % palette.length];
		bg.color = FlxColor.interpolate(bg.color, accent, Math.max(0, Math.min(1, elapsed * 3)));
		navAccent.color = bg.color;

		// smooth selection visuals (mirrors OptionsState style)
		if (grpOptions != null && baseXs != null)
		{
			var lerpVal:Float = Math.max(0, Math.min(1, elapsed * 6));
			for (num => item in grpOptions.members)
			{
				if (item == null || num >= baseXs.length) continue;
				var distance:Float = num - curSelectedPartial;
				var isSel:Bool = (num == curSelected);

				var targetX:Float = baseXs[num] + (isSel ? 40 : 0);
				var spr:FlxSprite = cast item;
				spr.x = FlxMath.lerp(spr.x, targetX, lerpVal);

				var targetAlpha:Float = isSel ? 1 : 0.55;
				if (Math.abs(distance) > 3.5) targetAlpha = 0.25;
				spr.alpha = FlxMath.lerp(spr.alpha, targetAlpha, lerpVal);
			}
			for (text in grpTexts)
			{
				if (text == null) continue;
				var targetAlpha:Float = (text.ID == curSelected) ? 1 : 0.55;
				text.alpha = FlxMath.lerp(text.alpha, targetAlpha, lerpVal);
			}
		}

		if (closing) return;

		if (bindingKey)
		{
			bindingKeyUpdate(elapsed);
			return;
		}

		if (controls.UI_UP_P)
		{
			FlxG.sound.play(Paths.sound('scrollMenu'));
			changeSelection(-1,true);
		}
		if (controls.UI_DOWN_P)
		{
			FlxG.sound.play(Paths.sound('scrollMenu'));
			changeSelection(1,true);
		}

		if (closing) return;
		if (controls.BACK)
		{
			FlxG.sound.play(Paths.sound('cancelMenu'));
			startClosing();
		}

		if (nextAccept <= 0)
		{
			switch (curOption.type)
			{
				case BOOL | KEYBIND:
					if (controls.ACCEPT)
						onAcceptPress();
				default:
					if (controls.UI_LEFT || controls.UI_RIGHT)
					{
						var pressed = (controls.UI_LEFT_P || controls.UI_RIGHT_P);
						if (holdTime > 0.5 || pressed)
						{
							if (pressed)
							{
								var add:Dynamic = null;
								if (curOption.type != STRING)
									add = controls.UI_LEFT ? -curOption.changeValue : curOption.changeValue;

								switch (curOption.type)
								{
									case INT, FLOAT, PERCENT:
										holdValue = curOption.getValue() + add;
										if (holdValue < curOption.minValue)
											holdValue = curOption.minValue;
										else if (holdValue > curOption.maxValue)
											holdValue = curOption.maxValue;

										if (curOption.type == INT)
										{
											holdValue = Math.round(holdValue);
											curOption.setValue(holdValue);
										}
										else
										{
											holdValue = FlxMath.roundDecimal(holdValue, curOption.decimals);
											curOption.setValue(holdValue);
										}

									case STRING:
										var num:Int = curOption.curOption; // lol
										if (controls.UI_LEFT_P)
											--num;
										else
											num++;

										if (num < 0)
											num = curOption.options.length - 1;
										else if (num >= curOption.options.length)
											num = 0;

										curOption.curOption = num;
										curOption.setValue(curOption.options[num]);
									// trace(curOption.options[num]);

									default:
								}
								updateTextFrom(curOption);
								curOption.change();
								FlxG.sound.play(Paths.sound('scrollMenu'));
							}
							else if (curOption.type != STRING)
							{
								holdValue += curOption.scrollSpeed * elapsed * (controls.UI_LEFT ? -1 : 1);
								if (holdValue < curOption.minValue)
									holdValue = curOption.minValue;
								else if (holdValue > curOption.maxValue)
									holdValue = curOption.maxValue;

								switch (curOption.type)
								{
									case INT:
										curOption.setValue(Math.round(holdValue));

									case PERCENT:
										curOption.setValue(FlxMath.roundDecimal(holdValue, curOption.decimals));

									default:
								}
								updateTextFrom(curOption);
								curOption.change();
							}
						}

						if (curOption.type != STRING)
							holdTime += elapsed;
					}
					else if (controls.UI_LEFT_R || controls.UI_RIGHT_R)
					{
						if (holdTime > 0.5)
							FlxG.sound.play(Paths.sound('scrollMenu'));
						holdTime = 0;
					}
			}

			if (controls.RESET #if TOUCH_CONTROLS_ALLOWED || touchPad.buttonC.justPressed #end)
			{
				var leOption:Option = optionsArray[curSelected];
				if (leOption.type != KEYBIND)
				{
					leOption.setValue(leOption.defaultValue);
					if (leOption.type != BOOL)
					{
						if (leOption.type == STRING)
							leOption.curOption = leOption.options.indexOf(leOption.getValue());
						updateTextFrom(leOption);
					}
				}
				else
				{
					leOption.setValue(!Controls.instance.controllerMode ? leOption.defaultKeys.keyboard : leOption.defaultKeys.gamepad);
					updateBind(leOption);
				}
				leOption.change();
				FlxG.sound.play(Paths.sound('cancelMenu'));
				reloadCheckboxes();
			}
		}

		if (nextAccept > 0)
		{
			nextAccept -= 1;
		}
	}

	function onAcceptPress()
	{
		switch (curOption.type)
		{
			case BOOL:
				FlxG.sound.play(Paths.sound('scrollMenu'));
				curOption.setValue((curOption.getValue() == true) ? false : true);
				curOption.change();
				reloadCheckboxes();

			case KEYBIND:
				bindingBlack = new FlxSprite().makeGraphic(1, 1, FlxColor.WHITE);
				bindingBlack.scale.set(FlxG.width, FlxG.height);
				bindingBlack.updateHitbox();
				bindingBlack.alpha = 0;
				FlxTween.tween(bindingBlack, {alpha: 0.6}, 0.35, {ease: FlxEase.linear});
				add(bindingBlack);

				bindingText = new Alphabet(FlxG.width / 2, 160, Language.getPhrase('controls_rebinding', 'Rebinding {1}', [curOption.name]), false);
				bindingText.alignment = CENTERED;
				add(bindingText);

				final escape:String = (controls.mobileC) ? "B" : "ESC";
				final backspace:String = (controls.mobileC) ? "C" : "Backspace";

				bindingText2 = new Alphabet(FlxG.width / 2, 340,
					Language.getPhrase('controls_rebinding2', 'Hold {1} to Cancel\nHold {2} to Delete', [escape, backspace]), true);
				bindingText2.alignment = CENTERED;
				add(bindingText2);

				bindingKey = true;
				holdingEsc = 0;
				ClientPrefs.toggleVolumeKeys(false);
				FlxG.sound.play(Paths.sound('scrollMenu'));
			default:
				return;
		}
	}

	function bindingKeyUpdate(elapsed:Float)
	{
		if (#if TOUCH_CONTROLS_ALLOWED touchPad.buttonB.pressed || #end FlxG.keys.pressed.ESCAPE || FlxG.gamepads.anyPressed(B))
		{
			holdingEsc += elapsed;
			if (holdingEsc > 0.5)
			{
				FlxG.sound.play(Paths.sound('cancelMenu'));
				closeBinding();
			}
		}
		else if (#if TOUCH_CONTROLS_ALLOWED touchPad.buttonC.pressed || #end FlxG.keys.pressed.BACKSPACE || FlxG.gamepads.anyPressed(BACK))
		{
			holdingEsc += elapsed;
			if (holdingEsc > 0.5)
			{
				if (!controls.controllerMode)
					curOption.keys.keyboard = NONE;
				else
					curOption.keys.gamepad = NONE;
				updateBind(!controls.controllerMode ? InputFormatter.getKeyName(NONE) : InputFormatter.getGamepadName(NONE));
				FlxG.sound.play(Paths.sound('cancelMenu'));
				closeBinding();
			}
		}
		else
		{
			holdingEsc = 0;
			var changed:Bool = false;
			if (!controls.controllerMode)
			{
				if (FlxG.keys.justPressed.ANY || FlxG.keys.justReleased.ANY)
				{
					var keyPressed:FlxKey = cast(FlxG.keys.firstJustPressed(), FlxKey);
					var keyReleased:FlxKey = cast(FlxG.keys.firstJustReleased(), FlxKey);

					if (keyPressed != NONE && keyPressed != ESCAPE && keyPressed != BACKSPACE)
					{
						changed = true;
						curOption.keys.keyboard = keyPressed;
					}
					else if (keyReleased != NONE && (keyReleased == ESCAPE || keyReleased == BACKSPACE))
					{
						changed = true;
						curOption.keys.keyboard = keyReleased;
					}
				}
			}
			else if (FlxG.gamepads.anyJustPressed(ANY)
				|| FlxG.gamepads.anyJustPressed(LEFT_TRIGGER)
				|| FlxG.gamepads.anyJustPressed(RIGHT_TRIGGER)
				|| FlxG.gamepads.anyJustReleased(ANY))
			{
				var keyPressed:FlxGamepadInputID = NONE;
				var keyReleased:FlxGamepadInputID = NONE;
				if (FlxG.gamepads.anyJustPressed(LEFT_TRIGGER))
					keyPressed = LEFT_TRIGGER; // it wasnt working for some reason
				else if (FlxG.gamepads.anyJustPressed(RIGHT_TRIGGER))
					keyPressed = RIGHT_TRIGGER; // it wasnt working for some reason
				else
				{
					for (i in 0...FlxG.gamepads.numActiveGamepads)
					{
						var gamepad:FlxGamepad = FlxG.gamepads.getByID(i);
						if (gamepad != null)
						{
							keyPressed = gamepad.firstJustPressedID();
							keyReleased = gamepad.firstJustReleasedID();
							if (keyPressed != NONE || keyReleased != NONE)
								break;
						}
					}
				}

				if (keyPressed != NONE && keyPressed != FlxGamepadInputID.BACK && keyPressed != FlxGamepadInputID.B)
				{
					changed = true;
					curOption.keys.gamepad = keyPressed;
				}
				else if (keyReleased != NONE && (keyReleased == FlxGamepadInputID.BACK || keyReleased == FlxGamepadInputID.B))
				{
					changed = true;
					curOption.keys.gamepad = keyReleased;
				}
			}

			if (changed)
			{
				var key:String = null;
				if (!controls.controllerMode)
				{
					if (curOption.keys.keyboard == null)
						curOption.keys.keyboard = 'NONE';
					curOption.setValue(curOption.keys.keyboard);
					key = InputFormatter.getKeyName(FlxKey.fromString(curOption.keys.keyboard));
				}
				else
				{
					if (curOption.keys.gamepad == null)
						curOption.keys.gamepad = 'NONE';
					curOption.setValue(curOption.keys.gamepad);
					key = InputFormatter.getGamepadName(FlxGamepadInputID.fromString(curOption.keys.gamepad));
				}
				updateBind(key);
				FlxG.sound.play(Paths.sound('confirmMenu'));
				closeBinding();
			}
		}
	}

	final MAX_KEYBIND_WIDTH = 320;

	function updateBind(?text:String = null, ?option:Option = null)
	{
		if (option == null)
			option = curOption;
		if (text == null)
		{
			text = option.getValue();
			if (text == null)
				text = 'NONE';

			if (!controls.controllerMode)
				text = InputFormatter.getKeyName(FlxKey.fromString(text));
			else
				text = InputFormatter.getGamepadName(FlxGamepadInputID.fromString(text));
		}

		var bind:AttachedText = cast option.child;
		var attach:AttachedText = new AttachedText(text, bind.offsetX);
		attach.sprTracker = bind.sprTracker;
		attach.copyAlpha = true;
		attach.ID = bind.ID;
		playstationCheck(attach);
		attach.scaleX = Math.min(1, MAX_KEYBIND_WIDTH / attach.width);
		attach.x = bind.x;
		attach.y = bind.y;

		option.child = attach;
		grpTexts.insert(grpTexts.members.indexOf(bind), attach);
		grpTexts.remove(bind);
		bind.destroy();
	}

	function playstationCheck(alpha:Alphabet)
	{
		if (!controls.controllerMode)
			return;

		var gamepad:FlxGamepad = FlxG.gamepads.firstActive;
		var model:FlxGamepadModel = gamepad != null ? gamepad.detectedModel : UNKNOWN;
		var letter = alpha.letters[0];
		if (model == PS4)
		{
			switch (alpha.text)
			{
				case '[', ']': // Square and Triangle respectively
					letter.image = 'alphabet_playstation';
					letter.updateHitbox();

					letter.offset.x += 4;
					letter.offset.y -= 5;
			}
		}
	}

	function closeBinding()
	{
		bindingKey = false;
		bindingBlack.destroy();
		remove(bindingBlack);

		bindingText.destroy();
		remove(bindingText);

		bindingText2.destroy();
		remove(bindingText2);
		ClientPrefs.toggleVolumeKeys(true);
	}

	function updateTextFrom(option:Option)
	{
		if (option.type == STRING && option.displayLabels != null && option.displayLabels.length == option.options.length)
		{
			var idx:Int = option.options.indexOf(Std.string(option.getValue()));
			if (idx >= 0)
			{
				option.text = option.displayFormat.replace('%v', option.displayLabels[idx]);
				return;
			}
		}
		var text:String = option.displayFormat;
		var val:Dynamic = option.getValue();
		if (option.type == PERCENT)
			val *= 100;
		var def:Dynamic = option.defaultValue;
		option.text = text.replace('%v', val).replace('%d', def);
	}

	function changeSelection(delta:Float, usePrecision:Bool = false)
	{
		if (optionsArray == null || optionsArray.length == 0) return; // nothing to select
		if (usePrecision)
		{
			curSelected = FlxMath.wrap(curSelected + Std.int(delta), 0, optionsArray.length - 1);
			curSelectedPartial = curSelected;
		}
		else
		{
			curSelectedPartial = FlxMath.bound(curSelectedPartial + delta, 0, optionsArray.length - 1);
			if(curSelected != Math.round(curSelectedPartial)) FlxG.sound.play(Paths.sound('scrollMenu'));
			curSelected = Math.round(curSelectedPartial);
		}
		descText.text = optionsArray[curSelected].description;
		descText.y = FlxG.height - descText.height - 12;

		for (num => item in grpOptions.members)
		{
			if (item is Alphabet) cast(item, Alphabet).targetY = num - curSelectedPartial;
			else if (item is CjkText) cast(item, CjkText).targetY = num - curSelectedPartial;
			cast(item, FlxSprite).alpha = 0.6;
			if (num == curSelected)
				cast(item, FlxSprite).alpha = 1;
		}
		for (text in grpTexts)
		{
			text.alpha = 0.6;
			if (text.ID == curSelected)
				text.alpha = 1;
		}

		if (grpOptions != null && baseXs != null)
		{
			for (num => item in grpOptions.members)
			{
				if (item == null || num >= baseXs.length) continue;
				var isSel:Bool = (num == curSelected);
				if (item is CjkText)
				{
					var ct:CjkText = cast item;
					FlxTween.tween(ct.scale, {x: isSel ? 1.06 : 0.95, y: isSel ? 1.06 : 0.95}, 0.22, {ease: FlxEase.quartOut});
				}
				else
				{
					FlxTween.cancelTweensOf(item, ['scaleX', 'scaleY']);
					FlxTween.tween(item, {scaleX: isSel ? 1.06 : 0.95, scaleY: isSel ? 1.06 : 0.95}, 0.22, {ease: FlxEase.quartOut});
				}
			}
		}

		if (descBox != null)
		{
			descBox.setPosition(descText.x - 10, descText.y - 10);
			descBox.setGraphicSize(Std.int(descText.width + 20), Std.int(descText.height + 25));
			descBox.updateHitbox();
		}

		curOption = optionsArray[curSelected]; // shorter lol
	}

	function reloadCheckboxes()
		for (checkbox in checkboxGroup)
			checkbox.daValue = Std.string(optionsArray[checkbox.ID].getValue()) == 'true'; // Do not take off the Std.string() from this, it will break a thing in Mod Settings Menu
}
