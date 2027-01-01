package backend.cne.script;

import backend.cne.CNEChart;
import backend.cne.CNECompat;
import backend.cne.script.CNEOptions;
import backend.cne.script.CNEPlayStateShim;
import haxe.PosInfos;
import hscript.Expr;
import hscript.Interp;
import hscript.Parser;
import hscript.Tools;


/**
 * CNE 兼容 HScript 解释器：在标准 hscript 基础上补充 parentInstance 字段回退解析。
 */
class CNEInterp extends Interp
{
	public var parentInstance:Dynamic = null;
	var parentFieldMap:Map<String, Bool> = new Map();
	var parentMethodCache:Map<String, Dynamic> = new Map();
	static var classCache:Map<String, Dynamic> = new Map();

	public function new()
	{
		super();
	}

	public function setParentInstance(p:Dynamic):Void
	{
		parentInstance = p;
		parentFieldMap = new Map();
		parentMethodCache = new Map();
		if (p != null)
		{
			try
			{
				for (f in Type.getInstanceFields(Type.getClass(p))) parentFieldMap.set(f, true);
			}
			catch (e:Dynamic) {}
		}
	}

	override function resolve(id:String):Dynamic
	{
		if (variables.exists(id)) return variables.get(id);
		if (imports.exists(id))
		{
			var v = imports.get(id);
			if (v != null) return v;
		}
		if (parentInstance != null)
		{
			if (parentMethodCache.exists(id)) return parentMethodCache.get(id);
			try
			{
				if (parentFieldMap.exists(id))
				{
					var v:Dynamic = Reflect.getProperty(parentInstance, id);
					if (v != null && Reflect.isFunction(v)) parentMethodCache.set(id, v);
					return v;
				}
				var v2:Dynamic = Reflect.getProperty(parentInstance, id);
				if (v2 != null) return v2;
			}
			catch (e:Dynamic) {}
		}
		if (usingPrefixes != null)
		{
			for (prefix in usingPrefixes)
			{
				var full = prefix.join('.') + '.' + id;
				if (classCache.exists(full))
				{
					var cc = classCache.get(full);
					if (cc != null) return cc;
				}
				else
				{
					var c0 = Type.resolveClass(full);
					classCache.set(full, c0);
					if (c0 != null) return c0;
				}
			}
		}
		if (classCache.exists(id)) return classCache.get(id);
		var c:Dynamic = Tools.getClass(id);
		classCache.set(id, c);
		if (c != null) return c;
		return super.resolve(id);
	}
}

/**
 * CNE 兼容脚本：一条 data/**\/*.hx 脚本的运行时封装。
 * 参考：CodenameEngine 1.0.1 funkin.backend.scripting.Script / HScript
 */
class CNEScript
{
	public var path:String;
	public var fileName:String;
	public var mod:String;
	public var active:Bool = true;
	public var loaded:Bool = false;
	public var interp:CNEInterp;
	public var parser:Parser;
	public var expr:Expr;
	public var code:String = null;
	var errCounts:Map<String, Int> = new Map();
	var fnCache:Map<String, Bool> = new Map();
	var fnRefs:Map<String, Dynamic> = new Map();

	public function new(path:String, code:String, mod:String)
	{
		this.path = path;
		var parts = path.split('/');
		this.fileName = parts.length > 0 ? parts[parts.length - 1] : path;
		this.mod = mod;
		this.code = code;

		interp = new CNEInterp();
		parser = new Parser();
		parser.allowTypes = true;
		parser.allowMetadata = true;
		parser.allowJSON = true;
		parser.onImport = function(pathSeg:Array<String>, star:Bool, asName:Null<String>)
		{
			if (star || pathSeg == null || pathSeg.length == 0)
			{
				interp.registerImport(pathSeg, star, asName);
				return;
			}
			var full = pathSeg.join('.');
			var c:Dynamic = Type.resolveClass(full);
			if (c == null)
			{
				try c = hscript.Tools.getClass(full)
				catch (e:Dynamic) c = null;
			}
			if (c != null)
			{
				var name = asName != null ? asName : pathSeg[pathSeg.length - 1];
				interp.imports.set(name, c);
			}
			else
			{
				interp.registerImport(pathSeg, star, asName);
			}
		};
		parser.onUsing = function(p:Array<String>) interp.registerUsing(p);
		parser.onPackage = function(p:Array<String>) interp.registerPackage(p);

		interp.errorHandler = function(e:Dynamic)
		{
			trace('[CNE-Script] $fileName: ' + Std.string(e));
		};
		interp.variables.set('trace', Reflect.makeVarArgs(function(args:Array<Dynamic>)
		{
			var s = '';
			for (a in args)
			{
				if (s.length > 0) s += ', ';
				s += Std.string(a);
			}
			trace('[$fileName] $s');
		}));
	}

	public function setParent(parent:Dynamic):Void
	{
		interp.setParentInstance(parent);
	}

	public function setVar(name:String, value:Dynamic):Void
	{
		if (interp != null && interp.variables != null) interp.variables.set(name, value);
	}

	public function getVar(name:String):Dynamic
	{
		if (interp != null && interp.variables != null) return interp.variables.get(name);
		return null;
	}

	/** 解析并执行脚本顶层代码（含顶层函数/变量声明）；失败只记录不抛出 */
	public function load():Bool
	{
		if (loaded) return true;
		loaded = true;
		if (code == null || code.trim().length == 0) return true;
		try
		{
			expr = parser.parseString(CNEScriptPreprocess.process(code), fileName);
			if (expr != null) interp.execute(expr);
		}
		catch (e:Dynamic)
		{
			logErr('load', e);
			return false;
		}
		return true;
	}

	public function hasFunction(name:String):Bool
	{
		if (fnCache.exists(name)) return fnCache.get(name);
		var res = false;
		if (interp != null && interp.variables != null && interp.variables.exists(name))
		{
			var f:Dynamic = interp.variables.get(name);
			res = f != null && Reflect.isFunction(f);
			if (res) fnRefs.set(name, f);
		}
		fnCache.set(name, res);
		return res;
	}

	/** 调用脚本中定义的顶层函数，异常安全 */
	public function call(name:String, ?args:Array<Dynamic>):Dynamic
	{
		if (!active || interp == null) return null;
		if (!hasFunction(name)) return null;
		try
		{
			var f:Dynamic = fnRefs.exists(name) ? fnRefs.get(name) : interp.variables.get(name);
			return Reflect.callMethod(null, f, args != null ? args : []);
		}
		catch (e:Dynamic)
		{
			logErr(name, e);
			return null;
		}
	}

	function logErr(ctx:String, e:Dynamic):Void
	{
		var msg = Std.string(e);
		var key = ctx + '|' + msg;
		var c = errCounts.exists(key) ? errCounts.get(key) : 0;
		c++;
		errCounts.set(key, c);
		if (c <= 3) trace('[CNE-Script] $fileName.$ctx() 异常: ' + msg);
		else if (c == 4) trace('[CNE-Script] $fileName.$ctx() 同类异常已抑制: ' + msg);
	}

	public function destroy():Void
	{
		if (!active) return;
		call('destroy', []);
		active = false;
		interp = null;
		parser = null;
		expr = null;
	}
}

