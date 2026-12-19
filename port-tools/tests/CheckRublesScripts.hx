import hscript.Parser;
import sys.io.File;

/** Parse the Black2Blue intros with the defines used by both macOS builds. */
class CheckRublesScripts
{
	static function main()
	{
		for (mode in ["dev", "release"])
		{
			for (song in ["black2blue", "black2blue-picomix"])
			{
				final parser = new Parser();
				parser.allowJSON = parser.allowMetadata = parser.allowTypes = true;
				parser.preprocesorValues = new Map<String, Dynamic>();
				parser.preprocesorValues.set(mode == "dev" ? "DEV_BUILD" : "RELEASE_BUILD", "1");
				parser.preprocesorValues.set("mac", "1");
				final path = 'assets/data/$song/intro.hx';
				parser.parseString(File.getContent(path), path);
				Sys.println('$mode $path OK');
			}
		}
	}
}
