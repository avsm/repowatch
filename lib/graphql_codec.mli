(*---------------------------------------------------------------------------
   Copyright (c) 2026 Anil Madhavapeddy <anil@recoil.org>. All rights reserved.
   SPDX-License-Identifier: ISC
  ---------------------------------------------------------------------------*)

(** Jsont codecs for GitHub GraphQL API responses.

    This module provides type-safe JSON codecs for decoding the responses
    from GitHub's GraphQL API for issues, pull requests, and discussions. *)

(** {1 Component Codecs} *)

val page_info : Graphql_types.Page_info.t Jsont.t
(** Codec for GraphQL pagination info. *)

val author : Graphql_types.Author.t Jsont.t
(** Codec for GitHub user/author. Handles null authors as "ghost". *)

val label : Graphql_types.Label.t Jsont.t
(** Codec for issue/PR labels. *)

val comment : Graphql_types.Comment.t Jsont.t
(** Codec for comments. *)

val timeline_item : Graphql_types.Timeline_item.t Jsont.t
(** Codec for timeline events. Uses __typename to determine event type. *)

(** {1 Issue/PR Codecs} *)

val issue_node : Graphql_types.Issue_node.t Jsont.t
(** Codec for GitHub issue nodes from GraphQL. *)

val pr_node : Graphql_types.Pr_node.t Jsont.t
(** Codec for GitHub PR nodes from GraphQL. *)

val issues_connection : Graphql_types.Issues_connection.t Jsont.t
(** Codec for paginated issues connection. *)

val prs_connection : Graphql_types.Prs_connection.t Jsont.t
(** Codec for paginated PRs connection. *)

(** {1 Discussion Codecs} *)

val discussion_node : Graphql_types.Discussion_node.t Jsont.t
(** Codec for GitHub discussion nodes from GraphQL. *)

(** {1 Response Codecs} *)

val repository_response : Graphql_types.Repository_response.t Jsont.t
(** Codec for the full issues/PRs query response. Expects the response to
    be wrapped in [\{"data": \{"repository": ...\}\}]. *)

val discussions_response : Graphql_types.Discussions_response.t Jsont.t
(** Codec for the discussions query response. Expects the response to
    be wrapped in [\{"data": \{"repository": ...\}\}]. *)

(** {1 Decoding Functions} *)

val decode_repository_response :
  string -> (Graphql_types.Repository_response.t, string) result
(** Decode a JSON string as an issues/PRs response. *)

val decode_discussions_response :
  string -> (Graphql_types.Discussions_response.t, string) result
(** Decode a JSON string as a discussions response. *)
