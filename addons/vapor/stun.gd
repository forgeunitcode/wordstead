extends RefCounted

# RFC 8489 Binding, IPv4. Vapor derives the IP independently from the HTTPS request.
const COOKIE := 0x2112a442


static func request(indication := false) -> PackedByteArray:
	var header := PackedByteArray([0, 0x11 if indication else 1, 0, 0])
	header.append_array(PackedByteArray([0x21, 0x12, 0xa4, 0x42]))
	header.append_array(Crypto.new().generate_random_bytes(12))
	return header


static func mapped_port(packet: PackedByteArray, query: PackedByteArray) -> int:
	if packet.size() < 20 or packet.slice(4, 20) != query.slice(4, 20):
		return 0
	var stream := StreamPeerBuffer.new()
	stream.big_endian = true
	stream.data_array = packet
	if stream.get_u16() != 0x0101 or stream.get_u16() != packet.size() - 20:
		return 0
	stream.seek(20)
	while stream.get_available_bytes() >= 4:
		var kind := stream.get_u16()
		var length := stream.get_u16()
		var end := stream.get_position() + ((length + 3) & ~3)
		if end > packet.size():
			return 0
		if kind == 0x0020 and length == 8 and stream.get_u16() == 1:
			return stream.get_u16() ^ (COOKIE >> 16)
		stream.seek(end)
	return 0
