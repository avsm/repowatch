(*---------------------------------------------------------------------------
   Copyright (c) 2026 Anil Madhavapeddy <anil@recoil.org>. All rights reserved.
   SPDX-License-Identifier: ISC
  ---------------------------------------------------------------------------*)

(* Codec for nullable strings - null decodes to None *)
let nullable_string = Jsont.option Jsont.string

let metadata =
  let kind = "Metadata" in
  Jsont.Object.map ~kind
    (fun repo year week week_start week_end cached_at ->
      Types.Metadata.make ~repo ~year ~week ~week_start ~week_end ~cached_at)
  |> Jsont.Object.mem "repo" Jsont.string ~enc:Types.Metadata.repo
  |> Jsont.Object.mem "year" Jsont.int ~enc:Types.Metadata.year
  |> Jsont.Object.mem "week" Jsont.int ~enc:Types.Metadata.week
  |> Jsont.Object.mem "week_start" Jsont.string ~enc:Types.Metadata.week_start
  |> Jsont.Object.mem "week_end" Jsont.string ~enc:Types.Metadata.week_end
  |> Jsont.Object.mem "cached_at" Jsont.string ~enc:Types.Metadata.cached_at
  |> Jsont.Object.finish

let issue =
  let kind = "Issue" in
  Jsont.Object.map ~kind
    (fun id title url user created_at updated_at closed_at body labels state
         comments ->
      Types.Issue.make ~id ~title ~url ~user ~created_at ~updated_at ~closed_at
        ~body ~labels ~state ~comments)
  |> Jsont.Object.mem "id" Jsont.int ~enc:Types.Issue.id
  |> Jsont.Object.mem "title" Jsont.string ~enc:Types.Issue.title
  |> Jsont.Object.mem "url" Jsont.string ~enc:Types.Issue.url
  |> Jsont.Object.mem "user" Jsont.string ~enc:Types.Issue.user
  |> Jsont.Object.mem "created_at" Jsont.string ~enc:Types.Issue.created_at
  |> Jsont.Object.mem "updated_at" Jsont.string ~enc:Types.Issue.updated_at
  |> Jsont.Object.mem "closed_at" nullable_string ~dec_absent:None
       ~enc:Types.Issue.closed_at
  |> Jsont.Object.mem "body" Jsont.string ~enc:Types.Issue.body
  |> Jsont.Object.mem "labels" (Jsont.list Jsont.string) ~enc:Types.Issue.labels
  |> Jsont.Object.mem "state" Jsont.string ~enc:Types.Issue.state
  |> Jsont.Object.mem "comments" (Jsont.list Jsont.string)
       ~enc:Types.Issue.comments
  |> Jsont.Object.finish

let pr =
  let kind = "PR" in
  Jsont.Object.map ~kind
    (fun id title url user created_at updated_at closed_at merged_at body
         labels state comments additions deletions changed_files mergeable draft ->
      Types.Pr.make ~id ~title ~url ~user ~created_at ~updated_at ~closed_at
        ~merged_at ~body ~labels ~state ~comments ~additions ~deletions
        ~changed_files ~mergeable ~draft)
  |> Jsont.Object.mem "id" Jsont.int ~enc:Types.Pr.id
  |> Jsont.Object.mem "title" Jsont.string ~enc:Types.Pr.title
  |> Jsont.Object.mem "url" Jsont.string ~enc:Types.Pr.url
  |> Jsont.Object.mem "user" Jsont.string ~enc:Types.Pr.user
  |> Jsont.Object.mem "created_at" Jsont.string ~enc:Types.Pr.created_at
  |> Jsont.Object.mem "updated_at" Jsont.string ~enc:Types.Pr.updated_at
  |> Jsont.Object.mem "closed_at" nullable_string ~dec_absent:None
       ~enc:Types.Pr.closed_at
  |> Jsont.Object.mem "merged_at" nullable_string ~dec_absent:None
       ~enc:Types.Pr.merged_at
  |> Jsont.Object.mem "body" Jsont.string ~enc:Types.Pr.body
  |> Jsont.Object.mem "labels" (Jsont.list Jsont.string) ~enc:Types.Pr.labels
  |> Jsont.Object.mem "state" Jsont.string ~enc:Types.Pr.state
  |> Jsont.Object.mem "comments" (Jsont.list Jsont.string) ~enc:Types.Pr.comments
  |> Jsont.Object.mem "additions" Jsont.int ~enc:Types.Pr.additions
  |> Jsont.Object.mem "deletions" Jsont.int ~enc:Types.Pr.deletions
  |> Jsont.Object.mem "changed_files" Jsont.int ~enc:Types.Pr.changed_files
  |> Jsont.Object.mem "mergeable" Jsont.string ~enc:Types.Pr.mergeable
  |> Jsont.Object.mem "draft" Jsont.bool ~enc:Types.Pr.draft
  |> Jsont.Object.finish

let discussion =
  let kind = "Discussion" in
  Jsont.Object.map ~kind
    (fun id title url user updated_at body category comments answered ->
      Types.Discussion.make ~id ~title ~url ~user ~updated_at ~body ~category
        ~comments ~answered)
  |> Jsont.Object.mem "id" Jsont.int ~enc:Types.Discussion.id
  |> Jsont.Object.mem "title" Jsont.string ~enc:Types.Discussion.title
  |> Jsont.Object.mem "url" Jsont.string ~enc:Types.Discussion.url
  |> Jsont.Object.mem "user" Jsont.string ~enc:Types.Discussion.user
  |> Jsont.Object.mem "updated_at" Jsont.string ~enc:Types.Discussion.updated_at
  |> Jsont.Object.mem "body" Jsont.string ~enc:Types.Discussion.body
  |> Jsont.Object.mem "category" Jsont.string ~enc:Types.Discussion.category
  |> Jsont.Object.mem "comments" Jsont.int ~enc:Types.Discussion.comments
  |> Jsont.Object.mem "answered" Jsont.bool ~enc:Types.Discussion.answered
  |> Jsont.Object.finish

let asset =
  let kind = "Asset" in
  Jsont.Object.map ~kind
    (fun name download_count size ->
      Types.Asset.make ~name ~download_count ~size)
  |> Jsont.Object.mem "name" Jsont.string ~enc:Types.Asset.name
  |> Jsont.Object.mem "download_count" Jsont.int ~enc:Types.Asset.download_count
  |> Jsont.Object.mem "size" Jsont.int ~enc:Types.Asset.size
  |> Jsont.Object.finish

let release =
  let kind = "Release" in
  Jsont.Object.map ~kind
    (fun tag_name name published_at author html_url body prerelease draft
         assets ->
      Types.Release.make ~tag_name ~name ~published_at ~author ~html_url ~body
        ~prerelease ~draft ~assets)
  |> Jsont.Object.mem "tag_name" Jsont.string ~enc:Types.Release.tag_name
  |> Jsont.Object.mem "name" Jsont.string ~enc:Types.Release.name
  |> Jsont.Object.mem "published_at" Jsont.string ~enc:Types.Release.published_at
  |> Jsont.Object.mem "author" Jsont.string ~enc:Types.Release.author
  |> Jsont.Object.mem "html_url" Jsont.string ~enc:Types.Release.html_url
  |> Jsont.Object.mem "body" Jsont.string ~enc:Types.Release.body
  |> Jsont.Object.mem "prerelease" Jsont.bool ~enc:Types.Release.prerelease
  |> Jsont.Object.mem "draft" Jsont.bool ~enc:Types.Release.draft
  |> Jsont.Object.mem "assets" (Jsont.list asset) ~enc:Types.Release.assets
  |> Jsont.Object.finish

let week_data =
  let kind = "Week_data" in
  Jsont.Object.map ~kind
    (fun metadata issues prs good_first_issues discussions releases users ->
      Types.Week_data.make ~metadata ~issues ~prs ~good_first_issues
        ~discussions ~releases ~users)
  |> Jsont.Object.mem "metadata" metadata ~enc:Types.Week_data.metadata
  |> Jsont.Object.mem "issues" (Jsont.list issue) ~enc:Types.Week_data.issues
  |> Jsont.Object.mem "prs" (Jsont.list pr) ~enc:Types.Week_data.prs
  |> Jsont.Object.mem "good_first_issues" (Jsont.list issue)
       ~enc:Types.Week_data.good_first_issues
  |> Jsont.Object.mem "discussions" (Jsont.list discussion)
       ~enc:Types.Week_data.discussions
  |> Jsont.Object.mem "releases" (Jsont.list release)
       ~enc:Types.Week_data.releases
  |> Jsont.Object.mem "users" (Jsont.list Jsont.string) ~dec_absent:[]
       ~enc:Types.Week_data.users
  |> Jsont.Object.finish

let decode_string s =
  Jsont_bytesrw.decode_string week_data s

let decode_file fs path =
  let content = Eio.Path.(load (fs / path)) in
  decode_string content

let encode_string data =
  match Jsont_bytesrw.encode_string week_data data with
  | Ok s -> s
  | Error e -> failwith ("encode failed: " ^ e)
