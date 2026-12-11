class_name ClubRules
extends RefCounted
## Club rules shared by the offline backend and the club screens. Same rules as
## server/functions/src/clubs.js (checkClubName, checkTag, checkText, can, botOpponent).

const EMBLEMS := 12
const COLORS := 10
const JOIN_MODES := ["open", "request", "invite"]
const CHAT_MAX := 140
const DESC_MAX := 120
const PAIR_WAIT_SEC := 6 * 3600
const BOT_PER_MEMBER := 600
const BIG_WIN_X := 25

## Club colours (index stored on the club) and emblem names (drawn by ClubEmblem).
const PALETTE := [Color("2ee6cf"), Color("2f7bff"), Color("9a7cff"), Color("ff4fa3"), Color("ff4d6a"), Color("ff7a1a"), Color("ffcc4d"), Color("3ee59f"), Color("bfefff"), Color("c9d4f2")]
const EMBLEM_NAMES := ["Bolt", "Crown", "Flame", "Star", "Shield", "Gem", "Skull", "Wings", "Moon", "Clover", "Rocket", "Heart"]

const _ADJ := ["Neon", "Volt", "Pixel", "Turbo", "Cosmic", "Electric", "Lucky", "Nova", "Hyper", "Static", "Prism", "Laser"]
const _NOUN := ["Foxes", "Comets", "Sparks", "Orbits", "Tigers", "Falcons", "Waves", "Pulses", "Rockets", "Otters", "Pandas", "Dragons"]


static func _plain(s: String) -> String:
	var t := s.to_lower()
	for ch in [" ", "_", ".", "-", "\t"]:
		t = t.replace(ch, "")
	var swaps := {"0": "o", "1": "i", "3": "e", "4": "a", "5": "s", "7": "t", "8": "b", "9": "g", "@": "a", "$": "s"}
	for k in swaps:
		t = t.replace(k, swaps[k])
	return t


static func blocked(s: String) -> bool:
	var p := _plain(s)
	for w in Economy.BLOCKED_WORDS:
		if p.contains(w):
			return true
	return false


static func check_club_name(name: String) -> String:
	if name.strip_edges() != name or name.length() < 3 or name.length() > 20:
		return "club_name_length"
	if name.contains("  ") or not "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789".contains(name[0]):
		return "club_name_chars"
	for ch in name:
		if not "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789 ".contains(ch):
			return "club_name_chars"
	if blocked(name):
		return "club_name_blocked"
	return ""


static func check_tag(tag: String) -> String:
	if tag.length() < 2 or tag.length() > 5:
		return "club_tag"
	for ch in tag:
		if not "ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789".contains(ch):
			return "club_tag"
	if blocked(tag):
		return "club_tag_blocked"
	return ""


static func check_text(text: String, max_len: int) -> String:
	var t := text.strip_edges()
	if t.length() > max_len:
		return "text_length"
	for ch in t:
		if ch.unicode_at(0) < 32:
			return "text"
	if blocked(t):
		return "text_blocked"
	return ""


## What a role may do to another member (op: kick, promote, demote, transfer, accept, invite).
static func can(role: String, op: String, target_role: String) -> bool:
	if role == "owner":
		return op != "transfer" or target_role != "owner"
	if role == "officer":
		return (op == "kick" and target_role == "member") or op == "accept" or op == "invite"
	return false


static func _lcg(s: int) -> int:
	return (s * 48271) % 2147483647


## A computer club for clubs with no real opponent; its score scales with the club's size.
static func bot_opponent(week: int, cid: String, members: int) -> Dictionary:
	var s := (Economy.stable_hash(cid) + week * 7919) % 2147483646 + 1
	s = _lcg(s)
	var adj: String = _ADJ[s % _ADJ.size()]
	s = _lcg(s)
	var noun: String = _NOUN[s % _NOUN.size()]
	s = _lcg(s)
	var final := floori(maxi(1, members) * BOT_PER_MEMBER * (80 + s % 41) / 100.0)
	var days := []
	for d in 7:
		s = _lcg(s)
		days.append(1 + s % 10)
	return {"name": "%s %s" % [adj, noun], "tag": (adj.left(2) + noun.left(2)).to_upper(), "final": final, "days": days}


static func bot_points(bot: Dictionary, week: int, now: int) -> int:
	return Economy.rival_points({"final": bot["final"], "days": bot["days"]}, week, now)


static func rank_name(rank: int) -> String:
	return Economy.CLUB_RANKS[clampi(rank, 0, Economy.CLUB_RANKS.size() - 1)]["name"]


## What reaching each club rank unlocks, for the club screens.
static func rank_rewards(rank: int) -> Array:
	var out := []
	var bonus := int(Economy.CLUB_RANKS[rank]["xp_bonus"])
	if bonus > 0:
		out.append("+%d%% XP on every spin" % bonus)
	for b in Economy.BANNERS:
		if int(b.get("club_rank", 0)) == rank:
			out.append("%s banner" % b["name"])
	for c in Economy.COSMETICS:
		if int(c.get("club_rank", 0)) == rank:
			out.append("%s machine style" % c["name"])
	return out


static func error_text(code: String) -> String:
	match code:
		"club_name_length":
			return "Club names are 3 to 20 letters or numbers."
		"club_name_chars":
			return "Use letters, numbers and single spaces."
		"club_name_blocked", "club_tag_blocked", "text_blocked":
			return "Please keep it friendly."
		"club_name_taken":
			return "That club name is taken."
		"club_tag":
			return "Tags are 2 to 5 capital letters or numbers."
		"text_length":
			return "That's too long."
		"too_fast":
			return "Slow down a little."
		"level_locked":
			return "Your level is too low for that."
		"not_enough_coins":
			return "Not enough coins."
		"in_club":
			return "You're already in a club."
		"rejoin_wait":
			return "You left a club recently. You can join another tomorrow."
		"club_full":
			return "That club is full (%d members)." % Economy.CLUB_MAX
		"invite_only":
			return "That club is invite only."
		"not_allowed":
			return "Only the club leader (or an officer) can do that."
		"no_player":
			return "No player has that name."
		"already_friends":
			return "You're already friends."
		"friends_full", "their_friends_full":
			return "Friend list is full (50)."
		"not_friends":
			return "You can send gifts to friends and club mates."
		"already_sent":
			return "You've already sent them a gift today."
		"gift_limit":
			return "You've sent all %d of today's gifts." % Economy.GIFT_SEND_CAP
		"open_limit":
			return "You've opened %d gifts today. More tomorrow!" % Economy.GIFT_OPEN_CAP
		"no_gifts":
			return "No gifts waiting."
		"boost_active":
			return "The XP boost is already on. Chip in again when it ends."
		"not_in_club":
			return "Join a club first."
		"online_only", "network":
			return "You're offline right now."
	return "Something went wrong. Please try again."
