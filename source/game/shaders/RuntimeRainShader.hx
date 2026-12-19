package game.shaders;

import openfl.utils.Assets;
import game.backend.assets.AssetsPaths;

/** Screen-space rain used by the Under Construction stage. */
class RuntimeRainShader extends RuntimePostEffectShader
{
    public var intensity(get, set):Float;
    var time:Float = 0;

    public function new()
    {
        super(Assets.getText(AssetsPaths.fragShader("rain")));
        setFloat("uTime", 0);
        setFloat("uIntensity", 0);
        setFloat("uPuddleScaleY", 1);
        setFloat("uPuddleY", FlxG.height);
        setFloatArray("uRainColor", [0.7, 0.8, 1.0]);
        setBool("uSpriteMode", false);
        setInt("numLights", 0);
    }

    function get_intensity():Float return getFloat("uIntensity");
    public function set_intensity(value:Float):Float
    {
        setFloat("uIntensity", value);
        return value;
    }

    public function update(elapsed:Float)
    {
        time += elapsed;
        setFloat("uTime", time);
    }
}
