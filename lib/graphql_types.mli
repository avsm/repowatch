(*---------------------------------------------------------------------------
   Copyright (c) 2026 Anil Madhavapeddy <anil@recoil.org>. All rights reserved.
   SPDX-License-Identifier: ISC
  ---------------------------------------------------------------------------*)

(** GraphQL response types for GitHub API.

    This module defines types for decoding GitHub GraphQL API responses for
    issues, pull requests, and discussions queries. *)

(** {1 Pagination} *)

module Page_info : sig
  type t
  (** Pagination information from a GraphQL connection. *)

  val make : has_next_page:bool -> end_cursor:string option -> t
  (** Create pagination info. *)

  val has_next_page : t -> bool
  (** Whether there are more pages available. *)

  val end_cursor : t -> string option
  (** Cursor for fetching the next page, if any. *)
end

(** {1 User Information} *)

module Author : sig
  type t
  (** A GitHub user or organization. *)

  val make : login:string -> t
  (** Create an author. *)

  val ghost : t
  (** The "ghost" author, used when the original author has been deleted. *)

  val login : t -> string
  (** The user's login name. Returns "ghost" for deleted users. *)
end

(** {1 Labels} *)

module Label : sig
  type t
  (** A GitHub issue or PR label. *)

  val make : name:string -> t
  (** Create a label. *)

  val name : t -> string
  (** The label name. *)
end

(** {1 Comments} *)

module Comment : sig
  type t
  (** A comment on an issue, PR, or discussion. *)

  val make :
    author:Author.t ->
    body_text:string ->
    created_at:string ->
    updated_at:string ->
    t
  (** Create a comment. *)

  val author : t -> Author.t
  (** The comment author. *)

  val body_text : t -> string
  (** The plain text body of the comment. *)

  val created_at : t -> string
  (** When the comment was created (ISO 8601). *)

  val updated_at : t -> string
  (** When the comment was last updated (ISO 8601). *)
end

(** {1 Timeline Events} *)

module Timeline_item : sig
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
        (** Timeline events from an issue or PR.

      These track activity that may have occurred during a given week,
      enabling filtering of items by their recent activity. *)

  val created_at : t -> string option
  (** Extract the timestamp from any timeline item, if present. *)
end

(** {1 Issues} *)

module Issue_node : sig
  type t
  (** A GitHub issue from the GraphQL API. *)

  val make :
    number:int ->
    title:string ->
    url:string ->
    created_at:string ->
    updated_at:string ->
    closed_at:string option ->
    body_text:string ->
    state:string ->
    author:Author.t ->
    labels:Label.t list ->
    comments:Comment.t list ->
    comments_total_count:int ->
    timeline_items:Timeline_item.t list ->
    t
  (** Create an issue node. *)

  val number : t -> int
  (** The issue number. *)

  val title : t -> string
  (** The issue title. *)

  val url : t -> string
  (** URL to the issue on GitHub. *)

  val created_at : t -> string
  (** When the issue was created (ISO 8601). *)

  val updated_at : t -> string
  (** When the issue was last updated (ISO 8601). *)

  val closed_at : t -> string option
  (** When the issue was closed, if closed. *)

  val body_text : t -> string
  (** The plain text body of the issue. *)

  val state : t -> string
  (** The issue state: "OPEN" or "CLOSED". *)

  val author : t -> Author.t
  (** The issue author. *)

  val labels : t -> Label.t list
  (** Labels applied to the issue. *)

  val comments : t -> Comment.t list
  (** Recent comments on the issue. *)

  val comments_total_count : t -> int
  (** Total number of comments. *)

  val timeline_items : t -> Timeline_item.t list
  (** Recent timeline events. *)
end

(** {1 Pull Requests} *)

module Pr_node : sig
  type t
  (** A GitHub pull request from the GraphQL API. *)

  val make :
    number:int ->
    title:string ->
    url:string ->
    created_at:string ->
    updated_at:string ->
    closed_at:string option ->
    merged_at:string option ->
    body_text:string ->
    state:string ->
    additions:int ->
    deletions:int ->
    changed_files:int ->
    mergeable:string ->
    is_draft:bool ->
    author:Author.t ->
    labels:Label.t list ->
    comments:Comment.t list ->
    comments_total_count:int ->
    timeline_items:Timeline_item.t list ->
    t
  (** Create a PR node. *)

  val number : t -> int
  (** The PR number. *)

  val title : t -> string
  (** The PR title. *)

  val url : t -> string
  (** URL to the PR on GitHub. *)

  val created_at : t -> string
  (** When the PR was created (ISO 8601). *)

  val updated_at : t -> string
  (** When the PR was last updated (ISO 8601). *)

  val closed_at : t -> string option
  (** When the PR was closed, if closed. *)

  val merged_at : t -> string option
  (** When the PR was merged, if merged. *)

  val body_text : t -> string
  (** The plain text body of the PR. *)

  val state : t -> string
  (** The PR state: "OPEN", "CLOSED", or "MERGED". *)

  val additions : t -> int
  (** Lines added. *)

  val deletions : t -> int
  (** Lines deleted. *)

  val changed_files : t -> int
  (** Number of files changed. *)

  val mergeable : t -> string
  (** Mergeable state: "MERGEABLE", "CONFLICTING", or "UNKNOWN". *)

  val is_draft : t -> bool
  (** Whether this is a draft PR. *)

  val author : t -> Author.t
  (** The PR author. *)

  val labels : t -> Label.t list
  (** Labels applied to the PR. *)

  val comments : t -> Comment.t list
  (** Recent comments on the PR. *)

  val comments_total_count : t -> int
  (** Total number of comments. *)

  val timeline_items : t -> Timeline_item.t list
  (** Recent timeline events. *)
end

(** {1 Connections (Paginated Lists)} *)

module Issues_connection : sig
  type t
  (** A paginated list of issues. *)

  val make : page_info:Page_info.t -> nodes:Issue_node.t list -> t
  (** Create an issues connection. *)

  val page_info : t -> Page_info.t
  (** Pagination information. *)

  val nodes : t -> Issue_node.t list
  (** The issues in this page. *)
end

module Prs_connection : sig
  type t
  (** A paginated list of pull requests. *)

  val make : page_info:Page_info.t -> nodes:Pr_node.t list -> t
  (** Create a PRs connection. *)

  val page_info : t -> Page_info.t
  (** Pagination information. *)

  val nodes : t -> Pr_node.t list
  (** The PRs in this page. *)
end

(** {1 Discussions} *)

module Discussion_node : sig
  type t
  (** A GitHub discussion from the GraphQL API. *)

  val make :
    number:int ->
    title:string ->
    url:string ->
    updated_at:string ->
    body_text:string ->
    author:Author.t ->
    category:string ->
    comments_count:int ->
    answered:bool ->
    t
  (** Create a discussion node. *)

  val number : t -> int
  (** The discussion number. *)

  val title : t -> string
  (** The discussion title. *)

  val url : t -> string
  (** URL to the discussion on GitHub. *)

  val updated_at : t -> string
  (** When the discussion was last updated (ISO 8601). *)

  val body_text : t -> string
  (** The plain text body of the discussion. *)

  val author : t -> Author.t
  (** The discussion author. *)

  val category : t -> string
  (** The discussion category name. *)

  val comments_count : t -> int
  (** Number of comments. *)

  val answered : t -> bool
  (** Whether the discussion has an accepted answer. *)
end

(** {1 API Responses} *)

module Repository_response : sig
  type t
  (** Response from the issues/PRs GraphQL query. *)

  val make : issues:Issues_connection.t -> pull_requests:Prs_connection.t -> t
  (** Create a repository response. *)

  val issues : t -> Issues_connection.t
  (** The issues connection. *)

  val pull_requests : t -> Prs_connection.t
  (** The pull requests connection. *)
end

module Discussions_response : sig
  type t
  (** Response from the discussions GraphQL query. *)

  val make : discussions:Discussion_node.t list -> t
  (** Create a discussions response. *)

  val discussions : t -> Discussion_node.t list
  (** The discussions list. *)
end
