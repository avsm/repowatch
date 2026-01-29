(*---------------------------------------------------------------------------
   Copyright (c) 2026 Anil Madhavapeddy <anil@recoil.org>. All rights reserved.
   SPDX-License-Identifier: ISC
  ---------------------------------------------------------------------------*)

(** ISO week calculations and date filtering.

    This module provides utilities for working with ISO 8601 week dates,
    which are used to partition GitHub activity data into weekly buckets.

    An ISO week always starts on Monday and ends on Sunday. Week 1 is the
    week containing the first Thursday of the year (equivalently, the week
    containing January 4th). *)

type t
(** An ISO week represented as a year and week number (1-53). *)

(** {1 Constructors} *)

val of_date : year:int -> month:int -> day:int -> t
(** [of_date ~year ~month ~day] returns the ISO week containing the given
    Gregorian date. Month is 1-12, day is 1-31. *)

val of_ptime : Ptime.t -> t
(** [of_ptime t] returns the ISO week containing the given timestamp. *)

val current : clock:_ Eio.Time.clock -> t
(** [current ~clock] returns the current ISO week based on the system clock. *)

val of_year_week : year:int -> week:int -> t
(** [of_year_week ~year ~week] creates an ISO week from year and week number.
    Week number should be 1-53. Raises [Invalid_argument] if week is out of
    range for the given year. *)

(** {1 Accessors} *)

val year : t -> int
(** [year t] returns the ISO week-year. Note that this may differ from the
    Gregorian year for dates near year boundaries. *)

val week : t -> int
(** [week t] returns the ISO week number (1-53). *)

(** {1 Date Boundaries} *)

val start_date : t -> string
(** [start_date t] returns the Monday of the week in ISO 8601 format
    (YYYY-MM-DD). *)

val end_date : t -> string
(** [end_date t] returns the Sunday of the week in ISO 8601 format
    (YYYY-MM-DD). *)

val start_ptime : t -> Ptime.t
(** [start_ptime t] returns the Monday of the week at 00:00:00 UTC. *)

val end_ptime : t -> Ptime.t
(** [end_ptime t] returns the Sunday of the week at 23:59:59 UTC. *)

(** {1 Timestamp Filtering} *)

val contains_timestamp : t -> string -> bool
(** [contains_timestamp t timestamp] returns [true] if the ISO 8601 timestamp
    falls within this week. Accepts timestamps in the format used by GitHub
    API (e.g., "2024-01-15T10:30:00Z"). Returns [false] if the timestamp
    cannot be parsed. *)

val contains_ptime : t -> Ptime.t -> bool
(** [contains_ptime t time] returns [true] if [time] falls within this week. *)

(** {1 Navigation} *)

val prev : t -> t
(** [prev t] returns the previous week. *)

val next : t -> t
(** [next t] returns the next week. *)

val range : from:t -> to_:t -> t list
(** [range ~from ~to_] generates a list of weeks from [from] to [to_]
    (inclusive). Returns an empty list if [from] is after [to_]. *)

(** {1 Comparison} *)

val compare : t -> t -> int
(** [compare a b] compares two weeks. Returns a negative integer if [a] is
    before [b], zero if equal, and a positive integer if [a] is after [b]. *)

val equal : t -> t -> bool
(** [equal a b] returns [true] if [a] and [b] represent the same week. *)

(** {1 Formatting} *)

val to_string : t -> string
(** [to_string t] returns a string representation in ISO week format
    (e.g., "2024-W03"). *)

val pp : Format.formatter -> t -> unit
(** [pp fmt t] pretty-prints the week. *)
