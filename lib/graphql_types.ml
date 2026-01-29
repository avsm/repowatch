(*---------------------------------------------------------------------------
   Copyright (c) 2026 Anil Madhavapeddy <anil@recoil.org>. All rights reserved.
   SPDX-License-Identifier: ISC
  ---------------------------------------------------------------------------*)

module Page_info = struct
  type t = { has_next_page : bool; end_cursor : string option }

  let make ~has_next_page ~end_cursor = { has_next_page; end_cursor }
  let has_next_page t = t.has_next_page
  let end_cursor t = t.end_cursor
end

module Author = struct
  type t = { login : string }

  let make ~login = { login }
  let ghost = { login = "ghost" }
  let login t = t.login
end

module Label = struct
  type t = { name : string }

  let make ~name = { name }
  let name t = t.name
end

module Comment = struct
  type t = {
    author : Author.t;
    body_text : string;
    created_at : string;
    updated_at : string;
  }

  let make ~author ~body_text ~created_at ~updated_at =
    { author; body_text; created_at; updated_at }

  let author t = t.author
  let body_text t = t.body_text
  let created_at t = t.created_at
  let updated_at t = t.updated_at
end

module Timeline_item = struct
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

  let created_at = function
    | Issue_comment { created_at } -> Some created_at
    | Labeled_event { created_at } -> Some created_at
    | Unlabeled_event { created_at } -> Some created_at
    | Closed_event { created_at } -> Some created_at
    | Reopened_event { created_at } -> Some created_at
    | Pr_commit { committed_date } -> Some committed_date
    | Pr_review { created_at } -> Some created_at
    | Merged_event { created_at } -> Some created_at
    | Unknown -> None
end

module Issue_node = struct
  type t = {
    number : int;
    title : string;
    url : string;
    created_at : string;
    updated_at : string;
    closed_at : string option;
    body_text : string;
    state : string;
    author : Author.t;
    labels : Label.t list;
    comments : Comment.t list;
    comments_total_count : int;
    timeline_items : Timeline_item.t list;
  }

  let make ~number ~title ~url ~created_at ~updated_at ~closed_at ~body_text
      ~state ~author ~labels ~comments ~comments_total_count ~timeline_items =
    {
      number;
      title;
      url;
      created_at;
      updated_at;
      closed_at;
      body_text;
      state;
      author;
      labels;
      comments;
      comments_total_count;
      timeline_items;
    }

  let number t = t.number
  let title t = t.title
  let url t = t.url
  let created_at t = t.created_at
  let updated_at t = t.updated_at
  let closed_at t = t.closed_at
  let body_text t = t.body_text
  let state t = t.state
  let author t = t.author
  let labels t = t.labels
  let comments t = t.comments
  let comments_total_count t = t.comments_total_count
  let timeline_items t = t.timeline_items
end

module Pr_node = struct
  type t = {
    number : int;
    title : string;
    url : string;
    created_at : string;
    updated_at : string;
    closed_at : string option;
    merged_at : string option;
    body_text : string;
    state : string;
    additions : int;
    deletions : int;
    changed_files : int;
    mergeable : string;
    is_draft : bool;
    author : Author.t;
    labels : Label.t list;
    comments : Comment.t list;
    comments_total_count : int;
    timeline_items : Timeline_item.t list;
  }

  let make ~number ~title ~url ~created_at ~updated_at ~closed_at ~merged_at
      ~body_text ~state ~additions ~deletions ~changed_files ~mergeable
      ~is_draft ~author ~labels ~comments ~comments_total_count ~timeline_items
      =
    {
      number;
      title;
      url;
      created_at;
      updated_at;
      closed_at;
      merged_at;
      body_text;
      state;
      additions;
      deletions;
      changed_files;
      mergeable;
      is_draft;
      author;
      labels;
      comments;
      comments_total_count;
      timeline_items;
    }

  let number t = t.number
  let title t = t.title
  let url t = t.url
  let created_at t = t.created_at
  let updated_at t = t.updated_at
  let closed_at t = t.closed_at
  let merged_at t = t.merged_at
  let body_text t = t.body_text
  let state t = t.state
  let additions t = t.additions
  let deletions t = t.deletions
  let changed_files t = t.changed_files
  let mergeable t = t.mergeable
  let is_draft t = t.is_draft
  let author t = t.author
  let labels t = t.labels
  let comments t = t.comments
  let comments_total_count t = t.comments_total_count
  let timeline_items t = t.timeline_items
end

module Issues_connection = struct
  type t = { page_info : Page_info.t; nodes : Issue_node.t list }

  let make ~page_info ~nodes = { page_info; nodes }
  let page_info t = t.page_info
  let nodes t = t.nodes
end

module Prs_connection = struct
  type t = { page_info : Page_info.t; nodes : Pr_node.t list }

  let make ~page_info ~nodes = { page_info; nodes }
  let page_info t = t.page_info
  let nodes t = t.nodes
end

module Discussion_node = struct
  type t = {
    number : int;
    title : string;
    url : string;
    updated_at : string;
    body_text : string;
    author : Author.t;
    category : string;
    comments_count : int;
    answered : bool;
  }

  let make ~number ~title ~url ~updated_at ~body_text ~author ~category
      ~comments_count ~answered =
    {
      number;
      title;
      url;
      updated_at;
      body_text;
      author;
      category;
      comments_count;
      answered;
    }

  let number t = t.number
  let title t = t.title
  let url t = t.url
  let updated_at t = t.updated_at
  let body_text t = t.body_text
  let author t = t.author
  let category t = t.category
  let comments_count t = t.comments_count
  let answered t = t.answered
end

module Repository_response = struct
  type t = {
    issues : Issues_connection.t;
    pull_requests : Prs_connection.t;
  }

  let make ~issues ~pull_requests = { issues; pull_requests }
  let issues t = t.issues
  let pull_requests t = t.pull_requests
end

module Discussions_response = struct
  type t = { discussions : Discussion_node.t list }

  let make ~discussions = { discussions }
  let discussions t = t.discussions
end
