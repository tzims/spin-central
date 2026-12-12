class_name Economy
extends RefCounted
## Player economy rules: wallet, XP and levels, daily rewards, missions, achievements, top-ups.
##
## This GDScript file is the reference version, used by the offline backend.
## server/functions/src/economy.js is a line-for-line port that runs on Firebase.
## tests/make_vectors.gd writes expected results that the server tests check against,
## so the two can't drift apart. Change one, change the other, then re-run both tests.
##
## All functions take a profile Dictionary, change it in place and return a result.

const VERSION := 4
const STARTING_COINS := 60000
const DAY_SEC := 86400
const WEEK_SEC := 604800

## ---- Free coins grow with the player. Most rewards are counted in "bet units": the bet one step
## below the biggest bet the player's level opens (bet_unit). A level 1 player's unit is 250 coins;
## at level 20 it's 10,000, so rewards stay worth having as bets climb.
## Free top-up when the player is out of coins: TOPUP_BETS units (at least TOPUP_MIN), every
## TOPUP_COOLDOWN_SEC (sooner while the player is still new).
const TOPUP_BETS := 40
const TOPUP_MIN := 10000
const TOPUP_COOLDOWN_SEC := 7200
const TOPUP_COOLDOWN_NEW_SEC := 3600
const TOPUP_NEW_LEVEL := 10
## Daily reward for days 1 to 7 of a streak, in bet units. From day 8 every day pays the day 7
## reward. Missing one day a week doesn't break the streak (the weekly "grace" day).
const DAILY_BETS := [8, 10, 12, 15, 18, 22, 40]
## Every level up pays LEVEL_UP_BETS times the biggest bet the new level opens.
const LEVEL_UP_BETS := 8
## XP for levels 1-4, kept short so a new player reaches the Starter Mission (level 5) quickly. From
## level 6 each level grows steeper, so bigger bets and level-ups keep their worth.
const EARLY_XP := [400, 900, 1500, 2200]
## The guaranteed first Overload: a new player's WELCOME_SPIN-th paid spin on Volt Grid lands
## 4 Volt Cores (shown as a welcome bonus), unless they found Overload on their own before that.
const WELCOME_SPIN := 6
const WELCOME_GRID := [1, 6, 2, 6, 3, 4, 0, 5, 2, 1, 3, 6, 4, 6, 0]

## Rewarded ads: only when the player taps "Watch an ad". Capped per day.
## Friend referrals: both players get REFERRAL_BONUS. Needs a verified phone (one per player);
## a code can bring in at most REFERRAL_CAP friends; a new player has REFERRAL_WINDOW_DAYS to use one.
const REFERRAL_BONUS := 50000
const REFERRAL_CAP := 10
const REFERRAL_WINDOW_DAYS := 7
const REF_CODE_LEN := 6
const REF_CODE_CHARS := "ABCDEFGHJKMNPQRSTUVWXYZ23456789" # no 0/O, 1/I/L
const AD_BETS := 10
const AD_DAILY_CAP := 5

## Optional coin packs (App Store consumables). Prices come from the App Store at runtime;
## "ref_price" is only the intended UK price point, shown in test builds. A pack's coins grow with
## the player's level (pack_multiplier), so a pack is worth the same number of spins at any level.
## The starter pack is offered once, after a player first runs out of coins: STARTER_BETS bet
## units plus STARTER_TOKENS free spins on Volt Grid.
const PRODUCTS := [
	{"id": "sc.coins.40k", "coins": 40000, "name": "Pocket", "ref_price": "£0.99"},
	{"id": "sc.coins.140k", "coins": 140000, "name": "Stack", "ref_price": "£2.99"},
	{"id": "sc.coins.260k", "coins": 260000, "name": "Bag", "ref_price": "£4.99"},
	{"id": "sc.coins.600k", "coins": 600000, "name": "Vault", "ref_price": "£9.99"},
	{"id": "sc.coins.1400k", "coins": 1400000, "name": "Reactor", "ref_price": "£19.99"},
	{"id": "sc.starter", "coins": 0, "name": "Starter pack", "ref_price": "£1.99", "starter": true},
]
const STARTER_BETS := 30
## The Starter Mission: a new player's first goal, reach level 5 (clubs open, Magma Vaults is
## already open, bets up to 1,000). Collected once; the card then goes away.
const STARTER_MISSION_LEVEL := 5
const STARTER_MISSION_COINS := 100000
const STARTER_MISSION_TOKENS := 10 ## free spins on Magma Vaults
const STARTER_TOKENS := 10

## Three missions a day: one from each tier. "bets" is the reward in bet units (see mission_reward).
## Missions with a "machine" only progress there, say so, and are only rolled once it's open.
const MISSION_POOL := [
	[
		{"id": "spins25", "kind": "spins", "param": 0, "target": 25, "bets": 8, "text": "Spin 25 times"},
		{"id": "wins10", "kind": "wins", "param": 0, "target": 10, "bets": 8, "text": "Win 10 spins"},
		{"id": "cluster5x3", "kind": "cluster", "param": 5, "target": 3, "bets": 8, "text": "Land 3 clusters of 5+ on Volt Grid", "machine": "volt_grid"},
		{"id": "magma30", "kind": "magma_spins", "param": 0, "target": 30, "bets": 8, "text": "Play 30 spins on Magma Vaults", "machine": "magma_vaults"},
	],
	[
		{"id": "mult4x2", "kind": "multiplier", "param": 4, "target": 2, "bets": 15, "text": "Hit a x4+ multiplier twice on Volt Grid", "machine": "volt_grid"},
		{"id": "cores15", "kind": "cores", "param": 0, "target": 15, "bets": 15, "text": "Land 15 wilds"},
		{"id": "wild4", "kind": "wild", "param": 0, "target": 4, "bets": 15, "text": "Win 4 times with a wild"},
		{"id": "cluster7", "kind": "cluster", "param": 7, "target": 1, "bets": 15, "text": "Land a cluster of 7+ on Volt Grid", "machine": "volt_grid"},
		{"id": "big5x3", "kind": "bigwin", "param": 5, "target": 3, "bets": 15, "text": "Win 5x your bet 3 times"},
		{"id": "vaults12", "kind": "vaults", "param": 0, "target": 12, "bets": 15, "text": "Land 12 Vaults on Magma Vaults", "machine": "magma_vaults"},
	],
	[
		{"id": "big10", "kind": "bigwin", "param": 10, "target": 1, "bets": 30, "text": "Win 10x your bet in one spin"},
		{"id": "overload1", "kind": "overload", "param": 0, "target": 1, "bets": 30, "text": "Trigger a bonus feature"},
		{"id": "mult10", "kind": "multiplier", "param": 10, "target": 1, "bets": 30, "text": "Hit a x10+ multiplier on Volt Grid", "machine": "volt_grid"},
		{"id": "wheel1", "kind": "wheel", "param": 0, "target": 1, "bets": 30, "text": "Spin the Magma Wheel", "machine": "magma_vaults"},
	],
]

## Weekly missions: three a week (one from each tier), bigger than the daily ones. Players outside
## a club never get the club mission.
const WEEKLY_POOL := [
	[
		{"id": "w_spins400", "kind": "spins", "param": 0, "target": 400, "bets": 40, "text": "Spin 400 times"},
		{"id": "w_wins150", "kind": "wins", "param": 0, "target": 150, "bets": 40, "text": "Win 150 spins"},
	],
	[
		{"id": "w_feature3", "kind": "overload", "param": 0, "target": 3, "bets": 70, "text": "Trigger 3 bonus features"},
		{"id": "w_big25", "kind": "bigwin", "param": 25, "target": 2, "bets": 70, "text": "Win 25x your bet twice"},
	],
	[
		{"id": "w_club300", "kind": "club", "param": 0, "target": 300, "bets": 100, "text": "Earn 300 Spinoff points for your club"},
		{"id": "w_gift10", "kind": "gift", "param": 0, "target": 10, "bets": 100, "text": "Send 10 gifts to friends or club mates"},
		{"id": "w_big50", "kind": "bigwin", "param": 50, "target": 1, "bets": 100, "text": "Win 50x your bet in one spin"},
	],
]

## Achievements, shown as badges players can wear on their banner.
## tier: 0 bronze, 1 silver, 2 gold, 3 platinum. icon: the badge's emblem (see BadgeArt).
## Most are checked against running totals (see _check_achievements); "need" is that total.
const ACHIEVEMENTS := [
	{"id": "spins100", "name": "Warmed Up", "text": "Play 100 spins", "reward": 2000, "tier": 0, "icon": "rocket", "cat": "Spinning", "stat": "spins", "need": 100},
	{"id": "spins500", "name": "Regular", "text": "Play 500 spins", "reward": 5000, "tier": 1, "icon": "rocket", "cat": "Spinning", "stat": "spins", "need": 500},
	{"id": "spins2500", "name": "Devoted", "text": "Play 2,500 spins", "reward": 20000, "tier": 2, "icon": "rocket", "cat": "Spinning", "stat": "spins", "need": 2500},
	{"id": "spins10k", "name": "Spin Legend", "text": "Play 10,000 spins", "reward": 75000, "tier": 3, "icon": "rocket", "cat": "Spinning", "stat": "spins", "need": 10000},
	{"id": "first_win", "name": "First Spark", "text": "Win your first spin", "reward": 1000, "tier": 0, "icon": "spark", "cat": "Winning"},
	{"id": "win50x", "name": "Surge", "text": "Win 50x your bet in one spin", "reward": 7500, "tier": 1, "icon": "flame", "cat": "Winning"},
	{"id": "win250x", "name": "Eruption", "text": "Win 250x your bet in one spin", "reward": 30000, "tier": 2, "icon": "flame", "cat": "Winning"},
	{"id": "win1000x", "name": "Supernova", "text": "Win 1,000x your bet in one spin", "reward": 100000, "tier": 3, "icon": "star", "cat": "Winning"},
	{"id": "won1m", "name": "Millionaire", "text": "Win 1,000,000 coins in total", "reward": 10000, "tier": 1, "icon": "coin", "cat": "Winning", "stat": "total_won", "need": 1000000},
	{"id": "won25m", "name": "High Roller", "text": "Win 25,000,000 coins in total", "reward": 50000, "tier": 2, "icon": "coin", "cat": "Winning", "stat": "total_won", "need": 25000000},
	{"id": "cluster8", "name": "Big Link", "text": "Land a cluster of 8+", "reward": 3000, "tier": 0, "icon": "link", "cat": "Features"},
	{"id": "mult10", "name": "Supercharged", "text": "Hit a x10+ multiplier", "reward": 4000, "tier": 1, "icon": "bolt", "cat": "Features"},
	{"id": "overload", "name": "Overloaded", "text": "Trigger Overload", "reward": 5000, "tier": 1, "icon": "bolt", "cat": "Features"},
	{"id": "vaultlock", "name": "Vault Breaker", "text": "Trigger Vault Lock", "reward": 5000, "tier": 1, "icon": "vault", "cat": "Features"},
	{"id": "features10", "name": "Feature Hunter", "text": "Trigger 10 bonus features", "reward": 15000, "tier": 1, "icon": "gem", "cat": "Features", "stat": "features", "need": 10},
	{"id": "features100", "name": "Bonus Master", "text": "Trigger 100 bonus features", "reward": 60000, "tier": 2, "icon": "gem", "cat": "Features", "stat": "features", "need": 100},
	{"id": "level10", "name": "Rising Star", "text": "Reach level 10", "reward": 10000, "tier": 1, "icon": "star", "cat": "Progress", "stat": "level", "need": 10},
	{"id": "level25", "name": "Veteran", "text": "Reach level 25", "reward": 40000, "tier": 2, "icon": "shield", "cat": "Progress", "stat": "level", "need": 25},
	{"id": "level50", "name": "Icon", "text": "Reach level 50", "reward": 120000, "tier": 3, "icon": "crown", "cat": "Progress", "stat": "level", "need": 50},
	{"id": "streak7", "name": "Full Week", "text": "Claim 7 daily rewards in a row", "reward": 10000, "tier": 1, "icon": "calendar", "cat": "Progress", "stat": "best_streak", "need": 7},
	{"id": "streak30", "name": "Unbroken", "text": "Claim 30 daily rewards in a row", "reward": 50000, "tier": 2, "icon": "calendar", "cat": "Progress", "stat": "best_streak", "need": 30},
	{"id": "styles5", "name": "Collector", "text": "Own 5 machine styles", "reward": 20000, "tier": 1, "icon": "palette", "cat": "Progress", "stat": "styles", "need": 5},
	{"id": "weekly_all", "name": "Week Done", "text": "Finish all 3 weekly missions in a week", "reward": 15000, "tier": 1, "icon": "calendar", "cat": "Progress"},
	{"id": "mastery5", "name": "Specialist", "text": "Reach Mastery 5 on a machine", "reward": 15000, "tier": 1, "icon": "shield", "cat": "Mastery", "stat": "mastery", "need": 5},
	{"id": "mastery10", "name": "Grandmaster", "text": "Reach Mastery 10 on a machine", "reward": 150000, "tier": 3, "icon": "crown", "cat": "Mastery", "stat": "mastery", "need": 10},
	{"id": "volt_legend", "name": "Volt Legend", "text": "Finish every Volt Grid mastery challenge", "reward": 100000, "tier": 3, "icon": "bolt", "cat": "Mastery"},
	{"id": "magma_legend", "name": "Magma Legend", "text": "Finish every Magma Vaults mastery challenge", "reward": 100000, "tier": 3, "icon": "flame", "cat": "Mastery"},
	{"id": "friend1", "name": "Better Together", "text": "Add a friend", "reward": 3000, "tier": 0, "icon": "heart", "cat": "Social"},
	{"id": "gift10", "name": "Generous", "text": "Send 10 gifts", "reward": 10000, "tier": 1, "icon": "gift", "cat": "Social", "stat": "gifts_sent", "need": 10},
	{"id": "gift100", "name": "Big Heart", "text": "Send 100 gifts", "reward": 40000, "tier": 2, "icon": "gift", "cat": "Social", "stat": "gifts_sent", "need": 100},
	{"id": "club_join", "name": "Team Player", "text": "Join a club", "reward": 3000, "tier": 0, "icon": "shield", "cat": "Clubs"},
	{"id": "spinoff1", "name": "Spinoff Victor", "text": "Win a Club Spinoff", "reward": 15000, "tier": 1, "icon": "trophy", "cat": "Clubs", "stat": "spinoff_wins", "need": 1},
	{"id": "spinoff10", "name": "Dynasty", "text": "Win 10 Club Spinoffs", "reward": 60000, "tier": 2, "icon": "trophy", "cat": "Clubs", "stat": "spinoff_wins", "need": 10},
]

## ---- Profile banners: the card friends and other players see. Each background opens at a level,
## with an achievement or with a club rank. Players pin up to BANNER_BADGES achievement badges on it.
const BANNERS := [
	{"id": "night", "name": "Midnight", "level": 1},
	{"id": "volt", "name": "Volt Surge", "level": 3},
	{"id": "magma", "name": "Magma Flow", "level": 5},
	{"id": "aurora", "name": "Aurora", "level": 12},
	{"id": "galaxy", "name": "Galaxy", "level": 20},
	{"id": "royal", "name": "Royal", "level": 1, "achievement": "level25"},
	{"id": "inferno", "name": "Inferno", "level": 1, "achievement": "win250x"},
	{"id": "grandmaster", "name": "Grandmaster", "level": 1, "achievement": "mastery10"},
	{"id": "crest", "name": "Club Crest", "level": 1, "club_rank": 2},
	{"id": "champion", "name": "Champion", "level": 1, "club_rank": 4},
	{"id": "legend", "name": "Legend", "level": 1, "club_rank": 6},
]
const BANNER_BADGES := 3
## Avatar frames and titles on the banner. They open the same ways as backgrounds: a level, an
## achievement, a club rank, or mastery on a machine ("mastery": [machine, level]).
const FRAMES := [
	{"id": "basic", "name": "Level Ring", "level": 1},
	{"id": "neon", "name": "Neon", "level": 4},
	{"id": "gold", "name": "Gold Leaf", "level": 10},
	{"id": "frost", "name": "Frostbite", "level": 18},
	{"id": "volt", "name": "Live Wire", "level": 1, "mastery": ["volt_grid", 5]},
	{"id": "flame", "name": "Eruption", "level": 1, "mastery": ["magma_vaults", 5]},
	{"id": "crown", "name": "Crowned", "level": 1, "achievement": "level25"},
	{"id": "diamond", "name": "Diamond", "level": 1, "achievement": "win250x"},
	{"id": "club", "name": "Club Shield", "level": 1, "club_rank": 3},
	{"id": "halo", "name": "Legend Halo", "level": 1, "club_rank": 6},
]
## Profile pictures in the avatar circle (drawn in code by AvatarArt). Same unlock rules as frames.
const PICTURES := [
	{"id": "initial", "name": "Your Initial", "level": 1},
	{"id": "ruby", "name": "Ruby", "level": 1},
	{"id": "emerald", "name": "Emerald", "level": 1},
	{"id": "amethyst", "name": "Amethyst", "level": 2},
	{"id": "sapphire", "name": "Sapphire", "level": 3},
	{"id": "topaz", "name": "Topaz", "level": 4},
	{"id": "lantern", "name": "Lantern", "level": 5},
	{"id": "pickaxe", "name": "Pickaxe", "level": 7},
	{"id": "cart", "name": "Ore Cart", "level": 10},
	{"id": "ember", "name": "Ember", "level": 14},
	{"id": "rocket", "name": "Rocket", "level": 20},
	{"id": "heart", "name": "Big Heart", "level": 1, "achievement": "gift10"},
	{"id": "vault", "name": "Vault", "level": 1, "achievement": "vaultlock"},
	{"id": "diamond", "name": "Diamond", "level": 1, "achievement": "win250x"},
	{"id": "crown", "name": "Crown", "level": 1, "achievement": "level25"},
	{"id": "trophy", "name": "Trophy", "level": 1, "achievement": "spinoff1"},
	{"id": "volt_core", "name": "Volt Core", "level": 1, "mastery": ["volt_grid", 3]},
	{"id": "magma_core", "name": "Magma Core", "level": 1, "mastery": ["magma_vaults", 3]},
	{"id": "shield", "name": "Club Shield", "level": 1, "club_rank": 2},
]
const TITLES := [
	{"id": "newcomer", "name": "Newcomer", "level": 1},
	{"id": "spinner", "name": "Spinner", "level": 3},
	{"id": "regular", "name": "Regular", "level": 8},
	{"id": "high_roller", "name": "High Roller", "level": 15},
	{"id": "veteran", "name": "Veteran", "level": 30},
	{"id": "living_legend", "name": "Living Legend", "level": 50},
	{"id": "lucky", "name": "Lucky Charm", "level": 1, "achievement": "first_win"},
	{"id": "sparky", "name": "Overloaded", "level": 1, "achievement": "overload"},
	{"id": "safecracker", "name": "Safecracker", "level": 1, "achievement": "vaultlock"},
	{"id": "jackpot", "name": "Jackpot Hunter", "level": 1, "achievement": "win250x"},
	{"id": "big_shot", "name": "Big Shot", "level": 1, "achievement": "win1000x"},
	{"id": "millionaire", "name": "Millionaire", "level": 1, "achievement": "won1m"},
	{"id": "tycoon", "name": "Tycoon", "level": 1, "achievement": "won25m"},
	{"id": "devoted", "name": "Devoted", "level": 1, "achievement": "streak30"},
	{"id": "collector", "name": "Collector", "level": 1, "achievement": "styles5"},
	{"id": "generous", "name": "Big Heart", "level": 1, "achievement": "gift100"},
	{"id": "team_player", "name": "Team Player", "level": 1, "achievement": "club_join"},
	{"id": "champion", "name": "Spinoff Champ", "level": 1, "achievement": "spinoff1"},
	{"id": "dynasty", "name": "Dynasty", "level": 1, "achievement": "spinoff10"},
	{"id": "volt_master", "name": "Volt Master", "level": 1, "mastery": ["volt_grid", 10]},
	{"id": "vault_master", "name": "Vault Master", "level": 1, "mastery": ["magma_vaults", 10]},
]

## ---- Machine mastery rewards. Each mastery level (spins played on a machine, MASTERY_SPINS) pays
## once when claimed: "bets" bet units of coins, plus free-spin tokens (one spin there at no cost).
## Only spins near the player's top bet count towards mastery, board points and missions
## (bet tier at most COUNT_TIERS_BELOW under the biggest one open), so tiny bets can't farm them.
const MASTERY_REWARDS := [
	{"bets": 0, "tokens": 0}, {"bets": 5, "tokens": 0}, {"bets": 8, "tokens": 5}, {"bets": 12, "tokens": 0},
	{"bets": 16, "tokens": 10}, {"bets": 20, "tokens": 0}, {"bets": 25, "tokens": 15}, {"bets": 30, "tokens": 0},
	{"bets": 40, "tokens": 20}, {"bets": 60, "tokens": 30},
]
const COUNT_TIERS_BELOW := 2
## Long challenges on each machine (they take weeks of play). Finishing all three earns the
## machine's Legend badge.
const MASTERY_CHALLENGES := [
	{"id": "features", "text": "Trigger the bonus feature 50 times", "target": 50, "coins": 100000, "tokens": 15},
	{"id": "big", "text": "Win 50x your bet 10 times", "target": 10, "coins": 150000, "tokens": 20},
	{"id": "won", "text": "Win 5,000,000 coins in total", "target": 5000000, "coins": 250000, "tokens": 25},
]
const MASTERY_LEGEND := {"volt_grid": "volt_legend", "magma_vaults": "magma_legend"}
## Token spins play at the player's bet, but no higher than this bet tier.
const TOKEN_MAX_BET_INDEX := 2

## ---- Gifts between friends and club mates. The game pays for every gift: the sender loses
## nothing, so coins never pass from one player to another (they can't be traded or sold).
const GIFT_BETS := 4 ## each gift is worth this many of the opener's bet units
const GIFT_SEND_CAP := 3 ## people a player can send a gift to each day
const GIFT_OPEN_CAP := 8 ## gifts a player can open a day
const FRIENDS_MAX := 50

## ---- Clubs and the weekly Club Spinoff. Every spin by a member adds club points: more for a
## higher bet tier, never more for winning, and each member can add at most SPINOFF_DAILY_CAP a
## day, so the club that plays most (not the luckiest or the biggest spender) wins the week.
const CLUB_MAX := 20
const CLUB_CREATE_COST := 50000
## Joining a club opens at CLUB_LEVEL; starting one at CLUB_CREATE_LEVEL.
const CLUB_LEVEL := 5
const CLUB_CREATE_LEVEL := 5
const CLUB_REJOIN_SEC := 86400 ## wait after leaving a club before joining another
const SPINOFF_DAILY_CAP := 400
## A member shares the Spinoff rewards once they've earned SPINOFF_MIN_POINTS for the club that week.
## Coins are in bet units; XP is fixed.
const SPINOFF_MIN_POINTS := 150
const SPINOFF_WIN := {"bets": 25, "xp": 1500}
const SPINOFF_TAKE_PART := {"bets": 8, "xp": 400}
## Club chest: the whole club's weekly points open bigger chests, paid to every member who shared
## the rewards: [club points, bet units].
const SPINOFF_CHESTS := [[2000, 5], [5000, 10], [10000, 20]]
const CLUB_XP_WIN := 1500
const CLUB_XP_TAKE_PART := 500
## Club treasury: members chip in their own coins (CLUB_CHIP_IN_BETS bet units at a time). When it
## reaches CLUB_BOOST_GOAL the whole club gets +CLUB_BOOST_XP% XP on every spin for a week.
## Nobody ever receives coins from it, so coins still never pass between players.
const CLUB_CHIP_IN_BETS := 20
const CLUB_BOOST_GOAL := 25 ## chip-ins, so a club of any level fills it at the same pace
const CLUB_BOOST_SEC := 7 * 86400
const CLUB_BOOST_XP := 10
## Club ranks come from club XP. Each rank gives members a small XP bonus on every spin and opens
## club-only rewards (banners and machine styles marked with club_rank).
const CLUB_RANKS := [
	{"name": "Bronze", "xp": 0, "xp_bonus": 0},
	{"name": "Silver", "xp": 1000, "xp_bonus": 2},
	{"name": "Gold", "xp": 2500, "xp_bonus": 4},
	{"name": "Platinum", "xp": 5000, "xp_bonus": 6},
	{"name": "Diamond", "xp": 8500, "xp_bonus": 8},
	{"name": "Master", "xp": 13000, "xp_bonus": 9},
	{"name": "Legend", "xp": 20000, "xp_bonus": 10},
]

## ---- Weekly leaderboards
## Every playable machine has its own board. A player can enter at most MAX_BOARDS a week, so
## rewards are capped however many machines they play. Points come only from playing: every
## spin on an entered machine earns POINTS_PER_TIER x (bet tier + 1), so 100 coins = 10 points
## and each bigger bet tier earns 10 more. Weeks run Monday 00:00 to Monday 00:00 UK time.
const MAX_BOARDS := 2
const POINTS_PER_TIER := 10
const PLAYABLE := ["volt_grid", "magma_vaults"]
## The player level each machine opens at (also shown in the lobby, see Machines).
const MACHINE_LEVEL := {"volt_grid": 1, "magma_vaults": 5}
## Paid on each entered board after the week ends: rank 1, ranks 2-5, then by how far up the board
## a player finished (rank as a percentage of everyone on it).
const BOARD_REWARDS := [
	{"id": "first", "text": "#1", "coins": 100000, "xp": 10000},
	{"id": "top5", "text": "#2 to #5", "coins": 50000, "xp": 5000},
	{"id": "top10", "text": "Top 10%", "coins": 25000, "xp": 2500},
	{"id": "top25", "text": "Top 25%", "coins": 12000, "xp": 1500},
	{"id": "top50", "text": "Top 50%", "coins": 5000, "xp": 750},
	{"id": "entry", "text": "Everyone who scores", "coins": 1500, "xp": 250},
]
## Computer-controlled rivals keep the boards busy until the game has REAL_PLAYERS_TARGET players a
## day: RIVALS_MAX of them with no players, none at the target. They're marked as rivals in the app.
const RIVALS_MAX := 30
const REAL_PLAYERS_TARGET := 1000
const RIVAL_TOP := 26000 ## the best rival's final weekly score: roughly 200 spins a day at a 250 bet

## ---- Machine styles (bought with coins, unlocked by level). The look of each theme lives in the app (MachineThemes).
## "featured" styles can only be bought in their week (FEATURED rotates weekly), at any level, for
## FEATURED_BETS bet units.
const FEATURED := ["carnival", "haunted", "candy"]
const FEATURED_BETS := 50
const COSMETICS := [
	{"id": "teal", "name": "Volt Teal", "level": 1, "price": 0},
	{"id": "crimson", "name": "Ruby Lounge", "level": 2, "price": 25000},
	{"id": "emerald", "name": "Jungle Temple", "level": 4, "price": 40000},
	{"id": "violet", "name": "Synthwave", "level": 6, "price": 60000},
	{"id": "gold", "name": "Gilded Palace", "level": 8, "price": 100000},
	{"id": "rose", "name": "Sakura", "level": 10, "price": 150000},
	{"id": "arctic", "name": "Frostbite", "level": 12, "price": 200000},
	{"id": "obsidian", "name": "Dragonforge", "level": 15, "price": 300000},
	{"id": "prismatic", "name": "Cosmic Prism", "level": 20, "price": 500000},
	{"id": "abyss", "name": "Abyssal Deep", "level": 25, "price": 1000000},
	{"id": "storm", "name": "Thunderstorm", "level": 30, "price": 2000000},
	{"id": "celestial", "name": "Celestial", "level": 40, "price": 5000000},
	{"id": "carnival", "name": "Carnival", "level": 1, "price": 0, "featured": true},
	{"id": "haunted", "name": "Haunted Manor", "level": 1, "price": 0, "featured": true},
	{"id": "candy", "name": "Candy Land", "level": 1, "price": 0, "featured": true},
	{"id": "club_ember", "name": "Ember Crest", "level": 1, "price": 0, "club_rank": 3},
	{"id": "club_frost", "name": "Aurora Crest", "level": 1, "price": 0, "club_rank": 5},
	{"id": "club_legend", "name": "Legend Crest", "level": 1, "price": 0, "club_rank": 6},
]

## ---- Machine mastery: spins played on a machine. Bigger bets need both player level and mastery.
const MASTERY_SPINS := [0, 50, 150, 400, 800, 1500, 2500, 4000, 6000, 9000]

## ---- Usernames, shown on the leaderboards.
const NAME_MIN := 3
const NAME_MAX := 16
const NAME_COOLDOWN_SEC := 7 * 86400 ## after the first choice, a name can change once a week
const NAME_CHARS := "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789_"
## Word filter for names, tags, descriptions and chat. Text is lower-cased and number swaps undone
## (0->o, 1->i ...). BLOCKED_WORDS are caught anywhere ("xxfuckxx"); BLOCKED_WHOLE only as a whole
## word, so ordinary names like "Smash It", "Grape Escape" or "Spicy Spins" pass. The NAME lists stop
## players and clubs posing as staff, and don't apply to chat.
const BLOCKED_WORDS := ["fuck", "fuk", "cunt", "nigg", "nigr", "fagg", "bitch", "whore", "slut", "rapist", "nazi", "hitler", "twat", "retard", "kike", "chink", "porn", "pussy", "penis", "vagina", "shithead", "dickhead", "wanker"]
const BLOCKED_WHOLE := ["shit", "shite", "rape", "wank", "spic", "cock", "dick", "anal", "anus", "paki", "fag"]
const BLOCKED_NAME_WORDS := ["spincentral", "moderator"]
const BLOCKED_NAME_WHOLE := ["admin", "official", "support", "staff", "mod"]

const ADJECTIVES := ["Neon", "Volt", "Pixel", "Turbo", "Cosmic", "Electric", "Lucky", "Nova", "Hyper", "Static", "Prism", "Laser"]
const NOUNS := ["Fox", "Comet", "Spark", "Orbit", "Tiger", "Falcon", "Wave", "Pulse", "Rocket", "Otter", "Panda", "Dragon"]


# ---------------------------------------------------------------- helpers

static func stable_hash(s: String) -> int:
	var h := 7
	for i in s.length():
		h = (h * 31 + s.unicode_at(i)) % 2147483647
	return h


static func day_of(now: int) -> int:
	return floori(now / float(DAY_SEC))


# ---- UK time. Leaderboard weeks run Monday 00:00 to Monday 00:00 in London, so they follow
# British Summer Time (last Sunday of March 01:00 UTC to last Sunday of October 01:00 UTC).

## Days since 1 Jan 1970 for a calendar date.
static func days_from_civil(y: int, m: int, d: int) -> int:
	var yy := y - (1 if m <= 2 else 0)
	var era := floori(yy / 400.0)
	var yoe := yy - era * 400
	var mp := (m + 9) % 12
	var doy := floori((153 * mp + 2) / 5.0) + d - 1
	var doe := yoe * 365 + floori(yoe / 4.0) - floori(yoe / 100.0) + doy
	return era * 146097 + doe - 719468


static func year_of_day(days: int) -> int:
	var z := days + 719468
	var era := floori(z / 146097.0)
	var doe := z - era * 146097
	var yoe := floori((doe - floori(doe / 1460.0) + floori(doe / 36524.0) - floori(doe / 146096.0)) / 365.0)
	var doy := doe - (365 * yoe + floori(yoe / 4.0) - floori(yoe / 100.0))
	var mp := floori((5 * doy + 2) / 153.0)
	var m := mp + 3 if mp < 10 else mp - 9
	return yoe + era * 400 + (1 if m <= 2 else 0)


## The day number of the last Sunday in a month (March or October).
static func last_sunday(y: int, m: int) -> int:
	var last := days_from_civil(y, m + 1, 1) - 1
	return last - (last + 4) % 7 # day 0 (1 Jan 1970) was a Thursday


## Seconds UK clocks are ahead of UTC at unix time t: 3600 in summer, else 0.
static func uk_offset(t: int) -> int:
	var y := year_of_day(floori(t / float(DAY_SEC)))
	var start := last_sunday(y, 3) * DAY_SEC + 3600
	var end := last_sunday(y, 10) * DAY_SEC + 3600
	return 3600 if t >= start and t < end else 0


## Leaderboard week number. Week w starts on Monday 00:00 UK time.
static func week_of(now: int) -> int:
	var local := now + uk_offset(now)
	return floori((floori(local / float(DAY_SEC)) + 3) / 7.0)


## Unix time week w starts (Monday 00:00 in London).
static func week_starts_at(week: int) -> int:
	var local := (week * 7 - 3) * DAY_SEC
	return local - uk_offset(local - 7200)


## Unix time the current leaderboard week ends.
static func week_ends_at(now: int) -> int:
	return week_starts_at(week_of(now) + 1)


## XP to go from level to the next. Grows faster than linearly, so each level takes longer.
static func xp_needed(level: int) -> int:
	if level <= EARLY_XP.size():
		return EARLY_XP[level - 1]
	return int(round(400.0 * pow(level, 1.8) * (1.0 + 0.12 * maxf(0.0, level - 5.0)) / 50.0)) * 50


static func mastery_level(spins: int) -> int:
	var lv := 0
	for need in MASTERY_SPINS:
		if spins >= need:
			lv += 1
	return lv


## Highest bet tier allowed at this player level and machine mastery.
static func unlocked_bet_index(level: int, mastery: int = 99) -> int:
	var m := 0
	for i in VoltMath.BETS.size():
		if VoltMath.BET_UNLOCK_LEVEL[i] <= level and VoltMath.BET_MASTERY[i] <= mastery:
			m = i
	return m


## The player's bet unit: the bet one step below the biggest one their level opens. Rewards that
## grow with the player are counted in these.
static func bet_unit(level: int) -> int:
	return int(VoltMath.BETS[maxi(0, unlocked_bet_index(level) - 1)])


static func level_up_coins(level: int) -> int:
	return LEVEL_UP_BETS * int(VoltMath.BETS[unlocked_bet_index(level)])


static func topup_amount(level: int) -> int:
	return maxi(TOPUP_MIN, TOPUP_BETS * bet_unit(level))


static func topup_cooldown(level: int) -> int:
	return TOPUP_COOLDOWN_NEW_SEC if level < TOPUP_NEW_LEVEL else TOPUP_COOLDOWN_SEC


static func ad_reward(level: int) -> int:
	return AD_BETS * bet_unit(level)


static func gift_amount(level: int) -> int:
	return GIFT_BETS * bet_unit(level)


static func mission_reward(level: int, t: Dictionary) -> int:
	return int(t.get("bets", 0)) * bet_unit(level)


static func mastery_coins(level: int, mastery: int) -> int:
	return int(MASTERY_REWARDS[mastery - 1]["bets"]) * bet_unit(level)


static func chip_in_amount(level: int) -> int:
	return CLUB_CHIP_IN_BETS * bet_unit(level)


## Coin packs give more as the player levels up, so a pack buys about the same number of spins.
static func pack_multiplier(level: int) -> int:
	if level < 5:
		return 1
	if level < 10:
		return 2
	if level < 15:
		return 4
	return 8


static func pack_coins(level: int, prod: Dictionary) -> int:
	if prod.get("starter", false):
		return STARTER_BETS * bet_unit(level)
	return int(prod["coins"]) * pack_multiplier(level)


## This week's featured style (buyable only this week).
static func featured_style(now: int) -> String:
	return FEATURED[week_of(now) % FEATURED.size()]


static func style_price(level: int, c: Dictionary) -> int:
	return FEATURED_BETS * bet_unit(level) if c.get("featured", false) else int(c["price"])


## Whether a spin at this bet tier counts towards mastery, board points and missions: only bets
## near the biggest one open to the player on that machine do.
static func spin_counts(level: int, mastery: int, bet_index: int) -> bool:
	return bet_index >= unlocked_bet_index(level, mastery) - COUNT_TIERS_BELOW


static func machine_level(machine_id: String) -> int:
	return int(MACHINE_LEVEL.get(machine_id, 999))


static func machine_spins(p: Dictionary, machine_id: String) -> int:
	var m: Variant = p["machines"].get(machine_id)
	return int(m.get("spins", 0)) if typeof(m) == TYPE_DICTIONARY else 0


static func points_for_bet(bet_index: int) -> int:
	return POINTS_PER_TIER * (bet_index + 1)


## Which BOARD_REWARDS entry a final rank earns (-1: none). 'total' is everyone on the board.
static func reward_tier(rank: int, total: int) -> int:
	if rank < 1 or total < 1:
		return -1
	if rank == 1:
		return 0
	if rank <= 5:
		return 1
	if rank * 100 <= total * 10:
		return 2
	if rank * 100 <= total * 25:
		return 3
	if rank * 100 <= total * 50:
		return 4
	return 5


static func cosmetic(id: String) -> Dictionary:
	for c in COSMETICS:
		if c["id"] == id:
			return c
	return {}


## "" if the name is allowed, else an error code.
static func check_name(name: String) -> String:
	if name.length() < NAME_MIN or name.length() > NAME_MAX:
		return "name_length"
	for ch in name:
		if not NAME_CHARS.contains(ch):
			return "name_chars"
	if not "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ".contains(name[0]):
		return "name_chars"
	if has_blocked(name, true):
		return "name_blocked"
	return ""


const _SWAPS := {"0": "o", "1": "i", "3": "e", "4": "a", "5": "s", "7": "t", "8": "b", "9": "g", "@": "a", "$": "s"}


static func _unswap(s: String) -> String:
	var t := s
	for k in _SWAPS:
		t = t.replace(k, _SWAPS[k])
	return t


## True if `s` contains a blocked word. `names` adds the staff-impersonation words.
static func has_blocked(s: String, names: bool) -> bool:
	var low := s.to_lower()
	for sep in ["_", ".", "-", "\t", ",", "!", "?"]:
		low = low.replace(sep, " ")
	var joined := _unswap(low.replace(" ", ""))
	var subs: Array = BLOCKED_WORDS + (BLOCKED_NAME_WORDS if names else [])
	for w in subs:
		if joined.contains(w):
			return true
	var wholes: Array = BLOCKED_WHOLE + (BLOCKED_NAME_WHOLE if names else [])
	for part in low.split(" ", false):
		if wholes.has(_unswap(part)):
			return true
	return false


## Lower-case form used to keep names unique.
static func name_key(name: String) -> String:
	return name.to_lower()


# ---- Rivals. Deterministic from the week and machine, so the server and app show the same ones.

static func _lcg(s: int) -> int:
	return (s * 48271) % 2147483647


## How many rivals a board gets, given how many different people played on one day.
static func rival_count(players: int) -> int:
	var p := clampi(players, 0, REAL_PLAYERS_TARGET)
	return floori((RIVALS_MAX * (REAL_PLAYERS_TARGET - p) + REAL_PLAYERS_TARGET / 2) / float(REAL_PLAYERS_TARGET))


static func rivals(week: int, machine_id: String, count: int) -> Array:
	var out := []
	var s := (stable_hash(machine_id) + week * 7919) % 2147483646 + 1
	var top := RIVAL_TOP
	for k in count:
		s = _lcg(s)
		var adj: String = ADJECTIVES[s % ADJECTIVES.size()]
		s = _lcg(s)
		var noun: String = NOUNS[s % NOUNS.size()]
		s = _lcg(s)
		var num := 10 + s % 90
		s = _lcg(s)
		var final := floori(top * (85 + s % 31) / 100.0)
		top = floori(top * 84 / 100.0)
		s = _lcg(s)
		var lvl := 2 + s % 12 + floori((count - k) / 2.0)
		var days := []
		for d in 7:
			s = _lcg(s)
			days.append(1 + s % 10)
		out.append({"id": "rival%d" % k, "name": "%s%s%d" % [adj, noun, num], "final": final, "level": lvl, "days": days})
	return out


## A rival's score at time 'now': it climbs through the week at its own daily pace.
static func rival_points(r: Dictionary, week: int, now: int) -> int:
	var start := week_starts_at(week)
	if now >= week_starts_at(week + 1):
		return int(r["final"])
	var elapsed := maxi(0, now - start)
	var day := mini(6, floori(elapsed / float(DAY_SEC)))
	var into := mini(DAY_SEC, elapsed - day * DAY_SEC)
	var total := 0
	var before := 0
	for d in 7:
		total += int(r["days"][d])
		if d < day:
			before += int(r["days"][d])
	return floori(int(r["final"]) * (before * DAY_SEC + int(r["days"][day]) * into) / float(total * DAY_SEC))


static func guest_name(uid: String) -> String:
	var h := stable_hash(uid)
	return "%s %s %d" % [ADJECTIVES[h % 12], NOUNS[floori(h / 12.0) % 12], 100 + floori(h / 144.0) % 900]


static func mission_template(id: String) -> Dictionary:
	for pool in [MISSION_POOL, WEEKLY_POOL]:
		for tier in pool:
			for t in tier:
				if t["id"] == id:
					return t
	return {}


## This week's three weekly missions (no club mission for players outside a club).
static func roll_weekly(uid: String, week: int, in_club: bool) -> Array:
	var s := (stable_hash(uid) + week * 104729) % 2147483646 + 1
	var out := []
	for tier in WEEKLY_POOL:
		var options := []
		for t in tier:
			if in_club or t["kind"] != "club":
				options.append(t)
		s = (s * 48271) % 2147483647
		var t: Dictionary = options[s % options.size()]
		out.append({"id": t["id"], "progress": 0, "claimed": false})
	return out


static func banner(id: String) -> Dictionary:
	for b in BANNERS:
		if b["id"] == id:
			return b
	return {}


static func banner_unlocked(p: Dictionary, id: String) -> bool:
	return look_unlocked(p, banner(id))


static func find_look(list: Array, id: String) -> Dictionary:
	for x in list:
		if x["id"] == id:
			return x
	return {}


## Whether a banner background, frame or title is open to this player.
static func look_unlocked(p: Dictionary, b: Dictionary) -> bool:
	if b.is_empty() or int(p["level"]) < int(b.get("level", 1)):
		return false
	if b.has("achievement") and not p["achievements"].has(b["achievement"]):
		return false
	if b.has("mastery") and mastery_level(machine_spins(p, String(b["mastery"][0]))) < int(b["mastery"][1]):
		return false
	return int(b.get("club_rank", 0)) <= int(p["club"]["best_rank"])


static func club_rank(club_xp: int) -> int:
	var r := 0
	for i in CLUB_RANKS.size():
		if club_xp >= int(CLUB_RANKS[i]["xp"]):
			r = i
	return r


## Club points for one spin at a bet tier: higher stakes earn more, wins earn nothing extra.
static func spinoff_points(bet_index: int) -> int:
	return bet_index + 1


static func tokens(p: Dictionary, machine_id: String) -> int:
	return int(p["tokens"].get(machine_id, 0))


static func mastery_record(p: Dictionary, machine_id: String) -> Dictionary:
	if typeof(p["mastery"].get(machine_id)) != TYPE_DICTIONARY:
		p["mastery"][machine_id] = {"features": 0, "big": 0, "won": 0, "levels": [], "done": []}
	return p["mastery"][machine_id]


## The UUID attached to each App Store purchase (StoreKit appAccountToken). The server checks it
## matches the player, so a receipt can't be redeemed on someone else's account.
## Same formula as server/functions/src/apple.js accountToken().
static func account_token(uid: String) -> String:
	var h := ("spin-central:" + uid).sha256_text()
	return "%s-%s-4%s-a%s-%s" % [h.substr(0, 8), h.substr(8, 4), h.substr(13, 3), h.substr(17, 3), h.substr(20, 12)]


static func product(id: String) -> Dictionary:
	for p in PRODUCTS:
		if p["id"] == id:
			return p
	return {}


static func achievement(id: String) -> Dictionary:
	for a in ACHIEVEMENTS:
		if a["id"] == id:
			return a
	return {}


## Today's three missions, from those the player can do (a machine's own missions only once it's open).
static func roll_missions(uid: String, day: int, level: int = 1) -> Array:
	var s := (stable_hash(uid) + day * 7919) % 2147483646 + 1
	var out := []
	for tier in MISSION_POOL:
		var options := []
		for t in tier:
			if not t.has("machine") or machine_level(String(t["machine"])) <= level:
				options.append(t)
		s = (s * 48271) % 2147483647
		var t: Dictionary = options[s % options.size()]
		out.append({"id": t["id"], "progress": 0, "claimed": false})
	return out


# ---------------------------------------------------------------- profile

static func new_profile(uid: String, now: int) -> Dictionary:
	return {
		"v": VERSION,
		"coins": STARTING_COINS,
		"level": 1,
		"xp": 0,
		"name": guest_name(uid),
		"created": now,
		"machines": {},
		"stats": {"spins": 0, "wins": 0, "biggest_win": 0, "total_won": 0, "best_x100": 0, "features": 0, "gifts_sent": 0, "spinoff_wins": 0, "best_streak": 0},
		"weekly": {"week": week_of(now), "boards": {}},
		"last_week": {"week": -1, "boards": {}, "claimed": true},
		"name_set": 0,
		"cosmetics": {"owned": ["teal"], "equipped": {}},
		"daily": {"streak": 0, "last_day": -1, "grace": -1},
		"welcome_done": false,
		"starter_mission": false,
		"missions": {"day": -1, "list": []},
		"achievements": [],
		"last_topup": 0,
		"ads": {"day": -1, "count": 0},
		"purchases": {"count": 0, "coins": 0, "starter": false},
		"social": new_social(),
		"banner": {"bg": "night", "badges": [], "frame": "basic", "title": "newcomer", "pic": "initial"},
		"mastery": {},
		"tokens": {},
		"weekly_missions": {"week": -1, "list": []},
		"gifts": {"day": -1, "sent": [], "opened": 0},
		"club": new_club_info(),
		"spinoff": {"week": week_of(now), "club": "", "points": 0, "day": -1, "day_points": 0},
		"last_spinoff": {"week": -1, "club": "", "points": 0, "claimed": true},
	}


## The player's club, as the server last saw it. Only the server changes this.
static func new_club_info() -> Dictionary:
	return {"id": "", "name": "", "tag": "", "rank": 0, "best_rank": 0, "left_at": 0, "boost_until": 0}


static func is_club_id(id: String) -> bool:
	if id.length() < 1 or id.length() > 40:
		return false
	for ch in id:
		if not "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789_-".contains(ch):
			return false
	return true


static func _sanitize_mission_list(src: Variant) -> Array:
	var list := []
	if typeof(src) == TYPE_ARRAY:
		for item in src:
			if typeof(item) == TYPE_DICTIONARY and typeof(item.get("id")) == TYPE_STRING:
				var t := mission_template(item["id"])
				if not t.is_empty():
					list.append({"id": item["id"], "progress": clampi(int(item.get("progress", 0)), 0, int(t["target"])), "claimed": bool(item.get("claimed", false))})
	return list


static func _str(v: Variant, max_len: int) -> String:
	return String(v).left(max_len) if typeof(v) == TYPE_STRING else ""


## Phone link, offers opt-in and friend referrals. Only the server changes these.
static func new_social() -> Dictionary:
	return {"phone_verified": false, "phone_hash": "", "marketing": false, "ref_code": "", "referred": false, "invites": 0, "ref_coins": 0}


## Rebuilds a profile from stored data, keeping only known, valid fields.
## Also upgrades Stage 1 saves.
static func sanitize_profile(d: Variant, uid: String, now: int) -> Dictionary:
	var p := new_profile(uid, now)
	if typeof(d) != TYPE_DICTIONARY:
		return p
	p["coins"] = maxi(0, int(d.get("coins", STARTING_COINS)))
	p["level"] = clampi(int(d.get("level", 1)), 1, 999)
	p["xp"] = maxi(0, int(d.get("xp", 0)))
	if typeof(d.get("name")) == TYPE_STRING and String(d["name"]).length() > 0:
		p["name"] = String(d["name"]).left(24)
	p["created"] = int(d.get("created", now))
	var machines: Variant = d.get("machines")
	if typeof(machines) == TYPE_DICTIONARY and typeof(machines.get(VoltMath.MACHINE_ID)) == TYPE_DICTIONARY:
		var src: Dictionary = machines[VoltMath.MACHINE_ID]
		var m := {"bets": {}, "grid": VoltMath.sanitize_grid(src.get("grid")), "spins": maxi(0, int(src.get("spins", 0)))}
		if typeof(src.get("bets")) == TYPE_DICTIONARY:
			for b in VoltMath.BETS:
				if src["bets"].has(str(b)):
					m["bets"][str(b)] = VoltMath.sanitize_state(src["bets"][str(b)])
		p["machines"][VoltMath.MACHINE_ID] = m
	if typeof(machines) == TYPE_DICTIONARY and typeof(machines.get(MagmaMath.MACHINE_ID)) == TYPE_DICTIONARY:
		var msrc: Dictionary = machines[MagmaMath.MACHINE_ID]
		p["machines"][MagmaMath.MACHINE_ID] = {"spins": maxi(0, int(msrc.get("spins", 0))), "seed": clampi(int(msrc.get("seed", 0)), 0, 2147483646)}
	var st: Variant = d.get("stats")
	if typeof(st) == TYPE_DICTIONARY:
		for k in p["stats"]:
			p["stats"][k] = maxi(0, int(st.get(k, 0)))
	var wk: Variant = d.get("weekly")
	if typeof(wk) == TYPE_DICTIONARY:
		p["weekly"] = {"week": int(wk.get("week", 0)), "boards": _sanitize_boards(wk.get("boards"))}
	var lw: Variant = d.get("last_week")
	if typeof(lw) == TYPE_DICTIONARY:
		p["last_week"] = {"week": int(lw.get("week", -1)), "boards": _sanitize_boards(lw.get("boards")), "claimed": bool(lw.get("claimed", true))}
	p["name_set"] = maxi(0, int(d.get("name_set", 0)))
	var cos: Variant = d.get("cosmetics")
	if typeof(cos) == TYPE_DICTIONARY:
		if typeof(cos.get("owned")) == TYPE_ARRAY:
			for id in cos["owned"]:
				if typeof(id) == TYPE_STRING and not cosmetic(id).is_empty() and not p["cosmetics"]["owned"].has(id):
					p["cosmetics"]["owned"].append(id)
		if typeof(cos.get("equipped")) == TYPE_DICTIONARY:
			for mid in PLAYABLE:
				var e: Variant = cos["equipped"].get(mid)
				if typeof(e) == TYPE_STRING and p["cosmetics"]["owned"].has(e):
					p["cosmetics"]["equipped"][mid] = e
	var dl: Variant = d.get("daily")
	if typeof(dl) == TYPE_DICTIONARY:
		p["daily"] = {"streak": maxi(0, int(dl.get("streak", 0))), "last_day": int(dl.get("last_day", -1)), "grace": int(dl.get("grace", -1))}
	# players from before the welcome bonus never get it
	p["welcome_done"] = bool(d.get("welcome_done", true))
	p["starter_mission"] = bool(d.get("starter_mission", false))
	var ms: Variant = d.get("missions")
	if typeof(ms) == TYPE_DICTIONARY:
		p["missions"] = {"day": int(ms.get("day", -1)), "list": _sanitize_mission_list(ms.get("list"))}
	var wm: Variant = d.get("weekly_missions")
	if typeof(wm) == TYPE_DICTIONARY:
		p["weekly_missions"] = {"week": int(wm.get("week", -1)), "list": _sanitize_mission_list(wm.get("list"))}
	var ach: Variant = d.get("achievements")
	if typeof(ach) == TYPE_ARRAY:
		for a in ach:
			if typeof(a) == TYPE_STRING and not achievement(a).is_empty() and not p["achievements"].has(a):
				p["achievements"].append(a)
	p["last_topup"] = int(d.get("last_topup", 0))
	var ads: Variant = d.get("ads")
	if typeof(ads) == TYPE_DICTIONARY:
		p["ads"] = {"day": int(ads.get("day", -1)), "count": clampi(int(ads.get("count", 0)), 0, AD_DAILY_CAP)}
	var pu: Variant = d.get("purchases")
	if typeof(pu) == TYPE_DICTIONARY:
		p["purchases"] = {"count": maxi(0, int(pu.get("count", 0))), "coins": maxi(0, int(pu.get("coins", 0))), "starter": bool(pu.get("starter", false))}
	var so: Variant = d.get("social")
	if typeof(so) == TYPE_DICTIONARY:
		var h := String(so.get("phone_hash", "")) if typeof(so.get("phone_hash")) == TYPE_STRING else ""
		var code := String(so.get("ref_code", "")) if typeof(so.get("ref_code")) == TYPE_STRING else ""
		p["social"] = {
			"phone_verified": bool(so.get("phone_verified", false)),
			"phone_hash": h if h.length() == 64 and h.is_valid_hex_number() else "",
			"marketing": bool(so.get("marketing", false)),
			"ref_code": code if is_ref_code(code) else "",
			"referred": bool(so.get("referred", false)),
			"invites": clampi(int(so.get("invites", 0)), 0, REFERRAL_CAP),
			"ref_coins": maxi(0, int(so.get("ref_coins", 0))),
		}
	var cl: Variant = d.get("club")
	if typeof(cl) == TYPE_DICTIONARY:
		var cid := _str(cl.get("id"), 40)
		var rank := clampi(int(cl.get("rank", 0)), 0, CLUB_RANKS.size() - 1)
		p["club"] = {
			"id": cid if is_club_id(cid) else "",
			"name": _str(cl.get("name"), 24) if is_club_id(cid) else "",
			"tag": _str(cl.get("tag"), 5) if is_club_id(cid) else "",
			"rank": rank if is_club_id(cid) else 0,
			"best_rank": clampi(maxi(int(cl.get("best_rank", 0)), rank if is_club_id(cid) else 0), 0, CLUB_RANKS.size() - 1),
			"left_at": maxi(0, int(cl.get("left_at", 0))),
			"boost_until": maxi(0, int(cl.get("boost_until", 0))) if is_club_id(cid) else 0,
		}
	var bn: Variant = d.get("banner")
	if typeof(bn) == TYPE_DICTIONARY:
		var bg := _str(bn.get("bg"), 24)
		if not banner(bg).is_empty():
			p["banner"]["bg"] = bg
		if typeof(bn.get("badges")) == TYPE_ARRAY:
			for a in bn["badges"]:
				if typeof(a) == TYPE_STRING and p["achievements"].has(a) and not p["banner"]["badges"].has(a) and p["banner"]["badges"].size() < BANNER_BADGES:
					p["banner"]["badges"].append(a)
		var fr := _str(bn.get("frame"), 24)
		if not find_look(FRAMES, fr).is_empty():
			p["banner"]["frame"] = fr
		var ti := _str(bn.get("title"), 24)
		if not find_look(TITLES, ti).is_empty():
			p["banner"]["title"] = ti
		var pc := _str(bn.get("pic"), 24)
		if not find_look(PICTURES, pc).is_empty():
			p["banner"]["pic"] = pc
	var mr: Variant = d.get("mastery")
	if typeof(mr) == TYPE_DICTIONARY:
		for mid in PLAYABLE:
			var src: Variant = mr.get(mid)
			if typeof(src) != TYPE_DICTIONARY:
				continue
			var rec := {"features": maxi(0, int(src.get("features", 0))), "big": maxi(0, int(src.get("big", 0))), "won": maxi(0, int(src.get("won", 0))), "levels": [], "done": []}
			if typeof(src.get("levels")) == TYPE_ARRAY:
				for lv in src["levels"]:
					if (typeof(lv) == TYPE_INT or typeof(lv) == TYPE_FLOAT) and int(lv) >= 2 and int(lv) <= MASTERY_SPINS.size() and not rec["levels"].has(int(lv)):
						rec["levels"].append(int(lv))
			if typeof(src.get("done")) == TYPE_ARRAY:
				for ch in MASTERY_CHALLENGES:
					if src["done"].has(ch["id"]):
						rec["done"].append(ch["id"])
			p["mastery"][mid] = rec
	var tk: Variant = d.get("tokens")
	if typeof(tk) == TYPE_DICTIONARY:
		for mid in PLAYABLE:
			if int(tk.get(mid, 0)) > 0:
				p["tokens"][mid] = int(tk[mid])
	var gf: Variant = d.get("gifts")
	if typeof(gf) == TYPE_DICTIONARY:
		var sent := []
		if typeof(gf.get("sent")) == TYPE_ARRAY:
			for u in gf["sent"]:
				if typeof(u) == TYPE_STRING and u.length() <= 128 and sent.size() < GIFT_SEND_CAP and not sent.has(u):
					sent.append(u)
		p["gifts"] = {"day": int(gf.get("day", -1)), "sent": sent, "opened": clampi(int(gf.get("opened", 0)), 0, GIFT_OPEN_CAP)}
	var so2: Variant = d.get("spinoff")
	if typeof(so2) == TYPE_DICTIONARY:
		var sc := _str(so2.get("club"), 40)
		p["spinoff"] = {"week": int(so2.get("week", p["spinoff"]["week"])), "club": sc if is_club_id(sc) else "", "points": maxi(0, int(so2.get("points", 0))), "day": int(so2.get("day", -1)), "day_points": clampi(int(so2.get("day_points", 0)), 0, SPINOFF_DAILY_CAP)}
	var ls: Variant = d.get("last_spinoff")
	if typeof(ls) == TYPE_DICTIONARY:
		var lc := _str(ls.get("club"), 40)
		p["last_spinoff"] = {"week": int(ls.get("week", -1)), "club": lc if is_club_id(lc) else "", "points": maxi(0, int(ls.get("points", 0))), "claimed": bool(ls.get("claimed", true))}
	return p


static func _sanitize_boards(b: Variant) -> Dictionary:
	var out := {}
	if typeof(b) != TYPE_DICTIONARY:
		return out
	for mid in PLAYABLE:
		if b.has(mid) and out.size() < MAX_BOARDS:
			out[mid] = maxi(0, int(b[mid]))
	return out


static func is_ref_code(code: String) -> bool:
	if code.length() != REF_CODE_LEN:
		return false
	for ch in code:
		if not REF_CODE_CHARS.contains(ch):
			return false
	return true


## Call at the start of every action: rolls new missions on a new day, resets the weekly best.
static func refresh(p: Dictionary, uid: String, now: int) -> void:
	var day := day_of(now)
	if int(p["missions"]["day"]) != day:
		p["missions"] = {"day": day, "list": roll_missions(uid, day, int(p["level"]))}
	var wk := week_of(now)
	if int(p["weekly"]["week"]) != wk:
		# The finished week's boards wait to be claimed (rewards are worked out from the final ranks).
		if not p["weekly"]["boards"].is_empty():
			p["last_week"] = {"week": int(p["weekly"]["week"]), "boards": p["weekly"]["boards"], "claimed": false}
		p["weekly"] = {"week": wk, "boards": {}}
	if int(p["weekly_missions"]["week"]) != wk:
		p["weekly_missions"] = {"week": wk, "list": roll_weekly(uid, wk, p["club"]["id"] != "")}
	if int(p["spinoff"]["week"]) != wk:
		# The finished Spinoff waits to be claimed once the club's result is known.
		if int(p["spinoff"]["points"]) > 0 and p["spinoff"]["club"] != "":
			p["last_spinoff"] = {"week": int(p["spinoff"]["week"]), "club": p["spinoff"]["club"], "points": int(p["spinoff"]["points"]), "claimed": false}
		p["spinoff"] = {"week": wk, "club": p["club"]["id"], "points": 0, "day": -1, "day_points": 0}


static func _result() -> Dictionary:
	return {"ok": true, "levels": [], "achievements": [], "missions_done": [], "extra": 0}


static func _error(code: String) -> Dictionary:
	return {"ok": false, "error": code}


static func _grant(p: Dictionary, id: String, res: Dictionary) -> void:
	if p["achievements"].has(id):
		return
	var a := achievement(id)
	p["achievements"].append(id)
	p["coins"] = int(p["coins"]) + int(a["reward"])
	res["achievements"].append(id)
	res["extra"] = int(res["extra"]) + int(a["reward"])


## Used by the server's social actions (friends, clubs).
static func grant_achievement(p: Dictionary, id: String, res: Dictionary) -> void:
	_grant(p, id, res)


## The running total an achievement with a "stat" is measured against.
static func achievement_stat(p: Dictionary, stat: String) -> int:
	match stat:
		"level":
			return int(p["level"])
		"styles":
			return p["cosmetics"]["owned"].size()
		"mastery":
			var best := 0
			for mid in PLAYABLE:
				best = maxi(best, mastery_level(machine_spins(p, mid)))
			return best
	return int(p["stats"].get(stat, 0))


## Grants every total-based achievement the player has reached.
static func _check_achievements(p: Dictionary, res: Dictionary) -> void:
	for a in ACHIEVEMENTS:
		if a.has("stat") and not p["achievements"].has(a["id"]) and achievement_stat(p, a["stat"]) >= int(a["need"]):
			_grant(p, a["id"], res)


## Adds XP. Every level gained pays level_up_coins (res["level_coins"] holds the total).
static func _add_xp(p: Dictionary, amount: int, res: Dictionary) -> void:
	p["xp"] = int(p["xp"]) + amount
	while int(p["xp"]) >= xp_needed(int(p["level"])):
		p["xp"] = int(p["xp"]) - xp_needed(int(p["level"]))
		p["level"] = int(p["level"]) + 1
		res["levels"].append(p["level"])
		var coins := level_up_coins(int(p["level"]))
		p["coins"] = int(p["coins"]) + coins
		res["level_coins"] = int(res.get("level_coins", 0)) + coins


# ---------------------------------------------------------------- leaderboards

## Enters this week's board for a machine. Up to MAX_BOARDS a week; entering again is a no-op.
static func join_board(p: Dictionary, machine_id: String) -> Dictionary:
	if not PLAYABLE.has(machine_id):
		return _error("unknown_machine")
	if int(p["level"]) < machine_level(machine_id):
		return _error("machine_locked")
	var boards: Dictionary = p["weekly"]["boards"]
	if not boards.has(machine_id):
		if boards.size() >= MAX_BOARDS:
			return _error("board_limit")
		boards[machine_id] = 0
	var res := _result()
	res["joined"] = machine_id
	return res


## Pays last week's leaderboard rewards. places maps machine id -> {"rank", "total"}, worked out
## by the backend from everyone's final scores. Boards with no points earn nothing.
static func claim_week(p: Dictionary, places: Dictionary) -> Dictionary:
	var lw: Dictionary = p["last_week"]
	if bool(lw["claimed"]) or lw["boards"].is_empty():
		return _error("nothing_to_claim")
	var res := _result()
	var rewards := []
	var coins := 0
	var xp := 0
	var keys: Array = lw["boards"].keys()
	keys.sort()
	for mid in keys:
		var pts := int(lw["boards"][mid])
		var place: Variant = places.get(mid)
		if pts <= 0 or typeof(place) != TYPE_DICTIONARY:
			continue
		var tier := reward_tier(int(place.get("rank", 0)), int(place.get("total", 0)))
		if tier < 0:
			continue
		var r: Dictionary = BOARD_REWARDS[tier]
		rewards.append({"machine": mid, "points": pts, "rank": int(place["rank"]), "total": int(place["total"]), "tier": tier, "coins": r["coins"], "xp": r["xp"]})
		coins += int(r["coins"])
		xp += int(r["xp"])
	lw["claimed"] = true
	p["coins"] = int(p["coins"]) + coins
	_add_xp(p, xp, res)
	_check_achievements(p, res)
	res["rewards"] = rewards
	res["reward"] = coins
	res["xp"] = xp
	return res


# ---------------------------------------------------------------- styles and names

static func buy_cosmetic(p: Dictionary, id: String, now: int) -> Dictionary:
	var c := cosmetic(id)
	if c.is_empty():
		return _error("unknown_item")
	if p["cosmetics"]["owned"].has(id):
		return _error("already_owned")
	if int(p["level"]) < int(c["level"]):
		return _error("level_locked")
	if int(c.get("club_rank", 0)) > int(p["club"]["best_rank"]):
		return _error("club_rank_locked")
	if c.get("featured", false) and featured_style(now) != id:
		return _error("not_featured")
	var price := style_price(int(p["level"]), c)
	if int(p["coins"]) < price:
		return _error("not_enough_coins")
	p["coins"] = int(p["coins"]) - price
	p["cosmetics"]["owned"].append(id)
	var res := _result()
	res["item"] = id
	res["price"] = price
	_check_achievements(p, res)
	return res


## Sets the banner background and the badges pinned on it (up to BANNER_BADGES earned achievements).
## frame / title / pic: "" keeps the current one.
static func set_banner(p: Dictionary, bg: String, badges: Variant, frame: String = "", title: String = "", pic: String = "") -> Dictionary:
	if banner(bg).is_empty():
		return _error("unknown_banner")
	if not banner_unlocked(p, bg):
		return _error("banner_locked")
	if typeof(badges) != TYPE_ARRAY or badges.size() > BANNER_BADGES:
		return _error("bad_badges")
	var list := []
	for a in badges:
		if typeof(a) != TYPE_STRING or not p["achievements"].has(a) or list.has(a):
			return _error("bad_badges")
		list.append(a)
	var cur: Dictionary = p["banner"]
	if frame == "":
		frame = String(cur.get("frame", "basic"))
	if title == "":
		title = String(cur.get("title", "newcomer"))
	var fr := find_look(FRAMES, frame)
	if fr.is_empty():
		return _error("unknown_frame")
	if frame != String(cur.get("frame", "basic")) and not look_unlocked(p, fr):
		return _error("frame_locked")
	var ti := find_look(TITLES, title)
	if ti.is_empty():
		return _error("unknown_title")
	if title != String(cur.get("title", "newcomer")) and not look_unlocked(p, ti):
		return _error("title_locked")
	if pic == "":
		pic = String(cur.get("pic", "initial"))
	var pc := find_look(PICTURES, pic)
	if pc.is_empty():
		return _error("unknown_pic")
	if pic != String(cur.get("pic", "initial")) and not look_unlocked(p, pc):
		return _error("pic_locked")
	p["banner"] = {"bg": bg, "badges": list, "frame": frame, "title": title, "pic": pic}
	return _result()


static func equip_cosmetic(p: Dictionary, machine_id: String, id: String) -> Dictionary:
	if not PLAYABLE.has(machine_id):
		return _error("unknown_machine")
	if not p["cosmetics"]["owned"].has(id):
		return _error("not_owned")
	p["cosmetics"]["equipped"][machine_id] = id
	return _result()


## Sets the player's username. The online server also makes sure nobody else has it.
static func choose_name(p: Dictionary, name: String, now: int) -> Dictionary:
	var err := check_name(name)
	if err != "":
		return _error(err)
	if int(p["name_set"]) > 0 and now - int(p["name_set"]) < NAME_COOLDOWN_SEC and name != p["name"]:
		return _error("name_cooldown")
	p["name"] = name
	p["name_set"] = now
	return _result()


# ---------------------------------------------------------------- daily reward

## The day 1 to 7 rewards for this player, in coins.
static func daily_rewards(level: int) -> Array:
	var out := []
	for b in DAILY_BETS:
		out.append(int(b) * bet_unit(level))
	return out


## Today's reward. One missed day a week is forgiven (the streak carries on); from day 8 on every
## day pays the day 7 reward.
static func daily_status(p: Dictionary, now: int) -> Dictionary:
	var day := day_of(now)
	var last := int(p["daily"]["last_day"])
	var streak := int(p["daily"]["streak"])
	var available := last != day
	var next_streak := streak
	var saved := false
	if available:
		if last == day - 1:
			next_streak = streak + 1
		elif last == day - 2 and streak > 0 and int(p["daily"].get("grace", -1)) != week_of(now):
			next_streak = streak + 1
			saved = true
		else:
			next_streak = 1
	var slot := mini(maxi(next_streak, 1), DAILY_BETS.size()) - 1
	return {
		"available": available,
		"streak": streak,
		"next_streak": next_streak,
		"slot": slot,
		"saved": saved,
		"reward": int(DAILY_BETS[slot]) * bet_unit(int(p["level"])),
		"seconds_left": (day + 1) * DAY_SEC - now,
	}


static func claim_daily(p: Dictionary, now: int) -> Dictionary:
	var st := daily_status(p, now)
	if not st["available"]:
		return _error("already_claimed")
	p["daily"] = {"streak": st["next_streak"], "last_day": day_of(now), "grace": week_of(now) if st["saved"] else int(p["daily"].get("grace", -1))}
	p["coins"] = int(p["coins"]) + int(st["reward"])
	p["stats"]["best_streak"] = maxi(int(p["stats"]["best_streak"]), int(st["next_streak"]))
	var res := _result()
	res["reward"] = st["reward"]
	res["streak"] = st["next_streak"]
	_check_achievements(p, res)
	return res


# ---------------------------------------------------------------- missions and top-up

static func claim_mission(p: Dictionary, id: String) -> Dictionary:
	for m in p["missions"]["list"]:
		if m["id"] != id:
			continue
		var t := mission_template(id)
		if m["claimed"]:
			return _error("already_claimed")
		if int(m["progress"]) < int(t["target"]):
			return _error("not_complete")
		m["claimed"] = true
		var reward := mission_reward(int(p["level"]), t)
		p["coins"] = int(p["coins"]) + reward
		var res := _result()
		res["reward"] = reward
		return res
	return _error("unknown_mission")


static func claim_weekly(p: Dictionary, id: String) -> Dictionary:
	for m in p["weekly_missions"]["list"]:
		if m["id"] != id:
			continue
		var t := mission_template(id)
		if m["claimed"]:
			return _error("already_claimed")
		if int(m["progress"]) < int(t["target"]):
			return _error("not_complete")
		m["claimed"] = true
		var reward := mission_reward(int(p["level"]), t)
		p["coins"] = int(p["coins"]) + reward
		var res := _result()
		res["reward"] = reward
		var all_done := true
		for o in p["weekly_missions"]["list"]:
			all_done = all_done and bool(o["claimed"])
		if all_done:
			_grant(p, "weekly_all", res)
		return res
	return _error("unknown_mission")


## Adds progress of one kind to the daily and weekly missions (gifts are counted by the server).
static func bump_missions(p: Dictionary, kind: String, amount: int, res: Dictionary) -> void:
	for list in [p["missions"]["list"], p["weekly_missions"]["list"]]:
		for ms in list:
			var t := mission_template(ms["id"])
			if ms["claimed"] or t.is_empty() or t["kind"] != kind or int(ms["progress"]) >= int(t["target"]):
				continue
			ms["progress"] = mini(int(t["target"]), int(ms["progress"]) + amount)
			if int(ms["progress"]) >= int(t["target"]):
				res["missions_done"].append(ms["id"])


# ---------------------------------------------------------------- mastery

## Claims a mastery level's reward (args level) or a finished challenge (args challenge).
static func claim_mastery(p: Dictionary, machine_id: String, level: int, challenge: String) -> Dictionary:
	if not PLAYABLE.has(machine_id):
		return _error("unknown_machine")
	var rec := mastery_record(p, machine_id)
	var res := _result()
	var coins := 0
	var toks := 0
	if challenge == "":
		if level < 2 or level > MASTERY_SPINS.size():
			return _error("bad_level")
		if mastery_level(machine_spins(p, machine_id)) < level:
			return _error("not_complete")
		if rec["levels"].has(level):
			return _error("already_claimed")
		rec["levels"].append(level)
		coins = mastery_coins(int(p["level"]), level)
		toks = int(MASTERY_REWARDS[level - 1]["tokens"])
	else:
		var ch := {}
		for c in MASTERY_CHALLENGES:
			if c["id"] == challenge:
				ch = c
		if ch.is_empty():
			return _error("unknown_challenge")
		if rec["done"].has(challenge):
			return _error("already_claimed")
		if int(rec[challenge]) < int(ch["target"]):
			return _error("not_complete")
		rec["done"].append(challenge)
		coins = int(ch["coins"])
		toks = int(ch["tokens"])
		if rec["done"].size() == MASTERY_CHALLENGES.size():
			_grant(p, MASTERY_LEGEND[machine_id], res)
	p["coins"] = int(p["coins"]) + coins
	if toks > 0:
		p["tokens"][machine_id] = tokens(p, machine_id) + toks
	res["reward"] = coins
	res["tokens"] = toks
	return res


# ---------------------------------------------------------------- gifts

## "" if the player can send a gift to `to_uid` today, else an error code.
static func gift_check(p: Dictionary, to_uid: String, uid: String, now: int) -> String:
	_roll_gift_day(p, now)
	if to_uid == "" or to_uid == uid:
		return "bad_target"
	if p["gifts"]["sent"].has(to_uid):
		return "already_sent"
	if p["gifts"]["sent"].size() >= GIFT_SEND_CAP:
		return "gift_limit"
	return ""


static func _roll_gift_day(p: Dictionary, now: int) -> void:
	if int(p["gifts"]["day"]) != day_of(now):
		p["gifts"] = {"day": day_of(now), "sent": [], "opened": 0}


## Records a gift sent (the server delivers it). The sender pays nothing and earns no XP.
static func send_gift(p: Dictionary, to_uid: String, uid: String, now: int) -> Dictionary:
	var err := gift_check(p, to_uid, uid, now)
	if err != "":
		return _error(err)
	p["gifts"]["sent"].append(to_uid)
	p["stats"]["gifts_sent"] = int(p["stats"]["gifts_sent"]) + 1
	var res := _result()
	bump_missions(p, "gift", 1, res)
	_check_achievements(p, res)
	return res


## Opens up to `count` waiting gifts, within the daily limit. res["opened"] says how many.
static func open_gifts(p: Dictionary, count: int, now: int) -> Dictionary:
	_roll_gift_day(p, now)
	var n := mini(maxi(0, count), GIFT_OPEN_CAP - int(p["gifts"]["opened"]))
	if count > 0 and n <= 0:
		return _error("open_limit")
	p["gifts"]["opened"] = int(p["gifts"]["opened"]) + n
	var each := gift_amount(int(p["level"]))
	p["coins"] = int(p["coins"]) + n * each
	var res := _result()
	res["opened"] = n
	res["reward"] = n * each
	return res


# ---------------------------------------------------------------- club spinoff

## Chest coins (in bet units) for the club's weekly points total.
static func chest_bets(club_points: int) -> int:
	var b := 0
	for c in SPINOFF_CHESTS:
		if club_points >= int(c[0]):
			b += int(c[1])
	return b


## Pays the player's share of last week's Spinoff. outcome: {"won": bool, "us": club points}, from
## the club's result. Members with fewer than SPINOFF_MIN_POINTS get nothing (res["too_few"]).
static func claim_spinoff(p: Dictionary, outcome: Dictionary) -> Dictionary:
	var ls: Dictionary = p["last_spinoff"]
	if bool(ls["claimed"]) or int(ls["points"]) <= 0:
		return _error("nothing_to_claim")
	var won := bool(outcome.get("won", false))
	ls["claimed"] = true
	var res := _result()
	res["won"] = won
	if int(ls["points"]) < SPINOFF_MIN_POINTS:
		res["too_few"] = true
		res["reward"] = 0
		res["chest"] = 0
		res["xp"] = 0
		return res
	var r: Dictionary = SPINOFF_WIN if won else SPINOFF_TAKE_PART
	var unit := bet_unit(int(p["level"]))
	var coins := int(r["bets"]) * unit
	var chest := chest_bets(int(outcome.get("us", 0))) * unit
	p["coins"] = int(p["coins"]) + coins + chest
	if won:
		p["stats"]["spinoff_wins"] = int(p["stats"]["spinoff_wins"]) + 1
	_add_xp(p, int(r["xp"]), res)
	_check_achievements(p, res)
	res["reward"] = coins + chest
	res["chest"] = chest
	res["xp"] = r["xp"]
	return res


## Takes the player's chip-in for their club's treasury (the server adds it to the club).
static func club_chip_in(p: Dictionary) -> Dictionary:
	if p["club"]["id"] == "":
		return _error("not_in_club")
	var amount := chip_in_amount(int(p["level"]))
	if int(p["coins"]) < amount:
		return _error("not_enough_coins")
	p["coins"] = int(p["coins"]) - amount
	var res := _result()
	res["amount"] = amount
	return res


static func topup_seconds_left(p: Dictionary, now: int) -> int:
	return maxi(0, int(p["last_topup"]) + topup_cooldown(int(p["level"])) - now)


static func claim_topup(p: Dictionary, now: int) -> Dictionary:
	if int(p["coins"]) >= int(VoltMath.BETS[0]):
		return _error("not_needed")
	if topup_seconds_left(p, now) > 0:
		return _error("cooldown")
	var amount := topup_amount(int(p["level"]))
	p["coins"] = int(p["coins"]) + amount
	p["last_topup"] = now
	var res := _result()
	res["reward"] = amount
	return res


## Collects the Starter Mission reward once the player reaches STARTER_MISSION_LEVEL.
static func claim_starter_mission(p: Dictionary) -> Dictionary:
	if bool(p["starter_mission"]):
		return _error("already_claimed")
	if int(p["level"]) < STARTER_MISSION_LEVEL:
		return _error("not_ready")
	p["starter_mission"] = true
	p["coins"] = int(p["coins"]) + STARTER_MISSION_COINS
	p["tokens"][MagmaMath.MACHINE_ID] = tokens(p, MagmaMath.MACHINE_ID) + STARTER_MISSION_TOKENS
	var res := _result()
	res["reward"] = STARTER_MISSION_COINS
	res["tokens"] = STARTER_MISSION_TOKENS
	return res


# ---------------------------------------------------------------- ads and purchases
# These are never called from a player request directly. Online, the server calls them only
# after Google (ad reward callback) or Apple (signed transaction) has confirmed the event.

static func ads_left(p: Dictionary, now: int) -> int:
	if int(p["ads"]["day"]) != day_of(now):
		return AD_DAILY_CAP
	return maxi(0, AD_DAILY_CAP - int(p["ads"]["count"]))


static func grant_ad_reward(p: Dictionary, now: int) -> Dictionary:
	if ads_left(p, now) <= 0:
		return _error("ad_limit")
	var day := day_of(now)
	var count := int(p["ads"]["count"]) + 1 if int(p["ads"]["day"]) == day else 1
	p["ads"] = {"day": day, "count": count}
	var reward := ad_reward(int(p["level"]))
	p["coins"] = int(p["coins"]) + reward
	var res := _result()
	res["reward"] = reward
	return res


static func grant_purchase(p: Dictionary, product_id: String) -> Dictionary:
	var prod := product(product_id)
	if prod.is_empty():
		return _error("unknown_product")
	var coins := pack_coins(int(p["level"]), prod)
	var starter := bool(prod.get("starter", false))
	p["coins"] = int(p["coins"]) + coins
	p["purchases"] = {"count": int(p["purchases"]["count"]) + 1, "coins": int(p["purchases"]["coins"]) + coins, "starter": bool(p["purchases"]["starter"]) or starter}
	var res := _result()
	if starter:
		p["tokens"][VoltMath.MACHINE_ID] = tokens(p, VoltMath.MACHINE_ID) + STARTER_TOKENS
		res["tokens"] = STARTER_TOKENS
	res["reward"] = coins
	res["product_id"] = product_id
	return res


# ---------------------------------------------------------------- spin

## forced_grid (Volt Grid) and forced_seed (Magma Vaults) are only for tests and debug builds;
## the server never accepts them. use_token plays the spin with a free-spin token (no cost, bet
## tier at most TOKEN_MAX_BET_INDEX).
static func spin(p: Dictionary, machine_id: String, bet_index: int, rng: RandomNumberGenerator, forced_grid: Array, now: int, forced_seed: int = 0, use_token: bool = false) -> Dictionary:
	if not PLAYABLE.has(machine_id):
		return _error("unknown_machine")
	if int(p["level"]) < machine_level(machine_id):
		return _error("machine_locked")
	if bet_index < 0 or bet_index >= VoltMath.BETS.size():
		return _error("bad_bet")
	var mastery := mastery_level(machine_spins(p, machine_id))
	if bet_index > unlocked_bet_index(int(p["level"]), mastery):
		return _error("bet_locked")
	if use_token:
		if tokens(p, machine_id) <= 0:
			return _error("no_tokens")
		bet_index = mini(bet_index, TOKEN_MAX_BET_INDEX)
	var bet: int = VoltMath.BETS[bet_index]
	# only bets near the player's top bet count towards mastery, board points and missions
	var counts := spin_counts(int(p["level"]), mastery, bet_index)
	var welcome := false
	var r: Dictionary
	if machine_id == MagmaMath.MACHINE_ID:
		if typeof(p["machines"].get(machine_id)) != TYPE_DICTIONARY:
			p["machines"][machine_id] = {"spins": 0, "seed": 0}
		var mm: Dictionary = p["machines"][machine_id]
		if not use_token and int(p["coins"]) < bet:
			return _error("not_enough_coins")
		var seed := forced_seed if forced_seed > 0 else rng.randi_range(1, 2147483646)
		r = MagmaMath.spin(bet, seed)
		mm["seed"] = seed
		if counts:
			mm["spins"] = int(mm.get("spins", 0)) + 1
	else:
		if typeof(p["machines"].get(machine_id)) != TYPE_DICTIONARY:
			p["machines"][machine_id] = {"bets": {}, "grid": [], "spins": 0}
		var m: Dictionary = p["machines"][machine_id]
		var key := str(bet)
		var state := VoltMath.sanitize_state(m["bets"].get(key))
		if use_token and int(state["free_spins"]) > 0:
			return _error("in_feature") # Overload spins are free already
		if int(state["free_spins"]) == 0 and not use_token and int(p["coins"]) < bet:
			return _error("not_enough_coins")
		var grid := forced_grid
		if not bool(p["welcome_done"]) and int(state["free_spins"]) == 0 and not use_token and grid.is_empty() and int(p["stats"]["spins"]) + 1 >= WELCOME_SPIN:
			grid = WELCOME_GRID
			welcome = true
		r = VoltMath.spin(bet, state, rng, grid)
		m["bets"][key] = r["state"]
		m["grid"] = r["grid"]
		if counts:
			m["spins"] = int(m.get("spins", 0)) + 1
		if r["triggered"]:
			p["welcome_done"] = true
	var total: int = r["total_win"]
	var paid: int = 0 if use_token else int(r["cost"])
	if use_token:
		p["tokens"][machine_id] = tokens(p, machine_id) - 1
		if int(p["tokens"][machine_id]) <= 0:
			p["tokens"].erase(machine_id)
	p["coins"] = int(p["coins"]) - paid + total

	var res := _result()
	res["spin"] = r
	res["token"] = use_token
	res["bet"] = bet
	res["counts"] = counts
	if welcome:
		res["welcome"] = true
	# XP: 1 for every 10 coins bet, plus the club rank's bonus and any club boost.
	var xp := floori(paid / 10.0)
	var bonus := int(CLUB_RANKS[int(p["club"]["rank"])]["xp_bonus"])
	if p["club"]["id"] != "" and now < int(p["club"]["boost_until"]):
		bonus += CLUB_BOOST_XP
	xp = floori(xp * (100 + bonus) / 100.0)
	_add_xp(p, xp, res)

	var stats: Dictionary = p["stats"]
	stats["spins"] = int(stats["spins"]) + 1
	if total > 0:
		stats["wins"] = int(stats["wins"]) + 1
	stats["total_won"] = int(stats["total_won"]) + total
	stats["biggest_win"] = maxi(int(stats["biggest_win"]), total)
	var x100 := floori(total * 100.0 / bet)
	stats["best_x100"] = maxi(int(stats["best_x100"]), x100)
	if r["triggered"]:
		stats["features"] = int(stats["features"]) + 1
	res["points"] = 0
	if counts and p["weekly"]["boards"].has(machine_id):
		res["points"] = points_for_bet(bet_index)
		p["weekly"]["boards"][machine_id] = int(p["weekly"]["boards"][machine_id]) + res["points"]

	# Mastery challenge progress on this machine.
	var rec := mastery_record(p, machine_id)
	if counts:
		if r["triggered"]:
			rec["features"] = int(rec["features"]) + 1
		if total >= bet * 50:
			rec["big"] = int(rec["big"]) + 1
		rec["won"] = int(rec["won"]) + total

	# Club Spinoff: points for playing, capped per member per day.
	res["club_points"] = 0
	if p["club"]["id"] != "":
		var so: Dictionary = p["spinoff"]
		if so["club"] != p["club"]["id"]:
			# changed club this week: the old club keeps what was earned for it
			so["club"] = p["club"]["id"]
			so["points"] = 0
		if int(so["day"]) != day_of(now):
			so["day"] = day_of(now)
			so["day_points"] = 0
		var pts := mini(spinoff_points(bet_index), SPINOFF_DAILY_CAP - int(so["day_points"]))
		so["day_points"] = int(so["day_points"]) + pts
		so["points"] = int(so["points"]) + pts
		res["club_points"] = pts

	var magma := machine_id == MagmaMath.MACHINE_ID
	var has_wild := false
	var max_size := 0
	var max_mult := 0
	var clusters: Array = r.get("clusters", [])
	for cl in clusters:
		max_size = maxi(max_size, cl["cells"].size())
		max_mult = maxi(max_mult, int(cl["multiplier"]))
		for i in cl["cells"]:
			if int(r["grid"][i]) == VoltMath.WILD:
				has_wild = true
	for l in r.get("lines", []):
		for i in l["cells"]:
			if int(r["grid"][i]) == MagmaMath.WILD:
				has_wild = true

	for list in [p["missions"]["list"], p["weekly_missions"]["list"]]:
		for ms in list:
			var t := mission_template(ms["id"])
			if ms["claimed"] or t.is_empty() or int(ms["progress"]) >= int(t["target"]):
				continue
			if not counts and t["kind"] != "club":
				continue
			var gain := 0
			var param := int(t["param"])
			match t["kind"]:
				"spins":
					gain = 1
				"wins":
					gain = 1 if total > 0 else 0
				"cluster":
					for cl in clusters:
						if cl["cells"].size() >= param:
							gain += 1
				"multiplier":
					for cl in clusters:
						if int(cl["multiplier"]) >= param:
							gain += 1
				"cores":
					gain = int(r.get("wild_count", 0)) if magma else int(r.get("wilds", 0))
				"wild":
					gain = 1 if has_wild else 0
				"magma_spins":
					gain = 1 if magma else 0
				"vaults":
					gain = MagmaMath.count_vaults(r["tiers"]) if magma else 0
				"wheel":
					gain = 1 if magma and not r["wheel"].is_empty() else 0
				"bigwin":
					gain = 1 if total >= bet * param else 0
				"overload":
					gain = 1 if r["triggered"] else 0
				"club":
					gain = int(res["club_points"])
			if gain > 0:
				ms["progress"] = mini(int(t["target"]), int(ms["progress"]) + gain)
				if int(ms["progress"]) >= int(t["target"]):
					res["missions_done"].append(ms["id"])

	if total > 0:
		_grant(p, "first_win", res)
	if max_size >= 8:
		_grant(p, "cluster8", res)
	if max_mult >= 10:
		_grant(p, "mult10", res)
	if r["triggered"]:
		_grant(p, "vaultlock" if machine_id == MagmaMath.MACHINE_ID else "overload", res)
	if total >= bet * 50:
		_grant(p, "win50x", res)
	if total >= bet * 250:
		_grant(p, "win250x", res)
	if total >= bet * 1000:
		_grant(p, "win1000x", res)
	_check_achievements(p, res)
	return res


## One entry point for every action, shared by the offline backend (the server has the same).
static func handle(action: String, p: Dictionary, args: Dictionary, uid: String, now: int, rng: RandomNumberGenerator, allow_forced_grid: bool = false) -> Dictionary:
	refresh(p, uid, now)
	match action:
		"profile":
			return _result()
		"spin":
			var forced: Array = args.get("forced_grid", []) if allow_forced_grid else []
			var bi: Variant = args.get("bet_index")
			var bet_index := int(bi) if typeof(bi) == TYPE_INT or typeof(bi) == TYPE_FLOAT else -1
			var fs: Variant = args.get("forced_seed")
			var forced_seed := int(fs) if allow_forced_grid and (typeof(fs) == TYPE_INT or typeof(fs) == TYPE_FLOAT) else 0
			return spin(p, String(args.get("machine", "")), bet_index, rng, forced, now, forced_seed, args.get("use_token") == true)
		"claim_daily":
			return claim_daily(p, now)
		"claim_mission":
			return claim_mission(p, String(args.get("id", "")))
		"claim_weekly":
			return claim_weekly(p, String(args.get("id", "")))
		"claim_topup":
			return claim_topup(p, now)
		"claim_starter_mission":
			return claim_starter_mission(p)
		"join_board":
			return join_board(p, String(args.get("machine", "")))
		"buy_cosmetic":
			return buy_cosmetic(p, String(args.get("id", "")), now)
		"equip_cosmetic":
			return equip_cosmetic(p, String(args.get("machine", "")), String(args.get("id", "")))
		"set_banner":
			return set_banner(p, String(args.get("bg", "")), args.get("badges"), _str(args.get("frame"), 24), _str(args.get("title"), 24), _str(args.get("pic"), 24))
		"claim_mastery":
			var lv: Variant = args.get("level")
			var level := int(lv) if typeof(lv) == TYPE_INT or typeof(lv) == TYPE_FLOAT else 0
			return claim_mastery(p, String(args.get("machine", "")), level, String(args.get("challenge", "")))
	return _error("unknown_action")