(*---------------------------------------------------------------------------
   Copyright (c) 2026 Anil Madhavapeddy <anil@recoil.org>. All rights reserved.
   SPDX-License-Identifier: ISC
  ---------------------------------------------------------------------------*)

let data_dir ~base_dir ~owner ~repo =
  Eio.Path.(base_dir / "gh" / owner / repo)

let week_filename ~week =
  Printf.sprintf "week-%02d-%04d.json" (Week.week week) (Week.year week)

let ensure_dir path =
  (* Create directory tree if it doesn't exist *)
  try Eio.Path.mkdirs ~exists_ok:true ~perm:0o755 path
  with Eio.Io _ -> ()

let save_week ~fs ~base_dir ~owner ~repo ~week ~data =
  let dir = data_dir ~base_dir:(Eio.Path.(fs / base_dir)) ~owner ~repo in
  ensure_dir dir;
  let filename = week_filename ~week in
  let filepath = Eio.Path.(dir / filename) in
  let json = Codec.encode_string data in
  Eio.Path.save ~create:(`Or_truncate 0o644) filepath json

let load_week ~fs ~base_dir ~owner ~repo ~week =
  let dir = data_dir ~base_dir:(Eio.Path.(fs / base_dir)) ~owner ~repo in
  let filename = week_filename ~week in
  let filepath = Eio.Path.(dir / filename) in
  try
    let content = Eio.Path.load filepath in
    match Codec.decode_string content with
    | Ok data -> Some data
    | Error _ -> None
  with Eio.Io _ -> None

let parse_week_filename filename =
  (* Parse "week-WW-YYYY.json" *)
  try
    if String.length filename < 17 then None
    else if not (String.sub filename 0 5 = "week-") then None
    else if not (String.sub filename (String.length filename - 5) 5 = ".json")
    then None
    else
      let week_str = String.sub filename 5 2 in
      let year_str = String.sub filename 8 4 in
      let week_num = int_of_string week_str in
      let year = int_of_string year_str in
      Some (Week.of_year_week ~year ~week:week_num)
  with _ -> None

let list_cached_weeks ~fs ~base_dir ~owner ~repo =
  let dir = data_dir ~base_dir:(Eio.Path.(fs / base_dir)) ~owner ~repo in
  try
    let entries = Eio.Path.read_dir dir in
    entries
    |> List.filter_map parse_week_filename
    |> List.sort Week.compare
  with Eio.Io _ -> []
