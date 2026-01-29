(*---------------------------------------------------------------------------
   Copyright (c) 2026 Anil Madhavapeddy <anil@recoil.org>. All rights reserved.
   SPDX-License-Identifier: ISC
  ---------------------------------------------------------------------------*)

module G = Graphql_types

let timestamp_in_week week timestamp = Week.contains_timestamp week timestamp

let any_timeline_event_in_week week items =
  List.exists
    (fun item ->
      match G.Timeline_item.created_at item with
      | Some ts -> timestamp_in_week week ts
      | None -> false)
    items

let issue_active_in_week ~week issue =
  timestamp_in_week week (G.Issue_node.created_at issue)
  || timestamp_in_week week (G.Issue_node.updated_at issue)
  || any_timeline_event_in_week week (G.Issue_node.timeline_items issue)

let pr_active_in_week ~week pr =
  timestamp_in_week week (G.Pr_node.created_at pr)
  || timestamp_in_week week (G.Pr_node.updated_at pr)
  || (match G.Pr_node.merged_at pr with
     | Some ts -> timestamp_in_week week ts
     | None -> false)
  || any_timeline_event_in_week week (G.Pr_node.timeline_items pr)

let discussion_active_in_week ~week discussion =
  timestamp_in_week week (G.Discussion_node.updated_at discussion)

let string_equal_ci a b = String.lowercase_ascii a = String.lowercase_ascii b

let has_label name issue =
  List.exists
    (fun label -> string_equal_ci name (G.Label.name label))
    (G.Issue_node.labels issue)

let has_label_pr name pr =
  List.exists
    (fun label -> string_equal_ci name (G.Label.name label))
    (G.Pr_node.labels pr)

let good_first_issue_labels =
  [
    "good first issue";
    "good-first-issue";
    "beginner";
    "beginner-friendly";
    "easy";
    "help wanted";
  ]

let is_good_first_issue issue =
  List.exists (fun label_name -> has_label label_name issue) good_first_issue_labels
