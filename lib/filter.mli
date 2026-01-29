(*---------------------------------------------------------------------------
   Copyright (c) 2026 Anil Madhavapeddy <anil@recoil.org>. All rights reserved.
   SPDX-License-Identifier: ISC
  ---------------------------------------------------------------------------*)

(** Week-based filtering for GitHub data.

    This module provides functions to filter GitHub issues, PRs, and discussions
    based on whether they had activity during a specific ISO week. Activity
    includes creation, updates, and timeline events. *)

(** {1 Activity Checking} *)

val issue_active_in_week : week:Week.t -> Graphql_types.Issue_node.t -> bool
(** [issue_active_in_week ~week issue] returns [true] if the issue has any
    activity during the given week.

    Activity is detected if any of:
    - The issue was created during the week
    - The issue was updated during the week
    - Any timeline event occurred during the week *)

val pr_active_in_week : week:Week.t -> Graphql_types.Pr_node.t -> bool
(** [pr_active_in_week ~week pr] returns [true] if the PR has any
    activity during the given week.

    Activity is detected if any of:
    - The PR was created during the week
    - The PR was updated during the week
    - The PR was merged during the week
    - Any timeline event occurred during the week *)

val discussion_active_in_week :
  week:Week.t -> Graphql_types.Discussion_node.t -> bool
(** [discussion_active_in_week ~week discussion] returns [true] if the
    discussion was updated during the given week. *)

(** {1 Label Helpers} *)

val is_good_first_issue : Graphql_types.Issue_node.t -> bool
(** [is_good_first_issue issue] returns [true] if the issue has a label
    commonly used to mark issues suitable for newcomers.

    Recognized labels include:
    - "good first issue"
    - "good-first-issue"
    - "beginner"
    - "beginner-friendly"
    - "easy"
    - "help wanted" *)

val has_label : string -> Graphql_types.Issue_node.t -> bool
(** [has_label name issue] returns [true] if the issue has a label matching
    the given name (case-insensitive). *)

val has_label_pr : string -> Graphql_types.Pr_node.t -> bool
(** [has_label_pr name pr] returns [true] if the PR has a label matching
    the given name (case-insensitive). *)
