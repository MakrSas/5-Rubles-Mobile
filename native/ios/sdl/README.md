# SDL UIScene support for Lime 8.2.3

The UIKit changes are backported from [Lime d006f5de620d](https://github.com/openfl/lime/commit/d006f5de620d8906ec41081286b3079936e6bec0) to the SDL revision used by Lime 8.2.3, `22d6e09a8ded9a0a6880ed02ed069d637f987540`.

The headers here cover the iPhone device compilation of the four UIKit source files. The original SDL license is in `LICENSE.txt`. The backport retains the older SDL implementation where possible and uses the storyboard controller directly when opening the launch screen.

`port-tools/patch-ios-lime.py` compiles the four files and replaces their corresponding members in the generated iOS archive. It checks the original archive hash before replacing anything. The installed Lime library stays unchanged.
