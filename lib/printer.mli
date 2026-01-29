(*---------------------------------------------------------------------------
   Copyright (c) 2026 Anil Madhavapeddy <anil@recoil.org>. All rights reserved.
   SPDX-License-Identifier: ISC
  ---------------------------------------------------------------------------*)

(** Pretty-printing for GitHub activity data.

    This module provides formatters for displaying activity data in
    human-readable formats. *)

(** {1 Basic Formatters} *)

val pp_metadata : Types.Metadata.t Fmt.t
(** Format metadata information. *)

val pp_issue : Types.Issue.t Fmt.t
(** Format an issue. *)

val pp_issue_short : Types.Issue.t Fmt.t
(** Format an issue in short form (one line). *)

val pp_pr : Types.Pr.t Fmt.t
(** Format a pull request. *)

val pp_pr_short : Types.Pr.t Fmt.t
(** Format a pull request in short form (one line). *)

val pp_discussion : Types.Discussion.t Fmt.t
(** Format a discussion. *)

val pp_discussion_short : Types.Discussion.t Fmt.t
(** Format a discussion in short form (one line). *)

val pp_asset : Types.Asset.t Fmt.t
(** Format a release asset. *)

val pp_release : Types.Release.t Fmt.t
(** Format a release. *)

val pp_release_short : Types.Release.t Fmt.t
(** Format a release in short form (one line). *)

(** {1 Summary Formatters} *)

val pp_week_summary : Types.Week_data.t Fmt.t
(** Format a summary of weekly activity. *)

val pp_week_data : Types.Week_data.t Fmt.t
(** Format complete weekly data. *)

(** {1 Statistics} *)

type stats = {
  total_issues : int;
  open_issues : int;
  closed_issues : int;
  total_prs : int;
  open_prs : int;
  merged_prs : int;
  closed_prs : int;
  draft_prs : int;
  total_discussions : int;
  answered_discussions : int;
  total_releases : int;
  total_users : int;
  total_additions : int;
  total_deletions : int;
  total_files_changed : int;
}
(** Statistics computed from weekly data. *)

val compute_stats : Types.Week_data.t -> stats
(** Compute statistics from weekly data. *)

val aggregate_stats : stats list -> stats
(** Aggregate multiple stats into one. *)

val pp_stats : stats Fmt.t
(** Format statistics. *)

val pp_stats_compact : stats Fmt.t
(** Format statistics in compact form. *)
