(*---------------------------------------------------------------------------
   Copyright (c) 2026 Anil Madhavapeddy <anil@recoil.org>. All rights reserved.
   SPDX-License-Identifier: ISC
  ---------------------------------------------------------------------------*)

(** File loading utilities for GitHub activity data.

    This module provides functions for loading JSON files from the filesystem
    and discovering files in directory structures. *)

(** {1 File Loading} *)

val load_file :
  Eio.Fs.dir_ty Eio.Path.t -> string -> (Types.Week_data.t, string) result
(** [load_file fs path] loads and parses a single JSON file.

    @param fs The filesystem capability
    @param path Path to the JSON file *)

val load_file_exn : Eio.Fs.dir_ty Eio.Path.t -> string -> Types.Week_data.t
(** [load_file_exn fs path] loads and parses a single JSON file.
    Raises [Failure] on error. *)

(** {1 Directory Loading} *)

val find_json_files : Eio.Fs.dir_ty Eio.Path.t -> string -> string list
(** [find_json_files fs dir] finds all JSON files in a directory tree.

    Files are returned in sorted order, which for the week-NN-YYYY.json format
    results in chronological ordering.

    @param fs The filesystem capability
    @param dir Root directory to search *)

val load_directory :
  Eio.Fs.dir_ty Eio.Path.t ->
  string ->
  (Types.Week_data.t list, (string * string) list) result
(** [load_directory fs dir] loads all JSON files from a directory.

    Returns [Ok data] if all files parse successfully, or [Error errors] with
    a list of (filename, error message) pairs for files that failed to parse. *)

val load_directory_partial :
  Eio.Fs.dir_ty Eio.Path.t ->
  string ->
  Types.Week_data.t list * (string * string) list
(** [load_directory_partial fs dir] loads all JSON files, returning both
    successfully parsed data and errors.

    This is useful when you want to process whatever data is available
    even if some files fail to parse. *)

(** {1 Repository Discovery} *)

val find_repos : Eio.Fs.dir_ty Eio.Path.t -> string -> string list
(** [find_repos fs data_dir] finds repository paths in a ruminant data directory.

    The ruminant format stores data in [data/gh/{owner}/{repo}/] structure.
    This function returns a list of "owner/repo" strings.

    @param fs The filesystem capability
    @param data_dir Root of the ruminant data directory (e.g., "data/gh") *)

val load_repo :
  Eio.Fs.dir_ty Eio.Path.t ->
  data_dir:string ->
  owner:string ->
  repo:string ->
  (Types.Week_data.t list, (string * string) list) result
(** [load_repo fs ~data_dir ~owner ~repo] loads all data for a repository.

    @param fs The filesystem capability
    @param data_dir Root of the ruminant data directory
    @param owner Repository owner
    @param repo Repository name *)
