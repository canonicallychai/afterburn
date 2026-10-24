extends GdUnitTestSuite

const PLAYER_SCENE: PackedScene = preload("res://scenes/player/first_person_player.tscn")

var player: CharacterBody3D

#runs before every test
func before_test() -> void:
	player = auto_free(PLAYER_SCENE.instantiate()) as CharacterBody3D

func test_one_dash_recharges_after_two_seconds() -> void:
	player.set("dash_charges", 0)
	player.call("_update_dash_recharge", 2.0)
	
	assert_int(int(player.get("dash_charges"))).is_equal(1)
	
#boundary value tests
func test_no_recharge_before_two_seconds() -> void:
	player.set("dash_charges", 0)
	player.call("_update_dash_recharge", 1.49)
	
	assert_int(int(player.get("dash_charges"))).is_equal(0)

func test_three_charges_recharge_after_six_seconds() -> void:
	player.set("dash_charges", 0)
	player.call("_update_dash_recharge", 6)
	
	assert_int(int(player.get("dash_charges"))).is_equal(3)

func test_recharge_never_exceeds_maximum() -> void:
	player.set("dash_charges", 2)
	player.call("_update_dash_recharge", 100)
	
	assert_int(int(player.get("dash_charges"))).is_equal(3)

func test_recharge_preserves_partial_progress() -> void:
	player.set("dash_charges", 1)
	player.set("dash_recharge_elapsed", 1.5)
	player.call("_update_dash_recharge", 1.0)
	
	assert_int(int(player.get("dash_charges"))).is_equal(2)
	assert_bool(is_equal_approx(float(player.get("dash_recharge_elapsed")), 1.0)).is_true()
