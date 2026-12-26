package backend;

/**
 * [RSlice] 超大贴图透明边裁剪:
 * 模组常用 2600~6000px 的超大 PNG(放大绘制在 1280x720 画面上), 绝大多数像素完全透明,
 * 在 macOS OpenGL-on-Metal 兼容层上会产生极高的填充/采样开销。这里在上传 GPU 贴图前把单图
 * 四周完全透明的像素裁掉, 同时通过 FlxFrame.sourceSize/offset 保留原图逻辑尺寸与偏移,
 * 因此精灵的 x/y/width/height/scale、Lua 脚本读取的尺寸与版式完全不变, 画面无损。
 */
class PerfTextures
{
	// ---------------- 透明边裁剪(Trim) ----------------
	/** 是否对超大单图自动裁剪完全透明的外圈像素(保持逻辑尺寸/偏移不变)。 */
	public static var trimEnabled:Bool = true;
	/** 只处理最长边 >= 该值的图片。 */
	public static var trimMinDim:Int = 768;
	/** 至少节省该比例的面积才裁剪(避免为几像素收益冒风险)。 */
	public static var trimMinSaved:Float = 0.15;
	/** 记录实际裁剪统计(调试/确认用)。 */
	public static var trimCount:Int = 0;
	public static var trimSavedPixels:Int = 0;

	/**
	 * 计算透明边裁剪矩形, 返回 [left, top, width, height]; 无需裁剪返回 null。
	 * 仅给"单图"使用(有同名 xml/txt/json 图集的图片会被调用方跳过)。
	 */
	public static function computeTrimRect(bitmap:openfl.display.BitmapData):Null<Array<Int>>
	{
		if (!trimEnabled || bitmap == null) return null;
		var w:Int = bitmap.width;
		var h:Int = bitmap.height;
		if ((w < trimMinDim && h < trimMinDim) || w <= 0 || h <= 0) return null;

		var rect:openfl.geom.Rectangle = null;
		try
		{
			// alpha != 0 的像素包围盒
			rect = bitmap.getColorBoundsRect(0xFF000000, 0x00000000, false);
		}
		catch (e:Dynamic)
		{
			return null;
		}
		if (rect == null || rect.width <= 0 || rect.height <= 0) return null;

		var l:Int = Std.int(Math.floor(rect.x));
		var t:Int = Std.int(Math.floor(rect.y));
		var r:Int = Std.int(Math.ceil(rect.x + rect.width));
		var b:Int = Std.int(Math.ceil(rect.y + rect.height));
		if (l < 0) l = 0;
		if (t < 0) t = 0;
		if (r > w) r = w;
		if (b > h) b = h;
		// 有空间时外扩 2px 透明边, 避免双线性采样在裁剪边缘被 clamp 拉伸
		if (l >= 2) l -= 2;
		if (t >= 2) t -= 2;
		if (r <= w - 2) r += 2;
		if (b <= h - 2) b += 2;

		var tw:Int = r - l;
		var th:Int = b - t;
		if (tw <= 0 || th <= 0) return null;
		if (tw == w && th == h) return null;
		var saved:Float = 1.0 - (tw * th) / (w * h);
		if (saved < trimMinSaved) return null;
		return [l, t, tw, th];
	}
}
