package backend.cne.script;

/**
 * CNE 脚本源码预处理：
 *  - 去除 // 与 /* *\/ 注释（hscript-meteoric 解析器不会跳过注释）
 *  - 将 0x 十六进制字面量转换为十进制（hscript 词法器不支持 0x）
 *  - 拆分链式赋值 A = B = C;（hscript 不支持链式赋值）
 */
class CNEScriptPreprocess
{
	public static function process(code:String):String
	{
		if (code == null) return '';
		var out = new StringBuf();
		var i = 0;
		var n = code.length;
		while (i < n)
		{
			var c = code.charCodeAt(i);
			// 字符串字面量原样保留（处理转义）
			if (c == '"'.code || c == "'".code)
			{
				var quote = c;
				out.addChar(c);
				i++;
				while (i < n)
				{
					var c2 = code.charCodeAt(i);
					out.addChar(c2);
					i++;
					if (c2 == '\\'.code)
					{
						if (i < n)
						{
							out.addChar(code.charCodeAt(i));
							i++;
						}
						continue;
					}
					if (c2 == quote) break;
				}
				continue;
			}
			// 行注释
			if (c == '/'.code && i + 1 < n && code.charCodeAt(i + 1) == '/'.code)
			{
				i += 2;
				while (i < n && code.charCodeAt(i) != '\n'.code) i++;
				continue;
			}
			// 块注释
			if (c == '/'.code && i + 1 < n && code.charCodeAt(i + 1) == '*'.code)
			{
				i += 2;
				while (i + 1 < n && !(code.charCodeAt(i) == '*'.code && code.charCodeAt(i + 1) == '/'.code)) i++;
				i += 2;
				continue;
			}
			// 十六进制字面量 0x...
			if (c == '0'.code && i + 1 < n && (code.charCodeAt(i + 1) == 'x'.code || code.charCodeAt(i + 1) == 'X'.code))
			{
				var prev = i > 0 ? code.charCodeAt(i - 1) : 0;
				var isIdentPrev = (prev >= 'a'.code && prev <= 'z'.code) || (prev >= 'A'.code && prev <= 'Z'.code)
					|| (prev >= '0'.code && prev <= '9'.code) || prev == '_'.code;
				if (!isIdentPrev)
				{
					var j = i + 2;
					while (j < n)
					{
						var h = code.charCodeAt(j);
						var isHex = (h >= '0'.code && h <= '9'.code) || (h >= 'a'.code && h <= 'f'.code) || (h >= 'A'.code && h <= 'F'.code);
						if (!isHex) break;
						j++;
					}
					if (j > i + 2)
					{
						var v:Int = 0;
						var k = i + 2;
						while (k < j)
						{
							var h = code.charCodeAt(k);
							var d = 0;
							if (h >= '0'.code && h <= '9'.code) d = h - '0'.code;
							else if (h >= 'a'.code && h <= 'f'.code) d = h - 'a'.code + 10;
							else d = h - 'A'.code + 10;
							v = (v << 4) | d;
							k++;
						}
						out.add(Std.string(v));
						i = j;
						continue;
					}
				}
			}
			out.addChar(c);
			i++;
		}
		var res = out.toString();
		// hscript 不支持对可选链赋值（a?.b = x），统一降级为普通属性访问
		res = res.split('?.').join('.');
		// CNE flixel fork 的 FlxTypedGroup.resolveGroup 静态方法兼容
		res = res.split('FlxTypedGroup.resolveGroup(').join('__cneResolveGroup(');
		// CNE flixel fork 的 camera/sprite addShader / removeShader 方法兼容
		var reAdd = ~/([A-Za-z_][A-Za-z0-9_.\[\]']*)\.addShader\(/g;
		res = reAdd.map(res, function(r:EReg):String return '__cneAddShader(' + r.matched(1) + ', ');
		var reRem = ~/([A-Za-z_][A-Za-z0-9_.\[\]']*)\.removeShader\(/g;
		res = reRem.map(res, function(r:EReg):String return '__cneRemoveShader(' + r.matched(1) + ', ');
		return splitChainedAssignments(res);
	}

	static function splitChainedAssignments(code:String):String
	{
		var out = new StringBuf();
		for (line in code.split('\n'))
		{
			var t = line.trim();
			var bad = t.length < 5 || !t.endsWith(';') || t.indexOf('=') < 0
				|| t.indexOf('==') >= 0 || t.indexOf('!=') >= 0 || t.indexOf('<=') >= 0 || t.indexOf('>=') >= 0
				|| t.indexOf('+=') >= 0 || t.indexOf('-=') >= 0 || t.indexOf('*=') >= 0 || t.indexOf('/=') >= 0
				|| t.indexOf('%=') >= 0 || t.indexOf('&&') >= 0 || t.indexOf('||') >= 0 || t.indexOf('?') >= 0
				|| t.indexOf('=>') >= 0 || t.startsWith('return') || t.startsWith('var ') || t.startsWith('final ');
			if (bad)
			{
				out.add(line + '\n');
				continue;
			}
			var semi = t.substr(0, t.length - 1);
			var parts = semi.split('=');
			if (parts.length < 3)
			{
				out.add(line + '\n');
				continue;
			}
			var rhs = parts[parts.length - 1].trim();
			var ok = rhs.length > 0 && rhs.indexOf('=') < 0 && rhs.indexOf(';') < 0;
			var lhsList:Array<String> = [];
			var lhsRe = ~/^[A-Za-z_][A-Za-z0-9_.\[\]]*$/;
			if (ok)
			{
				for (i in 0...parts.length - 1)
				{
					var lhs = parts[i].trim();
					if (lhs.length == 0 || !lhsRe.match(lhs))
					{
						ok = false;
						break;
					}
					lhsList.push(lhs);
				}
			}
			if (!ok)
			{
				out.add(line + '\n');
				continue;
			}
			var indent = '';
			var k = 0;
			while (k < line.length && (line.charAt(k) == ' ' || line.charAt(k) == '\t'))
			{
				indent += line.charAt(k);
				k++;
			}
			var idx = lhsList.length - 1;
			while (idx >= 0)
			{
				out.add(indent + lhsList[idx] + ' = ' + rhs + ';\n');
				idx--;
			}
		}
		return out.toString();
	}
}
