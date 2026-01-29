(*---------------------------------------------------------------------------
   Copyright (c) 2026 Anil Madhavapeddy <anil@recoil.org>. All rights reserved.
   SPDX-License-Identifier: ISC
  ---------------------------------------------------------------------------*)

module G = Graphql_types

let format_comment ~author ~body =
  Printf.sprintf "@%s: %s" author body

let issue_of_node node =
  let labels =
    List.map G.Label.name (G.Issue_node.labels node)
  in
  let comments =
    List.map
      (fun c ->
        format_comment
          ~author:(G.Author.login (G.Comment.author c))
          ~body:(G.Comment.body_text c))
      (G.Issue_node.comments node)
  in
  let state = String.lowercase_ascii (G.Issue_node.state node) in
  Types.Issue.make
    ~id:(G.Issue_node.number node)
    ~title:(G.Issue_node.title node)
    ~url:(G.Issue_node.url node)
    ~user:(G.Author.login (G.Issue_node.author node))
    ~created_at:(G.Issue_node.created_at node)
    ~updated_at:(G.Issue_node.updated_at node)
    ~closed_at:(G.Issue_node.closed_at node)
    ~body:(G.Issue_node.body_text node)
    ~labels
    ~state
    ~comments

let pr_of_node node =
  let labels =
    List.map G.Label.name (G.Pr_node.labels node)
  in
  let comments =
    List.map
      (fun c ->
        format_comment
          ~author:(G.Author.login (G.Comment.author c))
          ~body:(G.Comment.body_text c))
      (G.Pr_node.comments node)
  in
  (* Normalize state: GraphQL returns "OPEN", "CLOSED", "MERGED" *)
  let state =
    let raw_state = G.Pr_node.state node in
    match String.lowercase_ascii raw_state with
    | "merged" -> "merged"
    | "closed" ->
        (* Check if it was merged even though state is CLOSED *)
        if Option.is_some (G.Pr_node.merged_at node) then "merged"
        else "closed"
    | _ -> "open"
  in
  Types.Pr.make
    ~id:(G.Pr_node.number node)
    ~title:(G.Pr_node.title node)
    ~url:(G.Pr_node.url node)
    ~user:(G.Author.login (G.Pr_node.author node))
    ~created_at:(G.Pr_node.created_at node)
    ~updated_at:(G.Pr_node.updated_at node)
    ~closed_at:(G.Pr_node.closed_at node)
    ~merged_at:(G.Pr_node.merged_at node)
    ~body:(G.Pr_node.body_text node)
    ~labels
    ~state
    ~comments
    ~additions:(G.Pr_node.additions node)
    ~deletions:(G.Pr_node.deletions node)
    ~changed_files:(G.Pr_node.changed_files node)
    ~mergeable:(G.Pr_node.mergeable node)
    ~draft:(G.Pr_node.is_draft node)

let discussion_of_node node =
  Types.Discussion.make
    ~id:(G.Discussion_node.number node)
    ~title:(G.Discussion_node.title node)
    ~url:(G.Discussion_node.url node)
    ~user:(G.Author.login (G.Discussion_node.author node))
    ~updated_at:(G.Discussion_node.updated_at node)
    ~body:(G.Discussion_node.body_text node)
    ~category:(G.Discussion_node.category node)
    ~comments:(G.Discussion_node.comments_count node)
    ~answered:(G.Discussion_node.answered node)

(* Codec for REST API release *)
let nullable_string = Jsont.option Jsont.string

let rest_asset =
  Jsont.Object.map ~kind:"RestAsset"
    (fun name download_count size ->
      Types.Asset.make ~name ~download_count ~size)
  |> Jsont.Object.mem "name" Jsont.string ~enc:Types.Asset.name
  |> Jsont.Object.mem "download_count" Jsont.int ~enc:Types.Asset.download_count
  |> Jsont.Object.mem "size" Jsont.int ~enc:Types.Asset.size
  |> Jsont.Object.finish

let rest_author_login =
  Jsont.Object.map ~kind:"RestAuthor" (fun login -> login)
  |> Jsont.Object.mem "login" Jsont.string ~enc:(fun x -> x)
  |> Jsont.Object.finish

let rest_release =
  Jsont.Object.map ~kind:"RestRelease"
    (fun tag_name name published_at author html_url body prerelease draft assets ->
      let name = Option.value name ~default:tag_name in
      let body = Option.value body ~default:"" in
      Types.Release.make ~tag_name ~name ~published_at ~author ~html_url ~body
        ~prerelease ~draft ~assets)
  |> Jsont.Object.mem "tag_name" Jsont.string ~enc:Types.Release.tag_name
  |> Jsont.Object.mem "name" nullable_string ~dec_absent:None
       ~enc:(fun r -> Some (Types.Release.name r))
  |> Jsont.Object.mem "published_at" Jsont.string ~enc:Types.Release.published_at
  |> Jsont.Object.mem "author" rest_author_login ~enc:Types.Release.author
  |> Jsont.Object.mem "html_url" Jsont.string ~enc:Types.Release.html_url
  |> Jsont.Object.mem "body" nullable_string ~dec_absent:None
       ~enc:(fun r -> Some (Types.Release.body r))
  |> Jsont.Object.mem "prerelease" Jsont.bool ~enc:Types.Release.prerelease
  |> Jsont.Object.mem "draft" Jsont.bool ~enc:Types.Release.draft
  |> Jsont.Object.mem "assets" (Jsont.list rest_asset) ~enc:Types.Release.assets
  |> Jsont.Object.finish

let release_of_json json =
  match Jsont.Json.decode rest_release json with
  | Ok release -> Some release
  | Error _ -> None

let ptime_to_iso8601 t =
  let (y, m, d), ((hh, mm, ss), _tz) = Ptime.to_date_time t in
  Printf.sprintf "%04d-%02d-%02dT%02d:%02d:%02dZ" y m d hh mm ss

let make_metadata ~owner ~repo ~week ~cached_at =
  Types.Metadata.make
    ~repo:(Printf.sprintf "%s/%s" owner repo)
    ~year:(Week.year week)
    ~week:(Week.week week)
    ~week_start:(Week.start_date week)
    ~week_end:(Week.end_date week)
    ~cached_at:(ptime_to_iso8601 cached_at)

let issues_of_nodes ~week nodes =
  nodes
  |> List.filter (Filter.issue_active_in_week ~week)
  |> List.map issue_of_node

let prs_of_nodes ~week nodes =
  nodes
  |> List.filter (Filter.pr_active_in_week ~week)
  |> List.map pr_of_node

let discussions_of_nodes ~week nodes =
  nodes
  |> List.filter (Filter.discussion_active_in_week ~week)
  |> List.map discussion_of_node
