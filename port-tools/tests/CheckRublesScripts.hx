import hscript.Parser;
import sys.io.File;
using StringTools;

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
				final code = File.getContent(path);
				parser.parseString(code, path);
				// FlxSound multiplies pitch by timeScale. Applying the rate here
				// a second time makes the audio end before the cutscene.
				var pitchAssignments = 0;
				for (line in code.split("\n"))
				{
					final statement = StringTools.trim(line);
					if (statement.startsWith("music.pitch =") || statement.startsWith("sound.pitch ="))
					{
						if (!statement.endsWith("= 1;"))
							throw 'Unexpected pitch multiplier in $path: $statement';
						pitchAssignments++;
					}
				}
				if (pitchAssignments != 6) throw 'Missing pitch assignments in $path';
				Sys.println('$mode $path OK');
			}
		}
	}
}
