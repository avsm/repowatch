(*---------------------------------------------------------------------------
   Copyright (c) 2026 Anil Madhavapeddy <anil@recoil.org>. All rights reserved.
   SPDX-License-Identifier: ISC
  ---------------------------------------------------------------------------*)

(** Repository sync engine.

    This module provides the sync engine for fetching repository data from
    GitHub and transforming it into the ruminant format. It handles pagination,
    rate limiting, and week-based filtering. *)

(** {1 Progress Reporting} *)

type phase =
  [ `Issues_prs
  | `Discussions
  | `Releases
  | `Users
  ]
(** Sync phases. *)

type progress = {
  phase : phase;  (** Current sync phase. *)
  current : int;  (** Current page or item number. *)
  total : int option;  (** Total pages/items if known. *)
}
(** Progress information for sync callbacks. *)

(** {1 Sync Results} *)

type sync_result = {
  week_data : Types.Week_data.t;  (** The synced week data. *)
  issues_fetched : int;  (** Number of issues fetched. *)
  prs_fetched : int;  (** Number of PRs fetched. *)
  pages_fetched : int;  (** Total GraphQL pages fetched. *)
  rate_limit_remaining : int option;  (** Rate limit remaining after sync. *)
}
(** Result of a successful sync operation. *)

(** {1 Sync Operations} *)

val sync_week :
  client:Github.t ->
  owner:string ->
  repo:string ->
  week:Week.t ->
  ?on_progress:(progress -> unit) ->
  unit ->
  (sync_result, Github.error) result
(** [sync_week ~client ~owner ~repo ~week ()] fetches all repository
    activity for the given week.

    This function:
    - Queries GitHub GraphQL API for issues and PRs with pagination
    - Queries for discussions (single page)
    - Fetches releases via REST API
    - Filters all data to include only items active during the week
    - Extracts usernames from the data

    @param client GitHub API client
    @param owner Repository owner (user or organization)
    @param repo Repository name
    @param week ISO week to sync
    @param on_progress Optional callback for progress updates *)

val sync_range :
  client:Github.t ->
  owner:string ->
  repo:string ->
  from_week:Week.t ->
  to_week:Week.t ->
  ?on_progress:(progress -> unit) ->
  unit ->
  (sync_result list, Github.error) result
(** [sync_range ~client ~owner ~repo ~from_week ~to_week ()] syncs a
    range of weeks. Stops on the first error. *)

(** {1 Incremental Sync} *)

val merge_week_data : existing:Types.Week_data.t -> Types.Week_data.t -> Types.Week_data.t
(** [merge_week_data ~existing new_data] merges new data into existing data.

    Merging rules:
    - Issues/PRs/Discussions: newer entries (by ID) replace older ones
    - Releases: deduplicated by tag_name, newer replaces older
    - Users: union of both lists
    - Metadata: uses the new data's metadata (updated cached_at) *)

val sync_week_incremental :
  client:Github.t ->
  owner:string ->
  repo:string ->
  week:Week.t ->
  existing:Types.Week_data.t option ->
  ?on_progress:(progress -> unit) ->
  unit ->
  (sync_result, Github.error) result
(** [sync_week_incremental ~client ~owner ~repo ~week ~existing ()]
    fetches repository activity and merges with existing data if present.

    This is designed for daily cron jobs that incrementally update the
    current week's data. New items are added and existing items are
    updated with fresh data from GitHub. *)

(** {1 Configuration} *)

val max_pages : int
(** Maximum number of GraphQL pages to fetch (default: 20). *)

val early_exit_threshold : int
(** Number of pages without relevant activity before stopping early
    (default: 5). *)
