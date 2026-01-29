(*---------------------------------------------------------------------------
   Copyright (c) 2026 Anil Madhavapeddy <anil@recoil.org>. All rights reserved.
   SPDX-License-Identifier: ISC
  ---------------------------------------------------------------------------*)

module G = Graphql_types

type phase =
  [ `Issues_prs
  | `Discussions
  | `Releases
  | `Users
  ]

type progress = { phase : phase; current : int; total : int option }

type sync_result = {
  week_data : Types.Week_data.t;
  issues_fetched : int;
  prs_fetched : int;
  pages_fetched : int;
  rate_limit_remaining : int option;
}

let max_pages = 20
let early_exit_threshold = 5

(* Pagination state for issues/PRs sync *)
type pagination_state = {
  mutable issues_cursor : string option;
  mutable prs_cursor : string option;
  mutable issues_done : bool;
  mutable prs_done : bool;
  mutable pages_without_activity : int;
}

let sync_issues_prs ~client ~owner ~repo ~week ~on_progress =
  let state =
    {
      issues_cursor = None;
      prs_cursor = None;
      issues_done = false;
      prs_done = false;
      pages_without_activity = 0;
    }
  in
  let all_issues = ref [] in
  let all_prs = ref [] in
  let rec loop page_count =
    if page_count >= max_pages then Ok page_count
    else if state.issues_done && state.prs_done then Ok page_count
    else if state.pages_without_activity >= early_exit_threshold then
      Ok page_count
    else
      let variables =
        Graphql.
          {
            owner;
            name = repo;
            issues_after = state.issues_cursor;
            prs_after = state.prs_cursor;
          }
      in
      Option.iter
        (fun f ->
          f { phase = `Issues_prs; current = page_count + 1; total = None })
        on_progress;
      match Github.graphql client ~query:Graphql.issues_prs_query ~variables with
      | Error e -> Error e
      | Ok response_body -> (
          match Graphql_codec.decode_repository_response response_body with
          | Error msg -> Error (Github.Parse_error msg)
          | Ok response ->
              (* Process issues *)
              let issues_conn = G.Repository_response.issues response in
              let issues_page_info = G.Issues_connection.page_info issues_conn in
              let issue_nodes = G.Issues_connection.nodes issues_conn in
              let new_issues =
                List.filter (Filter.issue_active_in_week ~week) issue_nodes
              in
              all_issues := !all_issues @ new_issues;
              (* Update issues pagination *)
              if G.Page_info.has_next_page issues_page_info then
                state.issues_cursor <- G.Page_info.end_cursor issues_page_info
              else state.issues_done <- true;
              (* Process PRs *)
              let prs_conn = G.Repository_response.pull_requests response in
              let prs_page_info = G.Prs_connection.page_info prs_conn in
              let pr_nodes = G.Prs_connection.nodes prs_conn in
              let new_prs =
                List.filter (Filter.pr_active_in_week ~week) pr_nodes
              in
              all_prs := !all_prs @ new_prs;
              (* Update PRs pagination *)
              if G.Page_info.has_next_page prs_page_info then
                state.prs_cursor <- G.Page_info.end_cursor prs_page_info
              else state.prs_done <- true;
              (* Track activity for early exit *)
              if List.length new_issues = 0 && List.length new_prs = 0 then
                state.pages_without_activity <-
                  state.pages_without_activity + 1
              else state.pages_without_activity <- 0;
              loop (page_count + 1))
  in
  match loop 0 with
  | Ok pages -> Ok (!all_issues, !all_prs, pages)
  | Error e -> Error e

let sync_discussions ~client ~owner ~repo ~week ~on_progress =
  let variables =
    Graphql.{ owner; name = repo; issues_after = None; prs_after = None }
  in
  Option.iter
    (fun f -> f { phase = `Discussions; current = 1; total = Some 1 })
    on_progress;
  match Github.graphql client ~query:Graphql.discussions_query ~variables with
  | Error e -> Error e
  | Ok response_body -> (
      match Graphql_codec.decode_discussions_response response_body with
      | Error msg -> Error (Github.Parse_error msg)
      | Ok response ->
          let discussions = G.Discussions_response.discussions response in
          let active =
            List.filter (Filter.discussion_active_in_week ~week) discussions
          in
          Ok active)

let sync_releases ~client ~owner ~repo ~week ~on_progress =
  let week_start = Week.start_ptime week in
  let week_end = Week.end_ptime week in
  let rec loop page acc =
    if page > 5 then
      (* Max 5 pages of releases *)
      Ok acc
    else (
      Option.iter
        (fun f -> f { phase = `Releases; current = page; total = None })
        on_progress;
      match Github.get_releases client ~owner ~repo ~page with
      | Error e -> Error e
      | Ok response_body -> (
          match Jsont_bytesrw.decode_string (Jsont.list Jsont.json) response_body
          with
          | Error msg -> Error (Github.Parse_error msg)
          | Ok releases_json ->
              if List.length releases_json = 0 then Ok acc
              else
                let releases =
                  List.filter_map Transform.release_of_json releases_json
                in
                (* Filter by week *)
                let active =
                  List.filter
                    (fun r ->
                      match
                        Ptime.of_rfc3339 (Types.Release.published_at r)
                      with
                      | Ok (t, _, _) ->
                          Ptime.compare t week_start >= 0
                          && Ptime.compare t week_end <= 0
                      | Error _ -> false)
                    releases
                in
                (* Check if all releases are before the week *)
                let all_before =
                  List.for_all
                    (fun r ->
                      match
                        Ptime.of_rfc3339 (Types.Release.published_at r)
                      with
                      | Ok (t, _, _) -> Ptime.compare t week_start < 0
                      | Error _ -> true)
                    releases
                in
                if all_before then Ok (acc @ active)
                else loop (page + 1) (acc @ active)))
  in
  loop 1 []

let sync_week ~client ~owner ~repo ~week ?on_progress () =
  (* Sync issues and PRs *)
  match sync_issues_prs ~client ~owner ~repo ~week ~on_progress with
  | Error e -> Error e
  | Ok (issue_nodes, pr_nodes, pages) -> (
      (* Sync discussions *)
      match sync_discussions ~client ~owner ~repo ~week ~on_progress with
      | Error e -> Error e
      | Ok discussion_nodes -> (
          (* Sync releases *)
          match sync_releases ~client ~owner ~repo ~week ~on_progress with
          | Error e -> Error e
          | Ok releases ->
              (* Transform to Types *)
              let issues = List.map Transform.issue_of_node issue_nodes in
              let prs = List.map Transform.pr_of_node pr_nodes in
              let discussions =
                List.map Transform.discussion_of_node discussion_nodes
              in
              let good_first_issues =
                issue_nodes
                |> List.filter Filter.is_good_first_issue
                |> List.map Transform.issue_of_node
              in
              (* Get current time for metadata *)
              let cached_at =
                Option.value
                  (Ptime.of_float_s (Unix.gettimeofday ()))
                  ~default:Ptime.epoch
              in
              let metadata =
                Transform.make_metadata ~owner ~repo ~week ~cached_at
              in
              (* Create week data *)
              let week_data =
                Types.Week_data.make ~metadata ~issues ~prs ~good_first_issues
                  ~discussions ~releases ~users:[]
              in
              (* Extract users *)
              let users = Users.extract_from_week_data week_data in
              let week_data =
                Types.Week_data.make ~metadata ~issues ~prs ~good_first_issues
                  ~discussions ~releases ~users
              in
              Ok
                {
                  week_data;
                  issues_fetched = List.length issue_nodes;
                  prs_fetched = List.length pr_nodes;
                  pages_fetched = pages;
                  rate_limit_remaining = Github.rate_limit_remaining client;
                }))

let sync_range ~client ~owner ~repo ~from_week ~to_week ?on_progress () =
  let weeks = Week.range ~from:from_week ~to_:to_week in
  let rec loop results = function
    | [] -> Ok (List.rev results)
    | week :: rest -> (
        match sync_week ~client ~owner ~repo ~week ?on_progress () with
        | Error e -> Error e
        | Ok result -> loop (result :: results) rest)
  in
  loop [] weeks

(* Merge utilities for incremental sync *)

let merge_issues ~existing ~new_items =
  (* Build a map of new items by ID *)
  let new_map =
    List.fold_left
      (fun acc item -> (Types.Issue.id item, item) :: acc)
      [] new_items
  in
  (* Keep existing items that aren't in new, then add all new *)
  let existing_filtered =
    List.filter
      (fun item -> not (List.mem_assoc (Types.Issue.id item) new_map))
      existing
  in
  existing_filtered @ new_items

let merge_prs ~existing ~new_items =
  let new_map =
    List.fold_left (fun acc item -> (Types.Pr.id item, item) :: acc) [] new_items
  in
  let existing_filtered =
    List.filter
      (fun item -> not (List.mem_assoc (Types.Pr.id item) new_map))
      existing
  in
  existing_filtered @ new_items

let merge_discussions ~existing ~new_items =
  let new_map =
    List.fold_left
      (fun acc item -> (Types.Discussion.id item, item) :: acc)
      [] new_items
  in
  let existing_filtered =
    List.filter
      (fun item -> not (List.mem_assoc (Types.Discussion.id item) new_map))
      existing
  in
  existing_filtered @ new_items

let merge_releases ~existing ~new_items =
  let new_map =
    List.fold_left
      (fun acc item -> (Types.Release.tag_name item, item) :: acc)
      [] new_items
  in
  let existing_filtered =
    List.filter
      (fun item -> not (List.mem_assoc (Types.Release.tag_name item) new_map))
      existing
  in
  existing_filtered @ new_items

let merge_users ~existing ~new_items =
  List.sort_uniq String.compare (existing @ new_items)

let merge_week_data ~existing new_data =
  let issues =
    merge_issues
      ~existing:(Types.Week_data.issues existing)
      ~new_items:(Types.Week_data.issues new_data)
  in
  let prs =
    merge_prs
      ~existing:(Types.Week_data.prs existing)
      ~new_items:(Types.Week_data.prs new_data)
  in
  let good_first_issues =
    merge_issues
      ~existing:(Types.Week_data.good_first_issues existing)
      ~new_items:(Types.Week_data.good_first_issues new_data)
  in
  let discussions =
    merge_discussions
      ~existing:(Types.Week_data.discussions existing)
      ~new_items:(Types.Week_data.discussions new_data)
  in
  let releases =
    merge_releases
      ~existing:(Types.Week_data.releases existing)
      ~new_items:(Types.Week_data.releases new_data)
  in
  let users =
    merge_users
      ~existing:(Types.Week_data.users existing)
      ~new_items:(Types.Week_data.users new_data)
  in
  (* Use the new metadata (has updated cached_at timestamp) *)
  let metadata = Types.Week_data.metadata new_data in
  Types.Week_data.make ~metadata ~issues ~prs ~good_first_issues ~discussions
    ~releases ~users

let sync_week_incremental ~client ~owner ~repo ~week ~existing ?on_progress () =
  match sync_week ~client ~owner ~repo ~week ?on_progress () with
  | Error e -> Error e
  | Ok result ->
      let merged_data =
        match existing with
        | None -> result.week_data
        | Some existing_data -> merge_week_data ~existing:existing_data result.week_data
      in
      Ok { result with week_data = merged_data }
