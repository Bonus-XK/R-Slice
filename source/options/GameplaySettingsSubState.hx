package options;

import options.Option;

class GameplaySettingsSubState extends BaseOptionsMenu
{
	var hitsoundOption:Option;
	var hitsoundNotice:FlxText;
	var noticeAge:Float = 0;

	public function new()
	{
		title = Language.getPhrase('gameplay_menu', 'Gameplay Settings');
		rpcTitle = 'Gameplay Settings Menu'; //for Discord Rich Presence
		navDesc = Language.getPhrase('navdesc_GameplaySettingsSubState', 'Difficulty, helpers and gameplay tweaks');

		//I'd suggest using "Downscroll" as an example for making your own option since it is the simplest here
		var option:Option = new Option('Downscroll', //Name
			'If checked, notes go Down instead of Up, simple enough.', //Description
			'downScroll', //Save data variable name
			BOOL); //Variable type
		addOption(option);

		var option:Option = new Option('Middlescroll',
			'If checked, your notes get centered.',
			'middleScroll',
			BOOL);
		addOption(option);

		var option:Option = new Option('Opponent Notes',
			'If unchecked, opponent notes get hidden.',
			'opponentStrums',
			BOOL);
		addOption(option);

		var option:Option = new Option('Ghost Tapping',
			"If checked, you won't get misses from pressing keys\nwhile there are no notes able to be hit.",
			'ghostTapping',
			BOOL);
		addOption(option);
		
		var option:Option = new Option('Auto Pause',
			"If checked, the game automatically pauses if the screen isn't on focus.",
			'autoPause',
			BOOL);
		addOption(option);
		option.onChange = onChangeAutoPause;

		var option:Option = new Option('Pop Up Score',
			"If unchecked, hitting notes won't make \"sick\", \"good\".. and combo popups\n(Useful for low end " + Main.platform + ").",
			'popUpRating',
			BOOL);
		addOption(option);

		var option:Option = new Option('Disable Reset Button',
			"If checked, pressing Reset won't do anything.",
			'noReset',
			BOOL);
		addOption(option);

		var option:Option = new Option('Vibrations',
			"If checked, your device will vibrate at some cases.",
			'vibrating',
			BOOL);
		addOption(option);
		option.onChange = onChangeVibration;

		var option:Option = new Option('Sustains as One Note',
			"If checked, Hold Notes can't be pressed if you miss,\nand count as a single Hit/Miss.\nUncheck this if you prefer the old Input System.",
			'guitarHeroSustains',
			BOOL);
		addOption(option);

		var option:Option = new Option('Hitsound Volume',
			'Funny notes does \"Tick!\" when you hit them.',
			'hitsoundVolume',
			PERCENT);
		addOption(option);
		option.scrollSpeed = 1.6;
		option.minValue = 0.0;
		option.maxValue = 1;
		option.changeValue = 0.1;
		option.decimals = 1;
		option.onChange = onChangeHitsoundVolume;
		var option:Option = new Option('Icon Bop Style',
			'Health icon beat motion style: default = classic 1.2x pulse, none = still, or Meteoric styles (pulse, alternate, nod, hop, squash, ke).',
			'iconBopStyle', STRING, ['default', 'none', 'pulse', 'alternate', 'nod', 'hop', 'squash', 'ke']);
		addOption(option);

		option = new Option('Bot Mode',
			'AutoPlay behavior when Botplay is active: Tap = normal auto-hit; Destroy = notes vanish at receptor with no score/rating.',
			'botMode', STRING, ['tap', 'destroy']);
		addOption(option);

		var hitsounds:Array<String> = ['Default'];
		for (key in backend.HitsoundDomain.discover()) hitsounds.push(key);
		hitsoundOption = new Option('Hitsound',
			'Use your default punch or a different sound for each hit.\nOgg / WAV / MP3 clips: hitsounds folder in your save directory.',
			'hitsoundName', STRING, hitsounds);
		addOption(hitsoundOption);
		hitsoundOption.onChange = onChangeHitsound;

		var option:Option = new Option('Rating Offset',
			'Changes how late/early you have to hit for a "Sick!"\nHigher values mean you have to hit later.',
			'ratingOffset',
			INT);
		option.displayFormat = '%vms';
		option.scrollSpeed = 20;
		option.minValue = -30;
		option.maxValue = 30;
		addOption(option);

		var option:Option = new Option('Sick! Hit Window',
			'Changes the amount of time you have\nfor hitting a "Sick!" in milliseconds.',
			'sickWindow',
			FLOAT);
		option.displayFormat = '%vms';
		option.scrollSpeed = 15;
		option.minValue = 15.0;
		option.maxValue = 45.0;
		option.changeValue = 0.5;
		addOption(option);

		var option:Option = new Option('Good Hit Window',
			'Changes the amount of time you have\nfor hitting a "Good" in milliseconds.',
			'goodWindow',
			FLOAT);
		option.displayFormat = '%vms';
		option.scrollSpeed = 30;
		option.minValue = 15.0;
		option.maxValue = 90.0;
		option.changeValue = 0.5;
		addOption(option);

		var option:Option = new Option('Bad Hit Window',
			'Changes the amount of time you have\nfor hitting a "Bad" in milliseconds.',
			'badWindow',
			FLOAT);
		option.displayFormat = '%vms';
		option.scrollSpeed = 60;
		option.minValue = 15.0;
		option.maxValue = 135.0;
		option.changeValue = 0.5;
		addOption(option);

		var option:Option = new Option('Safe Frames',
			'Changes how many frames you have for\nhitting a note earlier or late.',
			'safeFrames',
			FLOAT);
		option.scrollSpeed = 5;
		option.minValue = 2;
		option.maxValue = 10;
		option.changeValue = 0.1;
		addOption(option);

		

		super();
		@:privateAccess hitsoundOption.curOption = hitsounds.indexOf(ClientPrefs.data.hitsoundName);
		if (hitsoundOption.curOption < 0) hitsoundOption.curOption = 0;
		hitsoundNotice = new FlxText(0, FlxG.height - 88, FlxG.width, '', 18);
		hitsoundNotice.setFormat(Paths.font('vcr.ttf'), 18, FlxColor.WHITE, CENTER);
		hitsoundNotice.active = false;
		add(hitsoundNotice);
	}

	function onChangeHitsoundVolume()
		backend.HitsoundDomain.preview(ClientPrefs.data.hitsoundVolume);

	function onChangeHitsound()
	{
		var key:String = Std.string(hitsoundOption.getValue());
		if (!backend.HitsoundDomain.isCustom(key) || backend.HitsoundDomain.soundFor(key) != null)
		{
			ClientPrefs.data.hitsoundName = backend.HitsoundDomain.isCustom(key) ? key : backend.HitsoundDomain.DEFAULT_KEY;
			noticeAge = 2.5;
			if (ClientPrefs.data.hitsoundVolume <= 0)
				hitsoundNotice.text = 'Raise Hitsound Volume to hear the preview.';
			else {
				backend.HitsoundDomain.preview(ClientPrefs.data.hitsoundVolume);
				hitsoundNotice.text = '';
			}
			return;
		}
		// Invalid clip: keep the persisted choice, and redraw key text on the next selector input.
		final keys:Array<String> = hitsoundOption.options;
		@:privateAccess hitsoundOption.curOption = keys.indexOf(ClientPrefs.data.hitsoundName);
		if (hitsoundOption.curOption < 0) hitsoundOption.curOption = 0;
		backend.HitsoundDomain.soundForDefault(ClientPrefs.data.hitsoundName);
		noticeAge = 2.5;
		hitsoundNotice.text = 'Cannot load this audio file. Kept your previous hitsound.';
		// Redraw through the regular selector on the next press.
		// The error is intentionally non-modal so it never traps gameplay input.
	}
	override function update(elapsed:Float)
	{
		super.update(elapsed);
		if (noticeAge > 0 && (noticeAge -= elapsed) <= 0) hitsoundNotice.text = '';
	}

	function onChangeAutoPause()
		FlxG.autoPause = ClientPrefs.data.autoPause;

	function onChangeVibration()
	{
		HapticUtil.vibrate(0, Constants.DEFAULT_VIBRATION_DURATION);
	}
}
