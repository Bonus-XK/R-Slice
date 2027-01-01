package funkin.backend.shaders;

import backend.Paths;
import flixel.addons.display.FlxRuntimeShader;
import flixel.graphics.tile.FlxGraphicsShader;

/**
 * CNE 兼容：CustomShader —— 按名称加载 mod 的 shaders/<name>.frag 运行时着色器。
 * 通过 FlxGraphicsShader 已展开的源码提取 Flixel/OpenFL 标准头，把 CNE shader 的
 * `#pragma header` 替换后交给 FlxRuntimeShader 编译，从而支持 openfl_TextureCoordv /
 * flixel_texture2D(bitmap, uv) 等新式 Flixel shader 写法。
 */
class CustomShader extends FlxRuntimeShader implements hscript.IHScriptCustomBehaviour
{
	public var name:String = null;
	public var valid:Bool = false;

	static var stdHeader:String = null;
	static var stdVertex:String = null;

	static function ensureStd()
	{
		if (stdHeader != null && stdVertex != null) return;
		try
		{
			var base = new FlxGraphicsShader();
			stdVertex = base.glVertexSource;
			var frag = base.glFragmentSource;
			var idx = frag.indexOf('void main');
			stdHeader = idx >= 0 ? frag.substr(0, idx) : frag;
		}
		catch (e:Dynamic)
		{
			stdHeader = '';
			stdVertex = null;
		}
	}

	public function new(?shaderName:String = null, ?fragCode:String = null, ?vertCode:String = null)
	{
		name = shaderName;
		ensureStd();
		var frag:String = fragCode;
		var vert:String = vertCode;
		#if sys
		if (frag == null && shaderName != null)
		{
			try
			{
				var p = Paths.getPath('shaders/' + shaderName + '.frag', TEXT);
				if (p != null && NativeFileSystem.exists(p)) frag = NativeFileSystem.getContent(p);
			}
			catch (e:Dynamic) {}
		}
		#end
		if (frag != null && frag.length > 0)
		{
			valid = true;
			frag = frag.split('#pragma header').join(stdHeader);
			if (vert == null) vert = stdVertex;
		}
		else
		{
			valid = false;
			// 空实现：退回 Flixel 默认 shader 源码，避免挂到 Sprite/Camera 后绘制异常
			frag = stdHeader + '\nvoid main(void)\n{\n\tgl_FragColor = flixel_texture2D(bitmap, openfl_TextureCoordv);\n}\n';
			vert = stdVertex;
		}
		super(frag, vert);
	}

	public function setShaderName(n:String):Void
	{
		name = n;
	}

	// hscript 动态字段读写（CNE 的 CustomShader 允许脚本直接写 u_xxx 等 uniform）
	var __fields:Map<String, Dynamic> = new Map();

	public function hget(field:String):Dynamic
	{
		if (__fields.exists(field)) return __fields.get(field);
		return null;
	}

	var flushedAll:Bool = false;

	public function hset(field:String, val:Dynamic):Dynamic
	{
		__fields.set(field, val);
		// 直接写 openfl Shader 的参数数组：既避免 FlxRuntimeShader.setXxx 找不到字段时的日志刷屏（每帧磁盘 IO 掉帧），
		// 又让运行时 shader 的 uniform 真正生效
		try
		{
			if (paramsReady())
			{
				if (!flushedAll)
				{
					flushedAll = true;
					for (k => v in __fields) setParam(k, v);
				}
				else
				{
					setParam(field, val);
				}
			}
		}
		catch (e:Dynamic) {}
		return val;
	}

	@:privateAccess
	function paramsReady():Bool
	{
		return this.__paramFloat != null || this.__paramInt != null || this.__paramBool != null;
	}

	@:privateAccess
	function setParam(field:String, val:Dynamic):Bool
	{
		if (this.__paramFloat != null && (Std.isOfType(val, Float) || Std.isOfType(val, Int)))
		{
			for (p in this.__paramFloat)
				if (p.name == field)
				{
					p.value = [val];
					return true;
				}
		}
		if (this.__paramInt != null && Std.isOfType(val, Int))
		{
			for (p in this.__paramInt)
				if (p.name == field)
				{
					p.value = [val];
					return true;
				}
		}
		if (this.__paramBool != null && Std.isOfType(val, Bool))
		{
			for (p in this.__paramBool)
				if (p.name == field)
				{
					p.value = [val];
					return true;
				}
		}
		return false;
	}
}
