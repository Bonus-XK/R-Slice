package backend;

import flixel.FlxSprite;
import flixel.tweens.FlxEase;
import flixel.tweens.FlxTween;
import flixel.util.FlxTimer;

/**
 * Ported from Meteoric's PopupAnim (classic / pop / slide / fade + duration scale).
 * Non-classic styles take over sprite motion and destroy the sprite when done.
 */
class PopupAnim
{
	public static inline final CLASSIC:String = 'classic';
	public static inline final POP:String = 'pop';
	public static inline final SLIDE:String = 'slide';
	public static inline final FADE:String = 'fade';

	public static final CHOICES:Array<String> = [CLASSIC, POP, SLIDE, FADE];

	static inline final IN_TIME:Float = 0.11;
	static inline final HOLD_TIME:Float = 0.08;
	static inline final OUT_TIME:Float = 0.16;
	static inline final POP_FROM:Float = 0.78;
	static inline final POP_OVER:Float = 1.06;
	static inline final POP_SETTLE:Float = 1.4;
	static inline final SLIDE_FROM:Float = 20;
	static inline final LIFT:Float = 14;

	public static inline function isCustom(style:String):Bool
	{
		return style == POP || style == SLIDE || style == FADE;
	}

	public static function play(spr:FlxSprite, style:String, rate:Float, durScale:Float):Void
	{
		if (spr == null) return;
		spr.velocity.set(0, 0);
		spr.acceleration.set(0, 0);

		var bsx:Float = spr.scale.x;
		var bsy:Float = spr.scale.y;
		var by:Float = spr.y;
		var r:Float = (rate > 0.01) ? rate : 1.0;
		var d:Float = (durScale > 0.01) ? durScale : 1.0;
		var tIn:Float = IN_TIME * d / r;
		var tHold:Float = HOLD_TIME * d / r;
		var tOut:Float = OUT_TIME * d / r;

		var finish:Void->Void = function() spr.destroy();
		switch (style)
		{
			case POP:
				spr.alpha = 1;
				scalePop(spr, bsx, bsy, POP_FROM, POP_OVER, tIn, FlxEase.expoOut, function()
				{
					scalePop(spr, bsx, bsy, POP_OVER, 1.0, tIn * POP_SETTLE, FlxEase.quadOut);
				});

			case SLIDE:
				spr.alpha = 0;
				spr.y = by + SLIDE_FROM;
				FlxTween.tween(spr, {y: by, alpha: 1}, tIn, {ease: FlxEase.cubeOut});

			default:
				spr.alpha = 0;
				FlxTween.tween(spr, {alpha: 1}, tIn, {ease: FlxEase.quadOut});
		}

		new FlxTimer().start(tIn + tHold, function(_)
		{
			if (style == FADE)
				FlxTween.tween(spr, {alpha: 0}, tOut, {ease: FlxEase.quadIn, onComplete: function(_) finish()});
			else
				FlxTween.tween(spr, {y: by - LIFT, alpha: 0}, tOut, {ease: FlxEase.quadIn, onComplete: function(_) finish()});
		});
	}

	static function scalePop(spr:FlxSprite, bsx:Float, bsy:Float, from:Float, to:Float, dur:Float, ease:Float->Float, ?done:Void->Void):Void
	{
		FlxTween.num(from, to, dur, {
			ease: ease,
			onComplete: function(_) {
				if (done != null) done();
			}
		}, function(v:Float) {
			if (spr == null || !spr.alive) return;
			spr.scale.set(bsx * v, bsy * v);
		});
	}
}
