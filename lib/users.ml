(*---------------------------------------------------------------------------
   Copyright (c) 2026 Anil Madhavapeddy <anil@recoil.org>. All rights reserved.
   SPDX-License-Identifier: ISC
  ---------------------------------------------------------------------------*)

(* Common words to exclude from username detection *)
let excluded_words =
  [
    (* Common English words that might appear with @ *)
    "all";
    "everyone";
    "here";
    "channel";
    "team";
    "author";
    "authors";
    "maintainer";
    "maintainers";
    "reviewer";
    "reviewers";
    "user";
    "users";
    "admin";
    "admins";
    "bot";
    "bots";
    "ghost";
    (* Programming terms *)
    "param";
    "params";
    "return";
    "returns";
    "type";
    "types";
    "value";
    "values";
    "deprecated";
    "since";
    "see";
    "link";
    "code";
    "example";
    "note";
    "warning";
    "todo";
    "fixme";
    "hack";
    (* OCaml-specific terms *)
    "raise";
    "raises";
    "inline";
    "ocaml";
    "opam";
    "dune";
    "module";
    "functor";
    "mli";
    "cma";
    "cmo";
    "cmx";
    "cmi";
    (* Git/GitHub terms *)
    "dependabot";
    "github";
    "actions";
    "codecov";
    "renovate";
  ]

(* Check if a string looks like a hex hash (commit SHA fragment) *)
let looks_like_hex s =
  String.length s >= 6
  && String.for_all
       (fun c -> (c >= '0' && c <= '9') || (c >= 'a' && c <= 'f'))
       (String.lowercase_ascii s)

let is_valid_username s =
  let len = String.length s in
  if len < 2 || len > 39 then false
  else if List.mem (String.lowercase_ascii s) excluded_words then false
  else if looks_like_hex s then false
  else
    (* Must start with letter *)
    let first = s.[0] in
    if not ((first >= 'a' && first <= 'z') || (first >= 'A' && first <= 'Z'))
    then false
    else
      (* Must not start or end with hyphen *)
      if s.[0] = '-' || s.[len - 1] = '-' then false
      else
        (* Must contain only alphanumeric and single hyphens *)
        let rec check i prev_hyphen =
          if i >= len then true
          else
            let c = s.[i] in
            if c = '-' then
              if prev_hyphen then false (* consecutive hyphens *)
              else check (i + 1) true
            else if
              (c >= 'a' && c <= 'z')
              || (c >= 'A' && c <= 'Z')
              || (c >= '0' && c <= '9')
            then check (i + 1) false
            else false
        in
        check 0 false

(* Extract @mentions from text *)
let extract_mentions text =
  let len = String.length text in
  let rec find_at i acc =
    if i >= len then acc
    else if text.[i] = '@' then
      let rec read_username j =
        if j >= len then j
        else
          let c = text.[j] in
          if
            (c >= 'a' && c <= 'z')
            || (c >= 'A' && c <= 'Z')
            || (c >= '0' && c <= '9')
            || c = '-'
          then read_username (j + 1)
          else j
      in
      let end_pos = read_username (i + 1) in
      if end_pos > i + 1 then
        let username = String.sub text (i + 1) (end_pos - i - 1) in
        if is_valid_username username then find_at end_pos (username :: acc)
        else find_at end_pos acc
      else find_at (i + 1) acc
    else find_at (i + 1) acc
  in
  find_at 0 [] |> List.sort_uniq String.compare

(* Extract username from comment format "@username: body" *)
let extract_comment_author comment =
  if String.length comment > 1 && comment.[0] = '@' then
    try
      let colon_pos = String.index comment ':' in
      let username = String.sub comment 1 (colon_pos - 1) in
      if is_valid_username username then Some username else None
    with Not_found -> None
  else None

let extract_from_week_data data =
  let users = ref [] in
  let add u = if is_valid_username u then users := u :: !users in
  (* Issue authors and mentions *)
  List.iter
    (fun issue ->
      add (Types.Issue.user issue);
      List.iter (fun m -> add m) (extract_mentions (Types.Issue.body issue));
      List.iter
        (fun comment ->
          Option.iter add (extract_comment_author comment);
          List.iter (fun m -> add m) (extract_mentions comment))
        (Types.Issue.comments issue))
    (Types.Week_data.issues data);
  (* PR authors and mentions *)
  List.iter
    (fun pr ->
      add (Types.Pr.user pr);
      List.iter (fun m -> add m) (extract_mentions (Types.Pr.body pr));
      List.iter
        (fun comment ->
          Option.iter add (extract_comment_author comment);
          List.iter (fun m -> add m) (extract_mentions comment))
        (Types.Pr.comments pr))
    (Types.Week_data.prs data);
  (* Good first issues *)
  List.iter
    (fun issue ->
      add (Types.Issue.user issue);
      List.iter (fun m -> add m) (extract_mentions (Types.Issue.body issue)))
    (Types.Week_data.good_first_issues data);
  (* Discussion authors *)
  List.iter
    (fun disc ->
      add (Types.Discussion.user disc);
      List.iter (fun m -> add m) (extract_mentions (Types.Discussion.body disc)))
    (Types.Week_data.discussions data);
  (* Release authors *)
  List.iter
    (fun rel -> add (Types.Release.author rel))
    (Types.Week_data.releases data);
  (* Return unique sorted list *)
  !users |> List.sort_uniq String.compare
