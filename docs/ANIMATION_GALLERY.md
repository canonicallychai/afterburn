# Animation gallery
Open **ANIMATION GALLERY** from the training menu. Twenty independent character displays loop idle, forward/back running, left/right strafing, jump/land, forward/back slides, four dash directions, sword swing, parry, successful deflection, left/right turn-in-place, and gun draw/return, aim, and fire/recoil.

Behind them, two enemy rows show the campaign enemy bodies on their own loops:

- **Pursuer (Sapper Bot):** spawn, idle, crawl, turn, attack (rear-up windup with the light tell, then the slam), hit, and death (breaks apart, then rebuilds).
- **Gunner (alien):** idle, run, aim (sweeping up and down), fire (glow tell and recoil every 1.5 s), hit, and death (plays, sinks, then rebuilds).

Enemy displays drive the bodies directly through `scripts/testing/enemy_gallery_actor.gd`, without AI, collision or damage.

WASD flies the inspection camera; mouse looks around; Space/Ctrl moves up/down; Shift speeds up; R resets the view; Esc opens the existing pause/navigation menu. Floating labels track each display, including its jumping height. The gallery uses the same world-character animation functions as the duel, without combat actors or damage. Each exhibit has its own rig and loop clock.

Scene: `scenes/testing/animation_gallery.tscn`. Gallery layout/camera: `scripts/testing/animation_gallery.gd`. Loop drivers: `scripts/testing/animation_gallery_actor.gd`.

