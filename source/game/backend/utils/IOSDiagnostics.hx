package game.backend.utils;

class IOSDiagnostics
{
    #if ios
    static var bytesWritten:Int = -1;
    static final limit:Int = 16 * 1024 * 1024;
    static final seen:Map<String, Bool> = [];
    static function path():String
        return haxe.io.Path.join([lime.system.System.documentsDirectory, "twist-diagnostic.log"]);
    #end

    public static function write(message:String):Void
    {
        #if ios
        try
        {
            final file = path();
            if (bytesWritten < 0)
                bytesWritten = sys.FileSystem.exists(file) ? sys.FileSystem.stat(file).size : 0;
            final line = DateTools.format(Date.now(), "%Y-%m-%d %H:%M:%S") + " " + message + "\n";
            if (bytesWritten + line.length > limit)
            {
                final previous = file + ".previous";
                if (sys.FileSystem.exists(previous)) sys.FileSystem.deleteFile(previous);
                sys.FileSystem.rename(file, previous);
                bytesWritten = 0;
            }
            final out = sys.io.File.append(file, false);
            out.writeString(line);
            out.close();
            bytesWritten += line.length;
        }
        catch (_:Dynamic) {}
        #end
    }

    public static function once(key:String):Void
    {
        #if ios
        if (!seen.exists(key))
        {
            seen.set(key, true);
            write(key);
        }
        #end
    }

    public static function error(context:String, error:Dynamic):Void
    {
        #if ios
        write("ERROR " + context + ": " + Std.string(error) + "\n" +
            haxe.CallStack.toString(haxe.CallStack.exceptionStack(true)));
        #end
    }
}
