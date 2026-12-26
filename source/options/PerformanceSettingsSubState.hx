package options;

class PerformanceSettingsSubState extends BaseOptionsMenu
{
	public function new()
	{
		title = 'Performance';
		rpcTitle = 'Performance Settings Menu';
		navDesc = 'Large-chart runtime optimizations and garbage collection';

		var option:Option = new Option('Enable GC',
			'When off, hxcpp automatic GC during play is disabled to remove GC spikes.\nMemory can grow over long sessions; restart game after turning back on. Default On.',
			'enableGC', BOOL);
		option.onChange = function() {
			#if cpp
			try { cpp.vm.Gc.enable(ClientPrefs.data.enableGC); } catch (e:Dynamic) {}
			#end
		};
		addOption(option);

		option = new Option('GC Breathing',
			'Every 20s of song playback, force a full garbage collection to cap memory ballooning on huge charts.\nCosts a ~0.02-0.08s hitch per pass. Default Off.',
			'gcBreathing', BOOL);
		addOption(option);

		option = new Option('Optimize Past Notes',
			'Skip spawning notes that are already behind the spawn window after time skips / rewinds (no miss, no splash).',
			'optimizeSpawnNote', BOOL);
		addOption(option);

		option = new Option('Fast Note Sort',
			'Skip per-frame draw-order sorting when fewer than 64 notes are on field or when visual order is unaffected. Default Off.',
			'fastSort', BOOL);
		addOption(option);

		option = new Option('Limit Field Notes',
			'Max simultaneously spawned Note sprites on field (0 = unlimited).\nExtra unspawned notes past the limit wait until slots free up.',
			'limitNotes', INT);
		option.changeValue = 50;
		option.minValue = 0;
		option.maxValue = 10000;
		option.displayFormat = '%v';
		addOption(option);

		option = new Option('Note Update Window (ms)',
			'Only run Note.update canBeHit/tooLate checks within +/- this window around song position.\n0 = update all notes (default). Distant notes still move on screen.',
			'noteUpdateWindow', INT);
		option.changeValue = 50;
		option.minValue = 0;
		option.maxValue = 2000;
		addOption(option);

		option = new Option('Less Bot Lag',
			'In Botplay, skip creating rating/combo popup sprites and splashes to reduce GC churn.\nScoring and hit accuracy are unchanged.',
			'lessBotLag', BOOL);
		addOption(option);

		option = new Option('Skip Spawn Callbacks',
			'Skip calling Lua/HScript onSpawnNote when spawning notes (saves heavy callback overhead on dense charts).\nOnly enable for charts without script note mods.',
			'spawnNoteEvent', BOOL);
		addOption(option);

		option = new Option('Skip Hit Callbacks',
			'Skip goodNoteHit/opponentNoteHit Lua/HScript callbacks (heavy script mods may break; off by default).',
			'noHitFuncs', BOOL);
		addOption(option);

		option = new Option('Light Strums: Player',
			'Receptors light up (confirm animation) when you hit or press keys. Default On.',
			'playerLightStrum', BOOL);
		addOption(option);

		option = new Option('Light Strums: Opponent',
			'Opponent receptors light up when opponent notes hit. Default On.',
			'opponentLightStrum', BOOL);
		addOption(option);

		option = new Option('Light Strums: Botplay',
			'Player receptors light up on Botplay hits. Default On.',
			'botLightStrum', BOOL);
		addOption(option);

		option = new Option('Parts Combined Difficulty',
			'Append a "Parts" difficulty to songs that ship split part charts (e.g. stupid-griefer-1..N).\nSelecting it streams and merges every part into one chart. Default Off.',
			'partsMode', BOOL);
		addOption(option);

		option = new Option('Note Count Sidebar',
			'Show a side panel during gameplay with chart note counts (Hits/Total/Raw/Clusters/Parts).\nUseful for huge or merged Part charts. Default On.',
			'showNoteSidebar', BOOL);
		addOption(option);

		super();
	}
}
