package game.backend.assets;

#if ios
import haxe.io.Path;
import lime.system.System;
import lime.utils.AssetLibrary;
import lime.utils.AssetManifest;
import lime.utils.Assets;

class IOSBundleAssets
{
	static var paths:Map<String, String> = [];

	public static function register():Void
	{
		// The manifest's rootPath is relative to the manifest directory.
		// Reading it by absolute path keeps its assets independent of Documents.
		final root = Path.addTrailingSlash(Path.join([System.applicationDirectory, "assets"]));
		final manifest = AssetManifest.fromFile(root + "manifest/default.json");
		if (manifest == null) throw "Cannot read the bundled iOS asset manifest";
		for (asset in manifest.assets)
		{
			final id:String = Reflect.field(asset, "id") ?? Reflect.field(asset, "path");
			if (id != null) paths.set(id.toLowerCase(), id);
		}
		Assets.registerLibrary("default", AssetLibrary.fromManifest(manifest));
	}

	public static function resolve(id:String):String
		return id == null ? null : (paths.get(id.toLowerCase()) ?? id);
}
#end
