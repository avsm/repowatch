(*---------------------------------------------------------------------------
   Copyright (c) 2026 Anil Madhavapeddy <anil@recoil.org>. All rights reserved.
   SPDX-License-Identifier: ISC
  ---------------------------------------------------------------------------*)

let load_file fs path = Codec.decode_file fs path

let load_file_exn fs path =
  match load_file fs path with
  | Ok data -> data
  | Error e -> failwith e

let is_json_file name =
  String.length name > 5 && String.sub name (String.length name - 5) 5 = ".json"

let rec find_json_files_rec fs dir acc =
  let path = Eio.Path.(fs / dir) in
  let entries =
    try Eio.Path.read_dir path
    with _ -> []
  in
  List.fold_left
    (fun acc entry ->
      let entry_path = Filename.concat dir entry in
      let full_path = Eio.Path.(fs / entry_path) in
      match Eio.Path.kind ~follow:true full_path with
      | `Directory -> find_json_files_rec fs entry_path acc
      | `Regular_file when is_json_file entry -> entry_path :: acc
      | _ -> acc)
    acc entries

let find_json_files fs dir =
  find_json_files_rec fs dir [] |> List.sort String.compare

let load_directory fs dir =
  let files = find_json_files fs dir in
  let results =
    List.map
      (fun file ->
        match load_file fs file with
        | Ok data -> `Ok (file, data)
        | Error e -> `Error (file, e))
      files
  in
  let successes, errors =
    List.partition_map
      (function
        | `Ok (_, data) -> Either.Left data
        | `Error (file, e) -> Either.Right (file, e))
      results
  in
  if errors = [] then Ok successes else Error errors

let load_directory_partial fs dir =
  let files = find_json_files fs dir in
  List.fold_left
    (fun (data, errors) file ->
      match load_file fs file with
      | Ok d -> (d :: data, errors)
      | Error e -> (data, (file, e) :: errors))
    ([], []) files
  |> fun (data, errors) -> (List.rev data, List.rev errors)

let find_repos fs data_dir =
  let path = Eio.Path.(fs / data_dir) in
  let owners =
    try Eio.Path.read_dir path
    with _ -> []
  in
  List.fold_left
    (fun acc owner ->
      let owner_path = Eio.Path.(fs / Filename.concat data_dir owner) in
      match Eio.Path.kind ~follow:true owner_path with
      | `Directory ->
          let repos =
            try Eio.Path.read_dir owner_path
            with _ -> []
          in
          List.fold_left
            (fun acc repo ->
              let repo_path =
                Eio.Path.(fs / Filename.concat (Filename.concat data_dir owner) repo)
              in
              match Eio.Path.kind ~follow:true repo_path with
              | `Directory -> Printf.sprintf "%s/%s" owner repo :: acc
              | _ -> acc)
            acc repos
      | _ -> acc)
    [] owners
  |> List.sort String.compare

let load_repo fs ~data_dir ~owner ~repo =
  let dir = Filename.concat (Filename.concat data_dir owner) repo in
  load_directory fs dir
