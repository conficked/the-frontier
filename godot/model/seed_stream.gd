extends RefCounted

# Domain-separated counter stream; 32-bit integers avoid signed overflow.
static func integer(seed_text: String, domain: String, counter: int) -> int:
	var digest := JSON.stringify([seed_text, domain, counter]).sha256_buffer()
	return (int(digest[0]) << 24) | (int(digest[1]) << 16) | (int(digest[2]) << 8) | int(digest[3])
