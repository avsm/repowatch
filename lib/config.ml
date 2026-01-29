(*---------------------------------------------------------------------------
   Copyright (c) 2026 Anil Madhavapeddy <anil@recoil.org>. All rights reserved.
   SPDX-License-Identifier: ISC
  ---------------------------------------------------------------------------*)

module Repository = struct
  type t = {
    owner : string;
    repo : string;
    group : string option;
  }

  let make ~owner ~repo ?group () = { owner; repo; group }
  let owner t = t.owner
  let repo t = t.repo
  let group t = t.group
  let full_name t = Printf.sprintf "%s/%s" t.owner t.repo

  let codec =
    Tomlt.(
      Table.(
        obj (fun owner repo group -> { owner; repo; group })
        |> mem "owner" string ~enc:(fun t -> t.owner)
        |> mem "repo" string ~enc:(fun t -> t.repo)
        |> opt_mem "group" string ~enc:(fun t -> t.group)
        |> finish))
end

module Github = struct
  type t = { token_env : string }

  let default_token_env = "GITHUB_TOKEN"
  let make ?(token_env = default_token_env) () = { token_env }
  let token_env t = t.token_env
  let get_token t = Sys.getenv_opt t.token_env

  let codec =
    Tomlt.(
      Table.(
        obj (fun token_env -> { token_env })
        |> mem "token_env" string ~dec_absent:default_token_env
             ~enc:(fun t -> t.token_env)
        |> finish))
end

module Cache = struct
  type t = {
    directory : string option;
    ttl_hours : int;
  }

  let default_ttl_hours = 24
  let make ?directory ?(ttl_hours = default_ttl_hours) () = { directory; ttl_hours }
  let directory t = t.directory
  let ttl_hours t = t.ttl_hours

  let codec =
    Tomlt.(
      Table.(
        obj (fun directory ttl_hours -> { directory; ttl_hours })
        |> opt_mem "directory" string ~enc:(fun t -> t.directory)
        |> mem "ttl_hours" int ~dec_absent:default_ttl_hours
             ~enc:(fun t -> t.ttl_hours)
        |> finish))
end

module Sync = struct
  type t = {
    output_dir : string;
    max_pages : int;
    early_exit_pages : int;
  }

  let default_output_dir = "data/gh"
  let default_max_pages = 20
  let default_early_exit_pages = 5

  let make ?(output_dir = default_output_dir) ?(max_pages = default_max_pages)
      ?(early_exit_pages = default_early_exit_pages) () =
    { output_dir; max_pages; early_exit_pages }

  let output_dir t = t.output_dir
  let max_pages t = t.max_pages
  let early_exit_pages t = t.early_exit_pages

  let codec =
    Tomlt.(
      Table.(
        obj (fun output_dir max_pages early_exit_pages ->
            { output_dir; max_pages; early_exit_pages })
        |> mem "output_dir" string ~dec_absent:default_output_dir
             ~enc:(fun t -> t.output_dir)
        |> mem "max_pages" int ~dec_absent:default_max_pages
             ~enc:(fun t -> t.max_pages)
        |> mem "early_exit_pages" int ~dec_absent:default_early_exit_pages
             ~enc:(fun t -> t.early_exit_pages)
        |> finish))
end

type t = {
  github : Github.t;
  repositories : Repository.t list;
  cache : Cache.t;
  sync : Sync.t;
}

let default_github = Github.make ()
let default_cache = Cache.make ()
let default_sync = Sync.make ()

let make ?(github = default_github) ?(repositories = []) ?(cache = default_cache)
    ?(sync = default_sync) () =
  { github; repositories; cache; sync }

let default = make ()
let github t = t.github
let repositories t = t.repositories
let cache t = t.cache
let sync t = t.sync

let codec =
  Tomlt.(
    Table.(
      obj (fun github repositories cache sync ->
          { github; repositories; cache; sync })
      |> mem "github" Github.codec ~dec_absent:default_github
           ~enc:(fun t -> t.github)
      |> mem "repositories" (list Repository.codec) ~dec_absent:[]
           ~enc:(fun t -> t.repositories)
      |> mem "cache" Cache.codec ~dec_absent:default_cache
           ~enc:(fun t -> t.cache)
      |> mem "sync" Sync.codec ~dec_absent:default_sync ~enc:(fun t -> t.sync)
      |> finish))

let load_from_path path =
  let content = Eio.Path.load path in
  match Tomlt_bytesrw.decode_string codec content with
  | Ok config -> config
  | Error e -> failwith (Tomlt.Error.to_string e)

let load_from_path_opt path =
  try
    let content = Eio.Path.load path in
    match Tomlt_bytesrw.decode_string codec content with
    | Ok config -> Some config
    | Error _ -> None
  with _ -> None

let xdg ~fs = Xdge.create fs "repowatch"

let load_xdg ~fs =
  let xdg = xdg ~fs in
  match Xdge.find_config_file xdg "config.toml" with
  | Some path -> load_from_path path
  | None -> failwith "No repowatch configuration found in XDG config directories"

let load_xdg_opt ~fs =
  let xdg = xdg ~fs in
  match Xdge.find_config_file xdg "config.toml" with
  | Some path -> load_from_path_opt path
  | None -> None

let config_dir ~fs =
  let xdg = xdg ~fs in
  Xdge.config_dir xdg
