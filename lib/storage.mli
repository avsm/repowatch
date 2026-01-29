(*---------------------------------------------------------------------------
   Copyright (c) 2026 Anil Madhavapeddy <anil@recoil.org>. All rights reserved.
   SPDX-License-Identifier: ISC
  ---------------------------------------------------------------------------*)

(** Persistent storage for sync results.

    This module provides functions to save and load weekly repository data
    in the ruminant JSON format, maintaining the directory structure
    [data/gh/{owner}/{repo}/]. *)

(** {1 Path Construction} *)

val data_dir :
  base_dir:Eio.Fs.dir_ty Eio.Path.t ->
  owner:string ->
  repo:string ->
  Eio.Fs.dir_ty Eio.Path.t
(** [data_dir ~base_dir ~owner ~repo] returns the directory path for
    repository data: [base_dir/gh/{owner}/{repo}/]. *)

val week_filename : week:Week.t -> string
(** [week_filename ~week] returns the filename for a week's data:
    [week-{WW}-{YYYY}.json]. *)

(** {1 Saving Data} *)

val save_week :
  fs:Eio.Fs.dir_ty Eio.Path.t ->
  base_dir:string ->
  owner:string ->
  repo:string ->
  week:Week.t ->
  data:Types.Week_data.t ->
  unit
(** [save_week ~fs ~base_dir ~owner ~repo ~week ~data] saves the weekly
    data to a JSON file, creating directories as needed.

    The file is written to [{base_dir}/gh/{owner}/{repo}/week-{WW}-{YYYY}.json]. *)

(** {1 Loading Data} *)

val load_week :
  fs:Eio.Fs.dir_ty Eio.Path.t ->
  base_dir:string ->
  owner:string ->
  repo:string ->
  week:Week.t ->
  Types.Week_data.t option
(** [load_week ~fs ~base_dir ~owner ~repo ~week] loads existing week data
    if present. Returns [None] if the file does not exist. *)

val list_cached_weeks :
  fs:Eio.Fs.dir_ty Eio.Path.t ->
  base_dir:string ->
  owner:string ->
  repo:string ->
  Week.t list
(** [list_cached_weeks ~fs ~base_dir ~owner ~repo] lists all cached weeks
    for a repository, sorted by date. *)

(** {1 Directory Management} *)

val ensure_dir : Eio.Fs.dir_ty Eio.Path.t -> unit
(** [ensure_dir path] creates the directory and all parent directories
    if they don't exist. *)
