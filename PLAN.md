# Repowatch GitHub Sync Implementation Plan

This document outlines the implementation plan for adding GitHub GraphQL query support to repowatch, enabling it to fetch repository activity data and store it in the same format as ruminant's `data/gh/` directory structure.

## Overview

The goal is to implement a `repowatch sync` command that:
1. Queries GitHub's GraphQL API for repository activity (issues, PRs, discussions)
2. Queries GitHub's REST API for releases
3. Filters data by ISO week
4. Saves results in the ruminant JSON format

## Reference Implementation Analysis

Based on analysis of the Python ruminant codebase, the key implementation patterns are:

### GraphQL Queries

**Issues and PRs Query** - Fetches both in a single query with cursor-based pagination:
```graphql
query($owner: String!, $name: String!, $issuesAfter: String, $prsAfter: String) {
  repository(owner: $owner, name: $name) {
    issues(first: 25, after: $issuesAfter, orderBy: {field: UPDATED_AT, direction: DESC}) {
      pageInfo { hasNextPage, endCursor }
      nodes {
        number, title, url, createdAt, updatedAt, closedAt, bodyText, state
        author { login }
        labels(first: 20) { nodes { name } }
        comments(first: 10, orderBy: {field: UPDATED_AT, direction: DESC}) {
          totalCount
          nodes { author { login }, bodyText, createdAt, updatedAt }
        }
        timelineItems(first: 100, itemTypes: [ISSUE_COMMENT, LABELED_EVENT, UNLABELED_EVENT, CLOSED_EVENT, REOPENED_EVENT]) {
          nodes {
            __typename
            ... on IssueComment { createdAt }
            ... on LabeledEvent { createdAt }
            ... on UnlabeledEvent { createdAt }
            ... on ClosedEvent { createdAt }
            ... on ReopenedEvent { createdAt }
          }
        }
      }
    }
    pullRequests(first: 25, after: $prsAfter, orderBy: {field: UPDATED_AT, direction: DESC}) {
      pageInfo { hasNextPage, endCursor }
      nodes {
        number, title, url, createdAt, updatedAt, closedAt, mergedAt, bodyText, state
        additions, deletions, changedFiles, mergeable, isDraft
        author { login }
        labels(first: 20) { nodes { name } }
        comments(first: 10, orderBy: {field: UPDATED_AT, direction: DESC}) {
          totalCount
          nodes { author { login }, bodyText, createdAt, updatedAt }
        }
        timelineItems(first: 100, itemTypes: [PULL_REQUEST_COMMIT, PULL_REQUEST_REVIEW, ISSUE_COMMENT, CLOSED_EVENT, REOPENED_EVENT, MERGED_EVENT]) {
          nodes {
            __typename
            ... on PullRequestCommit { commit { committedDate } }
            ... on PullRequestReview { createdAt }
            ... on IssueComment { createdAt }
            ... on ClosedEvent { createdAt }
            ... on ReopenedEvent { createdAt }
            ... on MergedEvent { createdAt }
          }
        }
      }
    }
  }
}
```

**Discussions Query** - Single-page fetch (no pagination):
```graphql
query($owner: String!, $name: String!) {
  repository(owner: $owner, name: $name) {
    discussions(first: 100, orderBy: {field: UPDATED_AT, direction: DESC}) {
      nodes {
        number, title, url, updatedAt, bodyText
        author { login }
        category { name }
        comments { totalCount }
        answerChosenAt
      }
    }
  }
}
```

### Pagination Strategy

- Cursor-based pagination with `first: 25` items per page
- Independent cursors for issues (`issuesAfter`) and PRs (`prsAfter`)
- Safety limits: max 20 pages, early termination if no activity in 5 pages
- Cursor change detection to prevent infinite loops

### Authentication

- Bearer token in `Authorization` header
- Token sources (priority order):
  1. Config file (`.ruminant-keys.toml` or our `config.toml`)
  2. `GITHUB_TOKEN` environment variable

### Rate Limiting

- Monitor `X-RateLimit-Remaining` and `X-RateLimit-Reset` headers
- Exponential backoff: 1s, 2s, 4s delays on retryable errors
- Max 3 retry attempts
- HTTP 502/503/504 are retryable; HTTP 403 is not

### Week Filtering

Items included if ANY of:
- Created during target week
- Updated during target week
- Timeline events during target week

---

## Implementation Plan

### Phase 1: Core Types and GraphQL Module

#### 1.1 GraphQL Types (`lib/graphql_types.mli`)

```ocaml
(** GraphQL response types for GitHub API *)

module PageInfo : sig
  type t
  val has_next_page : t -> bool
  val end_cursor : t -> string option
end

module Author : sig
  type t
  val login : t -> string  (* "ghost" if null *)
end

module Label : sig
  type t
  val name : t -> string
end

module Comment : sig
  type t
  val author : t -> Author.t
  val body_text : t -> string
  val created_at : t -> string
  val updated_at : t -> string
end

module TimelineItem : sig
  type t =
    | Issue_comment of { created_at : string }
    | Labeled_event of { created_at : string }
    | Unlabeled_event of { created_at : string }
    | Closed_event of { created_at : string }
    | Reopened_event of { created_at : string }
    | Pr_commit of { committed_date : string }
    | Pr_review of { created_at : string }
    | Merged_event of { created_at : string }
    | Unknown
end

module Issue_node : sig
  type t
  val number : t -> int
  val title : t -> string
  val url : t -> string
  val created_at : t -> string
  val updated_at : t -> string
  val closed_at : t -> string option
  val body_text : t -> string
  val state : t -> string
  val author : t -> Author.t
  val labels : t -> Label.t list
  val comments : t -> Comment.t list
  val timeline_items : t -> TimelineItem.t list
end

module Pr_node : sig
  type t
  (* Issue fields plus: *)
  val merged_at : t -> string option
  val additions : t -> int
  val deletions : t -> int
  val changed_files : t -> int
  val mergeable : t -> string
  val is_draft : t -> bool
  (* ... other accessors ... *)
end

module Issues_connection : sig
  type t
  val page_info : t -> PageInfo.t
  val nodes : t -> Issue_node.t list
end

module Prs_connection : sig
  type t
  val page_info : t -> PageInfo.t
  val nodes : t -> Pr_node.t list
end

module Discussion_node : sig
  type t
  val number : t -> int
  val title : t -> string
  val url : t -> string
  val updated_at : t -> string
  val body_text : t -> string
  val author : t -> Author.t
  val category : t -> string
  val comments_count : t -> int
  val answered : t -> bool
end

module Repository_response : sig
  type t
  val issues : t -> Issues_connection.t
  val pull_requests : t -> Prs_connection.t
end

module Discussions_response : sig
  type t
  val discussions : t -> Discussion_node.t list
end
```

#### 1.2 GraphQL Codecs (`lib/graphql_codec.ml`)

Jsont codecs for decoding GraphQL responses:

```ocaml
(* Example structure *)
let page_info_jsont = ...
let author_jsont = ...
let label_jsont = ...
let comment_jsont = ...
let timeline_item_jsont = ...
let issue_node_jsont = ...
let pr_node_jsont = ...
let issues_connection_jsont = ...
let prs_connection_jsont = ...
let repository_response_jsont = ...
let discussion_node_jsont = ...
let discussions_response_jsont = ...
```

#### 1.3 GraphQL Query Builder (`lib/graphql.mli`)

```ocaml
(** GraphQL query construction and execution *)

type query_variables = {
  owner : string;
  name : string;
  issues_after : string option;
  prs_after : string option;
}

val issues_prs_query : string
(** The GraphQL query string for fetching issues and PRs *)

val discussions_query : string
(** The GraphQL query string for fetching discussions *)

val build_request_body : query:string -> variables:query_variables -> string
(** Build JSON request body for GraphQL endpoint *)
```

### Phase 2: GitHub Client Module

#### 2.1 Client Types (`lib/github.mli`)

```ocaml
(** GitHub API client *)

type t
(** GitHub API client with authentication and rate limiting *)

type error =
  | Rate_limited of { reset_at : float }
  | Unauthorized
  | Forbidden
  | Not_found
  | Server_error of int
  | Network_error of string
  | Parse_error of string

val create :
  sw:Eio.Switch.t ->
  env:< clock: _ Eio.Time.clock; net: _ Eio.Net.t; .. > ->
  token:string ->
  t
(** Create a GitHub client with authentication *)

val create_from_env :
  sw:Eio.Switch.t ->
  env:< clock: _ Eio.Time.clock; net: _ Eio.Net.t; .. > ->
  (t, string) result
(** Create client using GITHUB_TOKEN environment variable *)

(** {1 GraphQL API} *)

val graphql :
  t ->
  query:string ->
  variables:(string * Jsont.Json.t) list ->
  (Jsont.Json.t, error) result
(** Execute a GraphQL query *)

(** {1 REST API} *)

val get_releases :
  t ->
  owner:string ->
  repo:string ->
  page:int ->
  (Jsont.Json.t, error) result
(** Fetch releases using REST API *)

val get_user :
  t ->
  username:string ->
  (Jsont.Json.t, error) result
(** Fetch user profile *)

(** {1 Rate Limit Info} *)

val rate_limit_remaining : t -> int option
(** Current rate limit remaining (if known) *)

val rate_limit_reset : t -> float option
(** Rate limit reset time as Unix timestamp (if known) *)
```

#### 2.2 Client Implementation (`lib/github.ml`)

Key implementation details:

```ocaml
(* Rate limit tracking *)
type rate_limit = {
  mutable remaining : int option;
  mutable reset_at : float option;
}

(* Retry logic with exponential backoff *)
let with_retry ~max_attempts ~clock f =
  let rec loop attempt =
    match f () with
    | Ok _ as result -> result
    | Error (Server_error code) when code >= 500 && attempt < max_attempts ->
        let delay = Float.pow 2.0 (Float.of_int attempt) in
        Eio.Time.sleep clock delay;
        loop (attempt + 1)
    | Error _ as err -> err
  in
  loop 0

(* GraphQL endpoint *)
let graphql_endpoint = "https://api.github.com/graphql"

(* REST API base *)
let rest_base = "https://api.github.com"

(* Execute GraphQL query *)
let graphql t ~query ~variables =
  let body = Graphql.build_request_body ~query ~variables in
  with_retry ~max_attempts:3 ~clock:t.clock (fun () ->
    let resp = Requests.post t.session graphql_endpoint
      ~headers:(Requests.Headers.empty
        |> Requests.Headers.add "Content-Type" "application/json")
      ~body:(Requests.Body.string body) in
    update_rate_limits t resp;
    match Requests.Response.status_code resp with
    | 200 -> parse_graphql_response resp
    | 401 -> Error Unauthorized
    | 403 -> check_rate_limit_or_forbidden t resp
    | 404 -> Error Not_found
    | code when code >= 500 -> Error (Server_error code)
    | code -> Error (Server_error code))
```

### Phase 3: Week-Based Filtering

#### 3.1 Week Utilities (`lib/week.mli`)

```ocaml
(** ISO week calculations and date filtering *)

type t
(** An ISO week (year, week number) *)

val of_date : year:int -> month:int -> day:int -> t
(** Get the ISO week containing the given date *)

val current : clock:_ Eio.Time.clock -> t
(** Get the current ISO week *)

val of_year_week : year:int -> week:int -> t
(** Create from year and week number (1-53) *)

val year : t -> int
val week : t -> int

val start_date : t -> string
(** Monday of the week in ISO 8601 format (YYYY-MM-DD) *)

val end_date : t -> string
(** Sunday of the week in ISO 8601 format (YYYY-MM-DD) *)

val contains_timestamp : t -> string -> bool
(** Check if an ISO 8601 timestamp falls within this week *)

val prev : t -> t
(** Previous week *)

val next : t -> t
(** Next week *)

val range : from:t -> to_:t -> t list
(** Generate list of weeks in range (inclusive) *)
```

#### 3.2 Activity Filtering (`lib/filter.mli`)

```ocaml
(** Filter GitHub data by week *)

val issue_active_in_week :
  week:Week.t ->
  Graphql_types.Issue_node.t ->
  bool
(** Check if issue has activity in the given week *)

val pr_active_in_week :
  week:Week.t ->
  Graphql_types.Pr_node.t ->
  bool
(** Check if PR has activity in the given week *)

val discussion_active_in_week :
  week:Week.t ->
  Graphql_types.Discussion_node.t ->
  bool
(** Check if discussion has activity in the given week *)

val is_good_first_issue :
  Graphql_types.Issue_node.t ->
  bool
(** Check if issue has good-first-issue labels *)
```

### Phase 4: Data Transformation

#### 4.1 Transform Module (`lib/transform.mli`)

```ocaml
(** Transform GraphQL responses to repowatch types *)

val issue_of_node : Graphql_types.Issue_node.t -> Types.Issue.t
(** Convert GraphQL issue node to Issue.t *)

val pr_of_node : Graphql_types.Pr_node.t -> Types.Pr.t
(** Convert GraphQL PR node to Pr.t *)

val discussion_of_node : Graphql_types.Discussion_node.t -> Types.Discussion.t
(** Convert GraphQL discussion node to Discussion.t *)

val release_of_json : Jsont.Json.t -> Types.Release.t option
(** Convert REST API release JSON to Release.t *)

val format_comment : author:string -> body:string -> string
(** Format comment as "@author: body" *)
```

### Phase 5: Sync Engine

#### 5.1 Sync Types (`lib/sync.mli`)

```ocaml
(** Repository sync engine *)

type progress = {
  phase : [ `Issues | `Prs | `Discussions | `Releases | `Users ];
  current : int;
  total : int option;
}

type sync_result = {
  week_data : Types.Week_data.t;
  issues_fetched : int;
  prs_fetched : int;
  pages_fetched : int;
  rate_limit_remaining : int option;
}

val sync_week :
  client:Github.t ->
  owner:string ->
  repo:string ->
  week:Week.t ->
  ?on_progress:(progress -> unit) ->
  unit ->
  (sync_result, Github.error) result
(** Sync a single week of repository data *)

val sync_range :
  client:Github.t ->
  owner:string ->
  repo:string ->
  from_week:Week.t ->
  to_week:Week.t ->
  ?on_progress:(progress -> unit) ->
  unit ->
  (sync_result list, Github.error) result
(** Sync a range of weeks *)
```

#### 5.2 Sync Implementation (`lib/sync.ml`)

Key implementation patterns:

```ocaml
(* Pagination state *)
type pagination_state = {
  mutable issues_cursor : string option;
  mutable prs_cursor : string option;
  mutable issues_done : bool;
  mutable prs_done : bool;
  mutable pages_without_activity : int;
}

(* Sync issues and PRs with pagination *)
let sync_issues_prs ~client ~owner ~repo ~week =
  let state = {
    issues_cursor = None;
    prs_cursor = None;
    issues_done = false;
    prs_done = false;
    pages_without_activity = 0;
  } in
  let issues = ref [] in
  let prs = ref [] in
  let max_pages = 20 in
  let early_exit_threshold = 5 in

  let rec loop page_count =
    if page_count >= max_pages then Ok ()
    else if state.issues_done && state.prs_done then Ok ()
    else if state.pages_without_activity >= early_exit_threshold then Ok ()
    else begin
      let variables = Graphql.{
        owner;
        name = repo;
        issues_after = state.issues_cursor;
        prs_after = state.prs_cursor;
      } in
      match Github.graphql client
              ~query:Graphql.issues_prs_query
              ~variables:(Graphql.variables_to_json variables) with
      | Error e -> Error e
      | Ok response ->
          let repo_data = Graphql_codec.decode_repository_response response in
          (* Process issues *)
          let new_issues = process_issues ~week repo_data.issues in
          (* Process PRs *)
          let new_prs = process_prs ~week repo_data.pull_requests in
          (* Update pagination state *)
          update_pagination_state state repo_data;
          (* Track activity *)
          if List.is_empty new_issues && List.is_empty new_prs then
            state.pages_without_activity <- state.pages_without_activity + 1
          else
            state.pages_without_activity <- 0;
          (* Accumulate results *)
          issues := new_issues @ !issues;
          prs := new_prs @ !prs;
          loop (page_count + 1)
    end
  in
  match loop 0 with
  | Ok () -> Ok (!issues, !prs)
  | Error e -> Error e
```

### Phase 6: Storage Module

#### 6.1 Storage Interface (`lib/storage.mli`)

```ocaml
(** Persistent storage for sync results *)

val data_dir : fs:Eio.Fs.dir_ty Eio.Path.t -> owner:string -> repo:string ->
  Eio.Fs.dir_ty Eio.Path.t
(** Get directory for repository data: {base}/gh/{owner}/{repo}/ *)

val week_file : week:Week.t -> string
(** Get filename for week: week-{WW}-{YYYY}.json *)

val save_week :
  fs:Eio.Fs.dir_ty Eio.Path.t ->
  base_dir:string ->
  owner:string ->
  repo:string ->
  week:Week.t ->
  data:Types.Week_data.t ->
  unit
(** Save week data to file, creating directories as needed *)

val load_week :
  fs:Eio.Fs.dir_ty Eio.Path.t ->
  base_dir:string ->
  owner:string ->
  repo:string ->
  week:Week.t ->
  Types.Week_data.t option
(** Load existing week data if present *)

val list_cached_weeks :
  fs:Eio.Fs.dir_ty Eio.Path.t ->
  base_dir:string ->
  owner:string ->
  repo:string ->
  Week.t list
(** List all cached weeks for a repository *)
```

### Phase 7: User Extraction

#### 7.1 User Module (`lib/users.mli`)

```ocaml
(** Extract and validate GitHub usernames *)

val extract_from_week_data : Types.Week_data.t -> string list
(** Extract all unique usernames from week data *)

val extract_mentions : string -> string list
(** Extract @mentions from text *)

val is_valid_username : string -> bool
(** Check if string is a valid GitHub username (not a common word, etc.) *)

val excluded_words : string list
(** List of words to exclude from username detection *)
```

Implementation notes:
- Username regex: `@([a-zA-Z][a-zA-Z0-9-]{0,38})`
- Exclude common words, programming terms, OCaml-specific terms
- Exclude hex strings (commit SHA fragments)
- Minimum 2 characters

### Phase 8: CLI Commands

#### 8.1 Sync Command (`bin/main.ml` additions)

```ocaml
(* sync command *)
let sync_cmd =
  let doc = "Sync repository data from GitHub" in
  let info = Cmd.info "sync" ~doc in
  let term =
    let open Term.Syntax in
    let+ xdg = xdg_term
    and+ repos = Arg.(value & pos_all string [] & info [] ~docv:"REPO"
        ~doc:"Repositories to sync (owner/repo format)")
    and+ week = Arg.(value & opt (some int) None &
        info ["w"; "week"] ~docv:"WEEK" ~doc:"ISO week number (default: current)")
    and+ year = Arg.(value & opt (some int) None &
        info ["y"; "year"] ~docv:"YEAR" ~doc:"Year (default: current)")
    and+ weeks_back = Arg.(value & opt int 1 &
        info ["n"; "weeks"] ~docv:"N" ~doc:"Number of weeks to sync (default: 1)")
    and+ output_dir = Arg.(value & opt string "data/gh" &
        info ["o"; "output"] ~docv:"DIR" ~doc:"Output directory (default: data/gh)")
    and+ force = Arg.(value & flag &
        info ["f"; "force"] ~doc:"Force re-sync even if cached")
    and+ log_level = Logs_cli.level () in
    (* Implementation *)
    ...
  in
  Cmd.v info term
```

#### 8.2 Additional Commands

```ocaml
(* repos command - list configured repositories *)
let repos_cmd = ...

(* status command - show sync status *)
let status_cmd = ...

(* users command - fetch user profiles *)
let users_cmd = ...
```

---

## File Structure

```
repowatch/
├── lib/
│   ├── dune                    # Updated dependencies
│   ├── repowatch.ml           # Updated exports
│   ├── types.mli/ml           # (existing)
│   ├── codec.mli/ml           # (existing)
│   ├── loader.mli/ml          # (existing)
│   ├── config.mli/ml          # (existing, extended for GitHub token)
│   ├── printer.mli/ml         # (existing)
│   ├── week.mli/ml            # NEW: ISO week utilities
│   ├── graphql_types.mli/ml   # NEW: GraphQL response types
│   ├── graphql_codec.mli/ml   # NEW: Jsont codecs for GraphQL
│   ├── graphql.mli/ml         # NEW: Query building
│   ├── github.mli/ml          # NEW: GitHub API client
│   ├── filter.mli/ml          # NEW: Week-based filtering
│   ├── transform.mli/ml       # NEW: Data transformation
│   ├── sync.mli/ml            # NEW: Sync engine
│   ├── storage.mli/ml         # NEW: File storage
│   └── users.mli/ml           # NEW: Username extraction
├── bin/
│   ├── dune                   # (existing)
│   └── main.ml               # Updated with sync commands
└── test/
    ├── dune                   # Updated
    ├── test_codec.ml         # (existing)
    ├── test_week.ml          # NEW
    ├── test_graphql.ml       # NEW
    ├── test_filter.ml        # NEW
    └── test_users.ml         # NEW
```

---

## Dependencies

Update `lib/dune`:
```dune
(library
 (name repowatch)
 (public_name repowatch)
 (libraries
  jsont jsont.bytesrw
  tomlt tomlt.bytesrw
  eio
  xdge
  requests
  logs
  fmt
  ptime ptime.clock.os))
```

---

## Implementation Order

### Week 1: Core Infrastructure
1. `week.mli/ml` - ISO week calculations
2. `graphql_types.mli/ml` - Response types
3. `graphql_codec.mli/ml` - JSON parsing
4. `graphql.mli/ml` - Query building
5. Tests for above

### Week 2: GitHub Client
1. `github.mli/ml` - HTTP client with auth and rate limiting
2. `filter.mli/ml` - Week-based filtering
3. `transform.mli/ml` - Data transformation
4. Tests for above

### Week 3: Sync Engine
1. `sync.mli/ml` - Pagination and sync logic
2. `storage.mli/ml` - File persistence
3. `users.mli/ml` - Username extraction
4. Tests for above

### Week 4: CLI Integration
1. Update `main.ml` with sync command
2. Update `config.mli/ml` for GitHub token
3. End-to-end testing
4. Documentation

---

## Testing Strategy

### Unit Tests
- Week calculations (edge cases: year boundaries, week 53)
- GraphQL response parsing
- Week filtering logic
- Username extraction and validation
- Data transformation

### Integration Tests
- Mock GitHub API responses
- Full sync workflow with fixtures
- Error handling (rate limits, auth failures)

### End-to-End Tests
- Sync real repository (with live API, opt-in)
- Validate output matches ruminant format

---

## Error Handling

All sync operations should:
1. Return `Result` types for recoverable errors
2. Log warnings for partial failures (e.g., some pages fail)
3. Preserve partial results when possible
4. Provide clear error messages with context

Rate limit handling:
- Detect via response headers
- Calculate wait time from reset timestamp
- Optionally wait and retry (with user confirmation for long waits)

---

## Configuration Extension

Add to `config.toml`:
```toml
[github]
token_env = "GITHUB_TOKEN"  # Or explicit token

[sync]
output_dir = "data/gh"
max_pages = 20
early_exit_pages = 5
concurrent_repos = 2

[[repositories]]
owner = "ocaml"
repo = "ocaml"
group = "core"

[[repositories]]
owner = "ocaml"
repo = "dune"
group = "tooling"
```

---

## Future Enhancements

1. **Incremental Sync**: Only fetch new data since last sync
2. **Parallel Repo Sync**: Sync multiple repos concurrently (respecting rate limits)
3. **User Profile Caching**: Fetch and cache user profiles
4. **Webhook Support**: React to GitHub webhooks for real-time updates
5. **Export Formats**: Generate reports, RSS feeds, etc.
