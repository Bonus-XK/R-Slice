package backend;
import flixel.FlxSubState;

import flixel.util.FlxColor;
import flixel.util.FlxGradient;
import flixel.util.FlxSpriteUtil;
import flixel.text.FlxText;
import flixel.tweens.FlxEase;

/**
 * Ported/adapted from Meteoric's CustomFadeTransition.
 * Styles: banner (RSlice classic wipe, default), fade, move, meteor, star.
 * finishCallback is invoked once on close, same contract as RSlice's original.
 */
class CustomFadeTransition extends FlxSubState
{
	public static var finishCallback:Void->Void;

	public static inline var MODE_BANNER:String = 'banner';
	public static inline var MODE_FADE:String = 'fade';
	public static inline var MODE_MOVE:String = 'move';
	public static inline var MODE_METEOR:String = 'meteor';
	public static inline var MODE_STAR:String = 'star';

	var isTransIn:Bool = false;
	var duration:Float;
	var elapsedTrans:Float = 0;

	var transBlack:FlxSprite;
	var transGradient:FlxSprite;
	var panelLeft:FlxSprite;
	var panelRight:FlxSprite;

	var meteorTail:FlxSprite;
	var meteorHead:FlxSprite;
	var meteorGlow:FlxSprite;
	var flashSpr:FlxSprite;

	var bloomRings:Array<FlxSprite> = [];
	var verText:FlxText;
	var infoText:FlxText;
	var accentBar:FlxSprite;

	public function new(duration:Float, isTransIn:Bool)
	{
		this.duration = duration;
		this.isTransIn = isTransIn;
		super();
	}

	static inline function primaryColor():FlxColor
		return states.freeplay.DesignTokens.primary;

	override function create()
	{
		cameras = [FlxG.cameras.list[FlxG.cameras.list.length - 1]];
		var mode:String = Std.string(ClientPrefs.data.CustomFade);
		if (mode == MODE_BANNER || mode == null)
		{
			createBanner();
		}
		else
		{
			switch (mode)
			{
				case MODE_MOVE: createMove();
				case MODE_METEOR: createMeteor();
				case MODE_STAR: createStar();
				default: createFade();
			}
			if (ClientPrefs.data.CustomFadeText)
				makeTexts();
		}
		super.create();
	}

	function createBanner()
	{
		var width:Int = Std.int(FlxG.width / Math.max(camera.zoom, 0.001));
		var height:Int = Std.int(FlxG.height / Math.max(camera.zoom, 0.001));
		transGradient = FlxGradient.createGradientFlxSprite(1, height, (isTransIn ? [0x0, FlxColor.BLACK] : [FlxColor.BLACK, 0x0]));
		transGradient.scale.x = width;
		transGradient.updateHitbox();
		transGradient.scrollFactor.set();
		transGradient.screenCenter(X);
		add(transGradient);

		transBlack = new FlxSprite().makeGraphic(1, 1, FlxColor.BLACK);
		transBlack.scale.set(width, height + 400);
		transBlack.updateHitbox();
		transBlack.scrollFactor.set();
		transBlack.screenCenter(X);
		add(transBlack);

		if (isTransIn)
			transGradient.y = transBlack.y - transBlack.height;
		else
			transGradient.y = -transGradient.height;
	}

	function createFade()
	{
		transBlack = new FlxSprite().makeGraphic(1, 1, FlxColor.BLACK);
		transBlack.scale.set(FlxG.width + 40, FlxG.height + 40);
		transBlack.updateHitbox();
		transBlack.screenCenter();
		transBlack.scrollFactor.set();
		transBlack.alpha = isTransIn ? 1 : 0;
		add(transBlack);
	}

	function createMove()
	{
		var w:Int = Std.int(FlxG.width * 0.62);
		var h:Int = Std.int(FlxG.height + 120);
		panelLeft = new FlxSprite().makeGraphic(w, h, 0xFF141821);
		panelLeft.updateHitbox();
		panelLeft.scrollFactor.set();
		panelLeft.y = -60;
		add(panelLeft);

		panelRight = new FlxSprite().makeGraphic(w, h, 0xFF141821);
		panelRight.updateHitbox();
		panelRight.scrollFactor.set();
		panelRight.y = -60;
		add(panelRight);
		addAccent();
	}

	function addAccent()
	{
		accentBar = new FlxSprite(0, FlxG.height - 6).makeGraphic(FlxG.width, 6, primaryColor());
		accentBar.scrollFactor.set();
		accentBar.alpha = 0.9;
		add(accentBar);
	}

	function createMeteor()
	{
		var bg = new FlxSprite().makeGraphic(FlxG.width + 40, FlxG.height + 40, 0xFF121626);
		bg.screenCenter();
		bg.scrollFactor.set();
		add(bg);

		meteorTail = FlxGradient.createGradientFlxSprite(24, 200, [0x00FFFFFF, primaryColor(), 0xFFFFFFFF], 1, 90);
		meteorTail.scale.set(2.8, 2.8);
		meteorTail.updateHitbox();
		meteorTail.angle = -32;
		meteorTail.scrollFactor.set();
		add(meteorTail);

		meteorHead = new FlxSprite().makeGraphic(28, 28, 0xFFFFFFFF);
		meteorHead.scrollFactor.set();
		add(meteorHead);

		meteorGlow = new FlxSprite().makeGraphic(80, 80, primaryColor());
		meteorGlow.blend = openfl.display.BlendMode.ADD;
		meteorGlow.alpha = 0.6;
		meteorGlow.scrollFactor.set();
		add(meteorGlow);

		flashSpr = new FlxSprite().makeGraphic(FlxG.width + 40, FlxG.height + 40, 0xFFFFFFFF);
		flashSpr.screenCenter();
		flashSpr.scrollFactor.set();
		flashSpr.alpha = 0;
		add(flashSpr);
		addAccent();
	}

	function createStar()
	{
		var bg = new FlxSprite().makeGraphic(FlxG.width + 40, FlxG.height + 40, 0xFF101420);
		bg.screenCenter();
		bg.scrollFactor.set();
		add(bg);

		for (i in 0...4)
		{
			var spr:FlxSprite = new FlxSprite().makeGraphic(64, 64, FlxColor.TRANSPARENT);
			FlxSpriteUtil.drawCircle(spr, 32, 32, 31, primaryColor());
			FlxSpriteUtil.drawCircle(spr, 32, 32, 25, 0xFF101420);
			var g:flixel.graphics.FlxGraphic = flixel.graphics.FlxGraphic.fromBitmapData(spr.pixels.clone(), false, 'star_ring_' + i, false);
			spr.loadGraphic(g);
			spr.updateHitbox();
			spr.scrollFactor.set();
			spr.origin.set(spr.width * 0.5, spr.height * 0.5);
			spr.screenCenter();
			spr.scale.set(0.01, 0.01);
			spr.alpha = 0;
			add(spr);
			bloomRings.push(spr);
		}
		addAccent();
	}

	function makeTexts()
	{
		verText = new FlxText(40, FlxG.height - 130, FlxG.width - 80, 'RSLICE ENGINE 3.4.2', 32);
		verText.setFormat(Paths.font('vcr.ttf'), 32, FlxColor.WHITE, LEFT, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
		verText.scrollFactor.set();
		add(verText);

		infoText = new FlxText(40, FlxG.height - 84, FlxG.width - 80, isTransIn ? 'COMPLETED !' : 'LOADING . . . . . .', 36);
		infoText.setFormat(Paths.font('vcr.ttf'), 36, primaryColor(), LEFT, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
		infoText.scrollFactor.set();
		add(infoText);
	}

	override function update(elapsed:Float)
	{
		super.update(elapsed);
		elapsedTrans += elapsed;
		var mode:String = Std.string(ClientPrefs.data.CustomFade);
		if (mode == MODE_BANNER || mode == null)
		{
			updateBanner(elapsed);
			return;
		}

		var d:Float = duration > 0 ? duration : 0.5;
		var p:Float = FlxMath.bound(elapsedTrans / (d * 1.6), 0, 1);

		switch (mode)
		{
			case MODE_MOVE:
				var w:Float = FlxG.width * 0.62;
				if (isTransIn)
				{
					panelLeft.x = -w + (w * 0.48) * (1 - FlxEase.cubeIn(p));
					panelRight.x = FlxG.width - w * 0.48 + w * FlxEase.cubeIn(p);
				}
				else
				{
					panelLeft.x = -w + (w * 0.48) * FlxEase.quadOut(FlxMath.bound(p * 1.5, 0, 1));
					panelRight.x = FlxG.width + w - (w * 0.48) * FlxEase.quadOut(FlxMath.bound(p * 1.5, 0, 1));
				}

			case MODE_METEOR:
				var mx:Float;
				var my:Float;
				if (isTransIn)
				{
					mx = (FlxG.width * 0.45) + p * FlxG.width * 1.5;
					my = (FlxG.height * 0.4) + p * FlxG.height * 0.9;
					flashSpr.alpha = Math.max(0, (1 - p * 5)) * 0.8;
				}
				else
				{
					var mp:Float = FlxMath.bound(p * 2.2, 0, 1);
					mx = -200 + mp * (FlxG.width * 0.62 + 200);
					my = -120 + mp * (FlxG.height * 0.55 + 120);
					flashSpr.alpha = (p > 0.45 && p < 0.75) ? Math.sin((p - 0.45) / 0.3 * Math.PI) * 0.75 : 0;
				}
				meteorHead.setPosition(mx, my);
				meteorGlow.setPosition(mx - 26, my - 26);
				meteorTail.setPosition(mx - 45, my - 230);

			case MODE_STAR:
				var s:Float = (isTransIn ? 16 * p : 16 * FlxEase.cubeOut(FlxMath.bound(p * 1.5, 0, 1)));
				for (i in 0...bloomRings.length)
				{
					var k:Float = Math.max(0.01, s * (1 - i * 0.2));
					bloomRings[i].scale.set(k, k);
					bloomRings[i].alpha = isTransIn ? Math.max(0, 0.85 - p) : Math.min(1, p * 2.5) * (1 - i * 0.15);
				}

			default:
				if (transBlack != null)
					transBlack.alpha = isTransIn ? (1 - FlxEase.quadIn(p)) : FlxEase.quadOut(FlxMath.bound(p * 1.5, 0, 1));
		}

		if (verText != null)
		{
			verText.alpha = isTransIn ? (1 - p) : Math.min(1, p * 3);
			infoText.alpha = verText.alpha;
		}
		if (accentBar != null)
			accentBar.alpha = isTransIn ? (1 - p) : Math.min(1, p * 3);

		if (p >= 1)
			close();
	}

	function updateBanner(elapsed:Float)
	{
		final height:Float = FlxG.height * Math.max(camera.zoom, 0.001);
		final targetPos:Float = transGradient.height + 50 * Math.max(camera.zoom, 0.001);
		if (duration > 0)
			transGradient.y += (height + targetPos) * elapsed / duration;
		else
			transGradient.y = targetPos;

		if (isTransIn)
			transBlack.y = transGradient.y + transGradient.height;
		else
			transBlack.y = transGradient.y - transBlack.height;

		if (transGradient.y >= targetPos || (duration <= 0 && elapsedTrans > 0.02))
			close();
	}

	override function close():Void
	{
		super.close();
		if (finishCallback != null)
		{
			finishCallback();
			finishCallback = null;
		}
	}
}
