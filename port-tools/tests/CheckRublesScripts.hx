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
				// Reassign the stored pitch to apply timeScale exactly once.
				// The original 1.5 cutscene uses a 4x fast-forward.
				var pitchAssignments = 0;
				for (line in code.split("\n"))
				{
					final statement = StringTools.trim(line);
					if (statement.startsWith("music.pitch =") || statement.startsWith("sound.pitch ="))
					{
						if (statement != "music.pitch = music.pitch;" && statement != "sound.pitch = sound.pitch;")
							throw 'Unexpected pitch multiplier in $path: $statement';
						pitchAssignments++;
					}
				}
				if (pitchAssignments != 4) throw 'Missing pitch assignments in $path';
				if (!code.contains("final skipRate = 4.0;")) throw 'Unexpected fast-forward rate in $path';
				Sys.println('$mode $path OK');
			}
		}
	}
}
