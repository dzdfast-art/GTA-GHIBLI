extends RefCounted

const APPROVED_VOICE_URL_PREFIX := "https://resource2.heygen.ai/"

static func is_approved(url: String) -> bool:
	if url.is_empty() or url != url.strip_edges():
		return false
	if not url.begins_with(APPROVED_VOICE_URL_PREFIX):
		return false
	if url.contains("@") or url.contains("\\") or url.contains(" ") or url.contains("\t") or url.contains("\n") or url.contains("\r"):
		return false
	var normalized_url := url.to_lower()
	if normalized_url.contains("%0a") or normalized_url.contains("%0d"):
		return false
	return url.length() > APPROVED_VOICE_URL_PREFIX.length()
