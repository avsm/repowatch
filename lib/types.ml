(*---------------------------------------------------------------------------
   Copyright (c) 2026 Anil Madhavapeddy <anil@recoil.org>. All rights reserved.
   SPDX-License-Identifier: ISC
  ---------------------------------------------------------------------------*)

module Metadata = struct
  type t = {
    repo : string;
    year : int;
    week : int;
    week_start : string;
    week_end : string;
    cached_at : string;
  }

  let make ~repo ~year ~week ~week_start ~week_end ~cached_at =
    { repo; year; week; week_start; week_end; cached_at }

  let repo t = t.repo
  let year t = t.year
  let week t = t.week
  let week_start t = t.week_start
  let week_end t = t.week_end
  let cached_at t = t.cached_at
end

module Issue = struct
  type t = {
    id : int;
    title : string;
    url : string;
    user : string;
    created_at : string;
    updated_at : string;
    closed_at : string option;
    body : string;
    labels : string list;
    state : string;
    comments : string list;
  }

  let make ~id ~title ~url ~user ~created_at ~updated_at ~closed_at ~body
      ~labels ~state ~comments =
    { id; title; url; user; created_at; updated_at; closed_at; body; labels;
      state; comments }

  let id t = t.id
  let title t = t.title
  let url t = t.url
  let user t = t.user
  let created_at t = t.created_at
  let updated_at t = t.updated_at
  let closed_at t = t.closed_at
  let body t = t.body
  let labels t = t.labels
  let state t = t.state
  let comments t = t.comments
end

module Pr = struct
  type t = {
    id : int;
    title : string;
    url : string;
    user : string;
    created_at : string;
    updated_at : string;
    closed_at : string option;
    merged_at : string option;
    body : string;
    labels : string list;
    state : string;
    comments : string list;
    additions : int;
    deletions : int;
    changed_files : int;
    mergeable : string;
    draft : bool;
  }

  let make ~id ~title ~url ~user ~created_at ~updated_at ~closed_at ~merged_at
      ~body ~labels ~state ~comments ~additions ~deletions ~changed_files
      ~mergeable ~draft =
    { id; title; url; user; created_at; updated_at; closed_at; merged_at;
      body; labels; state; comments; additions; deletions; changed_files;
      mergeable; draft }

  let id t = t.id
  let title t = t.title
  let url t = t.url
  let user t = t.user
  let created_at t = t.created_at
  let updated_at t = t.updated_at
  let closed_at t = t.closed_at
  let merged_at t = t.merged_at
  let body t = t.body
  let labels t = t.labels
  let state t = t.state
  let comments t = t.comments
  let additions t = t.additions
  let deletions t = t.deletions
  let changed_files t = t.changed_files
  let mergeable t = t.mergeable
  let draft t = t.draft
end

module Discussion = struct
  type t = {
    id : int;
    title : string;
    url : string;
    user : string;
    updated_at : string;
    body : string;
    category : string;
    comments : int;
    answered : bool;
  }

  let make ~id ~title ~url ~user ~updated_at ~body ~category ~comments ~answered =
    { id; title; url; user; updated_at; body; category; comments; answered }

  let id t = t.id
  let title t = t.title
  let url t = t.url
  let user t = t.user
  let updated_at t = t.updated_at
  let body t = t.body
  let category t = t.category
  let comments t = t.comments
  let answered t = t.answered
end

module Asset = struct
  type t = {
    name : string;
    download_count : int;
    size : int;
  }

  let make ~name ~download_count ~size = { name; download_count; size }
  let name t = t.name
  let download_count t = t.download_count
  let size t = t.size
end

module Release = struct
  type t = {
    tag_name : string;
    name : string;
    published_at : string;
    author : string;
    html_url : string;
    body : string;
    prerelease : bool;
    draft : bool;
    assets : Asset.t list;
  }

  let make ~tag_name ~name ~published_at ~author ~html_url ~body ~prerelease
      ~draft ~assets =
    { tag_name; name; published_at; author; html_url; body; prerelease; draft;
      assets }

  let tag_name t = t.tag_name
  let name t = t.name
  let published_at t = t.published_at
  let author t = t.author
  let html_url t = t.html_url
  let body t = t.body
  let prerelease t = t.prerelease
  let draft t = t.draft
  let assets t = t.assets
end

module Week_data = struct
  type t = {
    metadata : Metadata.t;
    issues : Issue.t list;
    prs : Pr.t list;
    good_first_issues : Issue.t list;
    discussions : Discussion.t list;
    releases : Release.t list;
    users : string list;
  }

  let make ~metadata ~issues ~prs ~good_first_issues ~discussions ~releases
      ~users =
    { metadata; issues; prs; good_first_issues; discussions; releases; users }

  let metadata t = t.metadata
  let issues t = t.issues
  let prs t = t.prs
  let good_first_issues t = t.good_first_issues
  let discussions t = t.discussions
  let releases t = t.releases
  let users t = t.users
end
