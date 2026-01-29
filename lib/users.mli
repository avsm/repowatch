(*---------------------------------------------------------------------------
   Copyright (c) 2026 Anil Madhavapeddy <anil@recoil.org>. All rights reserved.
   SPDX-License-Identifier: ISC
  ---------------------------------------------------------------------------*)

(** Extract and validate GitHub usernames.

    This module provides functions to extract GitHub usernames from
    weekly activity data and validate them against common patterns
    that shouldn't be treated as usernames. *)

(** {1 Username Extraction} *)

val extract_from_week_data : Types.Week_data.t -> string list
(** [extract_from_week_data data] extracts all unique usernames from
    the week data. This includes:
    - Issue and PR authors
    - Comment authors (extracted from "@user: comment" format)
    - Discussion authors
    - Release authors
    - Usernames mentioned in issue/PR bodies and comments *)

val extract_mentions : string -> string list
(** [extract_mentions text] extracts mentions (usernames prefixed with [\@])
    from text. Returns a list of unique usernames found. *)

(** {1 Validation} *)

val is_valid_username : string -> bool
(** [is_valid_username s] returns [true] if the string looks like a
    valid GitHub username and is not in the exclusion list.

    GitHub usernames:
    - Start with a letter
    - Contain only alphanumeric characters and hyphens
    - Are 1-39 characters long
    - Don't start or end with a hyphen
    - Don't contain consecutive hyphens *)

val excluded_words : string list
(** List of words that look like mentions but should be excluded.
    Includes common programming terms, OCaml-specific terms, and
    common English words. *)
