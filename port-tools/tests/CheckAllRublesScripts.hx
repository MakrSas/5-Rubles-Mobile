import hscript.Parser;
import sys.FileSystem;
import sys.io.File;
using StringTools;

/** Syntax-check asset HScript using the defines from a generated build hxml. */
class CheckAllRublesScripts
{
	static function walk(root:String, relative:String, files:Array<String>)
	{
		for (name in FileSystem.readDirectory(root + "/" + relative))
		{
			final next = relative.length == 0 ? name : relative + "/" + name;
			final full = root + "/" + next;
			if (FileSystem.isDirectory(full)) walk(root, next, files);
			else if (name.endsWith(".hx")) files.push(next);
		}
	}

	static function main()
	{
		final args = Sys.args();
		if (args.length != 2) throw "Expected asset directory and build hxml";
		final root = args[0];
		final defines = new Map<String, Dynamic>();
		for (line in File.getContent(args[1]).split("\n"))
		{
			if (!line.startsWith("-D ")) continue;
			final parts = line.substr(3).trim().split("=");
			final name = parts.shift();
			defines.set(name, parts.length == 0 ? "1" : parts.join("="));
		}
		for (name in ["cpp", "sys", "target.threaded", "target.static"])
			if (!defines.exists(name)) defines.set(name, "1");
		if (!defines.exists("haxe_ver")) defines.set("haxe_ver", "4.306");
		final files:Array<String> = [];
		walk(root, "", files);
		files.sort(Reflect.compare);
		var failures = 0;
		for (name in files)
		{
			final parser = new Parser();
			parser.allowJSON = parser.allowMetadata = parser.allowTypes = true;
			parser.preprocesorValues = defines.copy();
			try parser.parseString(File.getContent(root + "/" + name), name)
			catch (error:Dynamic)
			{
				failures++;
				Sys.println('$name: $error');
			}
		}
		Sys.println('Parsed ${files.length} scripts, $failures errors');
		if (failures != 0) Sys.exit(1);
	}
}
