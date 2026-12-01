# Lobby-code admission

Both PCs need the same build (lobby protocol 5). The four-digit UI and leading zeroes are preserved.

Steam's public lobby search resolves a code lookup digest to a lobby ID. The plaintext code is not published. Joining the Steam lobby starts a pending verification step; it does not grant a game slot. The owner sends a random, expiring challenge. The client responds with an HMAC-SHA256 proof bound to the lobby, host Steam identity, guest Steam identity, and challenge. The owner publishes the admitted guest's Steam ID only after a valid proof. Readiness, avatars, and match networking use only the owner and that admitted guest.

There are still exactly two gameplay slots. The underlying Steam lobby reserves extra raw membership capacity so an unverified member cannot immediately occupy the only guest slot. Unverified members are never included in the game's player list. Steam does not provide a password callback before entering a public lobby, so this is a game-level admission gate, not a guarantee that outsiders cannot enter the underlying Steam lobby.

Each Steam identity is limited to three failed proofs per minute. Challenges expire after ten seconds. The normal client permits five code lookups per minute. Pending joins time out or leave on BACK; ID entry and Steam invites cannot bypass verification. A guest can leave and a new code-validated guest can take the slot. Match-end returns keep the admitted pair in their existing lobby.

## Limits of four digits

A four-digit code has only 10,000 possibilities. Its public lookup digest can be exhaustively searched offline; the network attempt limits do not prevent that. These codes are convenient pairing identifiers with validation, not password-strength protection. Strong protection against deliberate guessing requires longer random secrets or a different discovery/admission service. A modified host is also authoritative over its own lobby and match.

## Verification

`tests/integration/lobby_admission_test.gd` covers the host/client handshake, rejection of wrong codes, forged approvals, replay and expiry, readiness isolation, pending-join cancellation, attempt limits, and a valid guest joining despite unrelated raw Steam members. Existing lobby-code, match-end, cancellation, departure, and combat suites exercise the surrounding flow.

API reference: [Steam matchmaking](https://partner.steamgames.com/doc/api/ISteamMatchmaking), [Steam networking messages](https://partner.steamgames.com/doc/api/ISteamNetworkingMessages).
