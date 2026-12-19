package game.backend.utils;

import game.backend.assets.AssetsPaths;

/** Lists chart files once, including separate difficulty charts. */
class ChartCatalog
{
    public static function list():Array<String>
    {
        var result:Array<String> = [];
        var seenFolders:Map<String, Bool> = new Map();
        var seenFiles:Map<String, Bool> = new Map();
        var root = Constants.SONG_CHART_FILES_FOLDER;
        var entries = AssetsPaths.getFolderDirectories(root, true);
        entries.reverse();
        for (entry in entries)
        {
            // Some asset libraries return nested paths for a folder listing.
            var relative = entry.substr(root.length + 1);
            var name = relative.split("/")[0];
            if (name.length == 0) continue;
            var folder = root + "/" + name;
            var folderKey = folder.toLowerCase();
            if (seenFolders.exists(folderKey)) continue;
            seenFolders.set(folderKey, true);
            for (file in AssetsPaths.getFolderContent(folder, true))
            {
                var key = file.toLowerCase();
                if (!key.startsWith(folderKey + "/") || !key.endsWith(".json") || seenFiles.exists(key)) continue;
                var filename = key.substr(folderKey.length + 1);
                if (filename.contains("/")) continue;
                var stem = filename.substr(0, filename.length - 5);
                var song = name.toLowerCase();
                if (stem != song && !stem.startsWith(song + "-")) continue;
                seenFiles.set(key, true);
                result.push(file);
            }
        }
        return result;
    }
}
