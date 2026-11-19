# Steam multiplayer testing

Steam initialization, two-person lobbies, movement, combat, and rounds are
implemented. Client movement prediction and latency compensation are pending.

Open Steam and sign in, launch Afterburn, choose **ONLINE 1v1 / STEAM SETUP**,
then click **Connect to Steam**. The screen should show your Steam name and ID.
Steam may display Spacewar because this development setup uses Valve's test
App ID 480. No Steam Direct payment is needed for this test identity.

Steam initializes only on request. Local modes remain available if Steam is
closed or initialization fails. Restart the Godot editor after installing the
extension so it discovers the native library.

Dependency: official GodotSteam 4.24 GDExtension (Godot 4.4+ package), downloaded
from https://codeberg.org/godotsteam/godotsteam/releases/tag/v4.24-gde.
Downloaded archive SHA-256:
`d4358888959a03f4df0c71aafbcdca8f34b8cb9d4522aa5c8454f0e9e3debbf7`.
The project's session calls `steamInitEx(480, false)` and pumps callbacks from
an always-processing autoload, including while the game is paused. The App ID
is passed directly; no `steam_appid.txt` is required for this initialization.
Use the GDExtension with stock Godot, not a custom editor containing another
copy of GodotSteam. Keep the package's license files with redistributed builds.

For lobby testing, open the same build on both PCs before sending an invite.
The host clicks **Host 1v1 lobby**, then **Invite Friend**. The guest accepts the
Steam invite while Afterburn is running. Alternatively the host uses **Copy
Lobby ID**, sends the ID, and the guest pastes it into **Join by Lobby ID**.
Friends-only lobbies have exactly two slots; both testers should be Steam
friends. Overlay availability can depend on how Godot was launched; joining by
ID avoids relying on the overlay. An invite that launches Spacewar instead of
Afterburn is a limitation of sharing test App ID 480; launch Afterburn first.

Both names should appear, with the host marked.
Steam profile pictures appear beside the local account and each lobby member.
Pictures load asynchronously and are cached for the session; a placeholder is
shown while loading or when Steam has no usable avatar. No Web API key is needed.

Click **Ready** on both PCs and
verify both see the ready state. **Cancel Ready** reverses it. **Leave Lobby**
clears the local session; if the original host leaves, the guest also leaves
rather than silently migrating the host. Back keeps the lobby active while
returning to the main menu; quitting leaves the lobby. Requests time out after
20 seconds and show a retryable error. Lobby ID joins reject other games and
incompatible protocol versions under App ID 480.

After both players are ready, the host chooses a map and clicks **Start 1v1**.
Both PCs must have exactly the same JSON file (including filename) in
their `Afterburn Maps` folder. The guest compares its file's SHA-256 against the
host's before loading; mismatch or missing files return an error instead of
starting different worlds. There is no automatic map transfer yet. The default
arena is also available and requires no saved map file.

Host controls P1, guest controls P2. Both can walk, look, jump, slide, and dash.
The host runs movement and collision for both actors; the guest submits input
and displays smoothed authoritative snapshots. Mouse aim is immediate on the
guest, but position waits for the host: some input delay is expected until
prediction/reconciliation is added. LMB swings the sword, F parries, and Q starts
the revolver sequence when sufficient ammo has been earned. Both players start
with zero ammo. Sword hits and successful parries earn ammo using the local duel
rules; the host alone resolves hits, parry windows, cooldowns, damage, healing,
and ammo rewards. Guest weapons only animate host state and never run hit queries.

The host scores knockouts and kill-zone falls, waits five seconds, then resets
both players at their authored spawns with full health, zero ammo, and fresh
charges/stability. First to five wins the match. The guest receives the same
score, winner, death state, countdown, and round reset.
The top-center HUD shows five white life circles for each player, with the host's
Steam portrait on the left and the guest's on the right, separated by an ×.
Each death removes one circle from that player. Losing all five circles loses
the match; a rematch restores them. Missing avatars use P1/P2 placeholders.

After a match, the host
can press Esc and click **Start rematch**. Local Tab switching and R reset are
disabled online. Ragdoll presentation runs locally on each PC; exact bone poses
are not replicated.
Press Esc and click **Return to lobby** to end the test on both PCs; Esc alone
toggles the menu without pausing the shared simulation. Disconnects or 15 seconds
without traffic end the test. Rejoin and ready up if the lobby itself was lost.

Transport uses the existing GodotSteam `ISteamNetworkingMessages` bindings:
reliable control/combat messages on channel 6, sequenced unreliable input/snapshots on
channel 7 at 30 Hz. Only the other lobby member is accepted. Packets carry the
lobby, protocol version, and per-match token; stale/invalid input and snapshots
are ignored. Attack requests have monotonic IDs and round IDs so duplicates or
late requests cannot replay an attack in a later round. Reliable combat events
carry state updates and one-time effects; snapshots also carry health, ammo,
stability, attack poses, deaths, and scores for convergence after packet loss.
The lobby protocol is now 3, so both PCs need this updated build.
This does not install a second Steam extension or switch the editor.

Next: live internet combat verification, then client prediction and latency
compensation. Parry timing is judged on the host, so latency can affect the guest.
Two-PC testing needs the same game build and separate signed-in Steam accounts.
Test App ID 480 is shared by other developers. Lobbies carry an Afterburn game
marker, protocol version, and original host ID. Future lobby searches must
filter on that marker and protocol version as well.
