# Steam multiplayer testing

Steps 1 and 2 add Steam initialization and two-person lobbies. Online gameplay
is not implemented yet.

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

Both names should appear, with the host marked. Click **Ready** on both PCs and
verify both see the ready state. **Cancel Ready** reverses it. **Leave Lobby**
clears the local session; if the original host leaves, the guest also leaves
rather than silently migrating the host. Back keeps the lobby active while
returning to the main menu; quitting leaves the lobby. Requests time out after
20 seconds and show a retryable error. Lobby ID joins reject other games and
incompatible protocol versions under App ID 480.

Next: peer connections, map hash agreement, then authoritative gameplay
replication and movement smoothing. Readiness currently confirms lobby state;
it does not start a match.
Two-PC testing needs the same game build and separate signed-in Steam accounts.
Test App ID 480 is shared by other developers. Lobbies carry an Afterburn game
marker, protocol version, and original host ID. Future lobby searches must
filter on that marker and protocol version as well.
