package backend;

/**
 * Millisecond-weighted accuracy (Meteoric AccuracyDomain.hx).
 * Continuous piecewise-linear weight between rating boundaries; endpoints match
 * discrete anchors (sick=1 / good=0.67 / bad=0.34 / shit=0). Disabled -> rating.ratingMod.
 */
class AccuracyDomain
{
	public static inline var GOOD_ANCHOR:Float = 0.67;
	public static inline var BAD_ANCHOR:Float = 0.34;

	public static function hitWeight(playbackRate:Float, normDiff:Float, daRating:Rating, keMode:Bool):Float
	{
		if (!ClientPrefs.data.msWeightedAccuracy || !(normDiff >= 0))
			return daRating.ratingMod;

		var sickW:Float;
		var goodW:Float;
		var badW:Float;
		var outerW:Float;
		if (keMode)
		{
			var ts:Float = Conductor.safeZoneOffset / 166;
			sickW = 45 * ts;
			goodW = 90 * ts;
			badW = 135 * ts;
			outerW = Conductor.safeZoneOffset;
		}
		else
		{
			sickW = ClientPrefs.data.sickWindow;
			goodW = ClientPrefs.data.goodWindow;
			badW = ClientPrefs.data.badWindow;
			var rate:Float = (playbackRate > 0.01) ? playbackRate : 1.0;
			outerW = Conductor.safeZoneOffset / rate;
		}

		if (normDiff <= sickW) return 1.0;
		if (normDiff <= goodW) return seg(sickW, goodW, 1.0, GOOD_ANCHOR, normDiff);
		if (normDiff <= badW) return seg(goodW, badW, GOOD_ANCHOR, BAD_ANCHOR, normDiff);
		if (normDiff <= outerW) return seg(badW, outerW, BAD_ANCHOR, 0.0, normDiff);
		return 0.0;
	}

	static function seg(a:Float, b:Float, wa:Float, wb:Float, d:Float):Float
	{
		var span:Float = b - a;
		if (!(span > 0)) return wb;
		return wa + (wb - wa) * ((d - a) / span);
	}
}
