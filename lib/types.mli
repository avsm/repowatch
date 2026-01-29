(*---------------------------------------------------------------------------
   Copyright (c) 2026 Anil Madhavapeddy <anil@recoil.org>. All rights reserved.
   SPDX-License-Identifier: ISC
  ---------------------------------------------------------------------------*)

(** Type definitions for GitHub repository activity data.

    These types correspond to the JSON schema used by the ruminant data format
    for weekly repository activity snapshots. *)

(** {1 Metadata} *)

module Metadata : sig
  type t
  (** Metadata about a weekly activity snapshot. *)

  val make :
    repo:string ->
    year:int ->
    week:int ->
    week_start:string ->
    week_end:string ->
    cached_at:string ->
    t
  (** Create metadata for a weekly snapshot.

      @param repo Repository in "owner/repo" format
      @param year The year
      @param week ISO week number (1-53)
      @param week_start Start date in ISO 8601 format
      @param week_end End date in ISO 8601 format
      @param cached_at Timestamp when data was cached *)

  val repo : t -> string
  (** Repository identifier in "owner/repo" format. *)

  val year : t -> int
  (** The year this snapshot covers. *)

  val week : t -> int
  (** ISO week number (1-53). *)

  val week_start : t -> string
  (** Start date of the week in ISO 8601 format. *)

  val week_end : t -> string
  (** End date of the week in ISO 8601 format. *)

  val cached_at : t -> string
  (** Timestamp when the data was cached. *)
end

(** {1 Issues} *)

module Issue : sig
  type t
  (** A GitHub issue. *)

  val make :
    id:int ->
    title:string ->
    url:string ->
    user:string ->
    created_at:string ->
    updated_at:string ->
    closed_at:string option ->
    body:string ->
    labels:string list ->
    state:string ->
    comments:string list ->
    t
  (** Create an issue record. *)

  val id : t -> int
  (** Issue number. *)

  val title : t -> string
  (** Issue title. *)

  val url : t -> string
  (** URL to the issue on GitHub. *)

  val user : t -> string
  (** Username who created the issue. *)

  val created_at : t -> string
  (** Creation timestamp in ISO 8601 format. *)

  val updated_at : t -> string
  (** Last update timestamp. *)

  val closed_at : t -> string option
  (** Closure timestamp if closed. *)

  val body : t -> string
  (** Issue body text. *)

  val labels : t -> string list
  (** Labels applied to the issue. *)

  val state : t -> string
  (** Issue state ("open" or "closed"). *)

  val comments : t -> string list
  (** List of comment texts. *)
end

(** {1 Pull Requests} *)

module Pr : sig
  type t
  (** A GitHub pull request. *)

  val make :
    id:int ->
    title:string ->
    url:string ->
    user:string ->
    created_at:string ->
    updated_at:string ->
    closed_at:string option ->
    merged_at:string option ->
    body:string ->
    labels:string list ->
    state:string ->
    comments:string list ->
    additions:int ->
    deletions:int ->
    changed_files:int ->
    mergeable:string ->
    draft:bool ->
    t
  (** Create a pull request record. *)

  val id : t -> int
  (** PR number. *)

  val title : t -> string
  (** PR title. *)

  val url : t -> string
  (** URL to the PR on GitHub. *)

  val user : t -> string
  (** Username who created the PR. *)

  val created_at : t -> string
  (** Creation timestamp. *)

  val updated_at : t -> string
  (** Last update timestamp. *)

  val closed_at : t -> string option
  (** Closure timestamp if closed. *)

  val merged_at : t -> string option
  (** Merge timestamp if merged. *)

  val body : t -> string
  (** PR body text. *)

  val labels : t -> string list
  (** Labels applied to the PR. *)

  val state : t -> string
  (** PR state ("open", "closed", or "merged"). *)

  val comments : t -> string list
  (** List of comment texts. *)

  val additions : t -> int
  (** Number of lines added. *)

  val deletions : t -> int
  (** Number of lines deleted. *)

  val changed_files : t -> int
  (** Number of files changed. *)

  val mergeable : t -> string
  (** Merge status ("MERGEABLE", "CONFLICTING", etc.). *)

  val draft : t -> bool
  (** Whether this is a draft PR. *)
end

(** {1 Discussions} *)

module Discussion : sig
  type t
  (** A GitHub discussion. *)

  val make :
    id:int ->
    title:string ->
    url:string ->
    user:string ->
    updated_at:string ->
    body:string ->
    category:string ->
    comments:int ->
    answered:bool ->
    t
  (** Create a discussion record. *)

  val id : t -> int
  (** Discussion ID. *)

  val title : t -> string
  (** Discussion title. *)

  val url : t -> string
  (** URL to the discussion on GitHub. *)

  val user : t -> string
  (** Username who created the discussion. *)

  val updated_at : t -> string
  (** Last update timestamp. *)

  val body : t -> string
  (** Discussion body text. *)

  val category : t -> string
  (** Discussion category. *)

  val comments : t -> int
  (** Number of comments. *)

  val answered : t -> bool
  (** Whether the discussion has been marked answered. *)
end

(** {1 Release Assets} *)

module Asset : sig
  type t
  (** A release asset (downloadable file). *)

  val make : name:string -> download_count:int -> size:int -> t
  (** Create an asset record. *)

  val name : t -> string
  (** Asset filename. *)

  val download_count : t -> int
  (** Number of downloads. *)

  val size : t -> int
  (** Asset size in bytes. *)
end

(** {1 Releases} *)

module Release : sig
  type t
  (** A GitHub release. *)

  val make :
    tag_name:string ->
    name:string ->
    published_at:string ->
    author:string ->
    html_url:string ->
    body:string ->
    prerelease:bool ->
    draft:bool ->
    assets:Asset.t list ->
    t
  (** Create a release record. *)

  val tag_name : t -> string
  (** Git tag name for the release. *)

  val name : t -> string
  (** Release title. *)

  val published_at : t -> string
  (** Publication timestamp. *)

  val author : t -> string
  (** Username who created the release. *)

  val html_url : t -> string
  (** URL to the release on GitHub. *)

  val body : t -> string
  (** Release notes body text. *)

  val prerelease : t -> bool
  (** Whether this is a prerelease. *)

  val draft : t -> bool
  (** Whether this is a draft release. *)

  val assets : t -> Asset.t list
  (** Downloadable assets attached to the release. *)
end

(** {1 Weekly Data} *)

module Week_data : sig
  type t
  (** Complete weekly activity snapshot for a repository. *)

  val make :
    metadata:Metadata.t ->
    issues:Issue.t list ->
    prs:Pr.t list ->
    good_first_issues:Issue.t list ->
    discussions:Discussion.t list ->
    releases:Release.t list ->
    users:string list ->
    t
  (** Create a weekly data snapshot. *)

  val metadata : t -> Metadata.t
  (** Snapshot metadata. *)

  val issues : t -> Issue.t list
  (** Issues with activity during the week. *)

  val prs : t -> Pr.t list
  (** Pull requests with activity during the week. *)

  val good_first_issues : t -> Issue.t list
  (** Issues labeled "good first issue". *)

  val discussions : t -> Discussion.t list
  (** Discussions with activity during the week. *)

  val releases : t -> Release.t list
  (** Releases published during the week. *)

  val users : t -> string list
  (** Usernames who were active during the week. *)
end
