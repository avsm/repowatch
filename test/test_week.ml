(*---------------------------------------------------------------------------
   Copyright (c) 2026 Anil Madhavapeddy <anil@recoil.org>. All rights reserved.
   SPDX-License-Identifier: ISC
  ---------------------------------------------------------------------------*)

(* Tests for Week module - ISO week calculations *)

let check_equal name expected actual =
  if expected <> actual then begin
    Printf.printf "FAIL %s: expected %s, got %s\n" name expected actual;
    exit 1
  end
  else Printf.printf "PASS %s\n" name

let check_bool name expected actual =
  if expected <> actual then begin
    Printf.printf "FAIL %s: expected %b, got %b\n" name expected actual;
    exit 1
  end
  else Printf.printf "PASS %s\n" name

let check_int name expected actual =
  if expected <> actual then begin
    Printf.printf "FAIL %s: expected %d, got %d\n" name expected actual;
    exit 1
  end
  else Printf.printf "PASS %s\n" name

let test_of_date () =
  (* Test well-known ISO week dates *)

  (* January 1, 2024 is a Monday - it's in week 1 of 2024 *)
  let w = Repowatch.Week.of_date ~year:2024 ~month:1 ~day:1 in
  check_int "2024-01-01 year" 2024 (Repowatch.Week.year w);
  check_int "2024-01-01 week" 1 (Repowatch.Week.week w);

  (* December 31, 2023 is a Sunday - last day of week 52 of 2023 *)
  let w = Repowatch.Week.of_date ~year:2023 ~month:12 ~day:31 in
  check_int "2023-12-31 year" 2023 (Repowatch.Week.year w);
  check_int "2023-12-31 week" 52 (Repowatch.Week.week w);

  (* January 1, 2023 is a Sunday - it's still in week 52 of 2022 *)
  let w = Repowatch.Week.of_date ~year:2023 ~month:1 ~day:1 in
  check_int "2023-01-01 year" 2022 (Repowatch.Week.year w);
  check_int "2023-01-01 week" 52 (Repowatch.Week.week w);

  (* January 2, 2023 is a Monday - it's week 1 of 2023 *)
  let w = Repowatch.Week.of_date ~year:2023 ~month:1 ~day:2 in
  check_int "2023-01-02 year" 2023 (Repowatch.Week.year w);
  check_int "2023-01-02 week" 1 (Repowatch.Week.week w);

  (* December 28, 2020 is a Monday in week 53 of 2020 (leap year) *)
  let w = Repowatch.Week.of_date ~year:2020 ~month:12 ~day:28 in
  check_int "2020-12-28 year" 2020 (Repowatch.Week.year w);
  check_int "2020-12-28 week" 53 (Repowatch.Week.week w);

  Printf.printf "All of_date tests passed\n"

let test_of_year_week () =
  let w = Repowatch.Week.of_year_week ~year:2024 ~week:3 in
  check_int "2024-W03 year" 2024 (Repowatch.Week.year w);
  check_int "2024-W03 week" 3 (Repowatch.Week.week w);
  check_equal "2024-W03 string" "2024-W03" (Repowatch.Week.to_string w);

  (* Test that invalid weeks are rejected *)
  (try
     let _ = Repowatch.Week.of_year_week ~year:2024 ~week:0 in
     Printf.printf "FAIL of_year_week invalid week 0: should have raised\n";
     exit 1
   with Invalid_argument _ -> Printf.printf "PASS of_year_week invalid week 0\n");

  (try
     let _ = Repowatch.Week.of_year_week ~year:2024 ~week:53 in
     Printf.printf
       "FAIL of_year_week invalid week 53 for 2024: should have raised\n";
     exit 1
   with Invalid_argument _ ->
     Printf.printf "PASS of_year_week invalid week 53 for 2024\n");

  (* 2020 has 53 weeks, so this should work *)
  let w = Repowatch.Week.of_year_week ~year:2020 ~week:53 in
  check_int "2020-W53 week" 53 (Repowatch.Week.week w);

  Printf.printf "All of_year_week tests passed\n"

let test_start_end_date () =
  (* Week 3 of 2024: Monday Jan 15 to Sunday Jan 21 *)
  let w = Repowatch.Week.of_year_week ~year:2024 ~week:3 in
  check_equal "2024-W03 start" "2024-01-15" (Repowatch.Week.start_date w);
  check_equal "2024-W03 end" "2024-01-21" (Repowatch.Week.end_date w);

  (* Week 1 of 2024: Monday Jan 1 to Sunday Jan 7 *)
  let w = Repowatch.Week.of_year_week ~year:2024 ~week:1 in
  check_equal "2024-W01 start" "2024-01-01" (Repowatch.Week.start_date w);
  check_equal "2024-W01 end" "2024-01-07" (Repowatch.Week.end_date w);

  (* Week 1 of 2023: Monday Jan 2 to Sunday Jan 8 *)
  let w = Repowatch.Week.of_year_week ~year:2023 ~week:1 in
  check_equal "2023-W01 start" "2023-01-02" (Repowatch.Week.start_date w);
  check_equal "2023-W01 end" "2023-01-08" (Repowatch.Week.end_date w);

  Printf.printf "All start_end_date tests passed\n"

let test_contains_timestamp () =
  let w = Repowatch.Week.of_year_week ~year:2024 ~week:3 in

  (* Monday at midnight should be included *)
  check_bool "contains monday start" true
    (Repowatch.Week.contains_timestamp w "2024-01-15T00:00:00Z");

  (* Sunday at 23:59:59 should be included *)
  check_bool "contains sunday end" true
    (Repowatch.Week.contains_timestamp w "2024-01-21T23:59:59Z");

  (* Middle of the week *)
  check_bool "contains wednesday" true
    (Repowatch.Week.contains_timestamp w "2024-01-17T14:30:00Z");

  (* Saturday before should not be included *)
  check_bool "excludes saturday before" false
    (Repowatch.Week.contains_timestamp w "2024-01-14T23:59:59Z");

  (* Monday after should not be included *)
  check_bool "excludes monday after" false
    (Repowatch.Week.contains_timestamp w "2024-01-22T00:00:00Z");

  (* Invalid timestamp should return false *)
  check_bool "invalid timestamp" false
    (Repowatch.Week.contains_timestamp w "not-a-timestamp");

  Printf.printf "All contains_timestamp tests passed\n"

let test_prev_next () =
  let w = Repowatch.Week.of_year_week ~year:2024 ~week:3 in

  let prev = Repowatch.Week.prev w in
  check_int "prev year" 2024 (Repowatch.Week.year prev);
  check_int "prev week" 2 (Repowatch.Week.week prev);

  let next = Repowatch.Week.next w in
  check_int "next year" 2024 (Repowatch.Week.year next);
  check_int "next week" 4 (Repowatch.Week.week next);

  (* Test year boundary *)
  let w1 = Repowatch.Week.of_year_week ~year:2024 ~week:1 in
  let prev_year = Repowatch.Week.prev w1 in
  check_int "prev crosses year - year" 2023 (Repowatch.Week.year prev_year);
  check_int "prev crosses year - week" 52 (Repowatch.Week.week prev_year);

  let w52 = Repowatch.Week.of_year_week ~year:2023 ~week:52 in
  let next_year = Repowatch.Week.next w52 in
  check_int "next crosses year - year" 2024 (Repowatch.Week.year next_year);
  check_int "next crosses year - week" 1 (Repowatch.Week.week next_year);

  Printf.printf "All prev_next tests passed\n"

let test_range () =
  let from = Repowatch.Week.of_year_week ~year:2024 ~week:2 in
  let to_ = Repowatch.Week.of_year_week ~year:2024 ~week:5 in
  let range = Repowatch.Week.range ~from ~to_ in
  check_int "range length" 4 (List.length range);
  check_equal "range[0]" "2024-W02"
    (Repowatch.Week.to_string (List.nth range 0));
  check_equal "range[3]" "2024-W05"
    (Repowatch.Week.to_string (List.nth range 3));

  (* Empty range when from > to *)
  let empty_range = Repowatch.Week.range ~from:to_ ~to_:from in
  check_int "empty range" 0 (List.length empty_range);

  (* Single week range *)
  let single = Repowatch.Week.range ~from ~to_:from in
  check_int "single week range" 1 (List.length single);

  Printf.printf "All range tests passed\n"

let test_compare () =
  let w1 = Repowatch.Week.of_year_week ~year:2024 ~week:3 in
  let w2 = Repowatch.Week.of_year_week ~year:2024 ~week:5 in
  let w3 = Repowatch.Week.of_year_week ~year:2023 ~week:52 in

  check_bool "w1 < w2" true (Repowatch.Week.compare w1 w2 < 0);
  check_bool "w2 > w1" true (Repowatch.Week.compare w2 w1 > 0);
  check_bool "w1 = w1" true (Repowatch.Week.compare w1 w1 = 0);
  check_bool "w3 < w1" true (Repowatch.Week.compare w3 w1 < 0);
  check_bool "w1 equal w1" true (Repowatch.Week.equal w1 w1);
  check_bool "w1 not equal w2" false (Repowatch.Week.equal w1 w2);

  Printf.printf "All compare tests passed\n"

let () =
  Printf.printf "Running Week module tests...\n\n";
  test_of_date ();
  test_of_year_week ();
  test_start_end_date ();
  test_contains_timestamp ();
  test_prev_next ();
  test_range ();
  test_compare ();
  Printf.printf "\nAll Week module tests passed!\n"
