(*---------------------------------------------------------------------------
   Copyright (c) 2026 Anil Madhavapeddy <anil@recoil.org>. All rights reserved.
   SPDX-License-Identifier: ISC
  ---------------------------------------------------------------------------*)

type t = { year : int; week : int }

(* Number of ISO weeks in a year. A year has 53 weeks if:
   - January 1 is a Thursday, or
   - January 1 is a Wednesday and it's a leap year *)
let weeks_in_year year =
  let jan1_weekday =
    (* Zeller's congruence for January 1 *)
    let y = if 1 <= 1 then year - 1 else year in
    let m = 13 in
    (* January treated as month 13 of previous year *)
    let q = 1 in
    let k = y mod 100 in
    let j = y / 100 in
    let h = (q + ((13 * (m + 1)) / 5) + k + (k / 4) + (j / 4) - (2 * j)) mod 7
    in
    (* Convert to ISO weekday (1=Monday, 7=Sunday) *)
    ((h + 5) mod 7) + 1
  in
  let is_leap = year mod 4 = 0 && (year mod 100 <> 0 || year mod 400 = 0) in
  if jan1_weekday = 4 || (jan1_weekday = 3 && is_leap) then 53 else 52

let of_year_week ~year ~week =
  let max_weeks = weeks_in_year year in
  if week < 1 || week > max_weeks then
    invalid_arg
      (Printf.sprintf "Week %d is out of range for year %d (max: %d)" week year
         max_weeks)
  else { year; week }

let year t = t.year
let week t = t.week

(* Convert Gregorian date to ISO week date *)
let of_date ~year ~month ~day =
  (* Algorithm based on ISO 8601 week date calculation *)
  (* First, calculate the day of year *)
  let days_before_month =
    [| 0; 31; 59; 90; 120; 151; 181; 212; 243; 273; 304; 334 |]
  in
  let is_leap = year mod 4 = 0 && (year mod 100 <> 0 || year mod 400 = 0) in
  let doy =
    days_before_month.(month - 1)
    + day
    + (if month > 2 && is_leap then 1 else 0)
  in
  (* Calculate day of week (1=Monday, 7=Sunday) using a known reference *)
  (* January 1, 2000 was a Saturday (day 6 in ISO) *)
  let days_since_2000 =
    let years_diff = year - 2000 in
    let leap_years =
      if years_diff >= 0 then
        let prev_year = year - 1 in
        (prev_year / 4) - (prev_year / 100) + (prev_year / 400)
        - ((1999 / 4) - (1999 / 100) + (1999 / 400))
      else
        let prev_year = year - 1 in
        (prev_year / 4) - (prev_year / 100) + (prev_year / 400)
        - ((1999 / 4) - (1999 / 100) + (1999 / 400))
    in
    (years_diff * 365) + leap_years + doy - 1
  in
  (* January 1, 2000 was Saturday = day 6 *)
  let dow = ((days_since_2000 mod 7) + 6 - 1 + 7) mod 7 + 1 in
  (* ISO week number calculation *)
  let week_num = (doy - dow + 10) / 7 in
  if week_num < 1 then
    (* Belongs to last week of previous year *)
    { year = year - 1; week = weeks_in_year (year - 1) }
  else if week_num > weeks_in_year year then
    (* Belongs to first week of next year *)
    { year = year + 1; week = 1 }
  else { year; week = week_num }

let of_ptime ptime =
  let (y, m, d), _ = Ptime.to_date_time ptime in
  of_date ~year:y ~month:m ~day:d

let current ~clock =
  let now = Eio.Time.now clock in
  match Ptime.of_float_s now with
  | Some ptime -> of_ptime ptime
  | None ->
      (* Fallback to epoch if conversion fails *)
      of_date ~year:1970 ~month:1 ~day:1

(* Calculate the Monday of week 1 for a given ISO week-year *)
let monday_of_week1 year =
  (* Week 1 contains January 4, so find the Monday of that week *)
  let jan4_days_since_2000 =
    let years_diff = year - 2000 in
    let prev_year = year - 1 in
    let leap_years =
      (prev_year / 4) - (prev_year / 100) + (prev_year / 400)
      - ((1999 / 4) - (1999 / 100) + (1999 / 400))
    in
    (years_diff * 365) + leap_years + 4 - 1
  in
  let jan4_dow = ((jan4_days_since_2000 mod 7) + 6 - 1 + 7) mod 7 + 1 in
  (* Monday of week 1 = January 4 - (weekday of Jan 4 - 1) *)
  jan4_days_since_2000 - (jan4_dow - 1)

let days_since_2000_to_date days =
  (* Approximate year *)
  let approx_year = 2000 + (days / 365) in
  let rec find_year y =
    let start_of_year =
      let years_diff = y - 2000 in
      let prev_year = y - 1 in
      let leap_years =
        (prev_year / 4) - (prev_year / 100) + (prev_year / 400)
        - ((1999 / 4) - (1999 / 100) + (1999 / 400))
      in
      (years_diff * 365) + leap_years
    in
    if start_of_year > days then find_year (y - 1) else (y, days - start_of_year)
  in
  let year, doy = find_year approx_year in
  let doy = doy + 1 in
  (* Convert to 1-based day of year *)
  let is_leap = year mod 4 = 0 && (year mod 100 <> 0 || year mod 400 = 0) in
  let days_in_month =
    [| 31; (if is_leap then 29 else 28); 31; 30; 31; 30; 31; 31; 30; 31; 30; 31 |]
  in
  let rec find_month m remaining =
    if remaining <= days_in_month.(m - 1) then (m, remaining)
    else find_month (m + 1) (remaining - days_in_month.(m - 1))
  in
  let month, day = find_month 1 doy in
  (year, month, day)

let start_ptime t =
  let monday_w1 = monday_of_week1 t.year in
  let monday = monday_w1 + ((t.week - 1) * 7) in
  let year, month, day = days_since_2000_to_date monday in
  match Ptime.of_date (year, month, day) with
  | Some pt -> pt
  | None -> Ptime.epoch

let end_ptime t =
  let monday_w1 = monday_of_week1 t.year in
  let sunday = monday_w1 + ((t.week - 1) * 7) + 6 in
  let year, month, day = days_since_2000_to_date sunday in
  match Ptime.of_date_time ((year, month, day), ((23, 59, 59), 0)) with
  | Some pt -> pt
  | None -> Ptime.epoch

let start_date t =
  let pt = start_ptime t in
  let (y, m, d), _ = Ptime.to_date_time pt in
  Printf.sprintf "%04d-%02d-%02d" y m d

let end_date t =
  let pt = end_ptime t in
  let (y, m, d), _ = Ptime.to_date_time pt in
  Printf.sprintf "%04d-%02d-%02d" y m d

let contains_ptime t time =
  let start = start_ptime t in
  let end_ = end_ptime t in
  Ptime.compare time start >= 0 && Ptime.compare time end_ <= 0

let parse_iso8601 s =
  (* Parse ISO 8601 timestamp like "2024-01-15T10:30:00Z" *)
  try
    let len = String.length s in
    if len < 10 then None
    else
      let year = int_of_string (String.sub s 0 4) in
      let month = int_of_string (String.sub s 5 2) in
      let day = int_of_string (String.sub s 8 2) in
      if len >= 19 then
        let hour = int_of_string (String.sub s 11 2) in
        let min = int_of_string (String.sub s 14 2) in
        let sec = int_of_string (String.sub s 17 2) in
        Ptime.of_date_time ((year, month, day), ((hour, min, sec), 0))
      else Ptime.of_date (year, month, day)
  with _ -> None

let contains_timestamp t timestamp =
  match parse_iso8601 timestamp with
  | Some time -> contains_ptime t time
  | None -> false

let prev t =
  if t.week > 1 then { year = t.year; week = t.week - 1 }
  else { year = t.year - 1; week = weeks_in_year (t.year - 1) }

let next t =
  let max_weeks = weeks_in_year t.year in
  if t.week < max_weeks then { year = t.year; week = t.week + 1 }
  else { year = t.year + 1; week = 1 }

let compare a b =
  match Int.compare a.year b.year with 0 -> Int.compare a.week b.week | c -> c

let equal a b = a.year = b.year && a.week = b.week

let range ~from ~to_ =
  let rec loop acc current =
    if compare current from < 0 then acc
    else loop (current :: acc) (prev current)
  in
  if compare from to_ > 0 then [] else loop [] to_

let to_string t = Printf.sprintf "%04d-W%02d" t.year t.week
let pp fmt t = Format.fprintf fmt "%s" (to_string t)
