(*---------------------------------------------------------------------------
   Copyright (c) 2026 Anil Madhavapeddy <anil@recoil.org>. All rights reserved.
   SPDX-License-Identifier: ISC
  ---------------------------------------------------------------------------*)

(** GitHub API client with authentication and rate limiting.

    This module provides a client for GitHub's GraphQL and REST APIs with
    automatic rate limit handling and retry logic. *)

(** {1 Types} *)

type t
(** GitHub API client with authentication and rate limiting. *)

type error =
  | Rate_limited of { reset_at : float }
      (** Request was rate limited. [reset_at] is Unix timestamp when
          the rate limit resets. *)
  | Unauthorized
      (** Authentication failed (HTTP 401). *)
  | Forbidden
      (** Access forbidden (HTTP 403), not rate limiting. *)
  | Not_found
      (** Resource not found (HTTP 404). *)
  | Server_error of int
      (** GitHub server error (HTTP 5xx). *)
  | Network_error of string
      (** Network-level error. *)
  | Parse_error of string
      (** JSON parsing error. *)

val pp_error : Format.formatter -> error -> unit
(** Pretty-print an error. *)

(** {1 Client Creation} *)

val create :
  sw:Eio.Switch.t ->
  env:
    < clock : float Eio.Time.clock_ty Eio.Resource.t
    ; net : _ Eio.Net.t
    ; fs : Eio.Fs.dir_ty Eio.Path.t
    ; .. > ->
  token:string ->
  t
(** [create ~sw ~env ~token] creates a GitHub client with the given
    authentication token.

    @param sw Switch for resource management
    @param env Eio environment with clock, net, and fs capabilities
    @param token GitHub personal access token or OAuth token *)

val create_from_env :
  sw:Eio.Switch.t ->
  env:
    < clock : float Eio.Time.clock_ty Eio.Resource.t
    ; net : _ Eio.Net.t
    ; fs : Eio.Fs.dir_ty Eio.Path.t
    ; .. > ->
  (t, string) result
(** [create_from_env ~sw ~env] creates a client using the [GITHUB_TOKEN]
    environment variable. Returns [Error msg] if the variable is not set. *)

(** {1 GraphQL API} *)

val graphql :
  t ->
  query:string ->
  variables:Graphql.query_variables ->
  (string, error) result
(** [graphql t ~query ~variables] executes a GraphQL query against GitHub's
    API and returns the raw JSON response body.

    This function automatically:
    - Retries on server errors with exponential backoff
    - Handles rate limiting with appropriate delays
    - Updates internal rate limit tracking *)

(** {1 REST API} *)

val get_releases :
  t ->
  owner:string ->
  repo:string ->
  page:int ->
  (string, error) result
(** [get_releases t ~owner ~repo ~page] fetches releases using the REST API.
    Returns the raw JSON response body. Page numbering starts at 1. *)

val get_user : t -> username:string -> (string, error) result
(** [get_user t ~username] fetches a user profile using the REST API.
    Returns the raw JSON response body. *)

(** {1 Rate Limit Information} *)

val rate_limit_remaining : t -> int option
(** [rate_limit_remaining t] returns the current rate limit remaining,
    if known from previous responses. *)

val rate_limit_reset : t -> float option
(** [rate_limit_reset t] returns the Unix timestamp when the rate limit
    resets, if known from previous responses. *)
