package funkin.backend.chart;

import backend.cne.CNEChart;
import backend.cne.CNECompat;
import backend.Mods;

/**
 * CNE 兼容：ChartMetaData 加载（供 CNE 脚本/Freeplay 脚本使用）。
 */
class Chart
{
	public static function loadChartMeta(songName:String, ?variant:String, ?difficulty:String, fromMods:Bool = true,
		includeMetaVariations:Bool = true):Dynamic
	{
		var meta:Dynamic = null;
		#if sys
		var mod = Mods.currentModDirectory;
		if (CNECompat.isCNEMod(mod) && CNEChart.findSongFolder(mod, songName) != null)
		{
			var raw = CNEChart.readMeta(mod, songName, difficulty);
			var folder = CNEChart.findSongFolder(mod, songName);
			meta = {};
			if (raw != null)
				for (f in Reflect.fields(raw))
					Reflect.setField(meta, f, Reflect.field(raw, f));
			meta.name = folder != null ? folder : songName;
			if (Reflect.field(meta, 'displayName') == null) meta.displayName = meta.name;
			if (Reflect.field(meta, 'icon') == null) meta.icon = 'face';
			if (Reflect.field(meta, 'color') == null) meta.color = '#9271FD';
			if (Reflect.field(meta, 'difficulties') == null)
				meta.difficulties = CNEChart.collectDifficulties(mod, songName);
			if (Reflect.field(meta, 'variants') == null) meta.variants = [];
			meta.metas = new haxe.ds.StringMap();
			meta.variant = variant;
			return meta;
		}
		#end
		meta = {
			name: songName,
			displayName: songName,
			icon: 'face',
			color: '#9271FD',
			bpm: 100,
			difficulties: ['normal'],
			variants: [],
			metas: new haxe.ds.StringMap(),
			variant: variant
		};
		return meta;
	}
}
