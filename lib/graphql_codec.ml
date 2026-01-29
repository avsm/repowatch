(*---------------------------------------------------------------------------
   Copyright (c) 2026 Anil Madhavapeddy <anil@recoil.org>. All rights reserved.
   SPDX-License-Identifier: ISC
  ---------------------------------------------------------------------------*)

module G = Graphql_types

(* Helper for nullable strings *)
let nullable_string = Jsont.option Jsont.string

(* Helper for nullable integers that default to 0 *)
let nullable_int_zero =
  Jsont.map
    ~dec:(fun v -> Option.value v ~default:0)
    ~enc:(fun v -> Some v)
    (Jsont.option Jsont.int)

let page_info =
  Jsont.Object.map ~kind:"PageInfo"
    (fun has_next_page end_cursor -> G.Page_info.make ~has_next_page ~end_cursor)
  |> Jsont.Object.mem "hasNextPage" Jsont.bool ~enc:G.Page_info.has_next_page
  |> Jsont.Object.mem "endCursor" nullable_string ~dec_absent:None
       ~enc:G.Page_info.end_cursor
  |> Jsont.Object.finish

(* Author can be null in GitHub responses (deleted users become "ghost") *)
let author_inner =
  Jsont.Object.map ~kind:"Author" (fun login -> G.Author.make ~login)
  |> Jsont.Object.mem "login" Jsont.string ~enc:G.Author.login
  |> Jsont.Object.finish

let author =
  Jsont.map
    ~dec:(fun opt -> Option.value opt ~default:G.Author.ghost)
    ~enc:(fun a -> if G.Author.login a = "ghost" then None else Some a)
    (Jsont.option author_inner)

let label =
  Jsont.Object.map ~kind:"Label" (fun name -> G.Label.make ~name)
  |> Jsont.Object.mem "name" Jsont.string ~enc:G.Label.name
  |> Jsont.Object.finish

let comment =
  Jsont.Object.map ~kind:"Comment" (fun author body_text created_at updated_at ->
      G.Comment.make ~author ~body_text ~created_at ~updated_at)
  |> Jsont.Object.mem "author" author ~enc:G.Comment.author
  |> Jsont.Object.mem "bodyText" Jsont.string ~enc:G.Comment.body_text
  |> Jsont.Object.mem "createdAt" Jsont.string ~enc:G.Comment.created_at
  |> Jsont.Object.mem "updatedAt" Jsont.string ~enc:G.Comment.updated_at
  |> Jsont.Object.finish

(* Codec for the nested commit object in PullRequestCommit timeline events *)
let commit_committed_date =
  Jsont.Object.map ~kind:"Commit" (fun committed_date -> committed_date)
  |> Jsont.Object.mem "committedDate" nullable_string ~dec_absent:None
       ~enc:(fun s -> s)
  |> Jsont.Object.finish

(* Timeline items use __typename to discriminate between types *)
let timeline_item =
  let open G.Timeline_item in
  (* Helper to decode based on __typename *)
  Jsont.Object.map ~kind:"TimelineItem"
    (fun typename created_at committed_date ->
      match typename with
      | "IssueComment" ->
          Issue_comment { created_at = Option.value created_at ~default:"" }
      | "LabeledEvent" ->
          Labeled_event { created_at = Option.value created_at ~default:"" }
      | "UnlabeledEvent" ->
          Unlabeled_event { created_at = Option.value created_at ~default:"" }
      | "ClosedEvent" ->
          Closed_event { created_at = Option.value created_at ~default:"" }
      | "ReopenedEvent" ->
          Reopened_event { created_at = Option.value created_at ~default:"" }
      | "PullRequestCommit" ->
          let date =
            Option.bind committed_date Fun.id |> Option.value ~default:""
          in
          Pr_commit { committed_date = date }
      | "PullRequestReview" ->
          Pr_review { created_at = Option.value created_at ~default:"" }
      | "MergedEvent" ->
          Merged_event { created_at = Option.value created_at ~default:"" }
      | _ -> Unknown)
  |> Jsont.Object.mem "__typename" Jsont.string ~enc:(fun item ->
         match item with
         | Issue_comment _ -> "IssueComment"
         | Labeled_event _ -> "LabeledEvent"
         | Unlabeled_event _ -> "UnlabeledEvent"
         | Closed_event _ -> "ClosedEvent"
         | Reopened_event _ -> "ReopenedEvent"
         | Pr_commit _ -> "PullRequestCommit"
         | Pr_review _ -> "PullRequestReview"
         | Merged_event _ -> "MergedEvent"
         | Unknown -> "Unknown")
  |> Jsont.Object.mem "createdAt" nullable_string ~dec_absent:None
       ~enc:(fun item ->
         match item with
         | Issue_comment { created_at }
         | Labeled_event { created_at }
         | Unlabeled_event { created_at }
         | Closed_event { created_at }
         | Reopened_event { created_at }
         | Pr_review { created_at }
         | Merged_event { created_at } ->
             Some created_at
         | Pr_commit _ | Unknown -> None)
  |> Jsont.Object.mem "commit" (Jsont.option commit_committed_date)
       ~dec_absent:None
       ~enc:(fun item ->
         match item with
         | Pr_commit { committed_date } -> Some (Some committed_date)
         | _ -> None)
  |> Jsont.Object.finish

(* Labels connection - extract nodes *)
let labels_nodes =
  Jsont.Object.map ~kind:"LabelsConnection" (fun labels -> labels)
  |> Jsont.Object.mem "nodes" (Jsont.list label) ~enc:(fun x -> x)
  |> Jsont.Object.finish

(* Comments connection - extract nodes and totalCount *)
let comments_connection =
  Jsont.Object.map ~kind:"CommentsConnection"
    (fun total_count nodes -> (total_count, nodes))
  |> Jsont.Object.mem "totalCount" Jsont.int ~enc:fst
  |> Jsont.Object.mem "nodes" (Jsont.list comment) ~enc:snd
  |> Jsont.Object.finish

(* Timeline items connection - extract nodes *)
let timeline_nodes =
  Jsont.Object.map ~kind:"TimelineConnection" (fun items -> items)
  |> Jsont.Object.mem "nodes" (Jsont.list timeline_item) ~enc:(fun x -> x)
  |> Jsont.Object.finish

let issue_node =
  Jsont.Object.map ~kind:"IssueNode"
    (fun number title url created_at updated_at closed_at body_text state author
         labels (comments_total_count, comments) timeline_items ->
      G.Issue_node.make ~number ~title ~url ~created_at ~updated_at ~closed_at
        ~body_text ~state ~author ~labels ~comments ~comments_total_count
        ~timeline_items)
  |> Jsont.Object.mem "number" Jsont.int ~enc:G.Issue_node.number
  |> Jsont.Object.mem "title" Jsont.string ~enc:G.Issue_node.title
  |> Jsont.Object.mem "url" Jsont.string ~enc:G.Issue_node.url
  |> Jsont.Object.mem "createdAt" Jsont.string ~enc:G.Issue_node.created_at
  |> Jsont.Object.mem "updatedAt" Jsont.string ~enc:G.Issue_node.updated_at
  |> Jsont.Object.mem "closedAt" nullable_string ~dec_absent:None
       ~enc:G.Issue_node.closed_at
  |> Jsont.Object.mem "bodyText" Jsont.string ~enc:G.Issue_node.body_text
  |> Jsont.Object.mem "state" Jsont.string ~enc:G.Issue_node.state
  |> Jsont.Object.mem "author" author ~enc:G.Issue_node.author
  |> Jsont.Object.mem "labels" labels_nodes ~enc:G.Issue_node.labels
  |> Jsont.Object.mem "comments" comments_connection
       ~enc:(fun n ->
         (G.Issue_node.comments_total_count n, G.Issue_node.comments n))
  |> Jsont.Object.mem "timelineItems" timeline_nodes
       ~enc:G.Issue_node.timeline_items
  |> Jsont.Object.finish

let pr_node =
  Jsont.Object.map ~kind:"PrNode"
    (fun number title url created_at updated_at closed_at merged_at body_text
         state additions deletions changed_files mergeable is_draft author labels
         (comments_total_count, comments) timeline_items ->
      G.Pr_node.make ~number ~title ~url ~created_at ~updated_at ~closed_at
        ~merged_at ~body_text ~state ~additions ~deletions ~changed_files
        ~mergeable ~is_draft ~author ~labels ~comments ~comments_total_count
        ~timeline_items)
  |> Jsont.Object.mem "number" Jsont.int ~enc:G.Pr_node.number
  |> Jsont.Object.mem "title" Jsont.string ~enc:G.Pr_node.title
  |> Jsont.Object.mem "url" Jsont.string ~enc:G.Pr_node.url
  |> Jsont.Object.mem "createdAt" Jsont.string ~enc:G.Pr_node.created_at
  |> Jsont.Object.mem "updatedAt" Jsont.string ~enc:G.Pr_node.updated_at
  |> Jsont.Object.mem "closedAt" nullable_string ~dec_absent:None
       ~enc:G.Pr_node.closed_at
  |> Jsont.Object.mem "mergedAt" nullable_string ~dec_absent:None
       ~enc:G.Pr_node.merged_at
  |> Jsont.Object.mem "bodyText" Jsont.string ~enc:G.Pr_node.body_text
  |> Jsont.Object.mem "state" Jsont.string ~enc:G.Pr_node.state
  |> Jsont.Object.mem "additions" nullable_int_zero ~enc:G.Pr_node.additions
  |> Jsont.Object.mem "deletions" nullable_int_zero ~enc:G.Pr_node.deletions
  |> Jsont.Object.mem "changedFiles" nullable_int_zero
       ~enc:G.Pr_node.changed_files
  |> Jsont.Object.mem "mergeable" Jsont.string ~enc:G.Pr_node.mergeable
  |> Jsont.Object.mem "isDraft" Jsont.bool ~enc:G.Pr_node.is_draft
  |> Jsont.Object.mem "author" author ~enc:G.Pr_node.author
  |> Jsont.Object.mem "labels" labels_nodes ~enc:G.Pr_node.labels
  |> Jsont.Object.mem "comments" comments_connection
       ~enc:(fun n -> (G.Pr_node.comments_total_count n, G.Pr_node.comments n))
  |> Jsont.Object.mem "timelineItems" timeline_nodes
       ~enc:G.Pr_node.timeline_items
  |> Jsont.Object.finish

let issues_connection =
  Jsont.Object.map ~kind:"IssuesConnection"
    (fun page_info nodes -> G.Issues_connection.make ~page_info ~nodes)
  |> Jsont.Object.mem "pageInfo" page_info ~enc:G.Issues_connection.page_info
  |> Jsont.Object.mem "nodes" (Jsont.list issue_node)
       ~enc:G.Issues_connection.nodes
  |> Jsont.Object.finish

let prs_connection =
  Jsont.Object.map ~kind:"PrsConnection"
    (fun page_info nodes -> G.Prs_connection.make ~page_info ~nodes)
  |> Jsont.Object.mem "pageInfo" page_info ~enc:G.Prs_connection.page_info
  |> Jsont.Object.mem "nodes" (Jsont.list pr_node) ~enc:G.Prs_connection.nodes
  |> Jsont.Object.finish

(* Category is a nested object with just a name *)
let category_name =
  Jsont.Object.map ~kind:"Category" (fun name -> name)
  |> Jsont.Object.mem "name" Jsont.string ~enc:(fun x -> x)
  |> Jsont.Object.finish

(* Comments for discussion is just totalCount *)
let discussion_comments_count =
  Jsont.Object.map ~kind:"DiscussionComments" (fun count -> count)
  |> Jsont.Object.mem "totalCount" Jsont.int ~enc:(fun x -> x)
  |> Jsont.Object.finish

let discussion_node =
  Jsont.Object.map ~kind:"DiscussionNode"
    (fun number title url updated_at body_text author category comments_count
         answer_chosen_at ->
      let answered = Option.is_some answer_chosen_at in
      G.Discussion_node.make ~number ~title ~url ~updated_at ~body_text ~author
        ~category ~comments_count ~answered)
  |> Jsont.Object.mem "number" Jsont.int ~enc:G.Discussion_node.number
  |> Jsont.Object.mem "title" Jsont.string ~enc:G.Discussion_node.title
  |> Jsont.Object.mem "url" Jsont.string ~enc:G.Discussion_node.url
  |> Jsont.Object.mem "updatedAt" Jsont.string ~enc:G.Discussion_node.updated_at
  |> Jsont.Object.mem "bodyText" Jsont.string ~enc:G.Discussion_node.body_text
  |> Jsont.Object.mem "author" author ~enc:G.Discussion_node.author
  |> Jsont.Object.mem "category" category_name ~enc:G.Discussion_node.category
  |> Jsont.Object.mem "comments" discussion_comments_count
       ~enc:G.Discussion_node.comments_count
  |> Jsont.Object.mem "answerChosenAt" nullable_string ~dec_absent:None
       ~enc:(fun d -> if G.Discussion_node.answered d then Some "" else None)
  |> Jsont.Object.finish

(* Repository wrapper for issues/PRs query *)
let repository_inner =
  Jsont.Object.map ~kind:"Repository"
    (fun issues pull_requests ->
      G.Repository_response.make ~issues ~pull_requests)
  |> Jsont.Object.mem "issues" issues_connection
       ~enc:G.Repository_response.issues
  |> Jsont.Object.mem "pullRequests" prs_connection
       ~enc:G.Repository_response.pull_requests
  |> Jsont.Object.finish

(* Data wrapper for issues/PRs response *)
let data_repository =
  Jsont.Object.map ~kind:"DataRepository" (fun repo -> repo)
  |> Jsont.Object.mem "repository" repository_inner ~enc:(fun x -> x)
  |> Jsont.Object.finish

let repository_response =
  Jsont.Object.map ~kind:"RepositoryResponse" (fun data -> data)
  |> Jsont.Object.mem "data" data_repository ~enc:(fun x -> x)
  |> Jsont.Object.finish

(* Discussions connection wrapper *)
let discussions_nodes =
  Jsont.Object.map ~kind:"DiscussionsConnection" (fun nodes -> nodes)
  |> Jsont.Object.mem "nodes" (Jsont.list discussion_node) ~enc:(fun x -> x)
  |> Jsont.Object.finish

(* Repository wrapper for discussions query *)
let repository_discussions_inner =
  Jsont.Object.map ~kind:"RepositoryDiscussions"
    (fun discussions -> G.Discussions_response.make ~discussions)
  |> Jsont.Object.mem "discussions" discussions_nodes
       ~enc:G.Discussions_response.discussions
  |> Jsont.Object.finish

(* Data wrapper for discussions response *)
let data_discussions =
  Jsont.Object.map ~kind:"DataDiscussions" (fun repo -> repo)
  |> Jsont.Object.mem "repository" repository_discussions_inner ~enc:(fun x -> x)
  |> Jsont.Object.finish

let discussions_response =
  Jsont.Object.map ~kind:"DiscussionsResponse" (fun data -> data)
  |> Jsont.Object.mem "data" data_discussions ~enc:(fun x -> x)
  |> Jsont.Object.finish

let decode_repository_response s =
  Jsont_bytesrw.decode_string repository_response s

let decode_discussions_response s =
  Jsont_bytesrw.decode_string discussions_response s
