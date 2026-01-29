(*---------------------------------------------------------------------------
   Copyright (c) 2026 Anil Madhavapeddy <anil@recoil.org>. All rights reserved.
   SPDX-License-Identifier: ISC
  ---------------------------------------------------------------------------*)

type query_variables = {
  owner : string;
  name : string;
  issues_after : string option;
  prs_after : string option;
}

let issues_prs_query =
  {|query($owner: String!, $name: String!, $issuesAfter: String, $prsAfter: String) {
  repository(owner: $owner, name: $name) {
    issues(first: 25, after: $issuesAfter, orderBy: {field: UPDATED_AT, direction: DESC}) {
      pageInfo {
        hasNextPage
        endCursor
      }
      nodes {
        number
        title
        url
        createdAt
        updatedAt
        closedAt
        bodyText
        state
        author {
          login
        }
        labels(first: 20) {
          nodes {
            name
          }
        }
        comments(first: 10, orderBy: {field: UPDATED_AT, direction: DESC}) {
          totalCount
          nodes {
            author {
              login
            }
            bodyText
            createdAt
            updatedAt
          }
        }
        timelineItems(first: 100, itemTypes: [ISSUE_COMMENT, LABELED_EVENT, UNLABELED_EVENT, CLOSED_EVENT, REOPENED_EVENT]) {
          nodes {
            __typename
            ... on IssueComment {
              createdAt
            }
            ... on LabeledEvent {
              createdAt
            }
            ... on UnlabeledEvent {
              createdAt
            }
            ... on ClosedEvent {
              createdAt
            }
            ... on ReopenedEvent {
              createdAt
            }
          }
        }
      }
    }
    pullRequests(first: 25, after: $prsAfter, orderBy: {field: UPDATED_AT, direction: DESC}) {
      pageInfo {
        hasNextPage
        endCursor
      }
      nodes {
        number
        title
        url
        createdAt
        updatedAt
        closedAt
        mergedAt
        bodyText
        state
        additions
        deletions
        changedFiles
        mergeable
        isDraft
        author {
          login
        }
        labels(first: 20) {
          nodes {
            name
          }
        }
        comments(first: 10, orderBy: {field: UPDATED_AT, direction: DESC}) {
          totalCount
          nodes {
            author {
              login
            }
            bodyText
            createdAt
            updatedAt
          }
        }
        timelineItems(first: 100, itemTypes: [PULL_REQUEST_COMMIT, PULL_REQUEST_REVIEW, ISSUE_COMMENT, CLOSED_EVENT, REOPENED_EVENT, MERGED_EVENT]) {
          nodes {
            __typename
            ... on PullRequestCommit {
              commit {
                committedDate
              }
            }
            ... on PullRequestReview {
              createdAt
            }
            ... on IssueComment {
              createdAt
            }
            ... on ClosedEvent {
              createdAt
            }
            ... on ReopenedEvent {
              createdAt
            }
            ... on MergedEvent {
              createdAt
            }
          }
        }
      }
    }
  }
}|}

let discussions_query =
  {|query($owner: String!, $name: String!) {
  repository(owner: $owner, name: $name) {
    discussions(first: 100, orderBy: {field: UPDATED_AT, direction: DESC}) {
      nodes {
        number
        title
        url
        updatedAt
        bodyText
        author {
          login
        }
        category {
          name
        }
        comments {
          totalCount
        }
        answerChosenAt
      }
    }
  }
}|}

(* JSON escape a string *)
let escape_json_string s =
  let b = Buffer.create (String.length s * 2) in
  String.iter
    (function
      | '"' -> Buffer.add_string b "\\\""
      | '\\' -> Buffer.add_string b "\\\\"
      | '\n' -> Buffer.add_string b "\\n"
      | '\r' -> Buffer.add_string b "\\r"
      | '\t' -> Buffer.add_string b "\\t"
      | c when Char.code c < 32 ->
          Buffer.add_string b (Printf.sprintf "\\u%04x" (Char.code c))
      | c -> Buffer.add_char b c)
    s;
  Buffer.contents b

let variables_to_json vars =
  let add_if_some key opt acc =
    match opt with
    | Some v -> (key, Jsont.Json.string v) :: acc
    | None -> acc
  in
  [ ("owner", Jsont.Json.string vars.owner); ("name", Jsont.Json.string vars.name) ]
  |> add_if_some "issuesAfter" vars.issues_after
  |> add_if_some "prsAfter" vars.prs_after

let build_request_body ~query ~variables =
  (* Build the JSON manually for efficiency and control *)
  let vars_json =
    let parts =
      let base =
        [
          Printf.sprintf "\"owner\": \"%s\"" (escape_json_string variables.owner);
          Printf.sprintf "\"name\": \"%s\"" (escape_json_string variables.name);
        ]
      in
      let with_issues =
        match variables.issues_after with
        | Some cursor ->
            base
            @ [ Printf.sprintf "\"issuesAfter\": \"%s\""
                  (escape_json_string cursor) ]
        | None -> base
      in
      match variables.prs_after with
      | Some cursor ->
          with_issues
          @ [ Printf.sprintf "\"prsAfter\": \"%s\"" (escape_json_string cursor) ]
      | None -> with_issues
    in
    "{" ^ String.concat ", " parts ^ "}"
  in
  Printf.sprintf "{\"query\": \"%s\", \"variables\": %s}"
    (escape_json_string query) vars_json
