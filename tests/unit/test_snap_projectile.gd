extends GdUnitTestSuite
## M5: projectile snapshot codec carries position, kind and direction
## (direction drives the arrow rotation on host and clients).

func test_projectile_roundtrip_with_direction() -> void:
	var src := {"id": 7, "kind": "arrow", "pos": Vector2(123.5, -44.25), "dir": Vector2(0.0, -1.0)}
	var enc := SnapCodec.encode_projectile(src)
	assert_int(enc.size()).is_equal(6)
	var dec: Dictionary = SnapCodec.decode_projectile(enc)
	assert_int(int(dec.get("id", -1))).is_equal(7)
	assert_str(str(dec.get("k", ""))).is_equal("arrow")
	assert_float(absf(float(dec.get("x", 0.0)) - 123.5)).is_less(0.2)
	assert_float(absf(float(dec.get("y", 0.0)) + 44.25)).is_less(0.2)
	assert_float(absf(float(dec.get("dx", 9.0)) - 0.0)).is_less(0.2)
	assert_float(absf(float(dec.get("dy", 9.0)) + 1.0)).is_less(0.2)

func test_projectile_kinds_and_legacy_4_tuple() -> void:
	for kind in ["arrow", "boomerang", "bomb"]:
		var dec: Dictionary = SnapCodec.decode_projectile(SnapCodec.encode_projectile({"id": 3, "kind": kind, "pos": Vector2(10, 20), "dir": Vector2.ZERO}))
		assert_str(str(dec.get("k", ""))).is_equal(kind)
		assert_float(Vector2(float(dec.get("x", 0.0)), float(dec.get("y", 0.0))).distance_to(Vector2(10, 20))).is_less(0.2)
	# old 4-element snapshots (no direction) still decode, direction = zero
	var legacy := SnapCodec.decode_projectile([5, 320, 160, 0])
	assert_int(int(legacy.get("id", -1))).is_equal(5)
	assert_str(str(legacy.get("k", ""))).is_equal("arrow")
	assert_float(Vector2(float(legacy.get("dx", 1.0)), float(legacy.get("dy", 1.0))).length()).is_less(0.01)
