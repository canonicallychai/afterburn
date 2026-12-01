extends RefCounted
## Host-owned admission; raw Steam membership never grants a gameplay slot.
const CHANNEL := 5
const MAX_PACKET_BYTES := 1024
const CHALLENGE_MS := 10000
const FAILURE_WINDOW_MS := 60000
const MAX_FAILURES := 3
var session: Node
var guest_id := 0
var pending_lobby := 0
var pending_code := ""
var pending_nonce := ""
var _approved_nonce := ""
var _challenges: Dictionary = {}
var _failures: Dictionary = {}
var _last_hello := 0

static func lookup(code: String) -> String:
    return ("afterburn-code-v5:" + code).sha256_text()

static func proof(code: String, nonce: String, lobby: int, owner: int, guest: int) -> String:
    var message := "afterburn-admission-v5|%d|%d|%d|%s" % [lobby, owner, guest, nonce]
    return Crypto.new().hmac_digest(HashingContext.HASH_SHA256, code.to_utf8_buffer(), message.to_utf8_buffer()).hex_encode()

func reset() -> void:
    guest_id = 0
    pending_lobby = 0
    pending_code = ""
    pending_nonce = ""
    _approved_nonce = ""
    _challenges.clear()

func _raw_members(lobby: int) -> Array[int]:
    var ids: Array[int] = []
    for index in int(session.steam.call("getNumLobbyMembers", lobby)):
        ids.append(int(session.steam.call("getLobbyMemberByIndex", lobby, index)))
    return ids

func _blocked(id: int) -> bool:
    if not _failures.has(id):
        return false
    if Time.get_ticks_msec() >= int(_failures[id].until):
        _failures.erase(id)
        return false
    return int(_failures[id].count) >= MAX_FAILURES

func _failure(id: int) -> void:
    if not _failures.has(id) or Time.get_ticks_msec() >= int(_failures[id].until):
        _failures[id] = {"count": 0, "until": Time.get_ticks_msec() + FAILURE_WINDOW_MS}
    _failures[id].count += 1

func _send(peer: int, lobby: int, kind: String, fields: Dictionary = {}) -> void:
    var packet := fields.duplicate()
    packet.type = kind
    packet.protocol = session.PROTOCOL
    packet.lobby = lobby
    session.steam.call("sendMessageToUser", peer, var_to_bytes(packet), 8, CHANNEL)

func sync_host(ids: Array[int]) -> void:
    if guest_id != 0 and not ids.has(guest_id):
        guest_id = 0
        _approved_nonce = ""
        session.steam.call("setLobbyData", session.lobby_id, "guest", "0")
    for id in _challenges.keys():
        if not ids.has(id):
            _challenges.erase(id)
    # Only one authenticated guest is admitted, regardless of raw lobby membership.
    if guest_id != 0:
        return
    for id in ids:
        if id != session.steam_id and not _challenges.has(id) and not _blocked(id):
            _challenge(id)

func _challenge(id: int) -> void:
    if _blocked(id):
        _send(id, session.lobby_id, "denied")
        return
    if not _challenges.has(id):
        _challenges[id] = {"nonce": Crypto.new().generate_random_bytes(24).hex_encode(), "until": Time.get_ticks_msec() + CHALLENGE_MS, "sent": -1000}
    if Time.get_ticks_msec() - int(_challenges[id].sent) < 500:
        return
    _challenges[id].sent = Time.get_ticks_msec()
    _send(id, session.lobby_id, "challenge", {"nonce": _challenges[id].nonce})

func begin(lobby: int, code: String) -> void:
    pending_lobby = lobby
    pending_code = code
    pending_nonce = ""
    _hello()

func _hello() -> void:
    if pending_lobby == 0:
        return
    _last_hello = Time.get_ticks_msec()
    _send(int(session.steam.call("getLobbyOwner", pending_lobby)), pending_lobby, "hello")

func accept_transport(id: int) -> void:
    var lobby: int = pending_lobby if pending_lobby != 0 else session.lobby_id
    if lobby == 0:
        # Steam can request the session just before the LobbyEnter callback.
        lobby = session.pending_id if session._joining_by_code else 0
    if lobby == 0:
        return
    var owner := int(session.steam.call("getLobbyOwner", lobby))
    if (owner == session.steam_id and _raw_members(lobby).has(id)) or (owner != session.steam_id and id == owner):
        session.steam.call("acceptSessionWithUser", id)

func tick() -> void:
    for packet in session.steam.call("receiveMessagesOnChannel", CHANNEL, 32):
        var payload: Variant = packet.get("payload")
        if not payload is PackedByteArray or payload.is_empty() or payload.size() > MAX_PACKET_BYTES:
            continue
        var data: Variant = bytes_to_var(payload)
        if data is Dictionary:
            receive(int(packet.get("identity", 0)), data)
    var now := Time.get_ticks_msec()
    if pending_lobby != 0 and now - _last_hello >= 1000:
        _hello()
    for id in _challenges.keys():
        if now >= int(_challenges[id].until):
            _challenges.erase(id)
            _failure(id)
    for id in _failures.keys():
        if now >= int(_failures[id].until):
            _failures.erase(id)

func receive(sender: int, data: Dictionary) -> void:
    if sender <= 0 or data.get("protocol") != session.PROTOCOL or not data.get("lobby") is int:
        return
    var lobby: int = data.lobby
    if lobby == 0 or lobby != (pending_lobby if pending_lobby != 0 else session.lobby_id):
        return
    var owner := int(session.steam.call("getLobbyOwner", lobby))
    if owner == session.steam_id:
        if not _raw_members(lobby).has(sender) or sender == owner:
            return
        if _blocked(sender):
            return
        if data.get("type") == "hello":
            if guest_id == sender:
                _send(sender, lobby, "accepted", {"nonce": _approved_nonce})
            elif guest_id == 0:
                _challenge(sender)
            else:
                _send(sender, lobby, "denied")
        elif data.get("type") == "proof":
            if guest_id != 0 or not _challenges.has(sender):
                return
            var challenge: Dictionary = _challenges[sender]
            if Time.get_ticks_msec() >= int(challenge.until):
                _challenges.erase(sender)
                _failure(sender)
                return
            var response: Variant = data.get("proof")
            var expected := proof(session.lobby_code, challenge.nonce, lobby, owner, sender)
            if not response is String or response.length() != 64 or not Crypto.new().constant_time_compare(expected.to_utf8_buffer(), response.to_utf8_buffer()):
                _failure(sender)
                if _blocked(sender):
                    _challenges.erase(sender)
                _send(sender, lobby, "denied")
                return
            # Only the Steam owner can publish the authenticated guest identity.
            if not session.steam.call("setLobbyData", lobby, "guest", str(sender)):
                _send(sender, lobby, "denied")
                return
            guest_id = sender
            _approved_nonce = challenge.nonce
            _challenges.clear()
            _send(sender, lobby, "accepted", {"nonce": _approved_nonce})
            session.refresh_members()
    elif pending_lobby != 0 and sender == owner:
        if data.get("type") == "challenge":
            var nonce: Variant = data.get("nonce")
            if not nonce is String or nonce.length() != 48 or nonce.hex_decode().size() != 24:
                return
            pending_nonce = nonce
            _send(owner, lobby, "proof", {"proof": proof(pending_code, nonce, lobby, owner, session.steam_id)})
        elif data.get("type") == "accepted" and not pending_nonce.is_empty() and data.get("nonce") == pending_nonce:
            var code := pending_code
            guest_id = session.steam_id
            pending_lobby = 0
            pending_code = ""
            pending_nonce = ""
            session.finish_code_admission(lobby, code)
        elif data.get("type") == "denied":
            session.fail_code_admission("Lobby code was rejected, admission was rate limited, or the lobby is full.")
