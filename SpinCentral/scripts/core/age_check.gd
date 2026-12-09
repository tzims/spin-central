class_name AgeCheck
extends RefCounted
## Date-of-birth age gate rules (pure functions so they can be tested).
## A neutral gate: the player enters their date of birth rather than ticking "I am 18+".

const MIN_AGE := 18


static func days_in_month(year: int, month: int) -> int:
	if month == 2:
		var leap := (year % 4 == 0 and year % 100 != 0) or year % 400 == 0
		return 29 if leap else 28
	return 30 if month in [4, 6, 9, 11] else 31


static func is_real_date(year: int, month: int, day: int) -> bool:
	return year >= 1900 and month >= 1 and month <= 12 and day >= 1 and day <= days_in_month(year, month)


## Whole years between the birth date and `today` ({"year","month","day"}).
static func age_on(year: int, month: int, day: int, today: Dictionary) -> int:
	var age: int = int(today["year"]) - year
	if int(today["month"]) < month or (int(today["month"]) == month and int(today["day"]) < day):
		age -= 1
	return age


## "ok", "under_age", "bad_date" (not a real date, or in the future).
static func check(year: int, month: int, day: int, today: Dictionary) -> String:
	if not is_real_date(year, month, day):
		return "bad_date"
	var age := age_on(year, month, day, today)
	if age < 0 or age > 120:
		return "bad_date"
	return "ok" if age >= MIN_AGE else "under_age"
