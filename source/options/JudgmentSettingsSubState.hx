package options;

class JudgmentSettingsSubState extends BaseOptionsMenu
{
	public function new()
	{
		title = 'Judgment';
		rpcTitle = 'Judgment Settings Menu';
		navDesc = 'Judgment windows, hit sounds, accuracy and rating styles';

		var option:Option = new Option('Note Judgment',
			'Select judgment mode:\nPE: Psych Engine windows (uses Rating Offset and the three windows below).\nKE: Kade Engine fixed 45/90/135ms scaled by safe frames (mash penalty).',
			'noteJudgment', STRING, ['PE', 'KE']);
		addOption(option);

		option = new Option('Marvelous Judgment',
			'KE mode: display the tightest hits as MARVELOUS (tinted SICK image; half of the Sick window).',
			'marvelousJudgement', BOOL);
		addOption(option);

		option = new Option('MS-Weighted Accuracy',
			'Interpolate accuracy weight by actual ms offset between rating windows\n(1.0 at center -> 0.67 -> 0.34 -> 0). Off uses discrete weights.',
			'msWeightedAccuracy', BOOL);
		addOption(option);

		option = new Option('Score Rating Style',
			'Rating text style on HUD:\nDefault: SFC / GFC / FC / SDC...\nPhigros: PHI (all marvelous/sick) / V (FC) / A / B / C / F (by accuracy).',
			'phigrosRating', STRING, ['Default', 'Phigros']);
		addOption(option);

		option = new Option('Bot Mode',
			'AutoPlay mode: \nTap = normal auto-hit with score & rating.\nDestroy = notes vanish at the receptor (no score, no misses, counted separately).',
			'botMode', STRING, ['tap', 'destroy']);
		addOption(option);

		var hsOptions:Array<String> = ['hitsound'];
		for (key in backend.HitsoundDomain.discover()) if (key != 'hitsound') hsOptions.push(key);
		option = new Option('Hitsound',
			'Hit sound clip (also editable in Gameplay). Put ogg/wav/mp3 in save directory /hitsounds/.',
			'hitsoundName', STRING, hsOptions);
		option.onChange = onChangeHitsoundName;
		addOption(option);

		option = new Option('Hitsound Volume',
			'Volume of the hit sound (0% = silent).',
			'hitsoundVolume', PERCENT);
		option.scrollSpeed = 1.6;
		option.minValue = 0.0;
		option.maxValue = 1;
		option.changeValue = 0.1;
		option.decimals = 1;
		option.onChange = onChangeHitsoundVolume;
		addOption(option);

		option = new Option('Rating Offset',
			'Changes how late/early you have to hit for a "Sick!"\nHigher values mean you have to hit later.',
			'ratingOffset', INT);
		option.displayFormat = '%vms';
		option.scrollSpeed = 20;
		option.minValue = -30;
		option.maxValue = 30;
		addOption(option);

		option = new Option('Sick! Hit Window',
			'"Sick!" judgment window in milliseconds (PE mode).',
			'sickWindow', FLOAT);
		option.displayFormat = '%vms';
		option.scrollSpeed = 15;
		option.minValue = 15.0;
		option.maxValue = 45.0;
		option.changeValue = 0.5;
		addOption(option);

		option = new Option('Good Hit Window',
			'"Good" judgment window in milliseconds (PE mode).',
			'goodWindow', FLOAT);
		option.displayFormat = '%vms';
		option.scrollSpeed = 30;
		option.minValue = 15.0;
		option.maxValue = 90.0;
		option.changeValue = 0.5;
		addOption(option);

		option = new Option('Bad Hit Window',
			'"Bad" judgment window in milliseconds (PE mode).',
			'badWindow', FLOAT);
		option.displayFormat = '%vms';
		option.scrollSpeed = 60;
		option.minValue = 15.0;
		option.maxValue = 135.0;
		option.changeValue = 0.5;
		addOption(option);

		option = new Option('Safe Frames',
			'Frames allowed for early/late hits (KE mode scales its windows with this).',
			'safeFrames', FLOAT);
		option.scrollSpeed = 5;
		option.minValue = 2;
		option.maxValue = 50;
		option.changeValue = 0.1;
		addOption(option);

		super();
	}

	function onChangeHitsoundVolume()
		backend.HitsoundDomain.preview(ClientPrefs.data.hitsoundVolume);

	function onChangeHitsoundName()
	{
		if (ClientPrefs.data.hitsoundVolume > 0)
			backend.HitsoundDomain.preview(ClientPrefs.data.hitsoundVolume);
	}
}
