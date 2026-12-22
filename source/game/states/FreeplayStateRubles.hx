package game.states;

import game.mobile.utils.SwipeUtil;

import flixel.FlxG;
import flixel.FlxCamera;
import flixel.graphics.frames.FlxFrame;
import flxanimate.FlxAnimate;
import flxanimate.frames.FlxAnimateFrames;
import flixel.math.FlxMatrix;
import flixel.FlxSprite;
import flixel.group.FlxSpriteGroup;
import flixel.math.FlxMath;
import flixel.math.FlxRect;
import flixel.sound.FlxSound;
import flixel.text.FlxText;
import flixel.tweens.FlxEase;
import flixel.tweens.FlxTween;
import flixel.util.FlxColor;
import game.backend.system.Paths;
import game.backend.system.states.MusicBeatSubstate;
import game.backend.utils.Controls;
import game.backend.utils.Highscore;
import game.objects.audio.WaveformSprite;
import game.states.LoadingState;
import game.states.playstate.PlayState;
import openfl.utils.Assets;
import haxe.Json;

/** The album/DVD freeplay screen, recovered from the 1.5 executable.
    The older FreeplayState remains available for engine and editor use. */
class FreeplayStateRubles extends MusicBeatSubstate
{
    // 1.5 FreeplayState.boot stores all 13 tracks, including character mixes.
    public static final songsList:Array<String> = [
        "black2blue",
        "black2blue-picomix",
        "rubls",
        "rubls-picomix",
        "nokia",
        "nokiaredarmix",
        "rofls",
        "roflspivomix",
        "bezdari",
        "bezdarinaisonjimix",
        "bezdariamalgamatmix",
        "hernya",
        "hernyamorumix",
    ];

    static function completedFreeplay(completed:Array<String>):Bool
    {
        if (completed == null) return false;
        for (song in songsList) if (!completed.contains(song)) return false;
        return true;
    }

    public static var reopenOnMenu:Bool = false;
    static var menuReturn:Bool = false;
    static var restorePending:Bool = false;
    static var returnIndex:Int = 0;
    static var returnMix:Int = 0;
    static var discordOnMenu:Bool = false;

    public static function requestDiscordOnMenu() discordOnMenu = true;
    public static function consumeDiscordOnMenu():Bool
    {
        var result = discordOnMenu;
        discordOnMenu = false;
        return result;
    }

    public static function markMenuReturn()
    {
        reopenOnMenu = false;
        menuReturn = true;
        restorePending = false;
    }

    public static function returnState():flixel.FlxState
    {
        game.objects.transitions.RublesTransition.useStickers();
        // The last missing track can also be a mix played from the DVD screen.
        var completed:Array<String> = FlxG.save.data.rubles5UnlockedSong;
        #if ios
        game.backend.utils.IOSDiagnostics.write("Freeplay return: completed=" + Std.string(completed) + " reopen=" + reopenOnMenu + " menu=" + menuReturn);
        #end
        if (completedFreeplay(completed) && completed.contains("add-me-in-5rubles")
            && completed.contains("matematika") && !completed.contains("under-construction"))
        {
            discordOnMenu = false;
            markMenuReturn();
        }
        if (reopenOnMenu)
        {
            reopenOnMenu = false;
            restorePending = true;
            return new RublesFreeplayHost();
        }
        var toMenu = menuReturn;
        menuReturn = false;
        return toMenu ? new game.backend.system.states.MusicBeatState("MenuState") : new game.states.FreeplayState();
    }

    var uiCamera:game.objects.improvedFlixel.FlxCamera;
    var players:Array<RublesDVDPlayer> = [];
    var selected:Int = 0;
    var blocked:Bool = false;
    var choosingMix:Bool = false;
    var previewPending:Bool = false;
    var previewGeneration = 0;
    var previewLoading = false;
    var entrance:Array<FlxTween> = [];
    var exitMovers:Array<{sprite:FlxSprite, dx:Float, dy:Float}> = [];
    var backdropTween:FlxTween;
    var exitTimer:flixel.util.FlxTimer;
    var backdropShader:flixel.addons.display.FlxRuntimeShader;
    var holdTime:Float = 0;
    var repeating:Bool = false;
    var preview:FlxSound;
    #if (lime_vorbis && sys)
    var previewVorbis:lime.media.vorbis.VorbisFile;
    var peakCache:Map<String, game.backend.system.audio.waveform.WaveformData> = [];
    #end
    var menuMusic:FlxSound;
    var album:RublesAlbumRoll;
    var albumTitle:FlxSprite;
    var albumTitleKey:String;
    var scores:RublesDigits;
    var clearDigits:RublesDigits;
    var stars:FlxSprite;
    var songBG:FlxSprite;
    var shadow:FlxSprite;
    var wave:WaveformSprite;
    var waveBG:FlxSprite;
    var pig:FlxSprite;
    var discord:FlxSprite;
    var border:FlxSprite;
    var background:FlxSprite;
    var coins:FlxSprite;
    var bgTween:FlxTween;
    var fadingBG:FlxSprite;
    var songBGKey:String = "b2b";
    var albumTween:FlxTween;
    var onDiscord:Void->Void;
    var unlockedDiscord:Bool = false;
    var discordTime:Float = 0;
    var showingHelp:Bool = false;
    var wasMouseVisible:Bool;
    var scoreLerp:Float = 0;
    var ratingLerp:Float = 0;
    var scoreTarget:Int = 0;
    var ratingTarget:Float = 0;

    public function new(?onClose:Void->Void, ?onDiscord:Void->Void)
    {
        super(FlxColor.TRANSPARENT, false);
        closeCallback = onClose;
        this.onDiscord = onDiscord;
    }

    #if TOUCH_CONTROLS
    var mobileBack:game.mobile.objects.MobileActionButton;
    #end
    override function create()
    {
        uiCamera = new game.objects.improvedFlixel.FlxCamera();
        FlxG.cameras.add(uiCamera, false);
        uiCamera.bgColor = FlxColor.TRANSPARENT;
        camera = uiCamera;
        super.create();
        trace("Rubles Freeplay: creating screen");
        wasMouseVisible = FlxG.mouse.visible;
        game.Main.setMenuCursorVisible(true);
        menuMusic = FlxG.sound.music;
        if (menuMusic != null) menuMusic.pause();

        background = new FlxSprite(0, 0, Paths.image("freeplay/bgfon"));
        background.setGraphicSize(1300, FlxG.height + 16);
        background.updateHitbox();
        background.scrollFactor.set();
        add(background);
        coins = new FlxSprite(0, 198.25, Paths.image("freeplay/bgbgbgbgbgcoins"));
        add(coins);
        var bankCoins = new FlxSprite(0, 198.25, Paths.image("freeplay/pigbankcoins"));
        add(bankCoins);
        shadow = new FlxSprite(0, 0, Paths.image("freeplay/songs_bg/shadow"));
        shadow.setPosition(580, 108.5);
        shadow.alpha = 0.75;
        add(shadow);
        songBG = new FlxSprite(580, 108.5, Paths.image("freeplay/songs_bg/b2b"));
        add(songBG);
        waveBG = new FlxSprite(350, 15, Paths.image("freeplay/waveformbg"));
        waveBG.scale.x = 385;
        waveBG.scrollFactor.set();
        waveBG.updateHitbox();
        album = new RublesAlbumRoll(110, 150);
        add(album);
        albumTitle = new FlxSprite(275, 335);
        albumTitle.frames = Paths.getSparrowAtlas("freeplay/album_roll/album_titles");
        albumTitle.animation.addByIndices("vol1", "VOL.1 placeholder", [0,1,2], "", 24, false);
        albumTitle.animation.addByIndices("vol2", "VOL.1 placeholder", [3,4,5], "", 24, false);
        add(albumTitle);

        loadPlayers();
        // Mask scrolling DVD rows before drawing the header frame and waveform.
        add(waveBG);
        border = new FlxSprite(-4.95, -12.4, Paths.image("freeplay/uniborder"));
        add(border);
        scores = new RublesDigits(910, 20, "score_nums", 6);
        add(scores);
        // FreeplayCleared creates three 45px slots and aligns the value to the right.
        clearDigits = new RublesDigits(1145, 107, "clear_nums", 3);
        add(clearDigits);
        stars = new FlxSprite(100, 105);
        stars.frames = Paths.getSparrowAtlas("freeplay/diff_stars");
        for (difficulty in 1...6)
            stars.animation.addByIndices(Std.string(difficulty), "stars",
                [difficulty * 3 - 2, difficulty * 3 - 1, difficulty * 3], "", 24, false);
        stars.offset.set(0, 0);
        add(stars);
        pig = new FlxSprite(22.5, 414.4);
        pig.frames = Paths.getSparrowAtlas("freeplay/piggybank");
        pig.animation.addByPrefix("pig", "pig", 24, true);
        pig.animation.play("pig");
        add(pig);
        discord = new FlxSprite(0, 0, Paths.image("freeplay/discord-unlock"));
        discord.scrollFactor.set();
        discord.screenCenter();
        discord.visible = unlockedDiscord;
        add(discord);
        if (players.length > 0)
        {
            if (restorePending)
            {
                selected = Std.int(FlxMath.bound(returnIndex, 0, players.length - 1));
                current().restoreMix(returnMix);
                restorePending = false;
            }
            changeSelection(0, true);
        }
        // FreeplayState.buildMenu (0x140974c00), timings in frames at 24 fps.
        background.alpha = 0;
        entrance.push(FlxTween.tween(background, {alpha: 1}, 8 / 24, {ease: FlxEase.quartOut}));
        slideIn(coins, 0, 750, 5);
        slideIn(bankCoins, -500, 0, 15, 4);
        slideIn(pig, -500, 0, 15, 4);
        slideIn(shadow, 700, 0, 8, 6);
        slideIn(songBG, 700, 0, 8, 6);
        slideIn(waveBG, 0, -750, 8);
        slideIn(border, 0, -250, 8);
        slideIn(scores, 0, -750, 8);
        slideIn(clearDigits, 0, -950, 8);
        slideIn(stars, 0, -250, 8);
        for (player in players) slideIn(player, 1450, 950, 11);
        #if TOUCH_CONTROLS
        add(mobileBack = new game.mobile.objects.MobileActionButton(false, uiCamera, 0.45));
        #end
        transitionBackdrop(true);
        trace("Rubles Freeplay: ready, " + players.length + " players");
    }

    function slideIn(sprite:FlxSprite, dx:Float, dy:Float, frames:Int, delay:Int = 0)
    {
        exitMovers.push({sprite: sprite, dx: dx, dy: dy});
        var target = {x: sprite.x, y: sprite.y};
        sprite.setPosition(sprite.x + dx, sprite.y + dy);
        entrance.push(FlxTween.tween(sprite, target, frames / 24, {
            startDelay: delay / 24, ease: FlxEase.quartOut
        }));
    }

    // FreeplayState.toogleBGTransition uses bgOnOptions on the camera's
    // captured background. The overlay fades with the screen's entrance.
    function transitionBackdrop(entering:Bool)
    {
        if (backdropTween != null) backdropTween.cancel();
        var shaderEnabled = game.backend.utils.ClientPrefs.instance.bgOptionsShader
            && game.backend.utils.ClientPrefs.instance.shaders && !game.backend.utils.ClientPrefs.instance.lowQuality;
        if (shaderEnabled)
        {
            if (backdropShader == null)
                backdropShader = new flixel.addons.display.FlxRuntimeShader(
                    Assets.getText(Paths.shaderFragment("engine/bgOnOptions")));
            backdropShader.setFloat("iFactor", entering ? 0 : 1);
            uiCamera.bgShader = backdropShader;
        }
        var from = entering ? 0.0 : 1.0;
        var to = entering ? 1.0 : 0.0;
        backdropTween = FlxTween.num(from, to, 0.25, {
            onComplete: _ -> {
                backdropTween = null;
                if (entering && uiCamera != null) uiCamera.bgShader = null;
            }
        }, value -> {
            if (uiCamera == null) return;
            if (shaderEnabled) backdropShader.setFloat("iFactor", value);
            uiCamera.bgColor = FlxColor.interpolate(FlxColor.TRANSPARENT, 0x990f0f0d, value);
        });
    }

    function loadPlayers()
    {
        var ext:Dynamic = Json.parse(Assets.getText(Paths.json("freeplay-mixes")));
        var week:Dynamic = Json.parse(Assets.getText("assets/weeks/5rubles.json"));
        var completed:Array<String> = FlxG.save.data.rubles5UnlockedSong;
        if (completed == null) completed = [];
        unlockedDiscord = completedFreeplay(completed) && FlxG.save.data.seenDiscordFreeplayHelp != true;
        var index = 0;
        for (song in (cast week.songs : Array<Dynamic>))
        {
            var name:String = song.songName;
            var key = Paths.formatToSongPath(name);
            var data:Dynamic = Reflect.field(ext, key);
            if (data == null) continue;
            var player = new RublesDVDPlayer(index++, name, data, completed);
            players.push(player);
            add(player);
        }
    }

    function current():RublesDVDPlayer
        return players.length == 0 ? null : players[selected];

    function changeSelection(delta:Int, snap:Bool = false)
    {
        if (players.length == 0) return;
        if (!snap)
        {
            if (delta != 0) game.mobile.haptics.HapticUtil.vibrate(0, 0.01, 0.5);
            if (choosingMix) current().restoreMix(0);
            choosingMix = false;
            current().unselect();
            selected = FlxMath.wrap(selected + delta, 0, players.length - 1);
            FlxG.sound.play(Paths.sound("scrollMenu"), 0.6);
        }
        for (i => player in players)
            player.moveToIndex(i - selected, snap);
        current().highlight();
        refreshSelection(snap);
        stopPreview();
        previewPending = true;
    }

    function refreshSelection(snap:Bool = false)
    {
        var p = current();
        if (p == null) return;
        album.changeAlbum(p.albumName(), snap);
        var bg = p.backgroundName();
        var key = "freeplay/songs_bg/" + bg;
        if (bg != songBGKey && Assets.exists(Paths.getPath("images/" + key + ".png")))
        {
            if (bgTween != null) bgTween.cancel();
            bgTween = null;
            if (fadingBG != null)
            {
                remove(fadingBG, true);
                fadingBG.destroy();
                fadingBG = null;
            }
            if (!snap)
            {
                fadingBG = new FlxSprite(songBG.x, songBG.y, songBG.graphic);
                fadingBG.scrollFactor.copyFrom(songBG.scrollFactor);
                fadingBG.color = songBG.color;
                insert(members.indexOf(songBG) + 1, fadingBG);
                // Keep the old image on top through the first render after loading.
                var previous = fadingBG;
                FlxG.signals.postDraw.addOnce(() -> {
                    if (fadingBG != previous) return;
                    bgTween = FlxTween.tween(previous, {alpha: 0}, 0.075, {
                        onComplete: _ -> {
                            remove(previous, true);
                            previous.destroy();
                            fadingBG = null;
                            bgTween = null;
                        }
                    });
                });
            }
            songBG.loadGraphic(Paths.image(key));
            songBGKey = bg;
        }
        songBG.color = FlxColor.WHITE;
        var volume = p.volumeName();
        if (albumTitleKey != p.albumName())
        {
            albumTitleKey = p.albumName();
            // Blue is the start of the change animation. The last frame is the plain title.
            albumTitle.animation.play(volume, true, false);
            if (snap) albumTitle.animation.finish();
        }
        var score = p.scoreData();
        scoreTarget = score == null ? 0 : score.score;
        ratingTarget = score == null ? 0 : score.rating * 100;
        var difficulty = Std.string(Std.int(FlxMath.bound(p.difficulty(), 1, 5)));
        if (stars.animation.name != difficulty)
        {
            stars.animation.play(difficulty, true);
            if (snap) stars.animation.finish();
        }
    }

    function stopPreview()
    {
        previewGeneration++;
        if (preview != null)
        {
            preview.stop();
            preview.destroy();
            preview = null;
        }
        #if (lime_vorbis && sys)
        if (previewVorbis != null)
        {
            previewVorbis.clear();
            previewVorbis = null;
        }
        #end
        if (wave != null)
        {
            remove(wave, true);
            wave.destroy();
            wave = null;
        }
    }

    function playPreview()
    {
        var p = current();
        if (p == null) return;
        var song = p.songName();
        var id = Paths.getPath("songs/" + Paths.formatToSongPath(song) + "/Inst." + Paths.SOUND_EXT);
        var path = Assets.getPath(id);
        #if (lime_vorbis && sys)
        // Desktop can stream the original Ogg without decoding the entire song.
        // Modified or embedded assets fall back to the asynchronous decoder below.
        if (startStreamPreview(song, path)) return;
        #end
        var generation = previewGeneration;
        var started = haxe.Timer.stamp();
        // Only one decode at a time. While busy, keep just the latest selection.
        previewLoading = true;
        new lime.app.Future(() -> {
            var buffer = path == null ? null : lime.media.AudioBuffer.fromFile(path);
            if (buffer == null)
            {
                var sound = Paths.inst(song);
                if (sound == null) throw "Missing instrumental " + song;
                buffer = @:privateAccess sound.__buffer;
            }
            var data = game.backend.system.audio.waveform.WaveformDataParser.interpretAudioBuffer(buffer);
            return {buffer: buffer, data: data};
        }, true).onError(error -> {
            previewLoading = false;
            trace("Freeplay preview: " + error);
        }).onComplete(result -> {
            previewLoading = false;
            #if DEV_BUILD
            trace("Freeplay preview decoded " + song + " in "
                + Math.round((haxe.Timer.stamp() - started) * 1000) + "ms"
                + (generation != previewGeneration ? " (stale)" : ""));
            #end
            if (generation != previewGeneration || blocked) return;
            startPreview(openfl.media.Sound.fromAudioBuffer(result.buffer), result.data);
        });
    }

    #if (lime_vorbis && sys)
    function startStreamPreview(song:String, path:String):Bool
    {
        var started = haxe.Timer.stamp();
        try
        {
            var key = Paths.formatToSongPath(song);
            var expected = "./assets/songs/" + key + "/Inst." + Paths.SOUND_EXT;
            var table = Paths.getPath("data/freeplay-waveforms/" + key + ".bin");
            if (path == null || !sys.FileSystem.exists(expected) || !Assets.exists(table)
                || sys.FileSystem.fullPath(path) != sys.FileSystem.fullPath(expected)) return false;
            var size = sys.FileSystem.stat(path).size;
            var cacheKey = key + "#" + size;
            var data = peakCache.get(cacheKey);
            if (data == null)
            {
                var bytes = Paths.getBytes("data/freeplay-waveforms/" + key + ".bin");
                data = game.backend.system.audio.waveform.WaveformDataParser.fromPeakTable(bytes, size);
                if (data == null) return false;
                peakCache.set(cacheKey, data);
            }
            var vorbis = lime.media.vorbis.VorbisFile.fromFile(path);
            if (vorbis == null) return false;
            previewVorbis = vorbis;
            var buffer = lime.media.AudioBuffer.fromVorbisFile(vorbis);
            if (buffer == null)
            {
                vorbis.clear();
                previewVorbis = null;
                return false;
            }
            startPreview(openfl.media.Sound.fromAudioBuffer(buffer), data);
            if (preview == null)
            {
                vorbis.clear();
                previewVorbis = null;
                return false;
            }
            #if DEV_BUILD
            trace("Freeplay stream ready " + song + " in "
                + Math.round((haxe.Timer.stamp() - started) * 1000) + "ms");
            #end
            return true;
        }
        catch (e:Dynamic)
        {
            if (previewVorbis != null)
            {
                previewVorbis.clear();
                previewVorbis = null;
            }
            trace("Freeplay stream fallback: " + e);
            return false;
        }
    }
    #end

    function startPreview(sound:openfl.media.Sound, data:game.backend.system.audio.waveform.WaveformData)
    {
        try
        {
            preview = FlxG.sound.load(sound, 0.7, true);
            if (preview == null) return;
            preview.loopTime = Math.floor(preview.length * 0.1);
            preview.play(false, preview.loopTime, Math.floor(preview.length * 0.45));
            wave = WaveformSprite.buildFromWaveformData(data, null, FlxColor.LIME, 0.5);
            wave.waveformColor = FlxColor.LIME;
            wave.setPosition(350, waveBG.y - 21);
            // WaveformSprite uses width/height as mesh coordinates.
            // Updating a sprite hitbox would offset the mesh from the header.
            wave.width = 365;
            wave.height = 125;
            wave.offset.set();
            wave.scale.set(1, 1);
            // The waveform sits above the album and every DVD/icon layer.
            add(wave);
        }
        catch (e:Dynamic) { trace("Freeplay preview: " + e); }
    }

    function confirmSong()
    {
        var p = current();
        if (p == null || blocked) return;
        var song = p.songName();
        if (PlayState.loadSong(song, null, null, false) == null)
        {
            trace("Freeplay chart unavailable: " + song);
            return;
        }
        blocked = true;
        game.mobile.haptics.HapticUtil.vibrate(0, 0.05, 0.5);
        reopenOnMenu = true;
        menuReturn = false;
        returnIndex = selected;
        returnMix = p.mixIndex();
        previewPending = false;
        stopPreview();
        if (menuMusic != null) menuMusic.stop();
        p.confirm();
        FlxG.sound.play(Paths.sound("freeplay/confirm"), 0.7);
        LoadingState.loadAndSwitchState(new PlayState());
        FlxTween.tween(uiCamera, {zoom: 1.25, "targetOffset.x": 25}, 0.5, {ease: FlxEase.cubeIn});
    }

    function exitToMenu(discordRequested:Bool = false)
    {
        if (blocked) return;
        blocked = true;
        previewPending = false;
        for (tween in entrance) if (!tween.finished) tween.cancel();
        // The native preview occupies FlxG.sound.music. Here it has its own channel.
        if (preview != null && preview.playing)
        {
            previewGeneration++;
            entrance.push(FlxTween.tween(preview, {pitch: 3.0}, 4 / 24, {
                ease: FlxEase.quartIn,
                onComplete: _ -> {
                    stopPreview();
                    FlxG.sound.playMusic(Paths.music("freakyMenu"), 0.7);
                    menuMusic = FlxG.sound.music;
                    menuMusic.pitch = 3;
                    entrance.push(FlxTween.tween(menuMusic, {pitch: 1.0}, 2 / 24, {ease: FlxEase.quartOut}));
                }
            }));
        }
        else
        {
            stopPreview();
            if (menuMusic != null && menuMusic.exists) menuMusic.resume();
        }
        FlxG.sound.play(Paths.sound("freeplay/close"), 0.7);
        if (discord.visible)
        {
            FlxG.save.data.seenDiscordFreeplayHelp = true;
            FlxG.save.flush();
            discord.visible = false;
        }
        var cb = discordRequested ? onDiscord : null;
        transitionBackdrop(false);
        FlxTween.tween(background, {alpha: 0}, 0.25, {ease: FlxEase.cubeIn});
        for (m in exitMovers)
            entrance.push(FlxTween.tween(m.sprite, {
                x: m.sprite.x + m.dx, y: m.sprite.y + m.dy
            }, 0.25, {ease: FlxEase.expoIn}));
        exitTimer = new flixel.util.FlxTimer().start(1 / 3, _ -> {
            close();
            if (cb != null) FlxG.signals.postUpdate.addOnce(cb);
        });
    }

    override function update(elapsed:Float)
    {
        super.update(elapsed);
        // The original smooths score and clear percentage before updating the digits.
        scoreLerp = smoothCounter(scoreLerp, scoreTarget, elapsed);
        ratingLerp = smoothCounter(ratingLerp, ratingTarget, elapsed);
        var scoreValue = Std.int(scoreLerp);
        var ratingValue = Std.int(ratingLerp);
        if (scores.value != scoreValue) scores.value = scoreValue;
        if (clearDigits.value != ratingValue) clearDigits.value = ratingValue;
        if (blocked) return;
        if (wave != null && preview != null)
        {
            wave.time = preview.time / 1000;
            wave.y = waveBG.y - 21;
        }
        if (entrance.length > 0)
        {
            entrance = [for (tween in entrance) if (!tween.finished) tween];
            if (entrance.length > 0) return;
        }
        if (previewPending && !previewLoading)
        {
            previewPending = false;
            playPreview();
        }
        SwipeUtil.poll(this);
        var pointer:flixel.input.FlxPointer = SwipeUtil.tap;
        if (!SwipeUtil.touchMode && FlxG.mouse.justPressed) pointer = FlxG.mouse;
        var c = Controls.instance;
        if (c.BACK #if TOUCH_CONTROLS || mobileBack.tapped() #end)
        {
            if (choosingMix) cancelChoice();
            else exitToMenu();
            return;
        }
        if (discord.visible)
        {
            discordTime += elapsed;
            if (discordTime >= 3 || c.ACCEPT || (pointer != null && pointer.overlaps(discord, uiCamera)))
                exitToMenu(true);
            return;
        }
        if (choosingMix)
        {
            if (c.ACCEPT) confirmSong();
            else if (c.UI_LEFT_P || SwipeUtil.wheel > 0 || SwipeUtil.dx < 0)
            {
                if (current().changeMix(-1)) mixChanged();
            }
            else if (c.UI_RIGHT_P || SwipeUtil.wheel < 0 || SwipeUtil.dx > 0)
            {
                if (current().changeMix(1)) mixChanged();
            }
            else if (pointer != null)
            {
                var point = pointer.getWorldPosition(uiCamera);
                var p = current();
                var direction = p.arrowAt(point.x, point.y);
                if (direction != 0)
                {
                    if (p.changeMix(direction)) mixChanged();
                }
                else if (point.x >= p.x && point.x <= p.x + 489 && point.y >= p.y && point.y <= p.y + 104)
                    confirmSong();
                else cancelChoice();
                point.put();
            }
            return;
        }
        var repeat = false;
        if (!c.UI_UP && !c.UI_DOWN)
        {
            repeating = false;
            holdTime = 0;
        }
        else
        {
            if (!repeating && holdTime >= 0.9) repeating = true;
            else if (repeating && holdTime >= 0.07)
            {
                holdTime = 0;
                repeat = true;
            }
            holdTime += elapsed;
        }
        if (c.UI_UP_P || (repeat && c.UI_UP) || SwipeUtil.wheel > 0 || SwipeUtil.dy < 0)
            changeSelection(-1);
        else if (c.UI_DOWN_P || (repeat && c.UI_DOWN) || SwipeUtil.wheel < 0 || SwipeUtil.dy > 0)
            changeSelection(1);
        else if (c.ACCEPT) acceptSelection();
        else if (pointer != null)
        {
            var mousePos = pointer.getWorldPosition(uiCamera);
            for (i => p in players)
            {
                if (mousePos.x >= p.x && mousePos.x <= p.x + 489 &&
                    mousePos.y >= p.y && mousePos.y <= p.y + 104)
                {
                    if (i == selected) acceptSelection();
                    else changeSelection(i - selected);
                    break;
                }
            }
            mousePos.put();
        }
    }

    static function smoothCounter(from:Float, to:Float, elapsed:Float):Float
    {
        if (from == to) return to;
        // CoolUtil.smoothLerp uses a 0.5s interval and a 0.01 decay.
        var next = FlxMath.lerp(from, to, 1 - Math.pow(0.01, elapsed / 0.5));
        return Math.abs(next - to) <= Math.max(0.00001, Math.abs(to) * 0.01) ? to : next;
    }

    function acceptSelection()
    {
        var p = current();
        if (p == null) return;
        if (!choosingMix && p.canChooseMix())
        {
            holdTime = 0;
            repeating = false;
            choosingMix = true;
            p.beginChoose();
        }
        else confirmSong();
    }

    function cancelChoice()
    {
        choosingMix = false;
        current().endChoose();
        mixChanged();
    }

    function mixChanged()
    {
        refreshSelection();
        stopPreview();
        previewPending = true;
    }

    override function destroy()
    {
        stopPreview();
        if (exitTimer != null) exitTimer.cancel();
        if (backdropTween != null) backdropTween.cancel();
        if (bgTween != null) bgTween.cancel();
        fadingBG = null;
        for (tween in entrance) if (!tween.finished) tween.cancel();
        if (albumTween != null) albumTween.cancel();
        FlxG.mouse.visible = wasMouseVisible;
        super.destroy();
        if (uiCamera != null)
        {
            if (FlxG.cameras.list.contains(uiCamera)) FlxG.cameras.remove(uiCamera, true);
            uiCamera = null;
        }
    }
}

private class RublesDVDPlayer extends FlxSpriteGroup
{
    public var baseName:String;
    var data:Dynamic;
    var mixes:Array<Dynamic>;
    var mix:Int = 0;
    var index:Int;
    var completed:Array<String>;
    var deck:FlxSprite;
    var title:FlxText;
    var titleGlow:openfl.filters.GlowFilter;
    var icons:Array<FlxSprite> = [];
    var extra:FlxSprite;
    var right:FlxSprite;
    var pulse:Float = 0;
    var scrollTime:Float = 0;
    var scrollRange:Float = 0;
    var showDelay:Float = 0;
    static var flicker:Array<Float>;
    static var flickerIndex:Int = 0;
    var newStamp:FlxSprite;
    var arrow:FlxSprite;
    var targetIndex:Int = 0;
    var visualIndex:Float = 0;
    var selected:Bool = false;
    var choosing:Bool = false;

    public function new(index:Int, name:String, data:Dynamic, completed:Array<String>)
    {
        super();
        this.index = index;
        if (flicker == null) flicker = [for (_ in 0...101) FlxG.random.float(0.85, 1.15)];
        baseName = name;
        this.data = data;
        this.completed = completed;
        mixes = data.mixes == null ? [] : cast data.mixes;
        deck = new FlxSprite();
        deck.frames = Paths.getSparrowAtlas("freeplay/dvd_player");
        deck.offset.set(65, 367);
        deck.animation.addByIndices("idle", "dvd_player", [0,1,2,3,4,5], "", 24, true);
        deck.animation.addByIndices("select", "dvd_player", [6,7,8,9,10,11,12,13,14,15], "", 24, false);
        deck.animation.addByIndices("selected-loop", "dvd_player", [13,14,15], "", 24, true);
        deck.animation.addByIndices("confirm", "dvd_player", [16,17,18,19,20,21,22,23,24,25,26,27,28,29,30,31,32,33,34,35], "", 24, false);
        deck.animation.addByIndices("confirm-loop", "dvd_player", [33,34,35], "", 24, true);
        deck.animation.addByIndices("unselect", "dvd_player", [9,8,7,6], "", 24, false);
        deck.animation.finishCallback = n -> {
            if (n == "select") deck.animation.play("selected-loop");
            else if (n == "unselect") deck.animation.play("idle");
            else if (n == "confirm") deck.animation.play("confirm-loop");
        };
        deck.animation.play("idle");
        add(deck);
        if (data.unMixIcon != null) extra = makeIcon(data.unMixIcon);
        icons.push(makeIcon(data.icon));
        if (baseCompleted()) for (m in mixes) icons.push(makeIcon(m.r_icon));
        var display = new game.objects.improvedFlixel.FlxFixedText(247, 38, 215, "", 34);
        title = display;
        title.setFormat(Paths.font("Technology.ttf"), 34, FlxColor.fromString(colorString()), "left");
        titleGlow = new openfl.filters.GlowFilter(title.color, 1, 8, 8, 1, 2);
        display.filters = [titleGlow];
        title.wordWrap = false;
        add(title);
        arrow = makeArrow(248);
        right = makeArrow(448);
        right.flipX = true;
        var isNew = data.newTrack == true && !baseCompleted();
        newStamp = new FlxSprite(isNew ? 450 : 400, 5);
        var stampKey = isNew ? "new_stamp" : "newmix_stamp";
        newStamp.frames = Paths.getSparrowAtlas("freeplay/" + stampKey);
        newStamp.animation.addByPrefix("newStamp", isNew ? "NEW0" : "NEWMIX", 24, true);
        newStamp.animation.play("newStamp");
        add(newStamp);
        refresh();
    }

    public function songName():String
        return mix == 0 ? baseName : Std.string(mixes[mix - 1].r_song);
    public function albumName():String
        return mix == 0 ? Std.string(data.album) : Std.string(mixes[mix - 1].r_album);
    public function volumeName():String
    {
        return switch (albumName()) {
            case "b2bpico", "rubpico", "vol2": "vol2";
            default: "vol1";
        }
    }
    public function backgroundName():String
        return data.bgSpr == null ? "b2b" : Std.string(data.bgSpr);
    public function colorString():String
        return data.color == null ? "#FFFFFF" : Std.string(data.color);
    public function difficulty():Int
        return mix == 0 ? Std.int(data.difficulty) : Std.int(mixes[mix - 1].r_difficulty);
    public function scoreData():Null<game.backend.utils.Highscore.ScoreData>
        return Highscore.getSongData(songName(), "");
    function baseCompleted():Bool
        return completed.contains(Paths.formatToSongPath(baseName));

    function makeArrow(px:Int):FlxSprite
    {
        var a = new FlxSprite(px, 43);
        a.frames = Paths.getSparrowAtlas("freeplay/selector");
        a.animation.add("static", [0], 12, false);
        a.animation.add("press", [1], 12, false);
        a.animation.finishCallback = n -> { if (n == "press") a.animation.play("static"); };
        a.animation.play("static");
        add(a);
        return a;
    }

    function makeIcon(name:String):FlxSprite
    {
        var s = new FlxSprite();
        s.frames = Paths.getSparrowAtlas("freeplay/icons/" + name);
        s.animation.add("idle", [0], 24, false);
        s.animation.add("confirm", [0,1,2,3,4,5], 24, false);
        s.animation.add("unconfirm", [5,4,3,2,1,0], 24, false);
        s.animation.play("idle");
        s.setPosition(-s.width * 0.5, -s.height * 0.35);
        add(s);
        return s;
    }

    function placeIcon(s:FlxSprite, dx:Float, size:Float, opacity:Float, tint:FlxColor, duration:Float, delay:Float = 0)
    {
        FlxTween.cancelTweensOf(s);
        FlxTween.cancelTweensOf(s.scale);
        FlxTween.cancelTweensOf(s.offset);
        if (duration == 0)
        {
            s.scale.set(size, size);
            s.offset.x = dx;
            s.alpha = opacity;
            s.color = tint;
            return;
        }
        var options = {startDelay: delay, ease: s == extra ? FlxEase.cubeOut : FlxEase.backOut};
        // ColorTween writes sprite.alpha as well as sprite.color in Flixel 5.6.
        var from = s.color;
        from.alphaFloat = s.alpha;
        tint.alphaFloat = opacity;
        FlxTween.tween(s.scale, {x: size, y: size}, duration, options);
        FlxTween.tween(s.offset, {x: dx}, duration, options);
        FlxTween.color(s, duration, from, tint, options);
    }

    function refresh(animate:Bool = false)
    {
        pulse = 0;
        title.text = choosing ? (mix == 0 ? data.selectName : mixes[mix - 1].r_name)
            : (data.overrideDisplayName == null ? baseName.toUpperCase() : data.overrideDisplayName);
        title.alignment = choosing ? "center" : "left";
        title.color = choosing ? FlxColor.WHITE : FlxColor.fromString(colorString());
        // DVDText changes its glow together with the selected text color.
        titleGlow.color = title.color.to24Bit();
        (cast title : game.objects.improvedFlixel.FlxFixedText).filters = [titleGlow];
        title.fieldWidth = choosing ? 215 : 0;
        title.wordWrap = false;
        scrollTime = 0;
        scrollRange = choosing ? 0 : Math.max(0, title.width - 215);
        title.offset.x = 0;
        title.clipRect = scrollRange > 0 ? FlxRect.get(0, 0, 215, title.height) : null;
        arrow.visible = right.visible = choosing;
        if (extra != null && !choosing)
            placeIcon(extra, 0, 1, 1, FlxColor.WHITE, animate ? 0.125 : 0);
        for (i => s in icons)
        {
            var active = i == mix;
            var dx = 0;
            if (choosing && !active)
                dx = extra != null ? -75 : (i - mix == 1 || i - mix == -2 ? 75 : -75);
            var side = choosing && !active;
            var opacity = choosing ? (active ? 1.0 : 0.75) : (i == 0 && extra == null ? 1.0 : 0.0);
            placeIcon(s, dx, side ? 0.75 : 1, opacity, side ? FlxColor.GRAY : FlxColor.WHITE,
                animate ? (choosing ? 0.25 : 0.15) : 0);
        }
        // Reorder only the icon slots. FlxSpriteGroup.add reapplies the group transform.
        var front = choosing ? icons[mix] : (extra != null ? extra : icons[0]);
        var slot = members.indexOf(deck) + 1;
        if (extra != null && extra != front) members[slot++] = extra;
        for (icon in icons) if (icon != front) members[slot++] = icon;
        members[slot] = front;
        newStamp.visible = data.newTrack == true && !baseCompleted();
        if (baseCompleted()) for (m in mixes)
            if (!completed.contains(Paths.formatToSongPath(m.r_song))) newStamp.visible = true;
    }

    public function arrowAt(px:Float, py:Float):Int
    {
        // The artwork is only 14x25. Give each arrow a finger-sized target.
        for (a in [arrow, right])
            if (a.visible && Math.abs(px - a.x - a.width / 2) <= 38 &&
                Math.abs(py - a.y - a.height / 2) <= 42)
                return a == arrow ? -1 : 1;
        return 0;
    }

    public function changeMix(delta:Int):Bool
    {
        // The character mixes become selectable after the base song is completed.
        if (!baseCompleted() || mixes.length == 0 || delta == 0) return false;
        game.mobile.haptics.HapticUtil.vibrate(0, 0.01, 0.5, 0.1);
        showDelay = 0;
        for (icon in icons)
        {
            FlxTween.completeTweensOf(icon);
            FlxTween.completeTweensOf(icon.scale);
            FlxTween.completeTweensOf(icon.offset);
        }
        mix = FlxMath.wrap(mix + delta, 0, mixes.length);
        refresh(true);
        (delta < 0 ? arrow : right).animation.play("press", true);
        FlxTween.cancelTweensOf(title.scale);
        title.scale.set(1.15, 0.75);
        FlxTween.tween(title.scale, {x: 1.035, y: 0.9}, 2 / 24, {
            onComplete: _ -> FlxTween.tween(title.scale, {x: 1, y: 1}, 2 / 24)
        });
        FlxG.sound.play(Paths.sound("freeplay/char_choose"), 0.7);
        return true;
    }

    public function mixIndex():Int return mix;

    public function restoreMix(index:Int)
    {
        mix = baseCompleted() ? Std.int(FlxMath.bound(index, 0, mixes.length)) : 0;
        refresh();
    }

    public function highlight()
    {
        selected = true;
        deck.animation.play("idle", true);
        refresh();
    }
    public function canChooseMix():Bool return baseCompleted() && mixes.length > 0;
    public function beginChoose()
    {
        choosing = true;
        deck.animation.play("select", true);
        if (extra == null) refresh(true);
        else
        {
            extra.animation.play("confirm", true);
            showDelay = 0.125;
            placeIcon(extra, 75, 0.85, 0.7, FlxColor.WHITE, 5 / 24, showDelay);
        }
        FlxG.sound.play(Paths.sound("freeplay/open"), 0.6);
    }
    public function endChoose()
    {
        choosing = false;
        FlxTween.cancelTweensOf(title.scale);
        title.scale.set(1, 1);
        deck.animation.play("unselect", true);
        showDelay = 0;
        mix = 0;
        refresh(true);
        if (extra != null) extra.animation.play("unconfirm", true);
        arrow.visible = false;
        FlxG.sound.play(Paths.sound("freeplay/close"), 0.5);
    }
    public function unselect()
    {
        selected = false;
        choosing = false;
        deck.animation.play("idle", true);
        refresh();
        arrow.visible = false;
    }
    public function confirm()
    {
        deck.animation.play("confirm", true);
        showDelay = 0;
        var chosen = !choosing && extra != null ? extra : icons[mix];
        chosen.animation.play("confirm", true);
        arrow.visible = right.visible = false;
    }

    public function moveToIndex(relative:Int, snap:Bool)
    {
        targetIndex = relative;
        if (snap)
        {
            visualIndex = relative;
            applyVisualIndex();
        }
    }

    function applyVisualIndex()
    {
        setPosition(680 + visualIndex * 75,
            390 + visualIndex * 150 - (visualIndex < 1 ? 20 * Math.min(1, 1 - visualIndex) : 0));
        var darkness = FlxMath.bound(Math.abs(visualIndex) * 0.5, 0, 1) * 0.5;
        var tint = FlxColor.WHITE.getDarkened(darkness);
        deck.color = tint;
        if (extra != null) extra.color = tint;
        if (!choosing) for (s in icons) s.color = tint;
        right.color = tint;
        newStamp.color = tint;
        arrow.color = tint;
        if (!choosing) title.color = FlxColor.fromString(colorString()).getDarkened(darkness);
    }

    override function update(elapsed:Float)
    {
        if (showDelay > 0)
        {
            showDelay -= elapsed;
            if (showDelay <= 0) refresh(true);
        }
        if (choosing && showDelay <= 0)
        {
            pulse += elapsed;
            title.alpha = Math.sin(pulse * 5 * Math.PI) < 0 ? 0.6 : 1;
            title.color = FlxColor.WHITE;
        }
        else
        {
            flickerIndex = (flickerIndex + 1) % flicker.length;
            title.alpha = flicker[flickerIndex];
        }
        // DVDText.initMove / moveTextRight / moveTextLeft (Windows 1.5).
        if (scrollRange > 0 && title.clipRect != null)
        {
            scrollTime += elapsed;
            var phase = Math.max(0, scrollTime - 0.6) % 4.6;
            var progress = phase < 2.3 ? Math.min(1, phase / 2) : Math.max(0, (4.3 - phase) / 2);
            var pixel = Math.round(scrollRange * FlxEase.sineInOut(progress));
            if (title.offset.x != pixel)
            {
                title.offset.x = pixel;
                var clip = title.clipRect;
                clip.x = pixel;
                title.clipRect = clip;
            }
        }
        // The original uses fpsLerp(index, targetIndex, 0.15).
        if (visualIndex != targetIndex)
        {
            var previous = visualIndex;
            visualIndex = game.backend.utils.CoolUtil.fpsLerp(visualIndex, targetIndex, 0.15, elapsed);
            if (Math.abs(previous - visualIndex) > 1e-7) applyVisualIndex();
        }
        super.update(elapsed);
    }
}

private class RublesAlbumRoll extends FlxAnimate
{
    static var atlasPath:String = "images/freeplay/album_roll";
    var current:String;
    var cover:FlxFrame;
    var coverMatrix = new FlxMatrix();
    var pinned:Array<flixel.graphics.FlxGraphic> = [];

    static function prepareAtlas():String
    {
        var path = Paths.getPath(atlasPath);
        var cached = FlxAnimateFrames.framesCollections.get(path);
        // The animation cache can outlive the Flixel bitmap cache on a state switch.
        if (cached != null && (cached.frames == null || Lambda.exists(cached.frames,
            f -> f == null || f.parent == null || f.parent.bitmap == null)))
            FlxAnimateFrames.framesCollections.remove(path);
        return path;
    }

    function pin(graphic:flixel.graphics.FlxGraphic)
    {
        if (graphic != null && !pinned.contains(graphic))
        {
            graphic.incrementUseCount();
            pinned.push(graphic);
        }
    }

    public function new(x:Float, y:Float)
    {
        super(x, y, prepareAtlas());
        for (frame in frames.frames) pin(frame.parent);
        anim.addByFrameLabel("appear", "on", 24, null, false);
        anim.addByFrameLabel("idle", "iiddllee", 24, null, true);
        anim.addByFrameLabel("switch", "choose", 24, null, false);
        anim.onComplete.add((name, _) -> { if (name != "idle") anim.play("idle"); });
        anim.play("appear");
    }
    public function changeAlbum(name:String, snap:Bool)
    {
        if (name == null || current == name) return;
        current = name;
        var path = "freeplay/album_roll/" + name;
        if (!Assets.exists(Paths.getPath("images/" + path + ".png"))) path = "freeplay/album_roll/vol1";
        var graphic = Paths.image(path);
        pin(graphic);
        cover = graphic.imageFrame.frame;
        if (!snap) anim.play("switch", true);
    }

    // AlbumRoll 0x140b4d7a0 scales the source texture in symbol space.
    // Avoid CPU readback from GPU-cached assets and keep the atlas UVs intact.
    override function drawLimb(limb:FlxFrame, matrix:FlxMatrix, ?colorTransform:openfl.geom.ColorTransform,
        ?filterin:Bool, ?blendMode:openfl.display.BlendMode, ?shader:flixel.system.FlxAssets.FlxShader,
        ?cameras:Array<FlxCamera>)
    {
        if (cover != null && limb != null && limb.name == "0002")
        {
            coverMatrix.identity();
            coverMatrix.scale(280 / cover.sourceSize.x, 280 / cover.sourceSize.y);
            coverMatrix.concat(matrix);
            matrix = coverMatrix;
            limb = cover;
        }
        super.drawLimb(limb, matrix, colorTransform, filterin, blendMode, shader, cameras);
    }

    override function destroy()
    {
        super.destroy();
        cover = null;
        for (graphic in pinned) graphic.decrementUseCount();
        pinned = [];
    }
}

private class RublesDigits extends FlxSpriteGroup
{
    var digits:Array<FlxSprite> = [];
    var atlas:String;
    public var value(default, set):Int = 0;
    public function new(x:Float, y:Float, atlas:String, count:Int)
    {
        super(x, y);
        this.atlas = atlas;
        for (i in 0...count)
        {
            var s = new FlxSprite(i * (atlas == "score_nums" ? 60 : 45), 0);
            s.frames = Paths.getSparrowAtlas("freeplay/" + atlas);
            for (n in 0...10)
                s.animation.addByPrefix("n" + n, atlas + "000" + n, 0, false);
            digits.push(s);
            add(s);
        }
        set_value(0);
    }
    function set_value(v:Int):Int
    {
        value = Std.int(Math.max(0, v));
        var str = Std.string(value);
        if (atlas == "score_nums") while (str.length < digits.length) str = "0" + str;
        for (i in 0...digits.length)
        {
            var at = str.length - digits.length + i;
            digits[i].visible = at >= 0;
            if (at >= 0) digits[i].animation.play("n" + str.charAt(at));
        }
        return value;
    }
}
