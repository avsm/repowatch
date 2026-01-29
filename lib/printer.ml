(*---------------------------------------------------------------------------
   Copyright (c) 2026 Anil Madhavapeddy <anil@recoil.org>. All rights reserved.
   SPDX-License-Identifier: ISC
  ---------------------------------------------------------------------------*)

let truncate_string max_len s =
  if String.length s <= max_len then s
  else String.sub s 0 (max_len - 3) ^ "..."

let pp_metadata ppf m =
  let open Types.Metadata in
  Fmt.pf ppf "@[<v>Repository: %s@,Year: %d, Week: %d@,Period: %s to %s@,Cached: %s@]"
    (repo m) (year m) (week m) (week_start m) (week_end m) (cached_at m)

let pp_labels ppf labels =
  if labels = [] then ()
  else Fmt.pf ppf " [%a]" Fmt.(list ~sep:(any ", ") string) labels

let pp_issue ppf i =
  let open Types.Issue in
  Fmt.pf ppf "@[<v>#%d %s@,  Author: @%s@,  State: %s%a@,  Created: %s@,  Updated: %s%a@]"
    (id i) (title i) (user i) (state i) pp_labels (labels i)
    (created_at i) (updated_at i)
    (fun ppf -> function
      | Some ca -> Fmt.pf ppf "@,  Closed: %s" ca
      | None -> ())
    (closed_at i)

let pp_issue_short ppf i =
  let open Types.Issue in
  let state_mark = if state i = "open" then "o" else "x" in
  Fmt.pf ppf "[%s] #%-5d %-60s @%s"
    state_mark (id i) (truncate_string 60 (title i)) (user i)

let pp_pr ppf p =
  let open Types.Pr in
  Fmt.pf ppf
    "@[<v>#%d %s%s@,  Author: @%s@,  State: %s%a@,  +%d -%d (%d files)@,  \
     Mergeable: %s@,  Created: %s@,  Updated: %s%a%a@]"
    (id p) (title p) (if draft p then " [DRAFT]" else "")
    (user p) (state p) pp_labels (labels p)
    (additions p) (deletions p) (changed_files p)
    (mergeable p) (created_at p) (updated_at p)
    (fun ppf -> function
      | Some ca -> Fmt.pf ppf "@,  Closed: %s" ca
      | None -> ())
    (closed_at p)
    (fun ppf -> function
      | Some ma -> Fmt.pf ppf "@,  Merged: %s" ma
      | None -> ())
    (merged_at p)

let pp_pr_short ppf p =
  let open Types.Pr in
  let state_mark =
    match merged_at p with
    | Some _ -> "M"
    | None -> if state p = "open" then "o" else "x"
  in
  let draft_mark = if draft p then "D" else " " in
  Fmt.pf ppf "[%s%s] #%-5d +%-5d -%-5d %-50s @%s"
    state_mark draft_mark (id p) (additions p) (deletions p)
    (truncate_string 50 (title p)) (user p)

let pp_discussion ppf d =
  let open Types.Discussion in
  Fmt.pf ppf "@[<v>#%d %s@,  Author: @%s@,  Category: %s@,  Comments: %d%s@,  Updated: %s@]"
    (id d) (title d) (user d) (category d) (comments d)
    (if answered d then " [ANSWERED]" else "")
    (updated_at d)

let pp_discussion_short ppf d =
  let open Types.Discussion in
  let answered_mark = if answered d then "A" else " " in
  Fmt.pf ppf "[%s] #%-5d %-50s (%s) @%s"
    answered_mark (id d) (truncate_string 50 (title d)) (category d) (user d)

let pp_asset ppf a =
  let open Types.Asset in
  let size_kb = size a / 1024 in
  Fmt.pf ppf "  - %s (%d KB, %d downloads)" (name a) size_kb (download_count a)

let pp_release ppf r =
  let open Types.Release in
  Fmt.pf ppf "@[<v>%s (%s)%s%s@,  Author: @%s@,  Published: %s@,  URL: %s%a@]"
    (tag_name r) (name r)
    (if prerelease r then " [PRE-RELEASE]" else "")
    (if draft r then " [DRAFT]" else "")
    (author r) (published_at r) (html_url r)
    (fun ppf assets ->
      if assets <> [] then
        Fmt.pf ppf "@,  Assets:@,  %a"
          Fmt.(list ~sep:(any "@,  ") pp_asset) assets)
    (assets r)

let pp_release_short ppf r =
  let open Types.Release in
  let marks =
    (if prerelease r then "P" else " ") ^
    (if draft r then "D" else " ")
  in
  Fmt.pf ppf "[%s] %-20s %-40s @%s"
    marks (tag_name r) (truncate_string 40 (name r)) (author r)

let pp_week_summary ppf w =
  let open Types.Week_data in
  let m = metadata w in
  let num_issues = List.length (issues w) in
  let num_prs = List.length (prs w) in
  let num_gfi = List.length (good_first_issues w) in
  let num_discussions = List.length (discussions w) in
  let num_releases = List.length (releases w) in
  let num_users = List.length (users w) in
  Fmt.pf ppf "@[<v>%a@,@,Activity: %d issues, %d PRs, %d discussions, %d releases@,\
              Good first issues: %d@,Active users: %d@]"
    pp_metadata m num_issues num_prs num_discussions num_releases
    num_gfi num_users

let pp_week_data ppf w =
  let open Types.Week_data in
  Fmt.pf ppf "@[<v>%a@,@,"
    pp_week_summary w;
  if issues w <> [] then
    Fmt.pf ppf "Issues:@,  @[<v>%a@]@,@,"
      Fmt.(list ~sep:(any "@,@,  ") pp_issue) (issues w);
  if prs w <> [] then
    Fmt.pf ppf "Pull Requests:@,  @[<v>%a@]@,@,"
      Fmt.(list ~sep:(any "@,@,  ") pp_pr) (prs w);
  if discussions w <> [] then
    Fmt.pf ppf "Discussions:@,  @[<v>%a@]@,@,"
      Fmt.(list ~sep:(any "@,@,  ") pp_discussion) (discussions w);
  if releases w <> [] then
    Fmt.pf ppf "Releases:@,  @[<v>%a@]@,"
      Fmt.(list ~sep:(any "@,@,  ") pp_release) (releases w);
  Fmt.pf ppf "@]"

type stats = {
  total_issues : int;
  open_issues : int;
  closed_issues : int;
  total_prs : int;
  open_prs : int;
  merged_prs : int;
  closed_prs : int;
  draft_prs : int;
  total_discussions : int;
  answered_discussions : int;
  total_releases : int;
  total_users : int;
  total_additions : int;
  total_deletions : int;
  total_files_changed : int;
}

let empty_stats = {
  total_issues = 0;
  open_issues = 0;
  closed_issues = 0;
  total_prs = 0;
  open_prs = 0;
  merged_prs = 0;
  closed_prs = 0;
  draft_prs = 0;
  total_discussions = 0;
  answered_discussions = 0;
  total_releases = 0;
  total_users = 0;
  total_additions = 0;
  total_deletions = 0;
  total_files_changed = 0;
}

let compute_stats w =
  let open Types in
  let issues = Week_data.issues w in
  let prs = Week_data.prs w in
  let discussions = Week_data.discussions w in
  let releases = Week_data.releases w in
  let users = Week_data.users w in
  let open_issues, closed_issues =
    List.fold_left
      (fun (o, c) i ->
        if Issue.state i = "open" then (o + 1, c) else (o, c + 1))
      (0, 0) issues
  in
  let open_prs, merged_prs, closed_prs, draft_prs, additions, deletions, files =
    List.fold_left
      (fun (op, mp, cp, dp, a, d, f) p ->
        let op, mp, cp =
          match Pr.merged_at p with
          | Some _ -> (op, mp + 1, cp)
          | None -> if Pr.state p = "open" then (op + 1, mp, cp) else (op, mp, cp + 1)
        in
        let dp = if Pr.draft p then dp + 1 else dp in
        (op, mp, cp, dp, a + Pr.additions p, d + Pr.deletions p, f + Pr.changed_files p))
      (0, 0, 0, 0, 0, 0, 0) prs
  in
  let answered_discussions =
    List.fold_left
      (fun acc d -> if Discussion.answered d then acc + 1 else acc)
      0 discussions
  in
  {
    total_issues = List.length issues;
    open_issues;
    closed_issues;
    total_prs = List.length prs;
    open_prs;
    merged_prs;
    closed_prs;
    draft_prs;
    total_discussions = List.length discussions;
    answered_discussions;
    total_releases = List.length releases;
    total_users = List.length users;
    total_additions = additions;
    total_deletions = deletions;
    total_files_changed = files;
  }

let aggregate_stats stats_list =
  List.fold_left
    (fun acc s ->
      {
        total_issues = acc.total_issues + s.total_issues;
        open_issues = acc.open_issues + s.open_issues;
        closed_issues = acc.closed_issues + s.closed_issues;
        total_prs = acc.total_prs + s.total_prs;
        open_prs = acc.open_prs + s.open_prs;
        merged_prs = acc.merged_prs + s.merged_prs;
        closed_prs = acc.closed_prs + s.closed_prs;
        draft_prs = acc.draft_prs + s.draft_prs;
        total_discussions = acc.total_discussions + s.total_discussions;
        answered_discussions = acc.answered_discussions + s.answered_discussions;
        total_releases = acc.total_releases + s.total_releases;
        total_users = acc.total_users + s.total_users;
        total_additions = acc.total_additions + s.total_additions;
        total_deletions = acc.total_deletions + s.total_deletions;
        total_files_changed = acc.total_files_changed + s.total_files_changed;
      })
    empty_stats stats_list

let pp_stats ppf s =
  Fmt.pf ppf "@[<v>\
    Issues:      %d total (%d open, %d closed)@,\
    Pull Reqs:   %d total (%d open, %d merged, %d closed, %d draft)@,\
    Discussions: %d total (%d answered)@,\
    Releases:    %d@,\
    Users:       %d@,\
    Code:        +%d -%d (%d files)@]"
    s.total_issues s.open_issues s.closed_issues
    s.total_prs s.open_prs s.merged_prs s.closed_prs s.draft_prs
    s.total_discussions s.answered_discussions
    s.total_releases s.total_users
    s.total_additions s.total_deletions s.total_files_changed

let pp_stats_compact ppf s =
  Fmt.pf ppf "I:%d P:%d D:%d R:%d (+%d -%d)"
    s.total_issues s.total_prs s.total_discussions s.total_releases
    s.total_additions s.total_deletions
