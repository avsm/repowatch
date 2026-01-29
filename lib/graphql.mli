(*---------------------------------------------------------------------------
   Copyright (c) 2026 Anil Madhavapeddy <anil@recoil.org>. All rights reserved.
   SPDX-License-Identifier: ISC
  ---------------------------------------------------------------------------*)

(** GraphQL query construction for GitHub API.

    This module provides the GraphQL query strings and request body building
    functions for fetching repository data from GitHub's GraphQL API. *)

(** {1 Query Variables} *)

type query_variables = {
  owner : string;  (** Repository owner (user or organization). *)
  name : string;  (** Repository name. *)
  issues_after : string option;  (** Cursor for issues pagination. *)
  prs_after : string option;  (** Cursor for PRs pagination. *)
}
(** Variables for the issues/PRs GraphQL query. *)

(** {1 Query Strings} *)

val issues_prs_query : string
(** The GraphQL query string for fetching issues and pull requests.

    This query fetches both issues and PRs in a single request with:
    - Cursor-based pagination (first 25 items per page)
    - Ordering by UPDATED_AT descending
    - Author information (handles deleted users)
    - Labels (first 20)
    - Recent comments (first 10)
    - Timeline events for activity tracking *)

val discussions_query : string
(** The GraphQL query string for fetching discussions.

    This is a simpler query that fetches the first 100 discussions
    ordered by UPDATED_AT descending, without pagination. *)

(** {1 Request Building} *)

val build_request_body : query:string -> variables:query_variables -> string
(** [build_request_body ~query ~variables] builds the JSON request body
    for the GitHub GraphQL endpoint.

    Returns a JSON string of the form:
    [\{"query": "...", "variables": \{...\}\}] *)

val variables_to_json : query_variables -> (string * Jsont.Json.t) list
(** [variables_to_json vars] converts query variables to a JSON-compatible
    association list for use with other GraphQL clients. *)
