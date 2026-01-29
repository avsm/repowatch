(*---------------------------------------------------------------------------
   Copyright (c) 2026 Anil Madhavapeddy <anil@recoil.org>. All rights reserved.
   SPDX-License-Identifier: ISC
  ---------------------------------------------------------------------------*)

(** Transform GraphQL responses to repowatch types.

    This module provides functions to convert the raw GraphQL response types
    into the normalized [Types] representations used for storage and analysis. *)

(** {1 Issue Transformation} *)

val issue_of_node : Graphql_types.Issue_node.t -> Types.Issue.t
(** [issue_of_node node] converts a GraphQL issue node to [Types.Issue.t].

    Comments are formatted as "@author: body" strings. *)

(** {1 Pull Request Transformation} *)

val pr_of_node : Graphql_types.Pr_node.t -> Types.Pr.t
(** [pr_of_node node] converts a GraphQL PR node to [Types.Pr.t].

    The state is normalized to lowercase ("open", "closed", "merged"). *)

(** {1 Discussion Transformation} *)

val discussion_of_node : Graphql_types.Discussion_node.t -> Types.Discussion.t
(** [discussion_of_node node] converts a GraphQL discussion node to
    [Types.Discussion.t]. *)

(** {1 Release Transformation} *)

val release_of_json : Jsont.Json.t -> Types.Release.t option
(** [release_of_json json] attempts to decode a release from the GitHub REST
    API JSON format. Returns [None] if decoding fails. *)

(** {1 Comment Formatting} *)

val format_comment : author:string -> body:string -> string
(** [format_comment ~author ~body] formats a comment as "@author: body". *)

(** {1 Metadata Construction} *)

val make_metadata :
  owner:string ->
  repo:string ->
  week:Week.t ->
  cached_at:Ptime.t ->
  Types.Metadata.t
(** [make_metadata ~owner ~repo ~week ~cached_at] creates metadata for a
    weekly snapshot. *)

(** {1 Batch Transformation} *)

val issues_of_nodes :
  week:Week.t -> Graphql_types.Issue_node.t list -> Types.Issue.t list
(** [issues_of_nodes ~week nodes] filters and transforms issues that were
    active during the given week. *)

val prs_of_nodes :
  week:Week.t -> Graphql_types.Pr_node.t list -> Types.Pr.t list
(** [prs_of_nodes ~week nodes] filters and transforms PRs that were
    active during the given week. *)

val discussions_of_nodes :
  week:Week.t ->
  Graphql_types.Discussion_node.t list ->
  Types.Discussion.t list
(** [discussions_of_nodes ~week nodes] filters and transforms discussions
    that were updated during the given week. *)
